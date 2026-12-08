@extends('layouts.app')
@section('title','Clients')
@section('content')
@php
  $total = (int) $stats['total'];
  $active = (int) $stats['active'];
  $inactive = max(0, $total - $active);
  $activePct = $total > 0 ? round($active / $total * 100) : 0;
  $statusVal = $status ?? '';
  $hasFilters = ($q ?? '') !== '' || $statusVal !== '';
  $clearUrl = route('clients.index');
  $statusUrl = function ($s) {
    return route('clients.index', array_merge(request()->except(['page', 'status']), $s ? ['status' => $s] : []));
  };
  $clientPals = [
    ['cover'=>'linear-gradient(135deg,#0a2f6b 0%,#0a5fd0 55%,#4f9cf9 100%)','band'=>'#0b4fae'],
    ['cover'=>'linear-gradient(135deg,#0a4d35 0%,#0f7049 55%,#2fb37a 100%)','band'=>'#0f7049'],
    ['cover'=>'linear-gradient(135deg,#6b2b00 0%,#c2570b 55%,#f0a03c 100%)','band'=>'#a8480a'],
    ['cover'=>'linear-gradient(135deg,#5b1040 0%,#a81d5c 55%,#e05a8a 100%)','band'=>'#941850'],
    ['cover'=>'linear-gradient(135deg,#3a1580 0%,#6127c9 55%,#9a6bf0 100%)','band'=>'#4e1fa8'],
    ['cover'=>'linear-gradient(135deg,#0a3f45 0%,#0f7b7b 55%,#3fb9ae 100%)','band'=>'#0d6b6b'],
    ['cover'=>'linear-gradient(135deg,#1a1717 0%,#3b3535 55%,#6b6666 100%)','band'=>'#2a2626'],
    ['cover'=>'linear-gradient(135deg,#4d3a06 0%,#8f6a06 55%,#d8a51f 100%)','band'=>'#7a5805'],
  ];
@endphp

<div class="page-head cl-head">
  <div class="cl-head-main">
    <span class="cl-head-ic" aria-hidden="true">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 21V5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v16"/><path d="M16 9h2a2 2 0 0 1 2 2v10M8 7h4M8 11h4M8 15h4M2 21h20"/></svg>
    </span>
    <div>
      <h1>Clients</h1>
      <div class="crumb">{{ $total }} {{ \Illuminate\Support\Str::plural('client', $total) }} · {{ $active }} active · {{ money($stats['outstanding']) }} outstanding</div>
    </div>
  </div>
  <div class="cl-head-actions noprint">
    <button class="btn sm sec" type="button" data-modal-open="import-modal">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v12m-4-4 4 4 4-4"/><path d="M4 17v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2"/></svg>
      Import
    </button>
    <a class="btn sm" href="{{ route('clients.create') }}">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>
      New client
    </a>
  </div>
</div>

<div class="cl-metrics">
  <div class="cl-metric">
    <span class="cl-metric-lbl">Total clients</span>
    <b class="cl-metric-val">{{ $total }}</b>
    <span class="cl-metric-sub">{{ $inactive }} inactive</span>
  </div>
  <div class="cl-metric">
    <span class="cl-metric-lbl">Active</span>
    <b class="cl-metric-val">{{ $active }}</b>
    <span class="cl-metric-sub">{{ $activePct }}% of all clients</span>
  </div>
  <div class="cl-metric">
    <span class="cl-metric-lbl">New this month</span>
    <b class="cl-metric-val">{{ $stats['new_month'] }}</b>
    <span class="cl-metric-sub">Added in {{ now()->format('F') }}</span>
  </div>
  <div class="cl-metric">
    <span class="cl-metric-lbl">Outstanding</span>
    <b class="cl-metric-val is-money">{{ money($stats['outstanding']) }}</b>
    <span class="cl-metric-sub">{{ $stats['outstanding'] > 0 ? 'Across open invoices' : 'No open balances' }}</span>
  </div>
</div>

