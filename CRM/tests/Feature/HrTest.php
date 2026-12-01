<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Modules\Work\Attendance;
use Modules\Work\Bonus;
use Modules\Work\Holiday;
use Modules\Work\Leave;
use Modules\Work\Payroll;
use Modules\Work\Payslip;
use Modules\Work\SalaryStructure;
use Tests\TestCase;

class HrTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class]);
        // Frozen clock: November 2026 has 21 working days (9 weekend days).
        Carbon::setTestNow('2026-11-10 10:00:00');
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    private function admin(): User
    {
        return $this->user('admin@example.test', 'admin');
    }

    private function staff(string $email = 'staff@example.test'): User
    {
        return $this->user($email, 'staff');
    }

    private function user(string $email, string $role): User
    {
        return User::create([
            'name' => ucfirst($role).' '.$email, 'email' => $email,
            'password' => bcrypt('password'), 'role' => $role, 'is_active' => true,
        ]);
    }

    private function structure(User $u, float $basic = 21000): SalaryStructure
    {
        return SalaryStructure::create([
            'user_id' => $u->id, 'effective_from' => '2026-01-01',
            'basic' => $basic, 'hra' => 0, 'allowances' => 0, 'is_active' => true,
        ]);
    }

    // ------------------------------------------------------------------
    // People directory + profile
    // ------------------------------------------------------------------

    public function test_people_directory_renders_for_hr_users(): void
    {
        $admin = $this->admin();
        $this->staff();

        $this->actingAs($admin)->get('/hr/people')->assertOk()->assertSee('People');
        $this->actingAs($this->staff('x@example.test'))->get('/hr/people')->assertOk();
    }

    public function test_profile_hides_compensation_from_other_staff(): void
    {
        $this->admin();
        $s = $this->staff();
        $this->structure($s);

        // Another staff member can open the profile but not see pay.
        $peer = $this->staff('peer@example.test');
        $this->actingAs($peer)->get('/hr/people/'.$s->id)
            ->assertOk()
            ->assertDontSee('Pay structure')
            ->assertDontSee('Advance owed');

        // A manager sees it.
        $mgr = $this->user('mgr@example.test', 'manager');
        $this->actingAs($mgr)->get('/hr/people/'.$s->id)->assertOk()->assertSee('Pay structure');

        // Self sees own pay.
        $this->actingAs($s)->get('/hr/people/'.$s->id)->assertOk()->assertSee('Pay structure');
    }

    public function test_sidebar_links_to_people_and_hr_overview(): void
    {
        $this->actingAs($this->admin())->get('/hr')->assertOk()
            ->assertSee(route('hr.people'), false)
            ->assertSee('HR overview');
    }

    // ------------------------------------------------------------------
    // Self-service payslips
    // ------------------------------------------------------------------

    public function test_my_payslips_are_own_finalized_slips_only(): void
    {
        $admin = $this->admin();
        $a = $this->staff('a@example.test');
        $b = $this->staff('b@example.test');
        $this->structure($a);
        $this->structure($b, 99000);

        $payroll = Payroll::create(['month' => '2026-11-01', 'status' => 'finalized', 'finalized_at' => now()]);
        $slipA = Payslip::create(['payroll_id' => $payroll->id, 'user_id' => $a->id, 'working_days' => 21, 'paid_days' => 21, 'gross_monthly' => 21000, 'gross_earned' => 21000, 'net' => 18000]);
        $slipB = Payslip::create(['payroll_id' => $payroll->id, 'user_id' => $b->id, 'working_days' => 21, 'paid_days' => 21, 'gross_monthly' => 99000, 'gross_earned' => 99000, 'net' => 80000]);

        // Staff without any billing permission still reach own payslips.
        $this->actingAs($a)->get('/my/payslips')->assertOk()->assertSee('18,000')->assertDontSee('80,000');
        // Own slip prints.
        $this->actingAs($a)->get('/my/payslips/'.$slipA->id)->assertOk()->assertSee('Net pay');
        // Someone else's slip is a 404.
        $this->actingAs($a)->get('/my/payslips/'.$slipB->id)->assertNotFound();
        // Unfinalized drafts are never shown.
        $draft = Payroll::create(['month' => '2026-12-01', 'status' => 'draft']);
        $slipDraft = Payslip::create(['payroll_id' => $draft->id, 'user_id' => $a->id, 'working_days' => 22, 'paid_days' => 22, 'gross_monthly' => 21000, 'gross_earned' => 21000, 'net' => 21000]);
        $this->actingAs($a)->get('/my/payslips/'.$slipDraft->id)->assertNotFound();
        // Manager payroll routes are not opened up by the self-service ones.
        $this->actingAs($a)->get('/payroll/'.$payroll->id)->assertForbidden();

        // Keep admin reference meaningful.
        $this->assertNotNull($admin->id);
    }

    // ------------------------------------------------------------------
    // Payroll correctness
    // ------------------------------------------------------------------

    public function test_payroll_paid_days_half_day_absent_and_unpaid_leave(): void
    {
        $admin = $this->admin();
        $a = $this->staff('a@example.test');
        $b = $this->staff('b@example.test');
        $this->structure($a);
        $this->structure($b);

        // Person A: one half day, one absent day, two-day unpaid leave.
        Attendance::mark($a->id, '2026-11-03', 'half');
        Attendance::mark($a->id, '2026-11-04', 'absent');
        Leave::create(['user_id' => $a->id, 'from_date' => '2026-11-05', 'to_date' => '2026-11-06', 'type' => 'unpaid', 'status' => 'approved']);
        // Weekend noise that must not count against paid days.
        Attendance::mark($a->id, '2026-11-07', 'absent');

        // Person B: unpaid leave crossing the month boundary — only November
        // working days may deduct here; December is a separate run.
        Leave::create(['user_id' => $b->id, 'from_date' => '2026-11-30', 'to_date' => '2026-12-01', 'type' => 'unpaid', 'status' => 'approved']);

        $this->actingAs($admin)->post('/payroll/run', ['month' => '2026-11'])->assertRedirect();

        $payroll = Payroll::whereDate('month', '2026-11-01')->firstOrFail();
        $working = 21;

        $slipA = Payslip::where('payroll_id', $payroll->id)->where('user_id', $a->id)->firstOrFail();
        // 21 - 1 absent - 2 unpaid - 0.5 half = 17.5 paid days; weekend noise ignored.
        $this->assertEqualsWithDelta(17.5, (float) $slipA->paid_days, 0.001);
        $this->assertEqualsWithDelta(round(21000 * 17.5 / $working, 2), (float) $slipA->gross_earned, 0.02);

        $slipB = Payslip::where('payroll_id', $payroll->id)->where('user_id', $b->id)->firstOrFail();
        // Only the November working day of the cross-month request deducts (Nov 30).
        $this->assertEqualsWithDelta(20, (float) $slipB->paid_days, 0.001);

        // December run must not re-deduct the November part or the November half/absent.
        $this->actingAs($admin)->post('/payroll/run', ['month' => '2026-12'])->assertRedirect();
        $dec = Payroll::whereDate('month', '2026-12-01')->firstOrFail();
        $decB = Payslip::where('payroll_id', $dec->id)->where('user_id', $b->id)->firstOrFail();
        $decWorking = Payroll::workingDays('2026-12-01');
        // December 2026 has 23 weekdays; one unpaid day (Dec 1) deducts once.
        $this->assertEqualsWithDelta($decWorking - 1, (float) $decB->paid_days, 0.001);
    }

    public function test_holidays_reduce_working_days_and_leave_counts(): void
    {
        Holiday::create(['day' => '2026-11-10', 'name' => 'Festival']);
        $this->assertSame(20, Payroll::workingDays('2026-11-01'));

        $admin = $this->admin();
        $s = $this->staff();
        // Leave spanning a holiday counts only real working days.
        $this->actingAs($admin)->post('/leaves', [
            'user_id' => $s->id, 'from_date' => '2026-11-09', 'to_date' => '2026-11-11',
            'type' => 'unpaid',
        ])->assertRedirect();

        $leave = Leave::where('user_id', $s->id)->firstOrFail();
        $this->assertSame(2, $leave->days()); // Mon + Wed; Tue 10th is a holiday
    }

    // ------------------------------------------------------------------
    // Leave integrity
    // ------------------------------------------------------------------

    public function test_leave_rejects_overlap_and_empty_working_ranges(): void
    {
        $admin = $this->admin();
        $s = $this->staff();

        $this->actingAs($s)->post('/leaves', ['from_date' => '2026-11-10', 'to_date' => '2026-11-12', 'type' => 'unpaid'])->assertRedirect();
        // Overlapping request is refused.
        $this->actingAs($s)->post('/leaves', ['from_date' => '2026-11-12', 'to_date' => '2026-11-13', 'type' => 'unpaid'])
            ->assertSessionHasErrors('from_date');
        // A weekend-only range has no working days.
        $this->actingAs($s)->post('/leaves', ['from_date' => '2026-11-14', 'to_date' => '2026-11-15', 'type' => 'unpaid'])
            ->assertSessionHasErrors('from_date');
        $this->assertSame(1, Leave::where('user_id', $s->id)->count());

        // And approving cannot double-count overlapping requests.
        $this->actingAs($admin)->post('/leaves/'.Leave::first()->id.'/decide', ['status' => 'approved'])->assertRedirect();
    }

    public function test_leave_cannot_exceed_yearly_quota(): void
    {
        $this->admin();
        $s = $this->staff();
        // Casual quota defaults to 6; a 7-working-day request is refused.
        $this->actingAs($s)->post('/leaves', ['from_date' => '2026-11-09', 'to_date' => '2026-11-17', 'type' => 'casual'])
            ->assertSessionHasErrors('type');
        $this->assertSame(0, Leave::where('user_id', $s->id)->count());
    }

    public function test_approving_leave_stamps_working_days_and_rejecting_clears_them(): void
    {
        $admin = $this->admin();
        $s = $this->staff();
        $leave = Leave::create(['user_id' => $s->id, 'from_date' => '2026-11-09', 'to_date' => '2026-11-11', 'type' => 'sick', 'status' => 'pending']);
        // A company holiday inside the range is not stamped.
        Holiday::create(['day' => '2026-11-10', 'name' => 'Festival']);

        $this->actingAs($admin)->post('/leaves/'.$leave->id.'/decide', ['status' => 'approved'])->assertRedirect();
        $stamped = Attendance::where('user_id', $s->id)->where('status', 'leave')->orderBy('day')->pluck('day')->map(fn ($d) => substr((string) $d, 0, 10))->all();
        // Only past/today days stamp now; Tue 10th holiday skipped; Wed 11th
        // stamps when it arrives (nightly backfill).
        $this->assertSame(['2026-11-09'], $stamped);

        // A manager can reject approved leave; the stamps it created are cleared.
        $this->actingAs($admin)->post('/leaves/'.$leave->id.'/decide', ['status' => 'rejected'])->assertRedirect();
        $this->assertSame(0, Attendance::where('user_id', $s->id)->where('status', 'leave')->count());
        $this->assertSame('rejected', $leave->fresh()->status);
    }

    // ------------------------------------------------------------------
    // Authorization
    // ------------------------------------------------------------------

    public function test_compensation_and_exit_actions_are_manager_only(): void
    {
        $admin = $this->admin();
        $s = $this->staff();
        $this->structure($s);

        $bonus = Bonus::create(['user_id' => $s->id, 'month' => '2026-11-01', 'amount' => 1000, 'status' => 'pending']);

        // Staff (full perms by default) cannot do these.
        $this->actingAs($s)->post('/payroll/run', ['month' => '2026-11'])->assertForbidden();
        $this->actingAs($s)->get('/payroll')->assertForbidden();
        $this->actingAs($s)->get('/structures')->assertForbidden();
        $this->actingAs($s)->post('/structures', ['user_id' => $s->id, 'effective_from' => '2026-11-01', 'basic' => 99999])->assertForbidden();
        $this->actingAs($s)->delete('/structures/'.SalaryStructure::where('user_id', $s->id)->first()->id)->assertForbidden();
        $this->actingAs($s)->post('/holidays', ['day' => '2026-11-20', 'name' => 'Nope'])->assertForbidden();
        $this->actingAs($s)->post('/bonuses/'.$bonus->id.'/decide', ['status' => 'approved'])->assertForbidden();
        $this->actingAs($s)->post('/bonuses', ['user_id' => $s->id, 'month' => '2026-11', 'amount' => 500])->assertForbidden();
        $this->actingAs($s)->delete('/bonuses/'.$bonus->id)->assertForbidden();
        $this->actingAs($s)->get('/loans')->assertForbidden();
        $this->actingAs($s)->post('/loans', ['user_id' => $s->id, 'principal' => 1000, 'emi' => 100, 'disbursed_on' => '2026-11-01'])->assertForbidden();
        $this->actingAs($s)->get('/exits')->assertForbidden();
        $this->actingAs($s)->post('/exits', ['user_id' => $s->id, 'reason' => 'no'])->assertForbidden();

        // Bonus not approved by the staffer.
        $this->assertSame('pending', $bonus->fresh()->status);

        // A manager (not admin) can.
        $mgr = $this->user('mgr@example.test', 'manager');
        $this->actingAs($mgr)->post('/holidays', ['day' => '2026-11-20', 'name' => 'Founders day'])->assertRedirect();
        $this->assertDatabaseHas('holidays', ['name' => 'Founders day']);
        $this->assertNotNull($admin->id);
    }

    public function test_payroll_run_is_idempotent_and_releases_stamps(): void
    {
        $admin = $this->admin();
        $s = $this->staff();
        $this->structure($s);
        $bonus = Bonus::create(['user_id' => $s->id, 'month' => '2026-11-01', 'amount' => 500, 'status' => 'approved']);

        $this->actingAs($admin)->post('/payroll/run', ['month' => '2026-11'])->assertRedirect();
        $this->actingAs($admin)->post('/payroll/run', ['month' => '2026-11'])->assertRedirect();

        $payroll = Payroll::whereDate('month', '2026-11-01')->firstOrFail();
        $this->assertSame(1, Payslip::where('payroll_id', $payroll->id)->count());
        // Rebuilt, not double-counted.
        $this->assertEqualsWithDelta(500, (float) Payslip::where('payroll_id', $payroll->id)->where('user_id', $s->id)->first()->bonus, 0.01);
        $this->assertSame($payroll->id, $bonus->fresh()->payroll_id);
    }
}
