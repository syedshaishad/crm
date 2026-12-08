<?php

namespace App\Http\Controllers;

use App\Models\Activity;
use Illuminate\Support\Facades\DB;
use Modules\Expenses\RecurringExpenseProfile;

class DashboardController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:dashboard');
    }
    public function index()
    {
        // Selected reporting month (defaults to the current month, never future).
        $selMonth = (string) request('month', '');
        $ref = now()->startOfMonth();
        if (preg_match('/^\d{4}-(0[1-9]|1[0-2])$/', $selMonth)) {
            try {
                $cand = \Carbon\Carbon::createFromFormat('Y-m-d', $selMonth.'-01')->startOfMonth();
                if ($cand->gte(now()->startOfMonth()->subMonths(23)) && $cand->lte(now()->startOfMonth())) $ref = $cand;
            } catch (\Throwable $e) {
            }
        }
        $selMonth = $ref->format('Y-m');
        $monthOptions = [];
        for ($mi = 23; $mi >= 0; $mi--) {
            $md = now()->startOfMonth()->subMonths($mi);
            $monthOptions[] = [
                'value' => $md->format('Y-m'),
                'label' => $md->format('M j').' - '.$md->copy()->endOfMonth()->format('M j, Y'),
            ];
        }

        $collectedAll = (float) db_live('payments')->sum('amount');
        $stats = [
            'clients' => db_live('clients')->count(),
            'projects' => db_live('projects')->count(),
            'open_tasks' => db_live('tasks')->whereNotIn('status', ['done', 'completed'])->count(),
            'unpaid_invoices' => db_live('invoices')->whereNotIn('status', ['paid', 'cancelled'])->count(),
            'revenue' => $collectedAll,
            'expenses' => db_live('expenses')->where('status','approved')->sum('amount'),
        ];
        $recentInvoices = db_live('invoices')->orderByDesc('id')->limit(5)->get();
        $recentTasks = db_live('tasks')->leftJoin('projects', 'projects.id', '=', 'tasks.project_id')->orderByDesc('tasks.id')->limit(5)->get(['tasks.id', 'tasks.title', 'tasks.status', 'tasks.priority', 'tasks.due_date', 'projects.name as project']);
        $overdue = db_live('invoices')->leftJoin('clients', 'clients.id', '=', 'invoices.client_id')->where('invoices.status', 'overdue')->orderBy('due_date')->limit(5)->get(['invoices.*', 'clients.name as client']);
        $dueSoon = db_live('tasks')->whereNotIn('status', ['done'])->whereNotNull('due_date')->where('due_date', '<=', now()->addDays(7)->toDateString())->orderBy('due_date')->limit(5)->get();

        // Cashflow: last 6 months money in vs money out. One grouped query per
        // table instead of one query per month (cross-platform date expression).
        $monthExpr = DB::getDriverName() === 'sqlite'
            ? fn ($col) => "strftime('%Y-%m', {$col})"
            : fn ($col) => "DATE_FORMAT({$col}, '%Y-%m')";
        $dayExpr = DB::getDriverName() === 'sqlite'
            ? fn ($col) => "strftime('%Y-%m-%d', {$col})"
            : fn ($col) => "DATE_FORMAT({$col}, '%Y-%m-%d')";
        $sixFrom = $ref->copy()->subMonths(5)->startOfMonth()->toDateString();
        $sixTo = $ref->copy()->endOfMonth()->toDateString();
        $revByMonth = db_live('payments')->whereBetween('paid_on', [$sixFrom, $sixTo])
            ->selectRaw($monthExpr('paid_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $expByMonth = db_live('expenses')->where('status', 'approved')->whereBetween('spent_on', [$sixFrom, $sixTo])
            ->selectRaw($monthExpr('spent_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $months = [];
        for ($m = 5; $m >= 0; $m--) {
            $d = $ref->copy()->subMonths($m);
            $key = $d->format('Y-m');
            $months[] = [
                'label' => $d->format('M'),
                'revenue' => (float) ($revByMonth[$key] ?? 0),
                'expenses' => (float) ($expByMonth[$key] ?? 0),
            ];
        }

        // Money position.
        $billed = (float) db_live('invoices')->whereNotIn('status', ['cancelled'])->sum('total');
        $collected = $collectedAll;
        $outstanding = max(0, $billed - $collected);
        $overdueTotal = (float) db_live('invoices')->where('status', 'overdue')->selectRaw('SUM(total - paid_amount - COALESCE(writeoff_amount,0)) as t')->value('t');
        $collectionRate = $billed > 0 ? round($collected / $billed * 100) : 100;

        // Collection funnel for the hero strip.
        $funnel = [
            ['label' => 'Collected', 'value' => $collected, 'color' => 'var(--dc-green)'],
            ['label' => 'Overdue', 'value' => (float) $overdueTotal, 'color' => 'var(--dc-red)'],
            ['label' => 'Pending', 'value' => max(0, $outstanding - (float) $overdueTotal), 'color' => 'var(--dc-amber)'],
        ];
        $funnelTotal = max(1, $billed);

        // Mini month calendar with due dots.
        $calY = (int) $ref->format('Y');
        $calM = (int) $ref->format('n');
        $calStart = (int) date('N', mktime(0, 0, 0, $calM, 1, $calY));
        $calDays = (int) date('t', mktime(0, 0, 0, $calM, 1, $calY));
        $dueMap = [];
        $calFrom = sprintf('%04d-%02d-01', $calY, $calM);
        $calTo = date('Y-m-t', mktime(0, 0, 0, $calM, 1, $calY));
        foreach (db_live('tasks')->whereNotIn('status', ['done'])->whereNotNull('due_date')->whereBetween('due_date', [$calFrom, $calTo])->selectRaw('date(due_date) d, COUNT(*) c')->groupBy('d')->get() as $r) {
            $dueMap[substr($r->d, 0, 10)]['tasks'] = $r->c;
        }
        foreach (db_live('invoices')->whereNotIn('status', ['paid', 'cancelled'])->whereNotNull('due_date')->whereBetween('due_date', [$calFrom, $calTo])->selectRaw('date(due_date) d, COUNT(*) c')->groupBy('d')->get() as $r) {
            $dueMap[substr($r->d, 0, 10)]['invoices'] = $r->c;
        }

        // Week activity: collections per day, last 7 days (one query).
        $weekFrom = now()->subDays(6)->toDateString();
        $weekTo = now()->toDateString();
        $payByDay = db_live('payments')->whereBetween('paid_on', [$weekFrom, $weekTo])
            ->selectRaw($dayExpr('paid_on').' d, SUM(amount) t')->groupBy('d')->pluck('t', 'd');
        $week = [];
        for ($wd = 6; $wd >= 0; $wd--) {
            $day = now()->subDays($wd);
            $week[] = [
                'label' => $day->format('D'),
                'value' => (float) ($payByDay[$day->toDateString()] ?? 0),
            ];
        }
        // 7-day series for the weekly panel: new pipeline value per day.
        $series7 = function (string $table, string $dateCol, string $sumCol, ?string $status = null) use ($dayExpr, $weekFrom, $weekTo) {
            $isDateTime = in_array($dateCol, ['created_at', 'updated_at'], true);
            $from = $isDateTime ? $weekFrom.' 00:00:00' : $weekFrom;
            $to = $isDateTime ? $weekTo.' 23:59:59' : $weekTo;
            $q = db_live($table)->whereBetween($dateCol, [$from, $to]);
            if ($status) $q->where('status', $status);
            $byDay = $q->selectRaw($dayExpr($dateCol).' d, SUM('.$sumCol.') t')->groupBy('d')->pluck('t', 'd');
            $vals = [];
            for ($wd = 6; $wd >= 0; $wd--) {
                $vals[] = (float) ($byDay[now()->subDays($wd)->toDateString()] ?? 0);
            }

            return $vals;
        };
        $pipeWeek = $series7('proposals', 'created_at', 'total');
        $payWeek = array_column($week, 'value');
        // Tasks finished per day (last 7 days) for the weekly panel switch.
        $doneByDay = db_live('tasks')->whereIn('status', ['done', 'completed'])
            ->whereBetween('updated_at', [$weekFrom.' 00:00:00', $weekTo.' 23:59:59'])
            ->selectRaw($dayExpr('updated_at').' d, COUNT(*) c')->groupBy('d')->pluck('c', 'd');
        $doneWeek = [];
        for ($wd = 6; $wd >= 0; $wd--) {
            $doneWeek[] = (int) ($doneByDay[now()->subDays($wd)->toDateString()] ?? 0);
        }
        $recentActivity = Activity::with('user')->orderByDesc('id')->limit(8)->get();

        // Forward look: company target vs this month, 3-month collection
        // average projected forward, and open pipeline coverage.
        $target = max(0, (float) setting('company.monthly_target', 0));
        $mtd = (float) ($months[5]['revenue'] ?? 0);
        $openPipe = (float) db_live('proposals')->where('status', 'sent')->sum('total');
        $targetPct = $target > 0 ? min(100, round($mtd / $target * 100)) : 0;

        // Deals closed (analytics overview): proposals won/lost this week vs
        // last week, month summary vs previous month, and win rate.
        $w0 = now()->startOfWeek()->toDateString();
        $pw0 = now()->subWeek()->startOfWeek()->toDateString();
        $pw1 = now()->subWeek()->endOfWeek()->toDateString();
        $m0 = $ref->copy()->startOfMonth()->toDateString();
        $m1 = $ref->copy()->endOfMonth()->toDateString();
        $pm0 = $ref->copy()->subMonth()->startOfMonth()->toDateString();
        $pm1 = $ref->copy()->subMonth()->endOfMonth()->toDateString();
        $proposalRows = db_live('proposals')->select('status', 'total', 'updated_at')
            ->where('updated_at', '>=', min($pw0, $pm0).' 00:00:00')->get();
        $dealSum = function ($status, $from, $to = null) use ($proposalRows) {
            $c = 0; $t = 0.0;
            foreach ($proposalRows as $row) {
                if ($row->status !== $status) continue;
                $day = substr((string) $row->updated_at, 0, 10);
                if ($day < $from || ($to && $day > $to)) continue;
                $c++; $t += (float) $row->total;
            }
            return ['c' => $c, 't' => $t];
        };
        $chg = function ($cur, $prev) {
            if ($prev > 0) return round(($cur - $prev) / $prev * 100, 1);
            return $cur > 0 ? 100 : 0;
        };
        $wonW = $dealSum('accepted', $w0);
        $wonPW = $dealSum('accepted', $pw0, $pw1);
        $lostW = $dealSum('declined', $w0);
        $lostPW = $dealSum('declined', $pw0, $pw1);
        $wonM = $dealSum('accepted', $m0, $m1);
        $lostM = $dealSum('declined', $m0, $m1);
        $wonPM = $dealSum('accepted', $pm0, $pm1);
        $deals = [
            'wonW' => $wonW, 'lostW' => $lostW,
            'wonChg' => $chg($wonW['t'], $wonPW['t']),
            'lostChg' => $chg($lostW['t'], $lostPW['t']),
            'wonM' => $wonM, 'wonPM' => $wonPM,
            'rate' => ($wonM['c'] + $lostM['c']) > 0 ? round($wonM['c'] / ($wonM['c'] + $lostM['c']) * 100, 1) : null,
        ];
        // Pipeline created this week + inbound/outbound lead split this month.
        $pipeW = db_live('proposals')->whereDate('created_at', '>=', $w0)->selectRaw('COUNT(*) c, COALESCE(SUM(total),0) t')->first();
        $deals['pipeW'] = ['c' => (int) ($pipeW->c ?? 0), 't' => (float) ($pipeW->t ?? 0)];
        $inSources = ['website', 'google', 'indiamart', 'justdial', 'referral', 'walkin', 'instagram', 'facebook', 'whatsapp'];
        $deals['inbound'] = (int) db_live('leads')->whereDate('created_at', '>=', $m0)->whereDate('created_at', '<=', $m1)->whereIn('source', $inSources)->count();
        $deals['outbound'] = (int) db_live('leads')->whereDate('created_at', '>=', $m0)->whereDate('created_at', '<=', $m1)->where('source', 'coldcall')->count();
        // Weekly performance: collections, new pipeline, tasks finished.
        $weekPay = (float) $payByDay->sum();
        $weekPayC = (int) db_live('payments')->where('paid_on', '>=', $w0)->count();
        $weekDone = (int) $doneByDay->sum();
        $perf = ['pay' => $weekPay, 'payC' => $weekPayC, 'done' => $weekDone,
            'payShare' => $mtd > 0 ? round($weekPay / $mtd * 100, 1) : ($weekPay > 0 ? 100 : 0)];
        $openDeals = (int) db_live('proposals')->where('status', 'sent')->count();
        // Open pipeline grouped by client (top 5 by value) for the dashboard panel.
        $pipeClients = db_live('proposals')->leftJoin('clients', 'clients.id', '=', 'proposals.client_id')
            ->where('proposals.status', 'sent')
            ->groupBy('clients.id', 'clients.name')
            ->selectRaw('clients.id as client_id, clients.name as client, COUNT(*) c, COALESCE(SUM(proposals.total),0) t, MIN(proposals.valid_until) as valid_until, MAX(proposals.number) as number, MAX(proposals.id) as id')
            ->orderByDesc('t')->limit(5)->get()
            ->map(function ($d) use ($openPipe) {
                $d->share = $openPipe > 0 ? round($d->t / $openPipe * 100, 1) : 0;
                $d->initial = strtoupper(mb_substr($d->client ?? '?', 0, 1));
                $d->gap = null;
                $d->gapTone = 'l';
                if ($d->valid_until) {
                    $days = now()->startOfDay()->diffInDays(\Carbon\Carbon::parse($d->valid_until)->startOfDay(), false);
                    if ($days < 0) { $d->gap = 'Expired'; $d->gapTone = 'r'; }
                    elseif ($days <= 7) { $d->gap = $days.'d left'; $d->gapTone = 'w'; }
                    else { $d->gap = 'On track'; $d->gapTone = 'l'; }
                }

                return $d;
            });
        // Monthly won/lost series for the deals area chart (last 6 months) +
        // precomputed SVG paths (viewBox 0 0 300 120), so the view stays dumb.
        // Two grouped queries, not one pair per month.
        $dealFrom = $ref->copy()->subMonths(5)->startOfMonth()->toDateTimeString();
        $dealTo = $ref->copy()->endOfMonth()->toDateTimeString();
        $wonByMonth = db_live('proposals')->where('status', 'accepted')->whereBetween('updated_at', [$dealFrom, $dealTo])
            ->selectRaw($monthExpr('updated_at').' m, SUM(total) t')->groupBy('m')->pluck('t', 'm');
        $lostByMonth = db_live('proposals')->where('status', 'declined')->whereBetween('updated_at', [$dealFrom, $dealTo])
            ->selectRaw($monthExpr('updated_at').' m, SUM(total) t')->groupBy('m')->pluck('t', 'm');
        $dealMonths = [];
        for ($m = 5; $m >= 0; $m--) {
            $d = $ref->copy()->subMonths($m);
            $key = $d->format('Y-m');
            $dealMonths[] = [
                'label' => $d->format('M'),
                'won' => (float) ($wonByMonth[$key] ?? 0),
                'lost' => (float) ($lostByMonth[$key] ?? 0),
            ];
        }
        $dmx = max(1, collect($dealMonths)->flatMap(fn ($x) => [$x['won'], $x['lost']])->max());
        $dxx = function ($i) { return round($i * (300 / 5), 1); };
        $dxy = function ($v) use ($dmx) { return round(110 - ($v / $dmx) * 100, 1); };
        $wonPts = [];
        $lostPts = [];
        foreach ($dealMonths as $i => $dm) {
            $wonPts[] = $dxx($i).','.$dxy($dm['won']);
            $lostPts[] = $dxx($i).','.$dxy($dm['lost']);
        }
        $dealChart = [
            'months' => $dealMonths,
            'wonLine' => 'M'.implode(' L', $wonPts),
            'wonArea' => 'M'.implode(' L', $wonPts).' L300,110 L0,110 Z',
            'lostLine' => 'M'.implode(' L', $lostPts),
            'dxx' => $dxx,
            'dxy' => $dxy,
        ];

        return view('dashboard', compact('stats', 'recentInvoices', 'recentTasks', 'overdue', 'dueSoon', 'months', 'billed', 'collected', 'outstanding', 'overdueTotal', 'collectionRate', 'funnel', 'funnelTotal', 'calY', 'calM', 'calStart', 'calDays', 'dueMap', 'week', 'payWeek', 'pipeWeek', 'doneWeek', 'pipeClients', 'recentActivity', 'target', 'mtd', 'targetPct', 'openPipe', 'deals', 'perf', 'openDeals', 'dealChart', 'ref', 'selMonth', 'monthOptions'));
    }
    /**
     * Forward-looking cash position. Everything here is derived from records
     * the app already keeps: open invoice balances for money in, active
     * recurring expense profiles for money out.
     */
    public function cashflow()
    {
        $today = now()->startOfDay();
        $start = $today->copy()->startOfWeek();
        $end = $start->copy()->addWeeks(13)->subDay();

        $weeks = [];
        for ($i = 0; $i < 13; $i++) {
            $from = $start->copy()->addWeeks($i);
            $weeks[] = [
                'from' => $from->toDateString(),
                'to' => $from->copy()->addDays(6)->toDateString(),
                'label' => $from->format('d M'),
                'in' => 0.0, 'out' => 0.0, 'net' => 0.0, 'cum' => 0.0,
            ];
        }
        $weekIndex = function ($date) use ($weeks) {
            $d = is_string($date) ? $date : $date->toDateString();
            foreach ($weeks as $i => $w) {
                if ($d >= $w['from'] && $d <= $w['to']) return $i;
            }
            return null;
        };

        $buckets = [
            'Not due yet' => 0.0, '0–30 days' => 0.0, '31–60 days' => 0.0,
            '61–90 days' => 0.0, '90+ days' => 0.0,
        ];
        $bucketCounts = array_fill_keys(array_keys($buckets), 0);
        $open = [];
        $outstanding = 0.0;
        $overdueTotal = 0.0;
        $dueWeek = 0.0;

        $rows = db_live('invoices')
            ->leftJoin('clients', 'clients.id', '=', 'invoices.client_id')
            ->whereNotIn('invoices.status', ['draft', 'paid', 'cancelled'])
            ->whereNotNull('invoices.due_date')
            ->select('invoices.id', 'invoices.number', 'invoices.due_date', 'invoices.total',
                'invoices.paid_amount', 'invoices.writeoff_amount', 'invoices.status',
                'clients.name as client')
            ->get();

        foreach ($rows as $inv) {
            $bal = max(0, round((float) $inv->total - (float) $inv->paid_amount - (float) ($inv->writeoff_amount ?? 0), 2));
            if ($bal <= 0) continue;
            $due = \Carbon\Carbon::parse($inv->due_date)->startOfDay();
            $daysOverdue = max(0, (int) $due->diffInDays($today, false));
            $open[] = [
                'id' => $inv->id, 'number' => $inv->number,
                'client' => $inv->client ?: '—', 'due_date' => $due->toDateString(),
                'balance' => $bal, 'days_overdue' => $daysOverdue, 'status' => $inv->status,
            ];
            $outstanding += $bal;
            if ($daysOverdue > 0) $overdueTotal += $bal;
            if ($due->gte($today) && $due->lte($today->copy()->addDays(7))) $dueWeek += $bal;

            $key = $daysOverdue === 0 ? 'Not due yet'
                : ($daysOverdue <= 30 ? '0–30 days'
                : ($daysOverdue <= 60 ? '31–60 days'
                : ($daysOverdue <= 90 ? '61–90 days' : '90+ days')));
            $buckets[$key] += $bal;
            $bucketCounts[$key]++;
            $wi = $weekIndex($due);
            if ($wi !== null) $weeks[$wi]['in'] += $bal;
        }

        $advance = function (\Carbon\Carbon $date, ?string $frequency) {
            switch (strtolower((string) $frequency)) {
                case 'daily': return $date->copy()->addDay();
                case 'weekly': return $date->copy()->addWeek();
                case 'quarterly': return $date->copy()->addMonthsNoOverflow(3);
                case 'yearly': case 'annually': return $date->copy()->addYearNoOverflow();
                default: return $date->copy()->addMonthNoOverflow();
            }
        };
        foreach (RecurringExpenseProfile::where('is_active', true)->get() as $profile) {
            if (! $profile->next_run_on || (float) $profile->amount <= 0) continue;
            $date = \Carbon\Carbon::parse($profile->next_run_on)->startOfDay();
            for ($guard = 0; $date->lte($end) && $guard < 60; $guard++) {
                if ($date->gte($start)) {
                    $wi = $weekIndex($date);
                    if ($wi !== null) $weeks[$wi]['out'] += (float) $profile->amount;
                }
                $date = $advance($date, $profile->frequency);
            }
        }

        $cumulative = 0.0;
        foreach ($weeks as &$w) {
            $w['net'] = $w['in'] - $w['out'];
            $cumulative += $w['net'];
            $w['cum'] = $cumulative;
        }
        unset($w);
        $maxFlow = max(1.0, (float) collect($weeks)->max(function ($w) { return max($w['in'], $w['out']); }));
        $maxCum = max(1.0, (float) collect($weeks)->max(function ($w) { return abs($w['cum']); }));

        $cutoff = $today->copy()->addDays(7)->toDateString();
        $chase = collect($open)
            ->filter(function ($x) use ($cutoff) { return $x['days_overdue'] > 0 || $x['due_date'] <= $cutoff; })
            ->sort(function ($a, $b) {
                if ($a['days_overdue'] !== $b['days_overdue']) return $b['days_overdue'] <=> $a['days_overdue'];
                return $b['balance'] <=> $a['balance'];
            })
            ->take(15)->values();

        return view('cashflow', compact('weeks', 'buckets', 'bucketCounts', 'chase',
            'outstanding', 'overdueTotal', 'dueWeek', 'maxFlow', 'maxCum', 'start', 'end'));
    }

    public function money()
    {
        // Cashflow: last 6 months money in vs money out. Grouped queries keep
        // this to three round trips and stay index-friendly on MySQL + SQLite.
        $monthExpr = DB::getDriverName() === 'sqlite'
            ? fn ($col) => "strftime('%Y-%m', {$col})"
            : fn ($col) => "DATE_FORMAT({$col}, '%Y-%m')";
        $sixFrom = now()->subMonths(5)->startOfMonth()->toDateString();
        $sixTo = now()->endOfMonth()->toDateString();
        $revByMonth = db_live('payments')->whereBetween('paid_on', [$sixFrom, $sixTo])
            ->selectRaw($monthExpr('paid_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $expByMonth = db_live('expenses')->where('status', 'approved')->whereBetween('spent_on', [$sixFrom, $sixTo])
            ->selectRaw($monthExpr('spent_on').' m, SUM(amount) t')->groupBy('m')->pluck('t', 'm');
        $months = [];
        for ($m = 5; $m >= 0; $m--) {
            $d = now()->subMonths($m);
            $key = $d->format('Y-m');
            $months[] = [
                'label' => $d->format('M'),
                'revenue' => (float) ($revByMonth[$key] ?? 0),
                'expenses' => (float) ($expByMonth[$key] ?? 0),
            ];
        }
        $maxBar = max(1, collect($months)->flatMap(fn ($x) => [$x['revenue'], $x['expenses']])->max());

        // Money position.
        $billed = (float) db_live('invoices')->whereNotIn('status', ['cancelled'])->sum('total');
        $collected = (float) db_live('payments')->sum('amount');
        $outstanding = max(0, $billed - $collected);
        $overdueTotal = (float) db_live('invoices')->where('status', 'overdue')->selectRaw('SUM(total - paid_amount - COALESCE(writeoff_amount,0)) as t')->value('t');
        $collectionRate = $billed > 0 ? round($collected / $billed * 100) : 100;

        // Invoice pipeline by status.
        $pipeline = db_live('invoices')->select('status', DB::raw('COUNT(*) c'), DB::raw('SUM(total) t'))->groupBy('status')->get();
        $pipelineTotal = max(1, $pipeline->sum('t'));

        // Forward look: company target vs this month, 3-month collection
        // average projected forward, and open pipeline coverage.
        $target = max(0, (float) setting('company.monthly_target', 0));
        // MTD is a true partial month, so it gets its own narrow range query;
        // the 3-month average reuses the grouped series above.
        $mtd = (float) db_live('payments')
            ->whereBetween('paid_on', [now()->startOfMonth()->toDateString(), now()->toDateString()])
            ->sum('amount');
        $avg3 = 0;
        for ($m = 1; $m <= 3; $m++) {
            $avg3 += (float) ($revByMonth[now()->subMonths($m)->format('Y-m')] ?? 0);
        }
        $avg3 = round($avg3 / 3, 2);
        $forecast = [];
        for ($m = 1; $m <= 3; $m++) {
            $forecast[] = ['label' => now()->addMonths($m)->format('M'), 'value' => $avg3];
        }
        $forecastMax = max(1, $avg3, $mtd, $target);
        $openPipe = (float) db_live('proposals')->where('status', 'sent')->sum('total');
        $targetPct = $target > 0 ? min(100, round($mtd / $target * 100)) : 0;

        $recentInvoices = db_live('invoices')->orderByDesc('id')->limit(5)->get();
        $overdue = db_live('invoices')->where('status', 'overdue')->orderBy('due_date')->limit(5)->get();

        return view('money', compact('months', 'maxBar', 'billed', 'collected', 'outstanding', 'overdueTotal', 'collectionRate', 'pipeline', 'pipelineTotal', 'target', 'mtd', 'targetPct', 'forecast', 'forecastMax', 'openPipe', 'recentInvoices', 'overdue'));
    }
    public function work()
    {
        $dayExpr = DB::getDriverName() === 'sqlite'
            ? fn ($col) => "strftime('%Y-%m-%d', {$col})"
            : fn ($col) => "DATE_FORMAT({$col}, '%Y-%m-%d')";

        // Today's focus: most urgent open tasks.
        $focusTasks = db_live('tasks')->leftJoin('projects', 'projects.id', '=', 'tasks.project_id')
            ->whereNotIn('tasks.status', ['done'])->orderByRaw('tasks.due_date IS NULL, tasks.due_date')->limit(5)
            ->get(['tasks.id', 'tasks.title', 'tasks.status', 'tasks.priority', 'tasks.due_date', 'projects.name as project']);

        // Mini month calendar with due dots.
        $calY = (int) now()->format('Y');
        $calM = (int) now()->format('n');
        $calStart = (int) date('N', mktime(0, 0, 0, $calM, 1, $calY));
        $calDays = (int) date('t', mktime(0, 0, 0, $calM, 1, $calY));
        $dueMap = [];
        $calFrom = sprintf('%04d-%02d-01', $calY, $calM);
        $calTo = date('Y-m-t', mktime(0, 0, 0, $calM, 1, $calY));
        foreach (db_live('tasks')->whereNotIn('status', ['done'])->whereNotNull('due_date')->whereBetween('due_date', [$calFrom, $calTo])->selectRaw('date(due_date) d, COUNT(*) c')->groupBy('d')->get() as $r) {
            $dueMap[substr($r->d, 0, 10)]['tasks'] = $r->c;
        }
        foreach (db_live('invoices')->whereNotIn('status', ['paid', 'cancelled'])->whereNotNull('due_date')->whereBetween('due_date', [$calFrom, $calTo])->selectRaw('date(due_date) d, COUNT(*) c')->groupBy('d')->get() as $r) {
            $dueMap[substr($r->d, 0, 10)]['invoices'] = $r->c;
        }

        // Week activity: collections per day, last 7 days (one query).
        $weekFrom = now()->subDays(6)->toDateString();
        $weekTo = now()->toDateString();
        $payByDay = db_live('payments')->whereBetween('paid_on', [$weekFrom, $weekTo])
            ->selectRaw($dayExpr('paid_on').' d, SUM(amount) t')->groupBy('d')->pluck('t', 'd');
        $week = [];
        for ($wd = 6; $wd >= 0; $wd--) {
            $day = now()->subDays($wd);
            $week[] = [
                'label' => $day->format('D'),
                'value' => (float) ($payByDay[$day->toDateString()] ?? 0),
            ];
        }
        $weekMax = max(1, collect($week)->max('value'));

        $recentTasks = db_live('tasks')->orderByDesc('id')->limit(8)->get();
        $dueSoon = db_live('tasks')->whereNotIn('status', ['done'])->whereNotNull('due_date')->where('due_date', '<=', now()->addDays(7)->toDateString())->orderBy('due_date')->limit(5)->get();

        return view('work', compact('focusTasks', 'calY', 'calM', 'calStart', 'calDays', 'dueMap', 'week', 'weekMax', 'recentTasks', 'dueSoon'));
    }
}
