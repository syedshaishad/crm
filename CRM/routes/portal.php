<?php

use App\Http\Controllers\PortalController;
use App\Models\ClientUser;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Route;

/*
| Client portal: separate session guard (`client`), separate table, zero
| access to workspace routes. Document view/sign/pay reuse the public
| token links — the portal lists and links, never duplicates them.
*/
Route::middleware('installed')->prefix('portal')->name('portal.')->group(function () {
    Route::get('/login', fn () => view('portal.login'))->middleware('guest:client')->name('login');
    Route::post('/login', function (Request $r) {
        $c = $r->validate(['email' => 'required|email', 'password' => 'required|string']);
        $user = ClientUser::where('email', $c['email'])->first();
        if ($user && (! $user->is_active || ! $user->client)) {
            return back()->withErrors(['email' => 'This portal access has been disabled.']);
        }
        if (! $user || ! Hash::check($c['password'], $user->password)) {
            return back()->withErrors(['email' => 'Invalid credentials.']);
        }
        Auth::guard('client')->login($user, $r->boolean('remember'));
        $r->session()->regenerate();

        // Explicit dashboard, never intended(): a stale staff intended URL
        // (e.g. "/") would bounce the client straight to the main login.
        return redirect()->route('portal.dashboard');
    })->middleware(['guest:client', 'throttle:10,1'])->name('login.post');

    Route::middleware(['auth:client', 'client.active', 'license', 'demo.guard'])->group(function () {
        Route::get('/', [PortalController::class, 'dashboard'])->name('dashboard');
        Route::get('/invoices', [PortalController::class, 'invoices'])->name('invoices');
        Route::get('/proposals', [PortalController::class, 'proposals'])->name('proposals');
        Route::get('/receipts', [PortalController::class, 'receipts'])->name('receipts');
        Route::get('/statement', [PortalController::class, 'statement'])->name('statement');
        Route::get('/work', [PortalController::class, 'work'])->name('work');
        Route::get('/documents', [PortalController::class, 'documents'])->name('documents');
        Route::get('/requests', [PortalController::class, 'requests'])->name('requests');
        Route::post('/requests', [PortalController::class, 'requestStore'])->name('requests.store');
        Route::post('/requests/{clientRequest}/reply', [PortalController::class, 'requestReply'])->name('requests.reply');
        Route::post('/work/{project}/feedback', [PortalController::class, 'feedback'])->name('work.feedback');
        Route::get('/password', [PortalController::class, 'passwordForm'])->name('password');
        Route::post('/password', [PortalController::class, 'passwordStore'])->name('password.store');
        Route::post('/logout', function (Request $r) {
            Auth::guard('client')->logout();
            $r->session()->invalidate();
            $r->session()->regenerateToken();

            return redirect()->route('portal.login');
        })->name('logout');
    });
});
