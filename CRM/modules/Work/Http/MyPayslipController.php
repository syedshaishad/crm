<?php

namespace Modules\Work\Http;

use Illuminate\Routing\Controller;
use Modules\Work\Payslip;

/**
 * Employee self-service payslips.
 *
 * Unlike the manager payroll screens, these routes require only an
 * authenticated staffer, and only ever show that person's own slips from
 * finalized runs — never anyone else's.
 */
class MyPayslipController extends Controller
{
    public function index()
    {
        $rows = Payslip::with('payroll')
            ->where('user_id', auth()->id())
            ->whereHas('payroll', fn ($q) => $q->where('status', 'finalized'))
            ->orderByDesc('payroll_id')
            ->paginate(perPage());

        return view('hr.payslips', compact('rows'));
    }

    public function show(Payslip $payslip)
    {
        abort_unless((int) $payslip->user_id === (int) auth()->id(), 404);
        $payroll = $payslip->payroll;
        abort_unless($payroll && $payroll->status === 'finalized', 404);
        $payslip->load('user');

        return view('hr.payslip', compact('payroll', 'payslip'));
    }
}