<div class="card cl-card proj-shell" data-ajax-region="clients-list">
  <div class="card-head cl-card-head">
    <div>
      <h2>Client list</h2>
      <span class="hint">{{ $clients->total() }} {{ \Illuminate\Support\Str::plural('client', $clients->total()) }}</span>
    </div>
  </div>

  <div class="cl-statuses" aria-label="Clients by status">
    <a class="cl-status-chip {{ $statusVal === '' ? 'on' : '' }}" href="{{ $statusUrl('') }}" @if($statusVal === '') aria-current="page" @endif><i style="background:var(--dc-ink)"></i>All ({{ $total }})</a>
    <a class="cl-status-chip {{ $statusVal === 'active' ? 'on' : '' }}" href="{{ $statusUrl('active') }}" @if($statusVal === 'active') aria-current="page" @endif><i style="background:var(--dc-green)"></i>Active ({{ $active }})</a>
    <a class="cl-status-chip {{ $statusVal === 'inactive' ? 'on' : '' }}" href="{{ $statusUrl('inactive') }}" @if($statusVal === 'inactive') aria-current="page" @endif><i style="background:var(--dc-muted)"></i>Inactive ({{ $inactive }})</a>
  </div>

  <form method="GET" data-ajax-filter data-region="clients-list" class="cl-filters noprint">
    <label class="cl-search">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.4-3.4"/></svg>
      <input class="in" name="q" value="{{ $q ?? '' }}" placeholder="Search name, company, email, phone…" aria-label="Search clients" autocomplete="off">
    </label>
    <select class="in cl-filter" name="status" aria-label="Filter by status">
      <option value="">All statuses</option>
      <option value="active" {{ $statusVal === 'active' ? 'selected' : '' }}>Active</option>
      <option value="inactive" {{ $statusVal === 'inactive' ? 'selected' : '' }}>Inactive</option>
    </select>
    <button class="btn sec sm cl-filter-btn">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 5h18l-7 8v5.2L10 20v-7z"/></svg>
      Filter
    </button>
    @if($hasFilters)<a class="btn sm sec cl-clear-btn" href="{{ $clearUrl }}">Clear</a>@endif
  </form>

  <form method="POST" action="{{ route('clients.store') }}" data-ajax-add data-region="clients-list" class="cl-quick noprint">
    @csrf
    <span class="cl-quick-lbl">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>
      Quick add
    </span>
    <input class="in" name="name" required placeholder="Client name" aria-label="New client name" autocomplete="off">
    <input class="in" name="company" placeholder="Company" aria-label="New client company" autocomplete="off">
    <input class="in" name="phone" placeholder="Phone" aria-label="New client phone" autocomplete="off">
    <button class="btn sm">Add client</button>
  </form>

  <div class="bulkbar noprint" data-bulk-bar data-bulk-url="{{ route('clients.bulk') }}" data-region="clients-list" hidden>
    <span class="sel"><b data-bulk-count>0</b> selected</span>
    <select data-bulk-value name="status"><option value="">Set status…</option><option value="active">Active</option><option value="inactive">Inactive</option></select>
    <button class="btn sm sec" data-bulk-apply="status">Apply</button>
    <span class="spacer"></span>
    <button class="btn sm danger" data-bulk-apply="delete">Delete</button>
  </div>

  <div class="proj-grid">
    <a class="proj-add" href="{{ route('clients.create') }}">
      <span class="pj-add-plus" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg></span>
      <b>Add New Client</b>
      <span>Another client, another adventure</span>
    </a>
    @forelse($clients as $c)
      @php
        $bal = max(0, ($c->billed ?? 0) - ($c->collected ?? 0));
        $isActive = ($c->status ?? 'active') === 'active';
        $display = $c->company ?: $c->name;
        $contact = $c->email ?: ($c->phone ?: ($c->company ? $c->name : 'No contact'));
        $balTxt = $bal <= 0 ? 'Settled'
          : ($bal >= 10000000 ? 'INR '.number_format($bal / 10000000, 1).'Cr'
          : ($bal >= 100000 ? 'INR '.number_format($bal / 100000, 1).'L'
          : ($bal >= 1000 ? 'INR '.number_format($bal / 1000, 0).'K'
          : 'INR '.number_format($bal, 0))));
        $pal = $clientPals[crc32(strtolower(trim($display))) % count($clientPals)];
        $mono = '';
        foreach (array_slice(preg_split('/\s+/', trim($display)) ?: [], 0, 2) as $cw) {
            $mono .= mb_strtoupper(mb_substr($cw, 0, 1));
        }
      @endphp
      <article class="proj-card" style="--pj-band:{{ $pal['band'] }};--pj-cover:{{ $pal['cover'] }}">
        <div class="pj-cover">
          <span class="pj-mono" aria-hidden="true">{{ $mono }}</span>
          <div class="pj-top">
            <span class="pj-state" style="--pj-dot:{{ $isActive ? 'var(--dc-green)' : 'var(--dc-muted)' }}"><i></i>{{ $isActive ? 'Active' : 'Inactive' }}</span>
            <label class="pj-pick" title="Select {{ $c->name }}">
              <input type="checkbox" class="bulk-check" value="{{ $c->id }}" aria-label="Select {{ $c->name }}">
              <span class="pj-pick-box" aria-hidden="true"></span>
              <span class="pj-pick-txt">Select</span>
            </label>
          </div>
          <div class="pj-stats">
            <span class="pj-stat"><i>Projects</i><b>{{ $c->projects_count }}</b></span>
            <span class="pj-stat"><i>Outstanding</i><b>{{ $balTxt }}</b></span>
            <span class="pj-stat"><i>Since</i><b>{{ d($c->created_at, 'M Y') ?: '—' }}</b></span>
          </div>
        </div>
        <div class="pj-band">
          <div class="pj-band-text">
            <h3><a class="ix-name" href="{{ route('clients.show', $c) }}">{{ $display }}</a></h3>
            <div class="pj-band-sub">{{ $contact }}</div>
          </div>
          @if($c->documents_count > 0)
            <span class="pj-files" title="{{ $c->documents_count }} {{ \Illuminate\Support\Str::plural('file', $c->documents_count) }}"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 11.5 12.5 20a5 5 0 0 1-7-7L14 4.5a3.5 3.5 0 0 1 5 5L10.5 18a2 2 0 0 1-3-3l8-8"/></svg>{{ $c->documents_count }}</span>
          @endif
          <details class="pj-menu">
            <summary aria-label="Actions for {{ $c->name }}" title="Client actions"><svg viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="5" r="1.7"/><circle cx="12" cy="12" r="1.7"/><circle cx="12" cy="19" r="1.7"/></svg></summary>
            <div class="pj-menu-list">
              <a class="ix-name" href="{{ route('clients.show', $c) }}">Open client</a>
              <a class="ix-name" href="{{ route('clients.edit', $c) }}">Edit details</a>
              @if(user_can('documents', 'view'))
                <a class="ix-name" href="{{ route('documents.index', ['client_id' => $c->id]) }}">Files ({{ $c->documents_count }})</a>
              @endif
              @if(user_can('billing', 'view'))
                <a class="ix-name" href="{{ route('clients.ledger', $c) }}">Ledger</a>
              @endif
              <form method="POST" action="{{ route('clients.destroy', $c) }}" data-confirm="Delete client {{ $c->name }}? Projects, tasks and invoices will be affected.">@csrf @method('DELETE')<button class="pj-del">Delete client</button></form>
            </div>
          </details>
        </div>
      </article>
    @empty
      <div class="proj-empty">
        <b>No clients found</b>
        <span>{{ $hasFilters ? 'Try a different search or clear the filters.' : 'Add your first client to start building your directory.' }}</span>
        @if($hasFilters)<a class="btn sm sec" href="{{ $clearUrl }}">Clear filters</a>@endif
      </div>
    @endforelse
  </div>
  {{ $clients->links() }}
</div>

<div class="modal" id="import-modal" role="dialog" aria-label="Import clients">
  <div class="modal-bg" data-modal-close></div>
  <div class="modal-card">
    <h3>Import clients</h3>
    <p class="hint" style="margin:0 0 12px">CSV with a header row. Required: <code>name</code>. Optional: <code>company, email, phone, address, gstin, state, status, notes</code>. Duplicates skipped by email, max 1000 rows. <a href="{{ route('export.csv','clients') }}">Download sample</a> · <a href="{{ route('import.index') }}">Full import page</a></p>
    <form method="POST" action="{{ route('import.store') }}" enctype="multipart/form-data">@csrf<input type="hidden" name="type" value="clients">
    <label class="f">CSV file</label><input class="in" type="file" name="file" accept=".csv,.txt" required>
    <div class="form-actions" style="margin-top:16px"><button class="btn" type="submit">Import</button><button class="btn sec" data-modal-close type="button">Cancel</button></div></form>
  </div>
</div>
@endsection
