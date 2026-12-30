<?php

/*
|--------------------------------------------------------------------------
| Demo server mode
|--------------------------------------------------------------------------
| When enabled (DEMO_MODE=true on a throwaway server only), visitors sign
| in with one shared demo account, sessions are short-lived (set
| SESSION_LIFETIME=60 in that server's .env), sensitive areas are blocked
| by DemoGuard, and `demo:reset` (hourly schedule) wipes all business data
| back to the seeded demo dataset. Never enable on a customer install:
| the reset command refuses to run while this is off, and stays off by
| default everywhere.
*/

return [
    'enabled' => (bool) env('DEMO_MODE', false),

    // The shared visitor account (admin role so Settings stays visible in
    // the demo; DemoGuard makes those pages read-only for this account).
    'email' => (string) env('DEMO_EMAIL', 'demo@demo.local'),
    'name' => (string) env('DEMO_NAME', 'Demo User'),
    'password' => (string) env('DEMO_PASSWORD', 'Demo1234!'),

    // Seed companions so the demo dataset looks like a real workspace.
    'admin_email' => (string) env('DEMO_ADMIN_EMAIL', 'demo-admin@demo.local'),
    'manager_email' => (string) env('DEMO_MANAGER_EMAIL', 'demo-manager@demo.local'),

    // Shared visitor login for the client portal (/portal/login); attached
    // to the first seeded client in DemoServerSeeder.
    'client_email' => (string) env('DEMO_CLIENT_EMAIL', 'client@demo.local'),
    'client_password' => (string) env('DEMO_CLIENT_PASSWORD', 'Demo1234!'),
];
