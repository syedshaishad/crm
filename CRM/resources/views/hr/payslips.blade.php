@extends('layouts.app')
@section('title','My payslips')
@section('content')

<x-page-header title="My payslips" crumb="Salary statements from finalized payroll runs" icon='<path d="M6 2h9l5 5v15H6z"/><path d="M14 2v6h6"/>'/>

<div class="card ix-card">
<div class="card-head"><h2>My payslips</h2><span class="hint">own slips only · printable</span></div>
<div class="tbl-scroll roomy"><table class="tbl"><tr><th>Month</th><th class="nowrap" style="text-align:right">Paid days</th><th class="nowrap" style="text-align:right">Net pay</th><th class="noprint"></th></tr>
@forelse($rows as $s)<tr>
<td><b>{{ $s->payroll->label() }}</b></td>
<td class="nowrap" style="text-align:right">{{ rtrim(rtrim(number_format((float) $s->paid_days, 2, '.', ''), '0'), '.') }}/{{ $s->working_days }}</td>
<td class="nowrap" style="text-align:right"><b>{{ money($s->net) }}</b></td>
<td class="noprint"><a class="icon-btn" href="{{ route('my.payslip', $s) }}">Payslip</a></td></tr>
@empty<tr><td colspan="4"><div class="empty">No payslips yet — they appear once a payroll run for you is finalized.</div></td></tr>@endforelse</table></div>
{{ $rows->links() }}</div>
@endsection
