<?php

namespace Modules\Work\Http;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Tasks\Task;
use Modules\Tasks\TaskTime;

class TeamController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:work');
    }

    /**
     * Who is drowning, who has room: open load + hours logged this week
     * against each person's weekly capacity.
     */
    public function load(Request $r)
    {
        $me = auth()->user();
        if (! ($me->isAdmin() || $me->isManager())) {
            abort(403, 'Only managers see the full team load.');
        }
        $weekStart = now()->startOfWeek()->toDateString();
        $weekEnd = now()->endOfWeek()->toDateString();
        $defaultCap = (int) setting('team.weekly_hours', 48);
        $users = User::where('is_active', true)->orderBy('name')->get();
        $userIds = $users->pluck('id')->all();

        // One grouped query per metric instead of 5 queries per user.
        $open = Task::whereIn('assigned_to', $userIds)->whereNotIn('status', ['done'])
            ->selectRaw('assigned_to as uid, COUNT(*) as c')->groupBy('uid')->pluck('c', 'uid');
        $dueWeek = Task::whereIn('assigned_to', $userIds)->whereNotIn('status', ['done'])
            ->whereDate('due_date', '>=', $weekStart)->whereDate('due_date', '<=', $weekEnd)
            ->selectRaw('assigned_to as uid, COUNT(*) as c')->groupBy('uid')->pluck('c', 'uid');
        $overdue = Task::whereIn('assigned_to', $userIds)->whereNotIn('status', ['done'])
            ->whereDate('due_date', '<', now()->toDateString())
            ->selectRaw('assigned_to as uid, COUNT(*) as c')->groupBy('uid')->pluck('c', 'uid');
        $mins = TaskTime::whereIn('user_id', $userIds)
            ->whereDate('worked_on', '>=', $weekStart)->whereDate('worked_on', '<=', $weekEnd)
            ->selectRaw('user_id as uid, SUM(minutes) as m')->groupBy('uid')->pluck('m', 'uid');
        $openTasks = Task::whereIn('assigned_to', $userIds)->whereNotIn('status', ['done'])
            ->orderBy('due_date')->orderBy('id')->get(['id', 'title', 'due_date', 'assigned_to']);

        $byUser = [];
        foreach ($openTasks as $t) {
            $byUser[$t->assigned_to][] = $t;
        }
        $rows = [];
        foreach ($users as $u) {
            $uid = $u->id;
            $cap = (int) ($u->capacity_hours ?: $defaultCap);
            $mins = (int) ($mins[$uid] ?? 0);
            $tasks = ($byUser[$uid] ?? collect())->take(50)->values()->all();
            $rows[] = [
                'user' => $u,
                'open' => (int) ($open[$uid] ?? 0),
                'dueWeek' => (int) ($dueWeek[$uid] ?? 0),
                'overdue' => (int) ($overdue[$uid] ?? 0),
                'mins' => $mins,
                'cap' => $cap,
                'pct' => $cap > 0 ? min(999, round($mins / 60 / $cap * 100)) : 0,
                'tasks' => $tasks,
            ];
        }
        usort($rows, fn ($a, $b) => $b['pct'] <=> $a['pct']);

        return view('team.load', compact('rows', 'defaultCap', 'weekStart', 'weekEnd'));
    }

    /** Move open tasks from one staffer to another (rebalance). */
    public function rebalance(Request $r)
    {
        $me = auth()->user();
        if (! ($me->isAdmin() || $me->isManager())) {
            abort(403, 'Only managers rebalance work.');
        }
        $data = $r->validate([
            'from_id' => 'required|exists:users,id', 'to_id' => 'required|exists:users,id|different:from_id',
            'task_ids' => 'required|array|min:1', 'task_ids.*' => 'integer',
        ]);
        $n = Task::whereIn('id', $data['task_ids'])->where('assigned_to', $data['from_id'])
            ->whereNotIn('status', ['done'])->update(['assigned_to' => $data['to_id']]);
        if ($n) {
            activity('tasks-rebalanced', null, auth()->user()->name.' moved '.$n.' task(s) to '.User::find($data['to_id'])->name);
        }

        return back()->with('ok', $n ? 'Moved '.$n.' open task(s).' : 'Nothing moved — tasks were already done or reassigned.');
    }
}
