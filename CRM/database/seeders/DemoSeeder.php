<?php

namespace Database\Seeders;

use App\Models\ClientRequest;
use App\Models\SavedView;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Modules\Clients\Client;
use Modules\Core\Numbering\NextNumber;
use Modules\Expenses\Expense;
use Modules\Invoices\Invoice;
use Modules\Leads\Lead;
use Modules\Payments\Payment;
use Modules\Petty\PettyEntry;
use Modules\Projects\Meeting;
use Modules\Projects\Project;
use Modules\Proposals\Proposal;
use Modules\Proposals\ProposalTemplate;
use Modules\Renewals\Renewal;
use Modules\Renewals\RenewalService;
use Modules\Settings\SettingStore;
use Modules\Tasks\Task;
use Modules\Work\Attendance;
use Modules\Work\FieldVisit;
use Modules\Work\Leave;
use Modules\Work\OvertimeEntry;

/**
 * Demo content for the features that ship empty on a fresh install:
 * saved list views, client-portal requests, the renewals pipeline and
 * proposal templates. Safe to re-run: every row is keyed by a natural
 * unique value, so nothing is duplicated.
 */
class DemoSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::where('role', 'admin')->orderBy('id')->first();
        $manager = User::where('role', 'manager')->orderBy('id')->first();
        if (! $admin) {
            $this->command?->warn('DemoSeeder needs at least one admin user.');

            return;
        }

        $this->savedViews($admin);
        $this->clientRequests($manager?->id);
        $this->renewals();
        $this->proposalTemplates($admin);
        $this->recentActivity($admin->id);
        $this->hrToday();
    }

    /** Attendance and HR records for the current week. */
    private function hrToday(): void
    {
        $today = now()->startOfDay();
        $staff = User::where('is_active', true)->orderBy('id')->limit(8)->get();
        if ($staff->isEmpty()) {
            return;
        }
        $marked = 0;
        for ($back = 0; $back <= 6; $back++) {
            $day = $today->copy()->subDays($back);
            if ($day->isWeekend()) continue;
            foreach ($staff->take(6) as $i => $u) {
                if (Attendance::where('user_id', $u->id)->whereDate('day', $day->toDateString())->exists()) continue;
                $status = match (true) {
                    $back === 1 && $i === 2 => 'leave',
                    $back === 2 && $i === 4 => 'absent',
                    $back === 3 && $i === 5 => 'half',
                    default => 'present',
                };
                Attendance::mark($u->id, $day->toDateString(), $status, $status === 'present' ? null : 'Demo · '.$status);
                $marked++;
            }
        }
        // One open check-in today, one completed visit yesterday.
        foreach ([
            ['Demo · open site visit', 0, 0, null],
            ['Demo · closed site visit', 1, 1, 95],
        ] as [$note, $ui, $daysAgo, $minutes]) {
            $in = $today->copy()->subDays($daysAgo)->setTime(10, 15);
            FieldVisit::firstOrCreate(['note' => $note], [
                'user_id' => $staff[$ui]->id,
                'check_in_at' => $in,
                'in_lat' => 17.3850, 'in_lng' => 78.4867,
                'check_out_at' => $minutes ? $in->copy()->addMinutes($minutes) : null,
                'out_lat' => $minutes ? 17.3850 : null, 'out_lng' => $minutes ? 78.4867 : null,
            ]);
        }
        OvertimeEntry::firstOrCreate(
            ['user_id' => $staff[1]->id, 'day' => $today->toDateString()],
            ['minutes' => 90, 'note' => 'Demo · late release', 'status' => 'pending']
        );
        Leave::firstOrCreate(
            ['user_id' => $staff[3]->id, 'from_date' => $today->toDateString(), 'to_date' => $today->copy()->addDays(2)->toDateString()],
            ['type' => 'casual', 'reason' => 'Demo · family function', 'status' => 'pending']
        );
        $this->command?->info('HR: '.$marked.' attendance marks + recent visits/overtime/leave');
    }

    /**
     * Records dated relative to "today" so weekly panels, MTD widgets, the
     * dashboard calendar and overdue lists have something to show. Existing
     * history is left alone; rows are marked "Demo ·" and never duplicated.
     */
    private function recentActivity(int $adminId): void
    {
        $s = app(SettingStore::class);
        $today = now()->startOfDay();
        $clients = Client::orderBy('id')->limit(6)->get();
        $projects = Project::orderBy('id')->limit(6)->get();
        $staff = User::where('is_active', true)->orderBy('id')->get();
        if ($clients->isEmpty() || $projects->isEmpty() || $staff->isEmpty()) {
            return;
        }
        $client = fn (int $i) => $clients[$i % $clients->count()];
        $staffAt = fn (int $i) => $staff[$i % $staff->count()]->id;
        $count = ['payments' => 0, 'invoices' => 0, 'proposals' => 0, 'tasks' => 0];

        // Advance payments (no invoice attached) over the last week.
        foreach ([[0, 28000, 'upi', 8], [1, 12500, 'bank', 3], [2, 7500, 'cash', 1]] as $i => [$ci, $amount, $method, $days]) {
            $marker = 'Demo · recent advance '.($i + 1);
            if (Payment::where('notes', $marker)->exists()) continue;
            Payment::create([
                'number' => NextNumber::take($s->get('payments.prefix', 'PAY-'), 'payments'),
                'client_id' => $client($ci)->id,
                'amount' => $amount, 'method' => $method,
                'reference' => 'DEMO-ADV-'.($i + 1),
                'paid_on' => $today->copy()->subDays($days)->toDateString(),
                'notes' => $marker,
                'public_token' => Str::random(32),
            ]);
            $count['payments']++;
        }

        // Recent approved expenses.
        foreach ([
            ['Demo · Figma annual plan', 'software', 4500, 'Figma', 2],
            ['Demo · Site visit fuel', 'travel', 1850, 'HP Petrol', 1],
            ['Demo · Office internet', 'utilities', 3200, 'ACT Fibernet', 5],
        ] as [$title, $category, $amount, $vendor, $days]) {
            if (Expense::where('title', $title)->exists()) continue;
            Expense::create([
                'number' => NextNumber::take($s->get('expense.prefix', 'EXP-'), 'expenses'),
                'title' => $title, 'category' => $category, 'amount' => $amount,
                'spent_on' => $today->copy()->subDays($days)->toDateString(),
                'vendor' => $vendor, 'method' => 'bank',
                'status' => 'approved', 'approved_by' => $adminId,
                'approved_on' => $today->copy()->subDays($days)->toDateString(),
                'created_by' => $adminId,
            ]);
        }

        // Tasks spread across statuses with due dates around today.
        foreach ([
            ['Demo · Finalise Q4 GST filing', -1, 'todo', 'urgent'],
            ['Demo · Review website copy', 0, 'in_progress', 'high'],
            ['Demo · Send AMC renewal quotes', 1, 'in_progress', 'medium'],
            ['Demo · Migrate client backups', 3, 'review', 'high'],
            ['Demo · Close October books', -3, 'done', 'medium'],
            ['Demo · Update onboarding deck', -1, 'done', 'low'],
        ] as $i => [$title, $due, $status, $priority]) {
            $p = $projects[$i % $projects->count()];
            $t = Task::firstOrCreate(['title' => $title], [
                'project_id' => $p->id, 'client_id' => $p->client_id,
                'assigned_to' => $staffAt($i + 1),
                'status' => $status, 'priority' => $priority,
                'due_date' => $today->copy()->addDays($due)->toDateString(),
                'estimate_minutes' => 60 + $i * 30,
            ]);
            if ($t->wasRecentlyCreated) $count['tasks']++;
        }

        // Invoices across the statuses that matter this week, with real items.
        foreach ([
            ['Demo · recent invoice · overdue', 0, -22, -6, 'overdue', 'Panel upgrade', 2, 9500, 0],
            ['Demo · recent invoice · due today', 1, -8, 0, 'sent', 'CCTV service', 1, 14000, 0],
            ['Demo · recent invoice · open', 2, -2, 12, 'sent', 'Annual support', 1, 38000, 0],
            ['Demo · recent invoice · draft', 3, 0, 15, 'draft', 'Site survey', 1, 5000, 0],
            ['Demo · recent invoice · part paid', 4, -12, 3, 'partial', 'Network setup', 1, 26000, 10000],
        ] as [$marker, $ci, $issued, $due, $status, $desc, $qty, $rate, $advance]) {
            if (Invoice::where('notes', $marker)->exists()) continue;
            $c = $client($ci);
            $inv = Invoice::create([
                'number' => NextNumber::take($s->get('invoice.prefix', 'INV-'), 'invoices'),
                'client_id' => $c->id,
                'created_by' => $adminId, 'assigned_to' => $adminId,
                'issue_date' => $today->copy()->addDays($issued)->toDateString(),
                'due_date' => $today->copy()->addDays($due)->toDateString(),
                'status' => 'draft', 'gst_rate' => 18,
                'place_of_supply' => $c->state ?? $s->get('company.state', ''),
                'notes' => $marker, 'public_token' => Str::random(32),
            ]);
            $inv->items()->create([
                'description' => $desc, 'qty' => $qty, 'rate' => $rate,
                'amount' => $qty * $rate, 'tax_rate' => 18, 'unit' => 'NOS',
            ]);
            $inv->recalc();
            if ($advance > 0) {
                Payment::create([
                    'number' => NextNumber::take($s->get('payments.prefix', 'PAY-'), 'payments'),
                    'invoice_id' => $inv->id, 'client_id' => $c->id,
                    'amount' => $advance, 'method' => 'bank',
                    'paid_on' => $today->copy()->subDays(2)->toDateString(),
                    'public_token' => Str::random(32),
                ]);
                $inv->recalc();
            }
            $inv->update(['status' => $status]);
            $count['invoices']++;
        }

        // Proposals: one expiring this week, one comfortably open.
        foreach ([
            ['Demo · Website retainer', 0, 5, 'Monthly retainer', 15000],
            ['Demo · Office network refresh', 1, 30, 'Firewall and switches', 32000],
        ] as [$marker, $ci, $validDays, $desc, $rate]) {
            if (Proposal::where('notes', $marker)->exists()) continue;
            $c = $client($ci);
            $prop = Proposal::create([
                'number' => NextNumber::take($s->get('proposal.prefix', 'PROP-'), 'proposals'),
                'client_id' => $c->id, 'created_by' => $adminId, 'assigned_to' => $adminId,
                'status' => 'sent',
                'issue_date' => $today->copy()->subDays(3)->toDateString(),
                'valid_until' => $today->copy()->addDays($validDays)->toDateString(),
                'gst_rate' => 18, 'place_of_supply' => $c->state ?? '',
                'notes' => $marker, 'sign_token' => Str::random(32),
            ]);
            $prop->items()->create([
                'description' => $desc, 'qty' => 1, 'rate' => $rate,
                'amount' => $rate, 'tax_rate' => 18, 'unit' => 'NOS', 'billing' => 'once',
            ]);
            $prop->recalc();
            $count['proposals']++;
        }

        // Fresh leads with follow-ups this week.
        foreach ([
            ['Vivek Anand', 'Anand Textiles', 'website', 'new', 45000, 1],
            ['Fatima Noor', 'Noor Interiors', 'referral', 'contacted', 28000, 3],
            ['Arjun Reddy', 'Reddy Logistics', 'google', 'qualified', 68000, 5],
        ] as $i => [$name, $company, $source, $stage, $value, $follow]) {
            Lead::firstOrCreate(['name' => $name, 'company' => $company], [
                'phone' => '+91 90000 01'.(10 + $i), 'email' => 'demo.lead'.$i.'@example.com',
                'city' => 'Hyderabad', 'state' => 'Telangana',
                'source' => $source, 'stage' => $stage, 'value' => $value,
                'follow_up_on' => $today->copy()->addDays($follow)->toDateString(),
                'assigned_to' => $staffAt(2 + $i),
            ]);
        }

        // Meetings in the next few days.
        foreach ([['Demo · Weekly pipeline review', 1, 11], ['Demo · Client onboarding call', 3, 15]] as [$title, $days, $hour]) {
            Meeting::firstOrCreate(['title' => $title], [
                'starts_at' => now()->addDays($days)->setTime($hour, 0),
                'duration_minutes' => 45, 'attendees' => [],
                'agenda' => 'Demo meeting', 'created_by' => $adminId,
            ]);
        }

        // Petty cash for today and yesterday.
        foreach ([
            ['Float top-up', 'in', 5000, 2],
            ['Courier charges', 'out', 320, 1],
            ['Lunch for site visit', 'out', 780, 0],
        ] as [$note, $kind, $amount, $days]) {
            PettyEntry::firstOrCreate(['note' => 'Demo · '.$note], [
                'entry_date' => $today->copy()->subDays($days)->toDateString(),
                'kind' => $kind, 'amount' => $amount, 'created_by' => $adminId,
            ]);
        }

        // A few entries for the dashboard's recent-activity feed.
        $acts = [
            ['created', 'Invoice', 'Demo · recent invoice · overdue', 'Created: Invoice (demo, recent)'],
            ['created', 'Payment', 'Demo · recent advance 1', 'Created: Payment (demo, recent)'],
            ['created', 'Proposal', 'Demo · Website retainer', 'Created: Proposal (demo, recent)'],
            ['created', 'Task', 'Demo · Review website copy', 'Created: Task (demo, recent)'],
            ['updated', 'Lead', 'Vivek Anand', 'Moved: Lead stage new → contacted'],
            ['created', 'Meeting', 'Demo · Weekly pipeline review', 'Created: Meeting (demo, recent)'],
        ];
        foreach ($acts as $i => [$action, $type, $label, $desc]) {
            if (DB::table('activities')->where('description', $desc)->exists()) continue;
            DB::table('activities')->insert([
                'user_id' => $adminId, 'actor' => 'staff', 'action' => $action,
                'subject_type' => $type, 'subject_id' => 0,
                'label' => $label, 'description' => $desc,
                'created_at' => $today->copy()->subDays($i)->addHours(10),
                'updated_at' => $today->copy()->subDays($i)->addHours(10),
            ]);
        }

        $this->command?->info('Recent demo: '.implode(', ', array_map(fn ($k, $v) => "$k $v", array_keys($count), $count)));
    }

    private function savedViews(User $admin): void
    {
        $views = [
            ['clients.index', 'Active clients', ['status' => 'active'], true],
            ['clients.index', 'Dormant clients', ['status' => 'inactive'], false],
            ['invoices.index', 'Overdue invoices', ['status' => 'overdue'], false],
            ['invoices.index', 'Partly paid', ['status' => 'partial'], false],
            ['tasks.index', 'Doing · high priority', ['status' => 'in_progress', 'priority' => 'high'], false],
            ['tasks.index', 'Review queue', ['status' => 'review'], false],
            ['leads.index', 'Proposal stage', ['stage' => 'proposal'], false],
            ['leads.index', 'Referral leads', ['source' => 'referral'], false],
        ];
        foreach ($views as [$route, $name, $query, $isDefault]) {
            SavedView::firstOrCreate(
                ['user_id' => $admin->id, 'route' => $route, 'name' => $name],
                ['query' => $query, 'is_default' => $isDefault]
            );
        }
        $this->command?->info('Saved views: '.count($views));
    }

    private function clientRequests(?int $managerId): void
    {
        $rows = [
            [
                'client_id' => 1, 'client_user_id' => 1,
                'subject' => 'GST invoice correction',
                'body' => 'Invoice INV-00001 shows our old GSTIN. Can you reissue it with 36AAACM1234C1Z5?',
                'status' => 'open', 'priority' => 'high',
                'messages' => [
                    ['from' => 'client', 'author' => 'Rahul Deshmukh', 'body' => 'Invoice INV-00001 shows our old GSTIN. Can you reissue it with 36AAACM1234C1Z5?', 'at' => now()->subDays(2)->toIso8601String()],
                ],
            ],
            [
                'client_id' => 2, 'client_user_id' => 2,
                'subject' => 'Delivery delay on challan DC-00003',
                'body' => 'The Hyderabad shipment was promised for Monday but has not arrived.',
                'status' => 'in_progress', 'priority' => 'normal',
                'messages' => [
                    ['from' => 'client', 'author' => 'Sneha Iyer', 'body' => 'The Hyderabad shipment was promised for Monday but has not arrived.', 'at' => now()->subDays(4)->toIso8601String()],
                    ['from' => 'staff', 'author' => 'Aisha Khan', 'body' => 'Checked with the route driver — it left the warehouse today and reaches you tomorrow.', 'at' => now()->subDays(3)->toIso8601String()],
                ],
            ],
            [
                'client_id' => 3, 'client_user_id' => 3,
                'subject' => 'Schedule the AMC visit',
                'body' => 'Please plan the UPS maintenance visit for next week.',
                'status' => 'done', 'priority' => 'low',
                'messages' => [
                    ['from' => 'client', 'author' => 'Dr. Anil Kumar', 'body' => 'Please plan the UPS maintenance visit for next week.', 'at' => now()->subDays(9)->toIso8601String()],
                    ['from' => 'staff', 'author' => 'Aisha Khan', 'body' => 'Booked for Tuesday 11am with the Bengaluru engineer.', 'at' => now()->subDays(8)->toIso8601String()],
                    ['from' => 'client', 'author' => 'Dr. Anil Kumar', 'body' => 'Thank you, works for us.', 'at' => now()->subDays(7)->toIso8601String()],
                ],
            ],
        ];
        $made = 0;
        foreach ($rows as $row) {
            // The demo clients only exist on a populated install.
            if (! Client::whereKey($row['client_id'])->exists()) continue;
            $row['client_user_id'] = \App\Models\ClientUser::where('client_id', $row['client_id'])->value('id');
            $row['assigned_to'] = $managerId;
            ClientRequest::firstOrCreate(
                ['client_id' => $row['client_id'], 'subject' => $row['subject']],
                $row
            );
            $made++;
        }
        $this->command?->info('Client requests: '.$made);
    }

    private function renewals(): void
    {
        // Build the pipeline from the AMC / expiry / recurring sources that
        // already carry renewal dates, then spread a few across statuses.
        $counts = app(RenewalService::class)->sync();
        foreach ([
            ['amc', 6, 'won'],       // old website AMC already renewed
            ['expiry', 3, 'lost'],   // insurance lapsed
            ['recurring', 1, 'ignored'],
        ] as [$type, $id, $status]) {
            Renewal::where('source_type', $type)->where('source_id', $id)->update(['status' => $status]);
        }
        $this->command?->info('Renewals: '.array_sum($counts).' synced from sources');
    }

    private function proposalTemplates(User $admin): void
    {
        ProposalTemplate::firstOrCreate(['name' => 'Website redesign starter'], [
            'gst_rate' => 18, 'discount' => 0, 'place_of_supply' => 'Telangana',
            'notes' => 'Prices include design, build and launch. Content and photography are billed separately.',
            'scope' => "Discovery workshop and sitemap\nUX wireframes for up to 8 pages\nVisual design and responsive build\nLaunch, analytics and 14-day support",
            'results' => 'A faster, mobile-first site that turns visitors into enquiries.',
            'terms' => '50% on order, 50% before launch. Two revision rounds included.',
            'items' => [
                ['description' => 'Discovery and UX wireframes', 'hsn_code' => '998314', 'unit' => 'NOS', 'tax_rate' => 18, 'billing' => 'once', 'qty' => 1, 'rate' => 45000],
                ['description' => 'Visual design and responsive build', 'hsn_code' => '998314', 'unit' => 'NOS', 'tax_rate' => 18, 'billing' => 'once', 'qty' => 1, 'rate' => 90000],
                ['description' => 'Launch, analytics and support', 'hsn_code' => '998314', 'unit' => 'NOS', 'tax_rate' => 18, 'billing' => 'once', 'qty' => 1, 'rate' => 15000],
            ],
            'created_by' => $admin->id,
        ]);
        ProposalTemplate::firstOrCreate(['name' => 'AMC renewal'], [
            'gst_rate' => 18, 'discount' => 0, 'place_of_supply' => 'Karnataka',
            'notes' => 'Annual maintenance for the coming year.',
            'scope' => "Preventive visits every quarter\nRemote support on business days\nPriority response within 4 hours",
            'terms' => 'Valid 30 days. Renews yearly unless cancelled in writing.',
            'items' => [
                ['description' => 'Annual maintenance contract', 'hsn_code' => '998719', 'unit' => 'NOS', 'tax_rate' => 18, 'billing' => 'yearly', 'qty' => 1, 'rate' => 36000],
            ],
            'created_by' => $admin->id,
        ]);
        $this->command?->info('Proposal templates: 2');
    }
}
