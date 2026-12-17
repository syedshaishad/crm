<?php

namespace Modules\Cheques\Http;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Modules\Cheques\PdcCheque;
use Modules\Clients\Client;
use Modules\Core\Numbering\NextNumber;
use Modules\Invoices\Invoice;
use Modules\Payments\Payment;

class PdcChequeController extends Controller
{
    public function __construct()
    {
        $this->middleware('perm:billing');
    }

    public function index(Request $r)
    {
        $q = PdcCheque::with(['client', 'invoice'])->orderBy('cheque_date');
        if ($r->filled('q')) {
            $s = '%'.$r->q.'%';
            $q->where(fn ($w) => $w->where('number', 'like', $s)->orWhere('cheque_no', 'like', $s)->orWhere('bank', 'like', $s)->orWhereHas('client', fn ($c) => $c->where('name', 'like', $s)->orWhere('company', 'like', $s)));
        }
        if ($r->filled('status') && array_key_exists($r->status, PdcCheque::statuses())) {
            $q->where('status', $r->status);
        }
        $stats = [
            'held' => (float) PdcCheque::where('status', 'held')->sum('amount'),
            'held_count' => PdcCheque::where('status', 'held')->count(),
            'due' => PdcCheque::where('status', 'held')->whereDate('cheque_date', '<=', now()->toDateString())->count(),
            'due_value' => (float) PdcCheque::where('status', 'held')->whereDate('cheque_date', '<=', now()->toDateString())->sum('amount'),
            'bounced' => PdcCheque::where('status', 'bounced')->count(),
            'cleared' => PdcCheque::where('status', 'cleared')->count(),
            'cleared_value' => (float) PdcCheque::where('status', 'cleared')->sum('amount'),
            'counts' => PdcCheque::selectRaw('status, COUNT(*) as c')->groupBy('status')->pluck('c', 'status')->all(),
            'total' => PdcCheque::count(),
        ];

        return view('cheques.index', ['cheques' => $q->paginate(perPage())->withQueryString(), 'q' => $r->q, 'status' => $r->status, 'stats' => $stats]);
    }

    public function create(Request $r)
    {
        return view('cheques.form', [
            'cheque' => new PdcCheque(['client_id' => $r->client_id, 'invoice_id' => $r->invoice_id, 'cheque_date' => now()->toDateString()]),
            'clients' => Client::orderBy('name')->get(), 'invoices' => Invoice::orderByDesc('id')->limit(200)->get(['id', 'number', 'client_id']),
        ]);
    }

    public function store(Request $r)
    {
        $data = $this->validated($r);
        if ($err = $this->checkInvoiceLink($data)) {
            return back()->withErrors(['invoice_id' => $err])->withInput();
        }
        $cheque = PdcCheque::create($data + ['number' => $this->nextNumber(), 'status' => 'held', 'created_by' => auth()->id()]);

        return redirect()->route('cheques.show', $cheque)->with('ok', 'Cheque recorded — held safely.');
    }

    public function show(PdcCheque $cheque)
    {
        $cheque->load(['client', 'invoice', 'payment']);

        return view('cheques.show', ['cheque' => $cheque]);
    }

    public function edit(PdcCheque $cheque)
    {
        abort_if(in_array($cheque->status, ['cleared', 'cancelled'], true), 400, 'Settled cheques cannot be edited.');

        return view('cheques.form', [
            'cheque' => $cheque,
            'clients' => Client::orderBy('name')->get(), 'invoices' => Invoice::orderByDesc('id')->limit(200)->get(['id', 'number', 'client_id']),
        ]);
    }

    public function update(Request $r, PdcCheque $cheque)
    {
        abort_if(in_array($cheque->status, ['cleared', 'cancelled'], true), 400, 'Settled cheques cannot be edited.');
        $data = $this->validated($r);
        if ($err = $this->checkInvoiceLink($data)) {
            return back()->withErrors(['invoice_id' => $err])->withInput();
        }
        $cheque->update($data);

        return redirect()->route('cheques.show', $cheque)->with('ok', 'Cheque updated.');
    }

    /** A linked invoice must exist (not trashed) and belong to the cheque's client. */
    protected function checkInvoiceLink(array $data): ?string
    {
        if (empty($data['invoice_id'])) {
            return null;
        }
        $inv = Invoice::find($data['invoice_id']);
        if (! $inv) {
            return 'That invoice no longer exists.';
        }
        if ((int) $inv->client_id !== (int) $data['client_id']) {
            return 'That invoice belongs to a different client.';
        }

        return null;
    }

