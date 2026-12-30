<?php

namespace App\Support;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;
use Modules\Clients\Client;
use Modules\Core\Numbering\NextNumber;
use Modules\Expenses\Expense;
use Modules\Invoices\Invoice;
use Modules\Leads\Lead;
use Modules\Payments\Payment;
use Modules\Products\Product;
use Modules\Projects\Project;
use Modules\Proposals\Proposal;
use Modules\Tasks\Task;

/**
 * The dataset a public demo server resets to every hour: three logins
 * (admin/manager are for the owner; the staff account is the shared visitor
 * login from config/demo.php) plus a small, realistic workspace assigned
 * mostly to the demo user so ownership-scoped screens are populated.
 * Run via `php artisan demo:reset` (which truncates first), but safe to
 * re-run standalone: demo rows are keyed naturally.
 */
class DemoServerSeeder extends Seeder
{
    public function run(): void
    {
        $password = (string) config('demo.password', 'Demo1234!');
        $admin = User::firstOrCreate(
            ['email' => config('demo.admin_email', 'demo-admin@demo.local')],
            ['name' => 'Demo Admin', 'password' => bcrypt($password), 'role' => 'admin', 'is_active' => true],
        );
        $manager = User::firstOrCreate(
            ['email' => config('demo.manager_email', 'demo-manager@demo.local')],
            ['name' => 'Demo Manager', 'password' => bcrypt($password), 'role' => 'manager', 'is_active' => true],
        );
        $demo = User::updateOrCreate(
            ['email' => config('demo.email', 'demo@demo.local')],
            ['name' => (string) config('demo.name', 'Demo User'), 'password' => bcrypt($password), 'role' => 'admin', 'is_active' => true],
        );

        $clients = [];
        foreach ([
            ['Priya Nair', 'Brightleaf Organics', 'priya@brightleaf.example', '+91 98200 41120', '27AAKCB4821F1Z5', 'Maharashtra'],
            ['Rohan Mehta', 'Mehta Textiles Pvt Ltd', 'rohan@mehtatex.example', '+91 99301 77845', '24AAACM7730E1Z2', 'Gujarat'],
            ['Ananya Iyer', 'Studio Ananya', 'hello@ananya.example', '+91 97420 55231', '29AAICS5520B1Z6', 'Karnataka'],
            ['Vikram Shah', 'Shah Logistics', 'vikram@shahlog.example', '+91 90040 88210', '36AAKCS9014D1Z9', 'Telangana'],
            ['Sana Khan', 'Khan Interiors', 'sana@khaninteriors.example', '+91 98111 20394', '07AAKCK3308C1Z4', 'Delhi'],
            ['Arjun Pillai', 'Pillai Foods', 'arjun@pillaifoods.example', '+91 98470 66418', '32AAKCP6612E1Z3', 'Kerala'],
        ] as [$name, $company, $email, $phone, $gstin, $state]) {
            $clients[] = Client::firstOrCreate(['email' => $email], [
                'name' => $name, 'company' => $company, 'phone' => $phone,
                'gstin' => $gstin, 'state' => $state, 'status' => 'active',
            ]);
        }

        // Client-portal demo login, attached to the first seeded client, with
        // a couple of requests so the portal's Requests page isn't empty.
        $portalUser = \App\Models\ClientUser::updateOrCreate(
            ['email' => (string) config('demo.client_email', 'client@demo.local')],
            [
                'client_id' => $clients[0]->id,
                'name' => $clients[0]->name,
                'password' => bcrypt((string) config('demo.client_password', 'Demo1234!')),
                'is_active' => true,
            ],
        );
        \App\Models\ClientRequest::firstOrCreate(
            ['client_id' => $clients[0]->id, 'subject' => 'Homepage copy changes'],
            [
                'client_user_id' => $portalUser->id,
                'body' => 'Could we update the homepage headline and add the new seasonal photos?',
                'status' => 'open', 'priority' => 'normal', 'assigned_to' => $demo->id,
                'messages' => [
                    ['from' => 'client', 'author' => $clients[0]->name, 'body' => 'Could we update the homepage headline and add the new seasonal photos?', 'at' => now()->subDay()->toIso8601String()],
                ],
            ],
        );

        foreach ([
            ['Website maintenance retainer', 'SRV-WEB-01', 15000, 18, '998313', 'MON'],
            ['Managed hosting (annual)', 'SRV-HOST-01', 24000, 18, '998315', 'NOS'],
            ['Brand identity package', 'PK-BRAND-01', 75000, 18, '998361', 'NOS'],
            ['Support hours block (10h)', 'SRV-SUP-10', 18000, 18, '998313', 'NOS'],
        ] as [$name, $sku, $rate, $tax, $hsn, $unit]) {
            Product::firstOrCreate(['sku' => $sku], [
                'name' => $name, 'description' => $name.'.', 'rate' => $rate,
                'tax_rate' => $tax, 'hsn_code' => $hsn, 'unit' => $unit, 'status' => 'active',
            ]);
        }

        $projects = [];
        foreach ([
            [$clients[0], 'Brightleaf e-commerce store', 'in_progress', 250000],
            [$clients[2], 'Studio portfolio refresh', 'in_progress', 85000],
            [$clients[4], 'Khan Interiors CRM rollout', 'new', 120000],
        ] as [$client, $name, $status, $budget]) {
            $projects[] = Project::firstOrCreate(['name' => $name], [
                'client_id' => $client->id, 'description' => $name.' — demo project.',
                'status' => $status, 'budget' => $budget,
                'start_date' => now()->subDays(9)->toDateString(), 'due_date' => now()->addDays(16)->toDateString(),
            ]);
        }

        foreach ([
            ['Design homepage hero section', 'in_progress', 'high', 0, 1],
            ['Fix checkout discount bug', 'todo', 'high', 2, 4],
            ['Write launch announcement post', 'todo', 'medium', 1, 6],
            ['Review hosting renewal dates', 'done', 'low', 0, -1],
        ] as [$title, $status, $priority, $projectIdx, $dueOffset]) {
            Task::firstOrCreate(['title' => $title], [
                'project_id' => $projects[$projectIdx]->id, 'client_id' => $projects[$projectIdx]->client_id,
                'assigned_to' => $demo->id, 'description' => $title.' (demo task).',
                'status' => $status, 'priority' => $priority, 'due_date' => now()->addDays($dueOffset)->toDateString(),
            ]);
        }

        foreach ([
            ['Kiran Rao', 'Globex Retail', 'qualified', 120000, 'referral'],
            ['Meera Joshi', 'Joshi Jewels', 'contacted', 64000, 'website'],
            ['Nikhil Verma', 'Verma Fitness', 'new', 45000, 'walk-in'],
            ['Tara Menon', 'Menon Travels', 'proposal', 98000, 'referral'],
        ] as [$name, $company, $stage, $value, $source]) {
            Lead::firstOrCreate(['email' => strtolower(str_replace(' ', '.', $name)).'@example.com'], [
                'name' => $name, 'company' => $company, 'phone' => '+91 90000 10000',
                'source' => $source, 'stage' => $stage, 'value' => $value,
                'follow_up_on' => now()->addDays(2)->toDateString(), 'assigned_to' => $demo->id,
            ]);
        }

        foreach ([
            [$clients[0], $projects[0], 'sent', [['Store design milestone', 1, 80000]], 18000],
            [$clients[2], $projects[1], 'partial', [['Portfolio design', 1, 42500]], 7650],
            [$clients[4], $projects[2], 'paid', [['CRM setup', 1, 60000]], 10800],
            [$clients[1], null, 'overdue', [['Textile catalogue shoot', 1, 32000]], 5760],
        ] as [$client, $project, $status, $items, $gst]) {
            if (Invoice::where('client_id', $client->id)->where('status', $status)->exists()) {
                continue;
            }
            $inv = Invoice::create([
                'number' => NextNumber::take('INV-', 'invoices'), 'client_id' => $client->id,
                'project_id' => $project?->id, 'issue_date' => now()->subDays($status === 'overdue' ? 40 : 6)->toDateString(),
                'due_date' => now()->addDays($status === 'overdue' ? -12 : 9)->toDateString(),
                'status' => 'draft', 'gst_rate' => 18, 'place_of_supply' => $client->state,
                'public_token' => Str::random(32), 'created_by' => $demo->id, 'assigned_to' => $demo->id,
            ]);
            foreach ($items as [$desc, $qty, $rate]) {
                $inv->items()->create(['description' => $desc, 'qty' => $qty, 'rate' => $rate, 'tax_rate' => 18, 'amount' => round($qty * $rate, 2)]);
            }
            $inv->recalc();
            if ($status === 'partial' || $status === 'paid') {
                $amount = $status === 'paid' ? (float) $inv->total : round((float) $inv->total / 2, 2);
                Payment::create([
                    'number' => NextNumber::take('PAY-', 'payments'), 'invoice_id' => $inv->id,
                    'client_id' => $client->id, 'amount' => $amount, 'method' => 'upi',
                    'paid_on' => now()->subDay()->toDateString(),
                ]);
            }
            $inv->update(['status' => $status]);
            if ($status === 'partial' || $status === 'paid') {
                $inv->refresh()->recalc();
                $inv->status = $status;
                $inv->save();
            }
        }

        foreach ([
            [$clients[3], 'Logistics dashboard proposal', 'sent'],
            [$clients[5], 'Food delivery website proposal', 'draft'],
        ] as [$client, $subject, $status]) {
            if (Proposal::where('client_id', $client->id)->where('status', $status)->exists()) {
                continue;
            }
            $prop = Proposal::create([
                'number' => NextNumber::take('PROP-', 'proposals'), 'client_id' => $client->id,
                'status' => 'draft', 'issue_date' => now()->toDateString(),
                'valid_until' => now()->addDays(14)->toDateString(), 'gst_rate' => 18,
                'sign_token' => Str::random(32), 'created_by' => $demo->id, 'assigned_to' => $demo->id,
            ]);
            $prop->items()->create(['description' => $subject.' — discovery & build', 'qty' => 1, 'rate' => 95000, 'tax_rate' => 18, 'amount' => 95000]);
            $prop->recalc();
            if ($status !== 'draft') {
                $prop->update(['status' => $status]);
            }
        }

        foreach ([
            ['Domain renewal', 'software', 1200, 'Namecheap'],
            ['Team lunch — client workshop', 'office', 2400, 'Cafe Madras'],
            ['Stock photos licence', 'marketing', 3900, 'Envato'],
        ] as [$title, $category, $amount, $vendor]) {
            $e = Expense::firstOrCreate(['title' => $title, 'vendor' => $vendor], [
                'category' => $category, 'amount' => $amount, 'spent_on' => now()->subDays(2)->toDateString(),
                'vendor' => $vendor, 'method' => 'card', 'created_by' => $demo->id,
            ]);
            $e->update(['number' => $e->number ?: NextNumber::take('EXP-', 'expenses'), 'status' => 'approved', 'approved_by' => $manager->id, 'approved_on' => now()->toDateString()]);
        }
    }
}
