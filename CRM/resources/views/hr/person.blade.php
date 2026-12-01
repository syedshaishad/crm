@extends('layouts.app')
@section('title', $user->name.' — HR profile')
@section('content')

<x-page-header title="{{ $user->name }}" crumb="HR profile" icon='<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 4-6 8-6s8 2 8 6"/>' :back="route('hr.people')"/>

<div class="cols-2" style="margin-bottom:14px">
<div class="card" style="margin-top:0">
  <div style="display:flex;gap:12px;align-items:center">
    @include('partials.avatar', ['user'=>$user,'class'=>'av lg'])
    <div>
      <h2 style="margin:0">{{ $user->name }}</h2>
      <div class="hint">{{ $user->designation ?: 'Team member' }}{{ $user->department ? ' · '.$user->department : '' }}</div>
      <div class="hint">{{ ucfirst($user->role) }} · @if($user->is_active)<span class="badge b-green">Active</span>@else<span class="badge b-grey">Former</span>@endif</div>
    </div>
  </div>
  <div style="margin-top:12px;display:flex;flex-wrap:wrap;gap:6px 18px" class="hint">
    <span>✉ {{ $user->email }}</span>
    @if($user->phone)<span>☎ {{ $user->phone }}</span>@endif
    @if($user->address)<span>⌂ {{ $user->address }}</span>@endif
    @if($user->joining_date)<span>Joined {{ d($user->joining_date,'j M Y') }}</span>@endif
    @if(!$user->is_active && $user->exit_date)<span>Left {{ d($user->exit_date,'j M Y') }}</span>@endif
  </div>
</div>
<div class="card" style="margin-top:0">
  <div class="card-head"><h3>{{ $thisMonthLabel }}</h3>@if($canManage || $isSelf)<a class="icon-btn" href="{{ route('attendance.index', ['user_id'=>$user->id,'month'=>$month]) }}">Attendance →</a>@endif</div>
  <div class="grid stats cols-4">
    <div class="stat"><div class="lbl">Present</div><b>{{ $thisMonth['present'] }}</b></div>
    <div class="stat"><div class="lbl">Half</div><b>{{ $thisMonth['half'] }}</b></div>
    <div class="stat"><div class="lbl">Leave</div><b>{{ $thisMonth['leave'] }}</b></div>
    <div class="stat"><div class="lbl">Absent</div><b>{{ $thisMonth['absent'] }}</b></div>
  </div>
</div>
</div>

<div class="grid stats cols-4" style="margin-bottom:14px">
  <div class="stat"><div class="lbl">Sick left</div><b>{{ $balances['sick']['left'] }}</b><div class="sub">of {{ $balances['sick']['quota'] }}</div></div>
  <div class="stat"><div class="lbl">Casual left</div><b>{{ $balances['casual']['left'] }}</b><div class="sub">of {{ $balances['casual']['quota'] }}</div></div>
  <div class="stat"><div class="lbl">Earned left</div><b>{{ $balances['earned']['left'] }}</b><div class="sub">of {{ $balances['earned']['quota'] }}</div></div>
  <div class="stat"><div class="lbl">Leave used</div><b>{{ $balances['sick']['used'] + $balances['casual']['used'] + $balances['earned']['used'] }}</b><div class="sub">days this year</div></div>
</div>

@if($canManage || $isSelf)
<div class="btnrow noprint" style="margin-bottom:14px">
  @if($user->is_active && ($canManage || $isSelf))<a class="btn sm sec" href="{{ route('attendance.index', ['user_id'=>$user->id,'month'=>$month]) }}">Attendance</a>@endif
  @if($user->is_active && ($canManage || $isSelf))<a class="btn sm sec" href="{{ route('leaves.index', ['user_id'=>$user->id]) }}">Leave</a>@endif
  @if($canManage)<a class="btn sm sec" href="{{ route('appraisals.index', ['user_id'=>$user->id]) }}">Appraisals</a>@endif
  @if($isSelf)<a class="btn sm sec" href="{{ route('my.payslips') }}">My payslips</a>@elseif($canManage)<a class="btn sm sec" href="{{ route('payroll.index') }}">Payroll</a>@endif
</div>
@endif

