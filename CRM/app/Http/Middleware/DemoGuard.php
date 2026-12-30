<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

/**
 * Demo-mode guard: while DEMO_MODE is on, the shared demo visitor account
 * can explore the whole workspace but cannot touch the areas that would
 * break the demo for everyone else — licence, updates, user management,
 * API/webhook administration, backups, account credentials and Trash purge.
 * Everything else (including hourly data resets) keeps the demo safe.
 */
class DemoGuard
{
    public function handle(Request $request, Closure $next)
    {
        if (! config('demo.enabled')) {
            return $next($request);
        }

        // Client portal demo account: same read-only treatment — requests
        // and replies are fine (they reset hourly), credential changes not.
        // (Checked first: portal requests carry no web-guard user.)
        $clientUser = auth('client')->user();
        if ($clientUser && ($clientUser->email ?? null) === config('demo.client_email')) {
            if ($request->route()?->getName() === 'portal.password.store') {
                abort(403, 'This area is read-only in the live demo.');
            }

            return $next($request);
        }

        $user = auth()->user();
        if (! $user || ($user->email ?? null) !== config('demo.email')) {
            return $next($request);
        }

        $path = $request->path();
        $blockedPrefixes = [
            'settings/license',
            'settings/updates',
            'settings/users',
            'settings/api',
            'settings/webhooks',
            'settings/backups',
            'settings/account/2fa',
            'import-export',
        ];
        // Settings stay visible in the demo (the visitor account is an
        // admin), but nothing there can be changed or downloaded.
        $isRead = in_array($request->method(), ['GET', 'HEAD'], true);
        foreach ($blockedPrefixes as $prefix) {
            if (str_starts_with($path, $prefix) && (! $isRead || str_contains($path, 'download'))) {
                abort(403, 'This area is read-only in the live demo.');
            }
        }
        // Profile/password changes would lock every visitor out.
        if ($path === 'settings/account' && $request->method() !== 'GET') {
            abort(403, 'This area is disabled in the live demo.');
        }
        // Permanent purge from Trash would delete beyond the hourly reset's
        // reach in the same request cycle; deletes to Trash stay allowed.
        if ($request->route()?->getName() === 'trash.destroy') {
            abort(403, 'This area is disabled in the live demo.');
        }

        return $next($request);
    }
}