    public function destroy(PdcCheque $cheque)
    {
        abort_if($cheque->status === 'cleared', 400, 'A cleared cheque stays on record — cancel instead.');
        $cheque->delete();

        return redirect()->route('cheques.index')->with('ok', 'Cheque moved to Trash.');
    }

    public function deposit(Request $r, PdcCheque $cheque)
    {
        abort_if($cheque->status !== 'held', 400, 'Only held cheques can be deposited.');
        $data = $r->validate(['deposited_on' => 'required|date']);
        $cheque->update(['status' => 'deposited', 'deposited_on' => $data['deposited_on']]);

        return back()->with('ok', 'Marked deposited — clear it when the bank confirms.');
    }

    /** Cleared: books a cheque payment (capped at the invoice balance). */
    public function clear(Request $r, PdcCheque $cheque)
    {
        $data = $r->validate(['cleared_on' => 'required|date']);
        $result = DB::transaction(function () use ($cheque, $data) {
            // Lock the cheque and its invoice so a double-click or two cashiers
            // cannot both clear it or book against a stale balance.
            $cheque = PdcCheque::whereKey($cheque->id)->lockForUpdate()->first();
            if (! $cheque || ! in_array($cheque->status, ['held', 'deposited'], true)) {
                return ['error' => 'Only held or deposited cheques can clear.'];
            }
            $amount = (float) $cheque->amount;
            if ($cheque->invoice_id) {
                $inv = Invoice::withTrashed()->whereKey($cheque->invoice_id)->lockForUpdate()->first();
                if (! $inv || $inv->trashed()) {
                    return ['error' => 'The linked invoice no longer exists — pick another invoice or clear as an advance.'];
                }
                if ($inv->status === 'cancelled') {
                    return ['error' => 'The linked invoice is cancelled — clear this cheque against an open invoice instead.'];
                }
                if ((int) $inv->client_id !== (int) $cheque->client_id) {
                    return ['error' => 'The linked invoice belongs to a different client.'];
                }
                $amount = min($amount, $inv->balance());
                if ($amount <= 0) {
                    return ['error' => 'The linked invoice is already fully paid.'];
                }
            }
            $payment = Payment::create([
                'number' => NextNumber::take(setting('payments.prefix', 'PAY-'), 'payments'),
                'public_token' => Str::random(32),
                'client_id' => $cheque->client_id, 'invoice_id' => $cheque->invoice_id,
                'amount' => $amount, 'method' => 'cheque', 'reference' => $cheque->cheque_no.($cheque->bank ? ' · '.$cheque->bank : ''),
                'paid_on' => $data['cleared_on'], 'notes' => 'Cleared from '.$cheque->number.'.',
            ]);
            $cheque->update(['status' => 'cleared', 'cleared_on' => $data['cleared_on'], 'payment_id' => $payment->id]);
            activity('cheque-cleared', $cheque, 'Cheque '.$cheque->cheque_no.' cleared '.money($amount));

            return ['payment' => $payment, 'amount' => $amount];
        });
        if (isset($result['error'])) {
            return back()->withErrors(['cheque' => $result['error']]);
        }

        return back()->with('ok', 'Cleared — payment '.$result['payment']->number.' of '.money($result['amount']).' booked.');
    }

    public function bounce(Request $r, PdcCheque $cheque)
    {
        abort_if(! in_array($cheque->status, ['held', 'deposited'], true), 400, 'Only held or deposited cheques can bounce.');
        $data = $r->validate(['notes' => 'nullable|string']);
        $cheque->update(['status' => 'bounced', 'notes' => trim(($cheque->notes ? $cheque->notes."\n" : '').'Bounced '.now()->toDateString().($data['notes'] ? ': '.$data['notes'] : '.'))]);
        activity('cheque-bounced', $cheque, 'Cheque '.$cheque->cheque_no.' bounced');

        return back()->with('warn', 'Marked bounced — follow up with '.($cheque->client->company ?: $cheque->client->name).'.');
    }

    public function cancel(PdcCheque $cheque)
    {
        abort_if($cheque->status === 'cleared', 400, 'A cleared cheque stays on record.');
        $cheque->update(['status' => 'cancelled']);

        return back()->with('ok', 'Cheque cancelled.');
    }

    protected function validated(Request $r): array
    {
        return $r->validate([
            'client_id' => 'required|exists:clients,id', 'invoice_id' => 'nullable|exists:invoices,id',
            'cheque_no' => 'required|string|max:40', 'bank' => 'nullable|string|max:120',
            'amount' => 'required|numeric|min:0.01', 'cheque_date' => 'required|date',
            'notes' => 'nullable|string',
        ]);
    }

    protected function nextNumber(): string
    {
        return NextNumber::take('CHQ-', 'pdc_cheques');
    }
}
