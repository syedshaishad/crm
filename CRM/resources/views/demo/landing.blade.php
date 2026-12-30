<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Live demo — CRM</title>
<style>
  :root { color-scheme: light dark; }
  * { box-sizing: border-box; }
  body { margin: 0; font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; background: #f5f6fa; color: #16161a; }
  @media (prefers-color-scheme: dark) { body { background: #101114; color: #f4f4f5; } .card { background: #1b1c20; border-color: #2e2f36; } .muted { color: #a1a1aa; } }
  .wrap { max-width: 560px; margin: 0 auto; padding: 48px 20px; }
  .mark { width: 56px; height: 56px; border-radius: 16px; background: linear-gradient(135deg, #3d5afe, #6d28d9); display: flex; align-items: center; justify-content: center; color: #fff; font-size: 26px; font-weight: 800; }
  h1 { font-size: 28px; margin: 20px 0 8px; letter-spacing: -0.02em; }
  p { line-height: 1.55; }
  .muted { color: #52525b; }
  .card { background: #fff; border: 1px solid #e4e4e7; border-radius: 16px; padding: 20px; margin-top: 24px; }
  .creds { font-family: ui-monospace, monospace; background: rgba(127,127,140,.12); border-radius: 10px; padding: 12px 14px; line-height: 1.7; word-break: break-all; }
  button { width: 100%; margin-top: 16px; padding: 14px; font-size: 16px; font-weight: 600; color: #fff; background: #3d5afe; border: 0; border-radius: 12px; cursor: pointer; }
  button:hover { background: #2f4bd8; }
  ul { line-height: 1.7; padding-left: 20px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="mark">C</div>
  <h1>Try the live CRM demo</h1>
  <p class="muted">A fully working copy of the app — clients, invoices, tasks, leads, proposals and payments — with sample data so you can click around freely.</p>

  <div class="card">
    <p style="margin-top:0"><strong>Shared demo login</strong> (also works in the mobile app):</p>
    <div class="creds">
      Server: {{ url('/') }}<br>
      Email: {{ config('demo.email', 'demo@demo.local') }}<br>
      Password: {{ config('demo.password', 'Demo1234!') }}
    </div>
    <p style="margin-top:14px"><strong>Client portal demo</strong> — see the customer side too:</p>
    <div class="creds">
      Portal: {{ url('/portal/login') }}<br>
      Email: {{ config('demo.client_email', 'client@demo.local') }}<br>
      Password: {{ config('demo.client_password', 'Demo1234!') }}
    </div>
    <form method="POST" action="{{ route('demo.login') }}">
      @csrf
      <button type="submit">Start the demo</button>
    </form>
    <ul class="muted">
      <li>Everything you create or change is wiped back to the sample data **every hour** — feel free to experiment.</li>
      <li>Other visitors share this same demo account, so you may see their changes too.</li>
      <li>Settings, licence and user management are locked for demo accounts.</li>
      <li>For the mobile app, use the same server address and credentials above.</li>
    </ul>
  </div>
</div>
</body>
</html>
