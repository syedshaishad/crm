<?php

namespace Modules\Work\Http;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Billing\Asset;
use Modules\Work\Appraisal;
use Modules\Work\Attendance;
use Modules\Work\ExitRecord;
use Modules\Work\Leave;
use Modules\Work\Payslip;
use Modules\Work\SalaryAdvance;
use Modules\Work\SalaryStructure;
use Modules\Work\StaffLoan;
use Modules\Work\Training;
use Modules\Work\UserSkill;

/**
 * HR people directory + per-employee profile.
 *
 * Everyone with HR access sees a staff directory and public profile fields.
 * Compensation, attendance detail, advances, loans, assets, appraisals and
 * exit records are shown to managers, or to the person themselves.
 */
class PeopleController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:work');
    }

    protected function canManage(): bool
    {
        $me = auth()->user();

        return $me && ($me->isAdmin() || $me->isManager());
    }

    public function index(Request $r)
    {
        $q = User::query()->orderBy('name');
        $scope = $r->input('scope', 'active');
        if ($scope === 'former') {
            $q->where('is_active', false);
        } elseif ($scope !== 'all') {
            $q->where('is_active', true);
        }
        if ($r->filled('q')) {
            $term = '%'.str_replace(['%', '_'], ['\\%', '\\_'], trim((string) $r->input('q'))).'%';
            $q->where(function ($x) use ($term) {
                $x->where('name', 'like', $term)
                    ->orWhere('email', 'like', $term)
                    ->orWhere('designation', 'like', $term)
                    ->orWhere('department', 'like', $term)
                    ->orWhere('phone', 'like', $term);
            });
        }
        if ($r->filled('department')) {
            $q->where('department', $r->input('department'));
        }
        if ($r->filled('role')) {
            $q->where('role', $r->input('role'));
        }

        $departments = User::whereNotNull('department')->where('department', '!=', '')->distinct()->orderBy('department')->pluck('department');

        return view('hr.people', [
            'people' => $q->paginate(perPage())->withQueryString(),
            'departments' => $departments,
            'q' => trim((string) $r->input('q')),
            'scope' => $scope,
            'department' => (string) $r->input('department'),
            'role' => (string) $r->input('role'),
            'activeCount' => User::where('is_active', true)->count(),
            'totalCount' => User::count(),
            'canManage' => $this->canManage(),
        ]);
    }

    public function show(User $user)
    {
        $me = auth()->user();
        $canManage = $this->canManage();
        $isSelf = $me->id === $user->id;
        $canSeePrivate = $canManage || $isSelf;

        $monthStart = now()->startOfMonth()->toDateString();
        $monthEnd = now()->endOfMonth()->toDateString();
        $marks = Attendance::where('user_id', $user->id)
            ->whereDate('day', '>=', $monthStart)->whereDate('day', '<=', $monthEnd)
            ->pluck('status', 'day')->mapWithKeys(fn ($s, $d) => [substr((string) $d, 0, 10) => $s]);
        $thisMonth = ['present' => 0, 'half' => 0, 'leave' => 0, 'absent' => 0];
        foreach ($marks as $s) {
            if (isset($thisMonth[$s])) {
                $thisMonth[$s]++;
            }
        }

        $data = [
            'user' => $user,
            'canManage' => $canManage,
            'isSelf' => $isSelf,
            'canSeePrivate' => $canSeePrivate,
            'thisMonth' => $thisMonth,
            'thisMonthLabel' => now()->format('F Y'),
            'balances' => Leave::balances($user->id),
            'recentLeaves' => Leave::where('user_id', $user->id)->orderByDesc('from_date')->limit(6)->get(),
            'skills' => UserSkill::with('skill')->where('user_id', $user->id)->orderByDesc('level')->get(),
            'trainings' => Training::where('user_id', $user->id)->orderByDesc('completed_on')->limit(5)->get(),
            'month' => now()->format('Y-m'),
            'structure' => null, 'advance' => 0.0, 'loans' => collect(), 'assets' => collect(),
            'appraisal' => null, 'exit' => null, 'finalizedSlips' => 0,
        ];

        if ($canSeePrivate) {
            $data['structure'] = SalaryStructure::for($user->id, now()->toDateString());
            $data['advance'] = SalaryAdvance::balance($user->id);
            $data['loans'] = StaffLoan::where('user_id', $user->id)->where('status', 'active')->orderBy('id')->get();
            $data['assets'] = Asset::where('assigned_to', $user->id)->orderBy('name')->get();
            $data['appraisal'] = Appraisal::with('reviewer')->where('user_id', $user->id)->orderByDesc('id')->first();
            $data['exit'] = ExitRecord::where('user_id', $user->id)->orderByDesc('id')->first();
            $data['finalizedSlips'] = Payslip::where('user_id', $user->id)
                ->whereHas('payroll', fn ($q) => $q->where('status', 'finalized'))->count();
        }

        return view('hr.person', $data);
    }
}
