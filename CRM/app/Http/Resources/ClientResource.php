<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ClientResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'company' => $this->company,
            'email' => $this->email,
            'phone' => $this->phone,
            'address' => $this->address,
            'gstin' => $this->gstin,
            'state' => $this->state,
            'status' => $this->status,
            'notes' => $this->notes,
            'billed' => (float) ($this->billed ?? $this->invoices->sum('total') ?? 0),
            'collected' => (float) ($this->collected ?? $this->invoices->sum('paid_amount') ?? 0),
            // Detail views (mobile client screen) list the client's invoices;
            // list endpoints don't load the relation, so this stays absent there.
            'invoices' => $this->whenLoaded('invoices', fn () => $this->invoices->map(fn ($i) => [
                'id' => $i->id,
                'number' => $i->number,
                'client_id' => $i->client_id,
                'status' => $i->status,
                'total' => (float) $i->total,
                'paid_amount' => (float) $i->paid_amount,
                'balance' => round(max(0, (float) $i->total - (float) $i->paid_amount), 2),
                'issue_date' => $i->issue_date?->toDateString(),
                'due_date' => $i->due_date?->toDateString(),
            ])->values()),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
