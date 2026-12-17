<?php

namespace Modules\Payments;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;

class Payment extends Model
{
    use SoftDeletes;

    protected $fillable = ['number', 'invoice_id', 'client_id', 'amount', 'method', 'reference', 'razorpay_payment_id', 'razorpay_order_id', 'paid_on', 'notes', 'public_token'];

    protected $casts = ['paid_on' => 'date'];

    /** Staff only see payments tied to invoices they own (managers/admins see all). */
    public function scopeVisibleTo($query, $user)
    {
        if ($user && method_exists($user, 'canManageInvoices') && $user->canManageInvoices()) {
            return $query;
        }
        $id = $user ? (int) $user->id : 0;

        return $query->where(function ($w) use ($id) {
            $w->whereNull('payments.invoice_id')
                ->orWhereHas('invoice', fn ($i) => $i->where(fn ($x) => $x->where('assigned_to', $id)->orWhere('created_by', $id)));
        });
    }

    public function isVisibleTo($user): bool
    {
        if (! $user) {
            return false;
        }
        if (method_exists($user, 'canManageInvoices') && $user->canManageInvoices()) {
            return true;
        }
        if (! $this->invoice_id) {
            return true;
        }

        return (bool) $this->invoice?->isVisibleTo($user);
    }

    public function invoice()
    {
        return $this->belongsTo(Invoice::class);
    }

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    protected static function booted(): void
    {
        static::creating(fn (Payment $p) => $p->public_token = $p->public_token ?: Str::random(32));
        // Store money at paisa precision; the UI accepts free-form numbers.
        static::saving(fn (Payment $p) => $p->amount = round((float) $p->amount, 2));
        static::saved(fn (Payment $p) => self::syncInvoice($p->invoice_id));
        // A reversed payment must not leave its claimed TDS behind — otherwise
        // recalc() keeps counting it and the invoice stays settled.
        static::deleting(fn (Payment $p) => DB::table('tds_entries')->where('payment_id', $p->id)->delete());
        static::created(function (Payment $p) {
            $p->loadMissing(['client', 'invoice']);
            \Modules\Core\Webhooks\Webhook::fire('payment.received', [
                'number' => $p->number, 'amount' => (float) $p->amount, 'method' => $p->method,
                'client' => $p->client->company ?? $p->client->name ?? null,
                'invoice' => $p->invoice->number ?? null,
            ]);
        });
        static::deleted(fn (Payment $p) => self::syncInvoice($p->invoice_id));
    }

    /** Recalculate invoice totals AND roll its status to match what is actually paid. */
    public static function syncInvoice($invoiceId): void
    {
        if (! $invoiceId || ! $inv = Invoice::find($invoiceId)) {
            return;
        }
        $inv->recalc();
        // Cancelled is terminal and manual — never touch it. Everything else
        // (draft/sent/partial/paid/overdue) follows the money so the status
        // always mirrors recorded payments. The nightly overdue job re-flags
        // past-due invoices with an outstanding balance.
        if ($inv->status === 'cancelled') {
            return;
        }
        $paid = (float) $inv->paid_amount + (float) ($inv->writeoff_amount ?? 0);
        $total = (float) $inv->total;
        $inv->status = $paid <= 0
            ? ($inv->status === 'draft' ? 'draft' : 'sent')
            : ($paid < $total ? 'partial' : 'paid');
        $inv->save();
    }
}
