<?php

namespace Modules\Projects\Http;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Modules\Clients\Client;
use Modules\Core\Numbering\NextNumber;
use Modules\Expenses\Expense;
use Modules\Invoices\Invoice;
use Modules\Projects\Project;
use Modules\Settings\SettingStore;
use Modules\Tasks\TaskTime;

class ProjectController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:work');
    }
    public function index(Request $r)
    {
        $q = Project::with('client')->with(['documents' => fn ($d) => $d->latest('id')->limit(2)])->withCount('tasks')->withCount('documents')->withCount(['tasks as done_tasks_count' => fn ($c) => $c->where('status', 'done')])->withSum('expenses as costs_sum', 'amount')->withSum(['invoices as billed_sum' => fn ($c) => $c->whereIn('status', ['sent', 'partial', 'paid', 'overdue'])], 'total')->orderByDesc('id');
        if ($r->filled('q')) {
            $s = '%'.$r->q.'%';
            $q->where(fn ($w) => $w->where('name', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)));
        }
        if ($r->filled('status')) {
            $q->where('status', $r->status);
        }
        $funnel = Project::select('status', DB::raw('COUNT(*) c'))->groupBy('status')->pluck('c', 'status');
        $stats = [
            'total' => Project::count(),
            'active' => Project::whereIn('status', ['new', 'in_progress'])->count(),
            'completed' => Project::where('status', 'completed')->count(),
            'budget' => (float) Project::sum('budget'),
        ];

        return view('projects.index', ['projects' => $q->paginate(perPage())->withQueryString(), 'q' => $r->q, 'status' => $r->status, 'funnel' => $funnel, 'stats' => $stats]);
    }

    public function show(Project $project)
    {
        $project->load(['client', 'tasks.times', 'tasks.checklist', 'tasks.blockers.blocker', 'expenses', 'invoices', 'documents']);
        $labor = $project->laborTotal();
        $estMin = $project->estimateMinutes();
        $workedMin = $project->workedMinutes();
        $unbilled = $project->unbilledTime();

        return view('projects.show', compact('project', 'labor', 'estMin', 'workedMin', 'unbilled'));
    }

    /**
     * Bill unbilled time: one draft invoice, one line per task
     * (hours × that task's rate), entries stamped so never double-billed.
     */
    public function billTime(Request $r, Project $project)
    {
        // Creating invoices needs real billing write access, not just work access.
        abort_unless(user_can('billing', 'full'), 403, 'Billing access is required to bill time.');

        $data = $r->validate(['gst_rate' => 'nullable|numeric|min:0|max:28']);
        $s = app(SettingStore::class);
        // Lock the project, then atomically claim each time entry so two
        // concurrent billing runs can never bill the same minutes twice.
        $result = DB::transaction(function () use ($project, $data, $s) {
            $locked = Project::whereKey($project->id)->lockForUpdate()->first();
            if (! $locked) {
                return ['error' => 'Project no longer exists.'];
            }
            $locked->load('client');
            $entries = $locked->unbilledTime();
            if ($entries->isEmpty()) {
                return ['error' => 'No unbilled time on this project.'];
            }
            $inv = Invoice::create([
                'number' => NextNumber::take($s->get('invoice.prefix', 'INV-'), 'invoices'),
                'client_id' => $locked->client_id, 'project_id' => $locked->id,
                'issue_date' => now()->toDateString(),
                'due_date' => now()->addDays((int) $s->get('invoice.due_days', 7))->toDateString(),
                'status' => 'draft', 'gst_rate' => $data['gst_rate'] ?? (float) $s->get('tax.default_gst_rate', 18),
                'place_of_supply' => $locked->client->state ?? $s->get('company.state', ''),
                'notes' => 'Billed time on '.$locked->name.'.',
                'currency' => $locked->client->currency ?? 'INR',
                'exchange_rate' => 1,
                'public_token' => Str::random(32), 'created_by' => auth()->id(),
            ]);
            $claimedTotal = 0;
            foreach ($entries->groupBy('task_id') as $taskId => $rows) {
                $task = $rows->first()->task;
                $mins = (int) $rows->sum('minutes');
                if ($mins < 1 || ! $task) {
                    continue;
                }
                $claimed = TaskTime::whereIn('id', $rows->pluck('id'))->whereNull('invoice_id')->update(['invoice_id' => $inv->id]);
                if ($claimed !== $rows->count()) {
                    throw new \RuntimeException('Some time entries were billed by another run — refresh and try again.');
                }
                $claimedTotal += $claimed;
                // Price from exact minutes (not rounded hours) so long and short
                // entries never drift by rounding.
                $amount = round(($mins / 60) * (float) $task->rate(), 2);
                $inv->items()->create([
                    'description' => $task->title.' — '.TaskTime::fmt($mins).' ('.$rows->count().' entries)',
                    'qty' => round($mins / 60, 4), 'unit' => 'HRS', 'rate' => $task->rate(),
                    'tax_rate' => null, 'amount' => $amount,
                ]);
            }
            if ($inv->items()->count() === 0) {
                $inv->delete();

                return ['error' => 'Nothing billable — entries below a minute are skipped.'];
            }
            $inv->recalc();

            return ['invoice' => $inv, 'entries' => $claimedTotal];
        });
        if (isset($result['error'])) {
            return back()->withErrors(['billing' => $result['error']]);
        }

        return redirect()->route('invoices.show', $result['invoice'])->with('ok', 'Draft invoice from '.$result['entries'].' time entries. Review and send.');
    }

    public function create()
    {
        return view('projects.form', ['project' => new Project, 'clients' => Client::orderBy('name')->get()]);
    }

    public function store(Request $r)
    {
        Project::create($r->validate(['client_id' => 'required|exists:clients,id', 'name' => 'required|string', 'description' => 'nullable|string', 'status' => 'nullable|string', 'start_date' => 'nullable|date', 'due_date' => 'nullable|date', 'budget' => 'nullable|numeric']));

        return redirect()->route('projects.index')->with('ok', 'Project saved.');
    }

    public function edit(Project $project)
    {
        return view('projects.form', ['project' => $project, 'clients' => Client::orderBy('name')->get()]);
    }

    public function update(Request $r, Project $project)
    {
        $project->update($r->validate(['client_id' => 'required|exists:clients,id', 'name' => 'required|string', 'description' => 'nullable|string', 'status' => 'nullable|string', 'start_date' => 'nullable|date', 'due_date' => 'nullable|date', 'budget' => 'nullable|numeric']));

        return redirect()->route('projects.index')->with('ok', 'Project updated.');
    }

    public function destroy(Project $project)
    {
        // Keep expenses for the books, just unlink them from the deleted project.
        Expense::where('project_id', $project->id)->update(['project_id' => null]);
        $project->delete();

        return back()->with('ok', 'Project moved to Trash.');
    }

    /** Bulk delete / status-change from the list checkboxes. */
    public function bulk(Request $r)
    {
        $data = $r->validate([
            'action' => 'required|in:delete,status', 'ids' => 'required|array|max:200', 'ids.*' => 'integer',
            'status' => 'required_if:action,status|in:new,in_progress,on_hold,completed,cancelled',
        ]);
        $done = 0;
        $errors = [];
        foreach (Project::whereIn('id', $data['ids'])->with('client')->get() as $project) {
            try {
                if ($data['action'] === 'delete') {
                    Expense::where('project_id', $project->id)->update(['project_id' => null]);
                    $project->delete();
                } else {
                    $project->update(['status' => $data['status']]);
                }
                $done++;
            } catch (\Throwable $e) {
                $errors[] = $project->name.': failed';
            }
        }
        return response()->json(['ok' => true, 'done' => $done, 'errors' => array_slice($errors, 0, 5)]);
    }
}
