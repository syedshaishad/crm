<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Modules\Clients\Client;
use Modules\Documents\Document;
use Modules\Expenses\Expense;
use Modules\Invoices\Invoice;
use Modules\Leads\Lead;
use Modules\Payments\Payment;
use Modules\Products\Product;
use Modules\Projects\Project;
use Modules\Proposals\Proposal;
use Modules\Tasks\Task;

class SearchController extends Controller
{
    /** Universal search across every module (min 2 chars, 8 hits per group). */
    public function index(Request $r)
    {
        $q = trim((string) $r->input('q', ''));
        $groups = [];
        if (mb_strlen($q) >= 2) {
            $s = '%'.$q.'%';
            $u = auth()->user();

            // Check the module and the permission BEFORE querying: a denied
            // group costs nothing and can never leak through search.
            $add = function (string $label, string $module, ?string $perm, callable $items) use (&$groups) {
                if (! module_enabled($module)) {
                    return;
                }
                if ($perm !== null && ! user_can($perm, 'view')) {
                    return;
                }
                $rows = $items();
                if (count($rows)) {
                    $groups[] = ['label' => $label, 'items' => $rows];
                }
            };

            $add('Clients', 'Clients', 'sales', function () use ($s) {
                return Client::where(fn ($w) => $w->where('name', 'like', $s)->orWhere('company', 'like', $s)->orWhere('email', 'like', $s)->orWhere('phone', 'like', $s))->limit(8)->get()
                    ->map(fn ($c) => ['title' => $c->company ?: $c->name, 'sub' => $c->company ? $c->name : ($c->email ?: $c->phone), 'url' => route('clients.show', $c)])->all();
            });

            $add('Projects', 'Projects', 'work', function () use ($s) {
                return Project::with('client')->where('name', 'like', $s)->limit(8)->get()
                    ->map(fn ($p) => ['title' => $p->name, 'sub' => ($p->client->company ?? $p->client->name ?? '').' · '.$p->status, 'url' => route('projects.show', $p)])->all();
            });

            $add('Tasks', 'Tasks', 'work', function () use ($s) {
                return Task::with('project')->where('title', 'like', $s)->limit(8)->get()
                    ->map(fn ($t) => ['title' => $t->title, 'sub' => ($t->project->name ?? 'No project').' · '.$t->status, 'url' => route('tasks.edit', $t)])->all();
            });

            $add('Leads', 'Leads', 'sales', function () use ($s) {
                return Lead::where(fn ($w) => $w->where('name', 'like', $s)->orWhere('company', 'like', $s)->orWhere('phone', 'like', $s))->limit(8)->get()
                    ->map(fn ($l) => ['title' => $l->company ?: $l->name, 'sub' => ($l->phone ?: '').' · '.$l->stage, 'url' => route('leads.edit', $l)])->all();
            });

            $add('Invoices', 'Invoices', 'billing', function () use ($s, $u) {
                return Invoice::with('client')->visibleTo($u)->where(fn ($w) => $w->where('number', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)->orWhere('company', 'like', $s)))
                    ->limit(8)->get()
                    ->map(fn ($i) => ['title' => $i->number, 'sub' => ($i->client->company ?? $i->client->name ?? '').' · '.$i->status, 'url' => route('invoices.show', $i)])->all();
            });

            $add('Proposals', 'Proposals', 'sales', function () use ($s, $u) {
                return Proposal::with('client')->visibleTo($u)
                    ->where(fn ($w) => $w->where('number', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)->orWhere('company', 'like', $s)))
                    ->limit(8)->get()
                    ->map(fn ($p) => ['title' => $p->number, 'sub' => ($p->client->company ?? $p->client->name ?? '').' · '.$p->status, 'url' => route('proposals.show', $p)])->all();
            });

