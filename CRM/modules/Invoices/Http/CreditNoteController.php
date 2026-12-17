<?php

namespace Modules\Invoices\Http;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Facades\DB;
use Modules\Clients\Client;
use Modules\Core\Numbering\NextNumber;
use Modules\Invoices\CreditNote;
use Modules\Invoices\Invoice;
use Modules\Payments\Payment;
use Modules\Settings\SettingStore;

class CreditNoteController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:billing');
    }
    public function index(Request $r)
    {
        $q = CreditNote::with(['client', 'invoice:id,number'])->visibleTo(auth()->user())->orderByDesc('id');
        if ($r->filled('q')) {
            $s = '%'.$r->q.'%';
            $q->where(fn ($w) => $w->where('number', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)->orWhere('company', 'like', $s)));
        }
        if ($r->filled('status')) {
            $q->where('status', $r->status);
        }

        $base = CreditNote::visibleTo(auth()->user());
        $stats = [
            'total' => (clone $base)->count(),
            'issued' => (float) (clone $base)->sum('amount'),
            'applied' => (float) (clone $base)->sum('applied_amount'),
            'open' => (clone $base)->where('status', 'open')->count(),
            'open_value' => (float) ((clone $base)->where('status', 'open')
                ->selectRaw('COALESCE(SUM(amount - COALESCE(applied_amount,0)),0) as v')->first()->v ?? 0),
        ];

        return view('credits.index', ['notes' => $q->paginate(perPage())->withQueryString(), 'q' => $r->q, 'status' => $r->status, 'stats' => $stats]);
    }

    public function create(Request $r)
    {
        $invoice = null;
        if ($r->filled('invoice_id')) {
            $invoice = Invoice::with('client')->find($r->invoice_id);
            abort_unless($invoice, 404);
            abort_unless($invoice->isVisibleTo(auth()->user()), 403);
        }

        return view('credits.form', [
            'note' => new CreditNote(['client_id' => $invoice->client_id ?? $r->client_id, 'invoice_id' => $invoice?->id, 'date' => now()->toDateString()]),
            'clients' => Client::orderBy('name')->get(),
            'invoice' => $invoice,
            'prefix' => app(SettingStore::class)->get('credit.prefix', 'CN-'),
        ]);
    }

    public function store(Request $r, SettingStore $s)
    {
        $data = $r->validate([
            'client_id' => 'required|exists:clients,id', 'invoice_id' => 'nullable|exists:invoices,id',
            'date' => 'nullable|date', 'amount' => 'required|numeric|min:0.01',
            'reason' => 'nullable|string|max:255', 'notes' => 'nullable|string',
        ]);
        if (! empty($data['invoice_id'])) {
            $inv = Invoice::find($data['invoice_id']);
            if (! $inv) {
                return back()->withErrors(['invoice_id' => 'That invoice no longer exists.'])->withInput();
            }
            abort_unless($inv->isVisibleTo(auth()->user()), 403);
            if ((int) $inv->client_id !== (int) $data['client_id']) {
                return back()->withErrors(['client_id' => 'That invoice belongs to a different client.'])->withInput();
            }
        }
        $prefix = $s->get('credit.prefix', 'CN-');
        $note = CreditNote::create([
            'number' => NextNumber::take($prefix, 'credit_notes'),
            'client_id' => $data['client_id'], 'invoice_id' => $data['invoice_id'] ?? null,
            'date' => $data['date'] ?? now()->toDateString(), 'amount' => $data['amount'],
            'status' => 'open', 'reason' => $data['reason'] ?? null, 'notes' => $data['notes'] ?? null,
            'created_by' => auth()->id(),
        ]);

        return redirect()->route('credits.show', $note)->with('ok', 'Credit note '.$note->number.' created.');
    }

    public function show(CreditNote $creditNote)
    {
        abort_unless($creditNote->isVisibleTo(auth()->user()), 403);
        $creditNote->load(['client', 'invoice']);
        $openInvoices = Invoice::visibleTo(auth()->user())->where('client_id', $creditNote->client_id)
            ->whereNotIn('status', ['paid', 'cancelled'])->orderByDesc('id')->get(['id', 'number', 'total', 'paid_amount']);

        return view('credits.show', ['note' => $creditNote, 'openInvoices' => $openInvoices]);
    }

    /** Apply (part of) the credit against an open invoice — books a 'credit' payment. */
    public function apply(Request $r, CreditNote $creditNote, SettingStore $s)
    {
        abort_unless($creditNote->isVisibleTo(auth()->user()), 403);
        $data = $r->validate(['invoice_id' => 'required|exists:invoices,id', 'amount' => 'required|numeric|min:0.01']);
        $result = DB::transaction(function () use ($creditNote, $data, $s) {
            $note = CreditNote::whereKey($creditNote->id)->lockForUpdate()->first();
            $invoice = Invoice::whereKey($data['invoice_id'])->lockForUpdate()->first();
            if (! $note || ! $invoice) {
                return ['error' => ['invoice' => 'That invoice no longer exists.']];
            }
            if (! $invoice->isVisibleTo(auth()->user())) {
                abort(403);
            }
            if ((int) $invoice->client_id !== (int) $note->client_id) {
                return ['error' => ['invoice' => 'That invoice belongs to a different client.']];
            }
            if (in_array($invoice->status, ['draft', 'paid', 'cancelled'], true)) {
                return ['error' => ['invoice' => 'That invoice needs no money.']];
            }
            $bal = $invoice->balance();
            $alloc = min(round((float) $data['amount'], 2), $note->remaining(), $bal);
            if ($alloc <= 0) {
                return ['error' => ['amount' => 'Nothing left to apply.']];
            }
            $payPrefix = $s->get('payments.prefix', 'PAY-');
            Payment::create([
                'number' => NextNumber::take($payPrefix, 'payments'),
                'invoice_id' => $invoice->id, 'client_id' => $invoice->client_id, 'amount' => $alloc,
                'method' => 'credit', 'reference' => $note->number,
                'paid_on' => now()->toDateString(), 'notes' => 'Applied from credit note '.$note->number.'.',
            ]);
            $note->increment('applied_amount', $alloc);
            $note->update(['status' => $note->fresh()->remaining() <= 0 ? 'applied' : 'open']);

            return ['alloc' => $alloc, 'number' => $invoice->number];
        });
        if (isset($result['error'])) {
            return back()->withErrors($result['error']);
        }

        return back()->with('ok', money($result['alloc']).' applied to '.$result['number'].'.');
    }

    public function destroy(CreditNote $creditNote)
    {
        abort_unless($creditNote->isVisibleTo(auth()->user()), 403);
        if ($creditNote->applied_amount > 0) {
            return back()->withErrors(['credit' => 'Partly applied — delete the credit payments first.']);
        }
        $creditNote->delete();

        return redirect()->route('credits.index')->with('ok', 'Credit note moved to Trash.');
    }
}

