<?php

namespace App\Http\Controllers\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Modules\Clients\Client;
use Modules\Expenses\Expense;
use Modules\Invoices\Invoice;
use Modules\Leads\Lead;
use Modules\Payments\Payment;
use Modules\Projects\Project;
use Modules\Tasks\Task;

/**
 * Compact dashboard for native clients: the numbers the web dashboard shows,
 * scoped like the v1 registers (staff only see their own invoices/payments;
 * expense and pipeline figures need the module permission).
 */
class DashboardApi extends BaseApi
{
    public function show(Request $r)
    {
        $user = $r->user();
        $canBilling = user_can('billing', 'view', $user);
        $canSales = user_can('sales', 'view', $user);

        $invoices = Invoice::visibleTo($user)->whereNotIn('status', ['cancelled']);
        $billed = (float) (clone $invoices)->sum('total');
        $collected = (float) Payment::visibleTo($user)->sum('amount');
        $overdue = (float) (clone $invoices)->where('status', 'overdue')
            ->selectRaw('SUM(total - paid_amount - COALESCE(writeoff_amount,0)) as t')->value('t');
        $outstanding = max(0, $billed - $collected);

        $stats = [
            'clients' => Client::count(),
            'projects' => Project::count(),
            'open_tasks' => Task::whereNotIn('status', ['done'])->count(),
            'unpaid_invoices' => (clone $invoices)->whereNotIn('status', ['paid'])->count(),
            'billed' => round($billed, 2),
            'collected' => round($collected, 2),
            'outstanding' => round($outstanding, 2),
            'overdue' => round(max(0, (float) $overdue), 2),
            'collection_rate' => $billed > 0 ? (int) round($collected / $billed * 100) : 100,
        ];
        if ($canBilling) {
            $stats['expenses'] = round((float) Expense::where('status', 'approved')->sum('amount'), 2);
        }
        if ($canSales) {
            $stats['pipeline'] = round((float) Lead::whereNotIn('stage', ['won', 'lost'])->sum('value'), 2);
        }

        return response()->json([
            'stats' => $stats,
            'trend' => $this->trend(),
            'recent_invoices' => (clone $invoices)->with('client:id,name,company')->orderByDesc('id')->limit(5)->get()
                ->map(fn ($i) => [
                    'id' => $i->id, 'number' => $i->number, 'client' => $i->client?->company ?: $i->client?->name,
                    'status' => $i->status, 'total' => (float) $i->total, 'balance' => $i->balance(),
                ])->values(),
            'overdue_invoices' => (clone $invoices)->where('status', 'overdue')->orderBy('due_date')->limit(5)->get()
                ->map(fn ($i) => [
                    'id' => $i->id, 'number' => $i->number, 'due_date' => $i->due_date?->toDateString(),
                    'balance' => $i->balance(),
                ])->values(),
            'due_tasks' => Task::whereNotIn('status', ['done'])->whereNotNull('due_date')
                ->where('due_date', '<=', now()->addDays(7)->toDateString())->orderBy('due_date')->limit(5)->get()
                ->map(fn ($t) => ['id' => $t->id, 'title' => $t->title, 'status' => $t->status, 'due_date' => $t->due_date?->toDateString()])->values(),
        ]);
    }

    /** Money in vs out for the last 6 months, one grouped query per table. */
    protected function trend(): array
    {
        $monthExpr = DB::getDriverName() === 'sqlite'
            ? fn ($col) => "strftime('%Y-%m', {$col})"
            : fn ($col) => "DATE_FORMAT({$col}, '%Y-%m')";
        $from = now()->startOfMonth()->subMonths(5)->toDateString();
        $to = now()->endOfMonth()->toDateString();
        $in = Payment::whereBetween('paid_on', [$from, $to])->selectRaw($monthExpr('paid_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $out = Expense::where('status', 'approved')->whereBetween('spent_on', [$from, $to])->selectRaw($monthExpr('spent_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $months = [];
        for ($m = 5; $m >= 0; $m--) {
            $d = now()->startOfMonth()->subMonths($m);
            $key = $d->format('Y-m');
            $months[] = ['label' => $d->format('M'), 'revenue' => (float) ($in[$key] ?? 0), 'expenses' => (float) ($out[$key] ?? 0)];
        }

        return $months;
    }
}
