@extends('layouts.app')
@section('title','Projects')
@section('content')
<x-page-header title="Projects" :crumb="$stats['total'].' projects · '.$stats['active'].' active'" icon='<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>'>
  @if(user_can('documents', 'view'))
    <a class="btn sm sec" href="{{ route('documents.index') }}">Files</a>
  @endif
  <a class="btn sm" href="{{ route('projects.create') }}">+ Add project</a>
</x-page-header>

<div class="grid stats">
  <div class="stat"><div class="lbl">Total projects</div><b>{{ $stats['total'] }}</b><div class="sub">{{ $stats['active'] }} active right now</div></div>
  <div class="stat"><div class="lbl">Completed</div><b>{{ $stats['completed'] }}</b><div class="sub">shipped</div></div>
  <div class="stat"><div class="lbl">Combined budget</div><b>{{ money($stats['budget']) }}</b><div class="sub">across all projects</div></div>
</div>

<div class="card ix-card proj-shell">
<div class="card-head"><h2>Project register</h2><span class="hint">{{ $projects->total() }} on this page set</span></div>
@php
  $fSum = (int) $funnel->sum();
  $fTotal = max(1, $fSum);
  $fColors = ['new'=>'var(--dc-faint)','in_progress'=>'var(--dc-blue)','on_hold'=>'var(--dc-amber)','completed'=>'var(--dc-green)','cancelled'=>'var(--dc-muted)'];
  $fTones = ['new' => 'grey', 'in_progress' => 'blue', 'on_hold' => 'amber', 'completed' => 'green', 'cancelled' => 'neutral'];
  $fLabels = ['new'=>'New','in_progress'=>'In progress','on_hold'=>'On hold','completed'=>'Completed','cancelled'=>'Cancelled'];
  $pjBands = ['new'=>'#2a2626','in_progress'=>'#0a5fd0','on_hold'=>'#8a5706','completed'=>'#0f7049','cancelled'=>'#5f5a5a'];
  $pjGrads = [
    'new'=>'linear-gradient(135deg,#171414 0%,#3b3535 55%,#615a5a 100%)',
    'in_progress'=>'linear-gradient(135deg,#053f88 0%,#0a5fd0 55%,#3b82f6 100%)',
    'on_hold'=>'linear-gradient(135deg,#6b4305 0%,#b97908 55%,#e6a91d 100%)',
    'completed'=>'linear-gradient(135deg,#084c31 0%,#0f7049 55%,#22a06b 100%)',
    'cancelled'=>'linear-gradient(135deg,#3f3a3a 0%,#5f5a5a 55%,#8f8989 100%)',
  ];
@endphp
<div class="status-summary" aria-label="Projects by status">
@foreach($fLabels as $fs=>$fl)
  @php $n = (int) ($funnel[$fs] ?? 0); $pct = $n > 0 ? (int) round($n / $fTotal * 100) : 0; @endphp
  <span class="status-summary-item" title="{{ $fl }}: {{ $n }} of {{ $fSum }} projects">
    <span class="status-summary-dot" style="background:{{ $fColors[$fs] }}"></span>
    <span class="status-summary-name">{{ $fl }}</span>
    <b>{{ $n }}</b>
    <span class="status-summary-pct">{{ $pct }}%</span>
  </span>
@endforeach
</div>
<form method="GET" data-ajax-filter data-region="projects-list" class="noprint rp-filter" style="display:flex;gap:8px;margin-bottom:12px;flex-wrap:wrap"><input class="in" style="margin:0;flex:2;min-width:160px" name="q" value="{{ $q ?? '' }}" placeholder="Search project or client…" aria-label="Search projects"><select class="in" style="margin:0;flex:1;min-width:140px" name="status" aria-label="Filter by status"><option value="">All statuses</option>@foreach($fLabels as $s=>$sl)<option value="{{ $s }}" {{ ($status ?? '')===$s?'selected':'' }}>{{ $sl }}</option>@endforeach</select><button class="btn sec sm">Filter</button>@if(($q ?? '') !== '' || ($status ?? '') !== '')<a class="btn sm sec" href="{{ route('projects.index') }}">Clear</a>@endif</form>
<div class="bulkbar noprint" data-bulk-bar data-bulk-url="{{ route('projects.bulk') }}" data-region="projects-list" hidden>
<span class="sel"><b data-bulk-count>0</b> selected</span>
<select data-bulk-value name="status"><option value="">Set status…</option><option value="new">New</option><option value="in_progress">In progress</option><option value="on_hold">On hold</option><option value="completed">Completed</option><option value="cancelled">Cancelled</option></select>
<button class="btn sm sec" data-bulk-apply="status">Apply</button>
<span class="spacer"></span>
<button class="btn sm danger" data-bulk-apply="delete">Delete</button>
</div>
<div data-ajax-region="projects-list">
<div class="proj-grid">
<a class="proj-add" href="{{ route('projects.create') }}">
  <span class="pj-add-plus" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg></span>
  <b>Add New Project</b>
  <span>Another project, another win</span>
