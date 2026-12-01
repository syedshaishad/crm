{{-- Printable payslip statement. Expects $payroll and $payslip (user loaded). --}}
@php
$payroll ??= $payslip->payroll;
$brandName = $brand['company_name'] ?? config('app.name');
$totalEarned = round((float) $payslip->gross_earned + (float) $payslip->overtime_pay + (float) $payslip->bonus + (float) $payslip->reimbursements, 2);
$totalDeducted = round((float) $payslip->advance_cut + (float) $payslip->loan_cut + (float) $payslip->tds, 2);
@endphp
<div class="card-head"><h2>Payslip — {{ $payroll->label() }}</h2><button class="btn sm noprint" onclick="window.print()">Print / PDF</button></div>
<div style="display:flex;justify-content:space-between;gap:12px;flex-wrap:wrap;margin-top:0;margin-bottom:10px">
  <div><b>{{ $brandName }}</b><div class="hint">Salary statement</div></div>
  <div class="hint" style="text-align:right">
    Period: {{ $payroll->label() }}<br>
    Paid on: {{ $payroll->finalized_at ? d($payroll->finalized_at, 'j M Y') : '—' }}
  </div>
</div>
<p style="margin-top:0"><b>{{ $payslip->user->name ?? '' }}</b>@if($payslip->user->designation)<span class="hint"> · {{ $payslip->user->designation }}</span>@endif @if($payslip->user->department)<span class="hint"> · {{ $payslip->user->department }}</span>@endif @if($payslip->user->joining_date)<span class="hint"> · since {{ d($payslip->user->joining_date,'j M Y') }}</span>@endif</p>
<div class="tbl-scroll"><table class="tbl">
<tr><th>Earnings</th><th style="text-align:right">Amount</th></tr>
<tr><td>Gross earned ({{ rtrim(rtrim(number_format((float) $payslip->paid_days, 2, '.', ''), '0'), '.') }}/{{ $payslip->working_days }} days of {{ money($payslip->gross_monthly) }})</td><td class="nowrap" style="text-align:right">{{ money($payslip->gross_earned) }}</td></tr>
@if($payslip->overtime_pay > 0)<tr><td>Overtime</td><td class="nowrap" style="text-align:right">{{ money($payslip->overtime_pay) }}</td></tr>@endif
@if($payslip->bonus > 0)<tr><td>Bonus</td><td class="nowrap" style="text-align:right">{{ money($payslip->bonus) }}</td></tr>@endif
@if($payslip->reimbursements > 0)<tr><td>Reimbursements</td><td class="nowrap" style="text-align:right">{{ money($payslip->reimbursements) }}</td></tr>@endif
<tr><td><b>Total earnings</b></td><td class="nowrap" style="text-align:right"><b>{{ money($totalEarned) }}</b></td></tr>
<tr><th>Deductions</th><th></th></tr>
@if($payslip->advance_cut > 0)<tr><td>Advance recovery</td><td class="nowrap" style="text-align:right">{{ money($payslip->advance_cut) }}</td></tr>@endif
@if($payslip->loan_cut > 0)<tr><td>Loan EMI</td><td class="nowrap" style="text-align:right">{{ money($payslip->loan_cut) }}</td></tr>@endif
@if($payslip->tds > 0)<tr><td>TDS (192)</td><td class="nowrap" style="text-align:right">{{ money($payslip->tds) }}</td></tr>@endif
<tr><td><b>Total deductions</b></td><td class="nowrap" style="text-align:right"><b>{{ money($totalDeducted) }}</b></td></tr>
<tr><td><b>Net pay</b></td><td class="nowrap" style="text-align:right"><b>{{ money($payslip->net) }}</b></td></tr>
</table></div>
<p class="hint">Generated {{ d(now()) }} · {{ $brandName }}</p>
