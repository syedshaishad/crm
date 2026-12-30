<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

/**
 * Credential login for native clients (Flutter app, desktop): the customer
 * points the app at their own server and signs in with the same email and
 * password they use on the web. A successful login mints a Sanctum token
 * the app keeps in the device keychain.
 */
class AuthApi extends BaseApi
{
    /** Public handshake: lets the app confirm the URL is a CRM server before login. */
    public function server()
    {
        $body = [
            'ok' => true,
            'product' => 'crm',
            'name' => config('app.name') ?: 'CRM',
            'version' => app_version(),
        ];
        // Public demo servers advertise their shared visitor login right in
        // the handshake, so the mobile login screen can offer it (the same
        // credentials are printed on the web login page and /demo landing).
        if (config('demo.enabled')) {
            $body['demo'] = [
                'email' => (string) config('demo.email'),
                'password' => (string) config('demo.password'),
            ];
        }

        return response()->json($body);
    }

    /** Exchange server credentials for a Sanctum token. */
    public function login(Request $r)
    {
        $data = $r->validate([
            'email' => 'required|email',
            'password' => 'required|string',
            'code' => 'nullable|string|max:32',
            'device_name' => 'nullable|string|max:60',
        ]);
        // Emails are case-insensitive: phone keyboards love to capitalize the
        // first letter, which used to fail the exact-match lookup.
        $user = User::whereRaw('lower(email) = ?', [mb_strtolower(trim($data['email']))])->first();
        if ($user && ! $user->is_active) {
            return response()->json(['message' => 'This account has been disabled.'], 403);
        }
        if (! $user || ! Hash::check($data['password'], $user->password)) {
            // Audit trail for failed sign-ins (never the password itself).
            \Illuminate\Support\Facades\Log::warning('API login failed', ['email' => $data['email'], 'ip' => $r->ip()]);

            return response()->json(['message' => 'Invalid credentials.'], 401);
        }
        // Two-factor: same rules as the web login (TOTP or a single-use
        // recovery code), but the app supplies the code in the same request.
        if ($user->twofa_enabled && $user->twofa_secret) {
            $code = trim((string) ($data['code'] ?? ''));
            if ($code === '') {
                return response()->json(['message' => 'Two-factor code required.', 'twofa' => true], 401);
            }
            $ok = totp_verify($user->twofa_secret, $code);
            if (! $ok) {
                $codes = json_decode($user->twofa_recovery_codes ?? '[]', true) ?: [];
                foreach ($codes as $i => $hash) {
                    if (Hash::check($code, $hash)) {
                        unset($codes[$i]);
                        $user->update(['twofa_recovery_codes' => json_encode(array_values($codes))]);
                        $ok = true;
                        break;
                    }
                }
            }
            if (! $ok) {
                return response()->json(['message' => 'Wrong two-factor code.', 'twofa' => true], 401);
            }
        }
        $token = $user->createToken($data['device_name'] ?? 'Mobile app', ['*']);

        return response()->json([
            'token' => $token->plainTextToken,
            'user' => $this->userPayload($user),
            'server' => ['name' => config('app.name') ?: 'CRM', 'version' => app_version()],
        ]);
    }

    /** Signed in: who am I, plus the module levels the app's navigation needs. */
    public function me(Request $r)
    {
        return response()->json(['user' => $this->userPayload($r->user())]);
    }

    /** Revoke only the token this device used (other devices stay signed in). */
    public function logout(Request $r)
    {
        $token = $r->user()->currentAccessToken();
        if ($token && method_exists($token, 'delete')) {
            $token->delete();
        }

        return response()->json(['message' => 'Signed out.']);
    }

    protected function userPayload(User $user): array
    {
        $can = [];
        foreach (['sales', 'billing', 'work', 'reports', 'documents'] as $module) {
            $can[$module] = ['view' => user_can($module, 'view', $user), 'full' => user_can($module, 'full', $user)];
        }

        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => $user->role,
            'designation' => $user->designation,
            'avatar_url' => $user->avatarUrl(),
            'can' => $can,
        ];
    }
}