</a>
@forelse($projects as $p)
@php
  $tpct = $p->tasks_count > 0 ? (int) round($p->done_tasks_count / $p->tasks_count * 100) : 0;
  $cost = (float) ($p->costs_sum ?? 0);
  $bpct = $p->budget > 0 ? (int) min(100, round($cost / $p->budget * 100)) : 0;
  $pOver = $p->due_date && substr((string) $p->due_date, 0, 10) < date('Y-m-d') && ! in_array($p->status, ['completed','cancelled'], true);
  $pjMono = '';
  foreach (array_slice(preg_split('/\s+/', trim($p->name)) ?: [], 0, 2) as $pw) {
      $pjMono .= mb_strtoupper(mb_substr($pw, 0, 1));
  }
@endphp
<article class="proj-card" style="--pj-band:{{ $pjBands[$p->status] ?? '#2a2626' }};--pj-cover:{{ $pjGrads[$p->status] ?? $pjGrads['new'] }}">
  <div class="pj-cover">
    <span class="pj-mono" aria-hidden="true">{{ $pjMono }}</span>
    <div class="pj-top">
      <span class="pj-state" style="--pj-dot:{{ $fColors[$p->status] ?? 'var(--dc-faint)' }}"><i></i>{{ $fLabels[$p->status] ?? ucfirst(str_replace('_', ' ', $p->status)) }}</span>
      @if($pOver)<span class="pj-state is-over"><i></i>Overdue</span>@endif
      <label class="pj-pick" title="Select {{ $p->name }}">
        <input type="checkbox" class="bulk-check" value="{{ $p->id }}">
        <span class="pj-pick-box" aria-hidden="true"></span>
        <span class="pj-pick-txt">Select</span>
      </label>
    </div>
    <div class="pj-stats">
      <span class="pj-stat"><i>Tasks</i><b>{{ $p->tasks_count > 0 ? $p->done_tasks_count.'/'.$p->tasks_count : '—' }}</b></span>
      <span class="pj-stat"><i>Budget</i><b>{{ $p->budget > 0 ? $bpct.'%' : '—' }}</b></span>
      <span class="pj-stat"><i>Due</i><b>{{ d($p->due_date, 'j M') ?: '—' }}</b></span>
    </div>
  </div>
  <div class="pj-band">
    <div class="pj-band-text">
      <h3><a class="ix-name" href="{{ route('projects.show', $p) }}">{{ $p->name }}</a></h3>
      <div class="pj-band-sub">{{ $p->client->company ?? $p->client->name ?? 'No client' }}</div>
    </div>
    @if($p->documents_count > 0)
      <span class="pj-files" title="{{ $p->documents_count }} {{ \Illuminate\Support\Str::plural('file', $p->documents_count) }}"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 11.5 12.5 20a5 5 0 0 1-7-7L14 4.5a3.5 3.5 0 0 1 5 5L10.5 18a2 2 0 0 1-3-3l8-8"/></svg>{{ $p->documents_count }}</span>
    @endif
    <details class="pj-menu">
      <summary aria-label="Actions for {{ $p->name }}" title="Project actions"><svg viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="5" r="1.7"/><circle cx="12" cy="12" r="1.7"/><circle cx="12" cy="19" r="1.7"/></svg></summary>
      <div class="pj-menu-list">
        <a class="ix-name" href="{{ route('projects.show', $p) }}">Open project</a>
        <a class="ix-name" href="{{ route('projects.edit', $p) }}">Edit details</a>
        @if(user_can('documents', 'view'))
          <a class="ix-name" href="{{ route('documents.index', ['project_id' => $p->id]) }}">Files ({{ $p->documents_count }})</a>
        @endif
        <form method="POST" action="{{ route('projects.destroy', $p) }}" data-confirm="Delete project {{ $p->name }}?">@csrf @method('DELETE')<button class="pj-del">Delete project</button></form>
      </div>
    </details>
  </div>
</article>
@empty
<div class="proj-empty">
  <b>No projects found</b>
  <span>Try a different search or <a href="{{ route('projects.index') }}">clear the filters</a>.</span>
</div>
@endforelse
</div>
{{ $projects->links() }}
</div>
</div>
@endsection
