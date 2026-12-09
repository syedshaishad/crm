<?php

namespace Modules\Projects;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Modules\Clients\Client;
use Modules\Documents\Document;
use Modules\Expenses\Expense;
use Modules\Tasks\Task;
use Modules\Tasks\TaskDependency;
use Modules\Tasks\TaskTime;

class Project extends Model
{
    use SoftDeletes;

    protected $fillable = ['client_id', 'name', 'description', 'status', 'start_date', 'due_date', 'budget'];

    protected $casts = ['start_date' => 'date', 'due_date' => 'date'];

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    public function tasks()
    {
        return $this->hasMany(Task::class);
    }

    public function expenses()
    {
        return $this->hasMany(Expense::class);
    }

    public function documents()
    {
        return $this->morphMany(Document::class, 'linkable');
    }

    public function feedback()
    {
        return $this->hasMany(ProjectFeedback::class);
    }

    public function csat(): ?float
    {
        $row = $this->feedback()->selectRaw('COUNT(*) as n, AVG(score) as a')->first();
        if (! $row || (int) $row->n === 0) {
            return null;
        }

        return round((float) $row->a, 1);
    }

    public function costTotal(): float
    {
        if ($this->relationLoaded('expenses')) {
            return (float) $this->expenses->sum('amount');
        }

        return (float) $this->expenses()->sum('amount');
    }

    /** Labor cost: logged hours × each task's rate. */
    public function laborTotal(): float
    {
        $tasks = $this->relationLoaded('tasks') ? $this->tasks : $this->tasks()->with('times')->get();

        return round($tasks->sum(fn ($t) => $t->laborCost()), 2);
    }

    /** Approved costs grouped by category (for the finance view). */
    public function costByCategory(): array
    {
        if ($this->relationLoaded('expenses')) {
            return $this->expenses
                ->where('status', 'approved')
                ->groupBy(fn ($e) => $e->category ?: 'other')
                ->map(fn ($rows) => (float) $rows->sum('amount'))
                ->sortDesc()
                ->all();
        }

        return $this->expenses()->where('status', 'approved')
            ->selectRaw('COALESCE(category,\'other\') as category, SUM(amount) as t')
            ->groupBy('category')->orderByDesc('t')->pluck('t', 'category')->all();
    }

    /** Estimate to complete: open tasks' remaining hours × their rates. */
    public function remainingCost(): float
    {
        $tasks = $this->relationLoaded('tasks')
            ? $this->tasks->whereNotIn('status', ['done'])
            : $this->tasks()->with('times')->whereNotIn('status', ['done'])->get();

        $total = 0;
        foreach ($tasks as $t) {
            $left = max(0, (int) $t->estimate_minutes - $t->minutesWorked());
            $total += $left / 60 * $t->rate();
        }

        return round($total, 2);
    }

    /** Forecast profit if the rest goes to estimate. */
    public function forecastProfit(): float
    {
        $spent = $this->relationLoaded('expenses')
            ? (float) $this->expenses->where('status', 'approved')->sum('amount')
            : (float) $this->expenses()->where('status', 'approved')->sum('amount');

        return round($this->billedTotal() - $spent - $this->laborTotal() - $this->remainingCost(), 2);
    }

    public function estimateMinutes(): int
    {
        if ($this->relationLoaded('tasks')) {
            return (int) $this->tasks->sum('estimate_minutes');
        }

        return (int) $this->tasks()->sum('estimate_minutes');
    }

    public function workedMinutes(): int
    {
        if ($this->relationLoaded('tasks')) {
            return (int) $this->tasks->sum(fn ($t) => $t->minutesWorked());
        }

        return (int) TaskTime::whereIn('task_id', $this->tasks()->pluck('id'))->sum('minutes');
    }

    /** Longest dependency chain (the critical path): task ids in order. */
    public function criticalPath(): array
    {
        if ($this->relationLoaded('tasks') && $this->tasks->every(fn ($t) => $t->relationLoaded('blockers'))) {
            $ids = $this->tasks->pluck('id');
            $deps = $this->tasks->flatMap(fn ($t) => $t->blockers)->groupBy('task_id');
        } else {
            $ids = $this->tasks()->pluck('id');
            $deps = TaskDependency::whereIn('task_id', $ids)->get()->groupBy('task_id');
        }

        $memo = [];
        $depth = function ($id) use (&$depth, &$memo, $deps) {
            if (isset($memo[$id])) {
                return $memo[$id];
            }
            $max = 0;
            foreach ($deps->get($id, collect()) as $d) {
                $max = max($max, $depth((int) $d->depends_on_task_id));
            }

            return $memo[$id] = $max + 1;
        };
        $best = [];
        $bestLen = 0;
        foreach ($ids as $id) {
            // rebuild one chain by walking deepest blockers
            $chain = [(int) $id];
            $cur = (int) $id;
            while (($deps->get($cur, collect())->sortByDesc(fn ($d) => $depth((int) $d->depends_on_task_id))->first()) !== null) {
                $next = $deps->get($cur)->sortByDesc(fn ($d) => $depth((int) $d->depends_on_task_id))->first();
                $cur = (int) $next->depends_on_task_id;
                if (in_array($cur, $chain, true)) {
                    break;
                }
                $chain[] = $cur;
            }
            if (count($chain) > $bestLen) {
                $bestLen = count($chain);
                $best = $chain;
            }
        }

        return $bestLen > 1 ? $best : [];
    }

    /** Unbilled time entries with their task context. */
    public function unbilledTime()
    {
        $ids = $this->relationLoaded('tasks') ? $this->tasks->pluck('id') : $this->tasks()->pluck('id');

        return TaskTime::with(['task', 'user'])
            ->whereIn('task_id', $ids)->whereNull('invoice_id')
            ->orderBy('worked_on')->orderBy('id')->get();
    }

    public function invoices()
    {
        return $this->hasMany(\Modules\Invoices\Invoice::class);
    }

    /** Filed revenue (drafts + cancelled never count as billed). */
    public function billedTotal(): float
    {
        if ($this->relationLoaded('invoices')) {
            return (float) $this->invoices->whereIn('status', ['sent', 'partial', 'paid', 'overdue'])->sum('total');
        }

        return (float) $this->invoices()->whereIn('status', ['sent', 'partial', 'paid', 'overdue'])->sum('total');
    }

    public function profit(): float
    {
        return round($this->billedTotal() - $this->costTotal(), 2);
    }
}
