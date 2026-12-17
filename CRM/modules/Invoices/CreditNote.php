<?php

namespace Modules\Invoices;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Modules\Clients\Client;

class CreditNote extends Model
{
    use SoftDeletes;

    protected $fillable = ['number', 'client_id', 'invoice_id', 'date', 'amount', 'applied_amount', 'status', 'reason', 'notes', 'created_by'];

    protected $casts = ['date' => 'date'];

    /** Staff see only credit notes they created; managers/admins see all. */
    public function scopeVisibleTo($query, $user)
    {
        if ($user && method_exists($user, 'canManageInvoices') && $user->canManageInvoices()) {
            return $query;
        }

        return $query->where('created_by', $user ? (int) $user->id : 0);
    }

    public function isVisibleTo($user): bool
    {
        if (! $user) {
            return false;
        }
        if (method_exists($user, 'canManageInvoices') && $user->canManageInvoices()) {
            return true;
        }

        return (int) $this->created_by === (int) $user->id;
    }

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    public function invoice()
    {
        return $this->belongsTo(Invoice::class);
    }

    public function remaining(): float
    {
        return max(0, round((float) $this->amount - (float) $this->applied_amount, 2));
    }
}
