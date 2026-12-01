@extends('layouts.app')
@section('title','People')
@section('content')

<x-page-header title="People" crumb="Staff directory — profiles, attendance and leave at a glance" icon='<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.5 3.4-5 6.5-5s5.7 1.5 6.5 5"/><circle cx="17" cy="9" r="2.6"/><path d="M15.5 14.6c2.9.2 5 1.6 5.7 4.4"/>'/>

<div class="grid stats cols-4" style="margin-bottom:14px">
  <div class="stat"><div class="lbl">Active staff</div><b>{{ $activeCount }}</b><div class="sub">{{ $totalCount - $activeCount }} former</div></div>
  <div class="stat"><div class="lbl">Departments</div><b>{{ $departments->count() }}</b></div>
  <div class="stat"><div class="lbl">Showing</div><b>{{ $people->total() }}</b></div>
  <div class="stat"><div class="lbl">Directory</div><b>{{ $scope === 'former' ? 'Former' : ($scope === 'all' ? 'All' : 'Active') }}</b></div>
</div>

<div class="card ix-card">
<form method="GET" class="noprint" style="display:flex;gap:8px;flex-wrap:wrap;align-items:end;margin-bottom:12px">
  <div style="flex:1 1 200px;min-width:160px"><label class="f">Search</label><input class="in" name="q" value="{{ $q }}" placeholder="Name, email, role, department…" aria-label="Search people" style="margin:0"></div>
  <div><label class="f">Department</label><select class="in" name="department" style="margin:0"><option value="">All</option>@foreach($departments as $d)<option value="{{ $d }}" {{ $department===$d?'selected':'' }}>{{ $d }}</option>@endforeach</select></div>
  <div><label class="f">Role</label><select class="in" name="role" style="margin:0"><option value="">All</option><option value="admin" {{ $role==='admin'?'selected':'' }}>Admin</option><option value="manager" {{ $role==='manager'?'selected':'' }}>Manager</option><option value="staff" {{ $role==='staff'?'selected':'' }}>Staff</option></select></div>
  <div><label class="f">Show</label><select class="in" name="scope" style="margin:0"><option value="active" {{ $scope==='active'?'selected':'' }}>Active</option><option value="former" {{ $scope==='former'?'selected':'' }}>Former</option><option value="all" {{ $scope==='all'?'selected':'' }}>All</option></select></div>
  <div><button class="btn sm">Filter</button>@if($q || $department || $role || $scope!=='active')<a class="btn sec sm" href="{{ route('hr.people') }}">Reset</a>@endif</div>
</form>
<div class="tbl-scroll roomy"><table class="tbl"><tr><th>Name</th><th>Role</th><th>Designation</th><th>Department</th><th>Joined</th><th>Status</th><th class="noprint"></th></tr>
@forelse($people as $p)<tr>
<td><a href="{{ route('hr.people.show', $p) }}" style="display:inline-flex;gap:8px;align-items:center">@include('partials.avatar', ['user'=>$p,'class'=>'av sm'])<span><b>{{ $p->name }}</b>@if($p->email)<div class="hint">{{ $p->email }}</div>@endif</span></a></td>
<td><span class="badge b-grey">{{ ucfirst($p->role) }}</span></td>
<td>{{ $p->designation ?: '—' }}</td>
<td>{{ $p->department ?: '—' }}</td>
<td class="nowrap">{{ $p->joining_date ? d($p->joining_date,'j M Y') : '—' }}</td>
<td>@if($p->is_active)<span class="badge b-green">Active</span>@else<span class="badge b-grey">Former{{ $p->exit_date ? ' '.d($p->exit_date,'j M Y') : '' }}</span>@endif</td>
<td class="noprint"><a class="icon-btn" href="{{ route('hr.people.show', $p) }}">View</a></td></tr>
@empty<tr><td colspan="7"><div class="empty">No one matches. Try a different search or reset filters.</div></td></tr>@endforelse</table></div>
{{ $people->links() }}</div>
@endsection