<div class="cols-2">
  <div>
    <div class="card" style="margin-top:0"><div class="card-head"><h3>Recent leave</h3></div>
    <div class="tbl-scroll"><table class="tbl"><tr><th>Dates</th><th>Type</th><th class="nowrap" style="text-align:right">Days</th><th>Status</th></tr>
    @forelse($recentLeaves as $l)<tr>
      <td class="nowrap">{{ d($l->from_date,'j M') }} → {{ d($l->to_date,'j M Y') }}</td>
      <td><span class="badge b-grey">{{ \Modules\Work\Leave::types()[$l->type] ?? $l->type }}</span></td>
      <td class="nowrap" style="text-align:right">{{ $l->days() }}</td>
      <td><span class="badge {{ $l->status==='approved' ? 'b-green' : ($l->status==='rejected' ? 'b-red' : 'b-amber') }}">{{ ucfirst($l->status) }}</span></td></tr>
    @empty<tr><td colspan="4"><div class="empty">No leave on record.</div></td></tr>@endforelse</table></div></div>

    <div class="card"><div class="card-head"><h3>Skills &amp; certifications</h3>@if($canManage)<a class="icon-btn" href="{{ route('skills.index') }}">Manage →</a>@endif</div>
    @forelse($skills as $s)<div class="mi-row" style="cursor:default"><span class="mi-ic">★</span><span style="flex:1"><b>{{ $s->skill->name ?? 'Skill' }}</b> · {{ \Modules\Work\UserSkill::levels()[$s->level] ?? $s->level }}</span>@if($s->certified)<span class="badge b-blue">Certified</span>@endif @if($s->certified && $s->cert_expires_on)<span class="hint nowrap">till {{ d($s->cert_expires_on,'j M Y') }}</span>@endif</div>
    @empty<p class="hint">No skills recorded.</p>@endforelse
    @forelse($trainings as $t)<div class="hint" style="margin-top:6px">✓ {{ $t->title }} · {{ d($t->completed_on,'j M Y') }}@if($t->valid_till) · valid till {{ d($t->valid_till,'j M Y') }}@endif</div>@empty @endforelse</div>
  </div>

  <div>
    @if($canSeePrivate)
    <div class="card" style="margin-top:0"><div class="card-head"><h3>Pay</h3>@if($canManage)<a class="icon-btn" href="{{ route('structures.index') }}">Structures →</a>@endif</div>
      <div class="tbl-scroll"><table class="tbl">
      <tr><td><b>Pay structure</b></td><td class="nowrap" style="text-align:right">@if($structure){{ money($structure->gross()) }}<div class="hint">since {{ d($structure->effective_from,'j M Y') }}</div>@else<span class="hint">not set</span>@endif</td></tr>
      @if($structure)<tr><td class="hint">Basic {{ money($structure->basic) }} · HRA {{ money($structure->hra) }} · Allow. {{ money($structure->allowances) }}</td><td></td></tr>@endif
      <tr><td><b>Advance owed</b></td><td class="nowrap" style="text-align:right">{{ money($advance) }}</td></tr>
      <tr><td><b>Active loans</b></td><td class="nowrap" style="text-align:right">{{ money($loans->sum(fn($l)=>$l->outstanding())) }}<div class="hint">{{ $loans->count() }} loan(s)</div></td></tr>
      @if($finalizedSlips)<tr><td><b>Payslips</b></td><td class="nowrap" style="text-align:right">{{ $finalizedSlips }}<div class="hint">@if($isSelf)<a href="{{ route('my.payslips') }}">open →</a>@elseif($canManage)<a href="{{ route('payroll.index') }}">open →</a>@endif</div></td></tr>@endif
      </table></div></div>

    <div class="card"><div class="card-head"><h3>Assigned assets</h3>@if($canManage)<a class="icon-btn" href="{{ route('assets.index') }}">Fixed assets →</a>@endif</div>
      @forelse($assets as $a)<div class="hint" style="margin-bottom:4px">▤ {{ $a->name }}@if($a->location) · {{ $a->location }}@endif</div>
      @empty<p class="hint">No assets assigned.</p>@endforelse</div>

    <div class="card"><div class="card-head"><h3>Latest appraisal</h3>@if($canManage)<a class="icon-btn" href="{{ route('appraisals.index', ['user_id'=>$user->id]) }}">Open →</a>@endif</div>
      @if($appraisal)<div style="margin-bottom:4px"><b>{{ $appraisal->period }}</b> · rating {{ $appraisal->rating }}/5 @if($appraisal->reviewer)<span class="hint">by {{ $appraisal->reviewer->name }}</span>@endif</div>
      @if($appraisal->strengths)<div class="hint"><b>Strengths:</b> {{ \Str::limit($appraisal->strengths,160) }}</div>@endif
      @if($appraisal->goals)<div class="hint"><b>Goals:</b> {{ \Str::limit($appraisal->goals,160) }}</div>@endif
      @else<p class="hint">No appraisals yet.</p>@endif</div>
    @endif

    @if($canManage && $exit)
    <div class="card"><div class="card-head"><h3>Exit</h3><a class="icon-btn" href="{{ route('exits.index') }}">Exits →</a></div>
      <div><b>{{ ucfirst($exit->status) }}</b>@if($exit->last_day) · last day {{ d($exit->last_day,'j M Y') }}@endif @if($exit->reason)<div class="hint">{{ \Str::limit($exit->reason,120) }}</div>@endif @if($exit->clearance)<div class="hint">Clearance: {{ \Str::limit($exit->clearance,120) }}</div>@endif</div></div>
    @endif
  </div>
</div>
@endsection