            $add('Payments', 'Payments', 'billing', function () use ($s) {
                return Payment::with(['invoice', 'client'])
                    ->where(fn ($w) => $w->where('number', 'like', $s)->orWhere('reference', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)->orWhere('company', 'like', $s)))
                    ->limit(8)->get()
                    ->map(fn ($p) => ['title' => $p->number ?? money($p->amount), 'sub' => ($p->client->name ?? '').' · '.$p->method, 'url' => $p->id ? route('payments.show', $p) : route('payments.index')])->all();
            });

            $add('Expenses', 'Expenses', 'billing', function () use ($s) {
                return Expense::where(fn ($w) => $w->where('title', 'like', $s)->orWhere('vendor', 'like', $s)->orWhere('number', 'like', $s))->limit(8)->get()
                    ->map(fn ($e) => ['title' => ($e->number ? $e->number.' · ' : '').$e->title, 'sub' => money($e->amount).' · '.$e->category, 'url' => route('expenses.show', $e)])->all();
            });

            $add('Documents', 'Documents', 'documents', function () use ($s) {
                return Document::where('name', 'like', $s)->limit(8)->get()
                    ->map(fn ($d) => ['title' => $d->name, 'sub' => fmt_size($d->size), 'url' => route('documents.download', $d)])->all();
            });

            $add('Products', 'Products', 'sales', function () use ($s) {
                return Product::where(fn ($w) => $w->where('name', 'like', $s)->orWhere('sku', 'like', $s)->orWhere('hsn_code', 'like', $s))->limit(8)->get()
                    ->map(fn ($p) => ['title' => $p->name, 'sub' => money($p->rate).($p->sku ? ' · '.$p->sku : ''), 'url' => route('products.edit', $p)])->all();
            });

            if ($u && $u->isAdmin()) {
                $users = User::where(fn ($w) => $w->where('name', 'like', $s)->orWhere('email', 'like', $s))->limit(8)->get();
                if ($users->isNotEmpty()) {
                    $groups[] = ['label' => 'Users', 'items' => $users->map(fn ($x) => [
                        'title' => $x->name, 'sub' => $x->email.' · '.$x->role,
                        'url' => route('settings.users.edit', $x),
                    ])->all()];
                }
            }

            // Command-style actions: typing "new inv" or "cash" jumps straight
            // to a screen. Same shape as search results, so the spot renders it.
            $actions = [
                ['New client', 'Action · Sales', 'clients.create', 'Clients', 'sales', 'new client add client'],
                ['New invoice', 'Action · Billing', 'invoices.create', 'Invoices', 'billing', 'new invoice bill'],
                ['New proposal', 'Action · Sales', 'proposals.create', 'Proposals', 'sales', 'new proposal quote'],
                ['New task', 'Action · Work', 'tasks.create', 'Tasks', 'work', 'new task todo'],
                ['New project', 'Action · Work', 'projects.create', 'Projects', 'work', 'new project'],
                ['New lead', 'Action · Sales', 'leads.create', 'Leads', 'sales', 'new lead'],
                ['New expense', 'Action · Billing', 'expenses.create', 'Expenses', 'billing', 'new expense spend'],
                ['New product', 'Action · Sales', 'products.create', 'Products', 'sales', 'new product item'],
                ['Cash flow', 'Go to · Dashboard', 'dashboard.cashflow', null, null, 'cash flow collections forecast'],
                ['Settings', 'Go to · Workspace', 'settings.index', null, null, 'settings preferences config'],
            ];
            $hits = [];
            foreach ($actions as $a) {
                if ($a[3] && ! module_enabled($a[3])) continue;
                if ($a[4] && ! user_can($a[4], 'view')) continue;
                if (str_contains(strtolower($a[0].' '.$a[5]), strtolower($q))) {
                    $hits[] = ['title' => $a[0], 'sub' => $a[1], 'url' => route($a[2])];
                }
            }
            if ($hits) {
                array_unshift($groups, ['label' => 'Actions', 'items' => array_slice($hits, 0, 6)]);
            }
        }
        if ($r->boolean('live') || $r->wantsJson()) {
            return response()->json(['q' => $q, 'groups' => $groups, 'total' => array_sum(array_map(fn ($g) => count($g['items']), $groups))]);
        }

        return view('search', compact('q', 'groups'));
    }
}
