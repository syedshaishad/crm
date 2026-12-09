<?php

namespace Modules\Work\Http;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;

/**
 * Base controller for staff registers in the Work module.
 */
abstract class OwnerScopedController extends Controller
{
    /**
     * Staff see only their own rows; managers and admins see everyone and may
     * narrow to one person with ?user_id=.
     *
     * @return array{0: \App\Models\User, 1: bool} [current user, can see everyone]
     */
    protected function scopeToOwner($query, Request $r, string $column = 'user_id'): array
    {
        $me = auth()->user();
        $canAll = $me->isAdmin() || $me->isManager();
        if (! $canAll) {
            $query->where($column, $me->id);
        } elseif ($r->filled('user_id')) {
            $query->where($column, $r->user_id);
        }

        return [$me, $canAll];
    }
}
