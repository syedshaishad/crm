@extends('layouts.app')
@section('title','Holidays')
@section('content')

<x-page-header title="Holidays" :crumb="'company calendar · payroll and rosters skip these'" icon='<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M8 2v4M16 2v4M4 10h16"/>'/>
<div class="card ix-card form-card" style="max-width:680px">
<div class="card-head"><h2>Company holidays ({{ date('Y') }})</h2><span class="hint">payroll + rosters skip these</span></div>
@if(auth()->user()->canManageInvoices())
<form method="POST" action="{{ route('holidays.store') }}" class="noprint" style="display:flex;gap:8px;align-items:end;margin-bottom:12px">@csrf
<div><label class="f">Day</label><input class="in" type="date" name="day" style="margin:0" required></div>
<div style="flex:1"><label class="f">Occasion</label><input class="in" name="name" required maxlength="120" style="margin:0" placeholder="e.g. Diwali"></div>
<div><button class="btn sm">Add</button></div></form>
@endif
<div class="tbl-scroll"><table class="tbl"><tr><th>Date</th><th>Occasion</th><th></th></tr>
@forelse($rows as $h)<tr><td class="nowrap">{{ d($h->day,'l, j F Y') }}</td><td><b>{{ $h->name }}</b></td>
<td style="text-align:right">@if(auth()->user()->canManageInvoices())<form method="POST" action="{{ route('holidays.destroy',$h) }}" style="display:inline" data-confirm="Remove {{ $h->name }}?">@csrf @method('DELETE')<button class="icon-btn danger">Delete</button></form>@endif</td></tr>
@empty<tr><td colspan="3"><div class="empty">No holidays marked.</div></td></tr>@endforelse</table></div>
{{ $rows->links() }}</div>
@endsection
