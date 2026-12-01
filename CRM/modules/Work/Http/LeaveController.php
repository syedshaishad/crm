<?php

namespace Modules\Work\Http;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Modules\Work\Attendance;
use Modules\Work\Leave;
use Modules\Work\WorkCalendar;

class LeaveController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:work');
    }

    public function index(Request $r)
    {
        $me = auth()->user();
        $canAll = $me->isAdmin() || $me->isManager();
        $q = Leave::with('user')->orderByDesc('id');
        if (! $canAll) {
            $q->where('user_id', $me->id);
        } elseif ($r->filled('user_id')) {
            $q->where('user_id', $r->user_id);
        }
        if ($r->filled('status')) {
            $q->where('status', $r->status);
        }
        $users = $canAll ? User::where('is_active', true)->orderBy('name')->get(['id', 'name']) : collect();
        $mine = Leave::balances($canAll && $r->filled('user_id') ? (int) $r->user_id : $me->id);

        return view('leaves.index', [
            'leaves' => $q->paginate(perPage())->withQueryString(),
            'users' => $users, 'canAll' => $canAll,
            'status' => $r->status, 'user_id' => $r->user_id,
            'balances' => $mine,
            'pending' => $canAll ? Leave::where('status', 'pending')->count() : 0,
        ]);
    }

    public function store(Request $r)
    {
        $data = $r->validate([
            'user_id' => 'nullable|exists:users,id',
            'from_date' => 'required|date', 'to_date' => 'required|date|after_or_equal:from_date',
            'type' => 'required|in:sick,casual,earned,unpaid', 'reason' => 'nullable|string|max:500',
        ]);
        $me = auth()->user();
        $uid = (int) ($data['user_id'] ?? $me->id);
        if ($uid !== $me->id && ! ($me->isAdmin() || $me->isManager())) {
            abort(403, 'You can only apply for yourself.');
        }
        $from = $data['from_date'];
        $to = $data['to_date'];
        // Only working days count; a range with no working days isn't leave.
        $days = WorkCalendar::workingDaysBetween($from, $to);
        if ($days === 0) {
            return back()->withErrors(['from_date' => 'That range has no working days — weekends and holidays are already off.'])->withInput();
        }
        // The same person can't be on leave twice over the same day.
        if (Leave::overlapping($uid, $from, $to)) {
            return back()->withErrors(['from_date' => 'That overlaps leave already requested or approved for this person.'])->withInput();
        }
        // Quota types can't be applied beyond the yearly balance.
        if ($data['type'] !== 'unpaid') {
            $balance = Leave::balances($uid, (int) \Carbon\Carbon::parse($from)->year)[$data['type']];
            if ($days > $balance['left']) {
                return back()->withErrors(['type' => 'Only '.$balance['left'].' day(s) of '.ucfirst($data['type']).' leave left for '.\Carbon\Carbon::parse($from)->year.' — '.($days - $balance['left']).' day(s) over.'])->withInput();
            }
        }
        $leave = Leave::create([
            'user_id' => $uid, 'from_date' => $from, 'to_date' => $to,
            'type' => $data['type'], 'reason' => $data['reason'] ?? null, 'status' => 'pending',
        ]);

        return back()->with('ok', 'Leave applied for '.$leave->days().' working day(s) — awaiting approval.');
    }

    /** Approve or reject (managers+). Approvals stamp attendance automatically. */
    public function decide(Request $r, Leave $leave)
    {
        $me = auth()->user();
        if (! ($me->isAdmin() || $me->isManager())) {
            abort(403, 'Only managers and admins decide leave.');
        }
        $data = $r->validate(['status' => 'required|in:approved,rejected']);
        $leave->update(['status' => $data['status'], 'decided_by' => $me->id, 'decided_at' => now()]);
        $note = 'Approved '.Leave::types()[$leave->type].' leave';
        if ($data['status'] === 'approved') {
            // Past + today get stamped now; future days stamp when they arrive
            // (the nightly scheduler backfills approved leave daily).
            // Weekends and company holidays are never leave days.
            $holidays = WorkCalendar::holidaysBetween($leave->from_date->toDateString(), $leave->to_date->toDateString());
            $d = $leave->from_date->copy();
            $today = now()->toDateString();
            while ($d->lte($leave->to_date)) {
                if ($d->toDateString() <= $today && WorkCalendar::isWorkingDay($d, $holidays)) {
                    Attendance::mark($leave->user_id, $d->toDateString(), 'leave', $note);
                }
                $d->addDay();
            }
        } else {
            // Withdrawing approval un-stamps only days this approval stamped;
            // a manager's own mark for the same day is left alone.
            Attendance::where('user_id', $leave->user_id)
                ->where('status', 'leave')->where('note', $note)
                ->whereDate('day', '>=', $leave->from_date->toDateString())
                ->whereDate('day', '<=', $leave->to_date->toDateString())
                ->delete();
        }
        activity('leave-'.$data['status'], $leave, 'Leave '.$leave->from_date->toDateString().' → '.$leave->to_date->toDateString().' '.$data['status']);

        return back()->with('ok', 'Leave '.$data['status'].'.');
    }

    public function destroy(Leave $leave)
    {
        $me = auth()->user();
        if ($leave->user_id !== $me->id && ! ($me->isAdmin() || $me->isManager())) {
            abort(403);
        }
        if ($leave->status === 'approved') {
            return back()->withErrors(['leave' => 'Approved leave stays on record — ask a manager to reject it instead.']);
        }
        $leave->delete();

        return back()->with('ok', 'Leave request withdrawn.');
    }
}
