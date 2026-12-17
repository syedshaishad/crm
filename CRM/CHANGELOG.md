# Changelog

> Version numbering was reset to **1.0.0** on 2026-10-19. The entries below are
> kept for history; the current codebase is the 1.0.0 baseline. Demo seeders
> and demo records are not part of the release.

## Unreleased

- Mobile API login: native clients can now sign in with the customer's own
  server credentials (`POST /api/v1/login` mints a Sanctum token, with the
  same disabled-account and two-factor rules as the web login), plus
  `GET /api/v1/server` handshake, `GET /api/v1/me` and `POST /api/v1/logout`
  (revokes only that device's token). Covered by 5 feature tests.

- Third audit pass (bugs, authorization and performance) with regression tests:
  - **Authorization/ownership**: payments, credit notes and recurring invoice
    profiles are scoped to the staff member who owns them (managers/admins
    still see all); webhook and API-token pages are admin-only; activity log
    and import/export exports follow module permissions; documents, expenses,
    proposals and task files served through `files/{path}` now require the
    owning module's permission for logged-in staff; exit, challan, report
    schedule and project time-billing routes check the right module.
  - **Server-side request forgery**: webhook URLs are validated (scheme, DNS,
    private/loopback/link-local ranges) before save, ping or delivery, and the
    ping response no longer reflects the remote body.
  - **Money integrity**: invoice store/update and payment record/split/delete
    run in transactions with row locks; a payment can't target another
    client's invoice or a settled/cancelled one; split allocations can't exceed
    the invoice balance; deleting a payment or an invoice cleans up its TDS
    rows (and stock entries); cheque clearing validates the linked invoice,
    trashes and caps the amount; expense TDS is validated and only kept on
    approval; credit-note application locks note + invoice and checks the
    client; proposal conversion re-fetches under a lock and refuses
    already-converted proposals; time billing claims unbilled task time atomically
    and prices exact minutes.
  - **Recurring tasks**: respawn logic is centralized on the model and now also
    fires from bulk updates, handover, public accept and the API, with
    month-end dates clamping instead of overflowing.
  - **Proposal validity** is inclusive on the last day everywhere (list, sign,
    follow-up).
  - **Performance**: grouped aggregates replace per-row queries on the team
    page, renewals sync, staff loans, document explorer, notification bell and
    the settings outbox; the product picker escapes catalog JSON; a fourth
    index migration covers line-item FKs, TDS/stock/expiry, HR registers,
    cheques, routes and log tables; credit notes are now soft-deletable and
    restorable from Trash.
  - 7 new feature tests (65 total / 263 assertions).

- Quality pass over the whole app (two audit rounds, every finding fixed and verified):
  - Trash lists and restores AMC contracts, delivery challans and purchase orders,
    including their line items.
  - Invoice totals and paid amounts are rounded to paisa and payments are stored
    at 2dp, with new tests for the GST calculator and the payment lifecycle.
  - Private uploads (documents, expense receipts, signatures, proposal covers,
    task attachments) moved off the world-readable public disk onto a guarded
    `files/{path}` route; `php artisan files:privatize` migrates existing files.
  - A new index migration covers project, task, lead, AMC, challan, document and
    client-request columns that SQLite installations never indexed.
  - Query work: project detail 73 → 16 queries; the invoice register stats, the
    six-month report trend, leaves, salary and payroll pages lost their N+1s;
    expense and challan status headers now run one grouped query each.
  - The stale-lead filter runs in SQL, the default saved view is applied to an
    unfiltered list, and global search checks module and permission before
    querying each group.
  - `db_live()` detects soft-deletable tables from the schema; logs rotate daily
    (14 days kept); only the local reverse proxy is trusted for forwarded headers.
  - Shared helpers replaced four copies of the line-item sync loop, four
    month-range parsers and the Work registers' owner-scoping.
  - JWT/PKI dependencies updated to their patched releases; `composer audit` is clean.

- HR section completion (nothing further scoped out):
  - **People directory + per-employee profile** (`/hr/people`, `/hr/people/{user}`):
    staff search/filters, role/department/status, contact, joining, this-month
    attendance, leave balances, recent leave, skills & certifications, training;
    managers (or the person) additionally see pay structure, advance owed,
    active loans, payslip count, assigned assets, latest appraisal and exit
    record. Compensation stays manager-only; everyone with HR access sees a
    basic directory. HR overview and People added to the sidebar.
  - **Employee self-service payslips** (`/my/payslips`, `/my/payslip/{id}`):
    own slips from finalized payroll runs only, no billing permission needed;
    payslip statement extracted to a shared partial. Linked from My account and
    the HR hub; the HR profile links through too.
  - **Payroll correctness**: half days count as half a paid day; unpaid leave
    is clipped to the month, counts only working days (no weekends/holidays),
    can't double-deduct across a month boundary; absences on weekends don't
    count; holidays reduce working days everywhere (payroll + leave).
  - **Leave integrity**: no overlapping requests; a range with no working days
    is refused; yearly quota can't be exceeded; approval stamps only working
    days (skipping holidays); a manager can reject approved leave and the
    auto-stamped attendance is cleared; rejecting no longer leaves paid
    attendance behind.
  - **Authorization tightened**: bonus proposal/approval, pay-structure
    create/edit/delete, payroll run/finalize/discard + view, salary structure
    list, staff-loan create/delete/list, holiday create/delete, and exit
    open/complete/withdraw are manager/admin only; bonuses can't be approved by
    the person receiving them; matching nav links hidden for staff. Payroll,
    structures, advances, loans, exits remain module-permission gated.
  - **Roster navigation**: shifts can page two weeks back/forward (`?week=`).
  - 11 new feature tests (58 total / 237 assertions).

- Licensing and update trust hardening (the "realistic verdict" pass):
  - certificate signing keys are **pinned in code** (`config/trust_root.php`,
    no `env()`), and `storage/app/.license_keyring.json` is only a cache of
    pinned bytes. Writing your own public key there and self-signing a
    certificate no longer grants access; key rotation ships with an app release;
  - certificates are now checked against the **runtime** domain and installation
    id (`dom` / `inst` claims the server already signs), plus a pinned issuer.
    Copying an activated install's `storage/app` files to another server or
    domain fails; live re-validation is required instead. CLI/cron binds to
    `APP_URL`, so that must match the licensed domain;
  - offline validity is the earliest of every expiry claim, the server's grace
    and a hard 7-day cap. `LICENSE_REVALIDATE_MINUTES` is clamped to 5..240, so
    `.env` can no longer turn a short offline window into permanent offline use;
  - module and user-limit claims are honoured instead of hardcoded to `*`;
    the licence middleware is deny-by-default — an unnamed route no longer
    skips the gate (the PATCH proposals alias was one);
  - update packages now carry a signed `manifest.json` (per-file SHA-256) and
    `signature.json` (Ed25519 over the exact manifest bytes). Verification
    happens before backup or file writes, requires an exact file-set match,
    and rejects unsigned, tampered or unpinned packages. Package `update.php`
    is never included or evaluated — metadata is parsed as inert text (this
    removes an admin-upload → arbitrary-PHP path);
  - the private signing key lives in gitignored
    `deploy/keys/update-signing.key` and is excluded from every release zip.
    Builds must be signed; `--licensee="Customer / Order"` embeds a per-order
    watermark shown in `Settings → License`. `UPDATE_RELEASE_KEY` is deprecated
    and legacy HMAC packages require an explicit second opt-in;
  - TLS verification for the licence and download channels is mandatory — no
    `LICENSE_VERIFY_SSL` env switch. Per-order API credentials are documented
    as the required reseller process;
  - added an optional **encoded build** for buyers who need the gate boundary
    to ship as bytecode: `deploy/encoded-files.php` lists the 11 files that
    decide or wire up the licence verdict, and `build-package.php --variant=encoded`
    swaps encoder output into a separate, equally signed release under
    `releases/<version>/encoded/`. It refuses missing/unchanged encoder output,
    checks the encoded bytes in both zips, and leaves the readable build
    untouched; setup and loader requirements are in `deploy/ENCODED-BUILD.md`;
  - added ten more PHPUnit tests (28 total / 111 assertions) covering forged
    keyrings, domain/installation binding, the grace cap, module claims, the
    unnamed-route gate, signed/unsigned/tampered/smuggled packages, unpinned
    signers and the no-PHP-execution guarantee;
  - outbound HTTPS (licence API and package download) now points cURL at the
    Mozilla CA store bundled by `composer/ca-bundle`. A host without a system
    trust store — most shared hosting and stock Windows PHP — no longer fails
    activation with "cURL error 60: unable to get local issuer certificate";
    host `curl.cainfo`/`SSL_CERT_FILE` settings still win, and a genuine
    certificate failure now reports what to fix instead of echoing curl.
    Verification is still mandatory and cannot be switched off. Six more tests
    (34 total / 130 assertions).

- Security: the invoice catalog picker, Ctrl+K spotlight results and the lead
  board's in-place card refresh now build DOM nodes (textContent and element
  properties) instead of concatenating HTML strings, and spotlight links are
  restricted to same-origin URLs. Server data can no longer become markup there
  (closes the five CodeQL alerts on `public/assets/js/app.js`).

- Licensing rotation: the licence server's December signing key is pinned in
  `config/trust_root.php` alongside the older keys still inside their offline
  window, and status readers no longer assume the `active` key always exists
  (`license:check` reports a refusal instead of crashing).

- Dependency security refresh (no application changes required):
  - `laravel/framework` 12.69.2 → 12.74.0, `symfony/http-foundation`
    7.4.18 → 7.4.25, `league/commonmark` 2.10.1 → 2.10.10 and
    `web-token/jwt-library` 4.2.3 → 4.3.0 (the last one behind VAPID Web Push);
  - `composer audit` reports no advisories (previously 30 across 8 packages),
    and GitHub's Dependabot alerts for the default branch are cleared;
  - full suite still green — 34 tests / 130 assertions.

- Build and release hygiene:
  - CI runs the full PHPUnit suite on PHP 8.2, 8.3 and 8.4, plus a MySQL 8 job
    that migrates from scratch and rolls back, on every push and pull request
    (`.github/workflows/tests.yml`). `laravel/pint` is pinned to 1.30.4 so the
    lock file still installs on PHP 8.2 — newer Pint releases require PHP 8.3;
  - `composer install` no longer runs `artisan key:generate --force`, so
    installing dependencies can never rewrite a live `APP_KEY`. The installer
    still generates the key on first run. Commits to `master` are signed with
    an SSH key and the branch ruleset requires verified signatures;
  - release packages now ship runtime dependencies only: the builder asks
    Composer for `--no-dev` output, so Pint, PHPUnit, Faker, Mockery and their
    autoload entries are no longer distributed. The fresh-install zip drops
    from 18.5 MB to about 9.3 MB, and package discovery matches the shipped
    vendor (no missing Tinker provider).

- AiSensy WhatsApp integration:
  - the existing Meta Cloud API sender is now a dispatcher with two providers.
    `Settings → Integrations` has an **Active provider** switch; only the
    selected provider's credential fields are shown, and changing the switch
    swaps the panel instantly. Invoice nudges, nightly auto-reminders,
    scheduled report messages and the test send all follow the saved provider
    without changing their call sites;
  - AiSensy uses its API-campaign endpoint
    (`https://backend.aisensy.com/campaign/t1/api/v2`) with a campaign per
    message type (reminder, report, test). The API key is encrypted at rest
    with the app key and only ever rendered masked; there is an explicit
    "remove saved key" control. Campaign names, source label and the Meta
    report template are configurable in the same card;
  - every attempt — Meta or AiSensy — is journaled in `whatsapp_logs`, now
    with a `provider` column; the reminders audit page shows which provider
    delivered each nudge and the exact campaign/template plus any error;
  - the nightly reminder and scheduled-report commands now go through the
    shared dispatcher instead of hand-rolling Meta HTTP calls, so AiSensy gets
    the same throttles and logs;
  - fixed a pre-existing bug found while testing: `last_whatsapp_at` was not
    mass-assignable, so the one-a-day manual throttle never recorded a send.
    It is now fillable and the throttle works;
  - added ten PHPUnit tests with `Http::fake()` covering the AiSensy payload,
    success/failure journaling, invoice routing and the daily timestamp, the
    Meta fallback path, encrypted key storage and the clear-key flow.

- Database + web-server verification (MariaDB 11.4.9 / Apache 2.4.71):
  - installed a portable MariaDB server and ran the complete migration chain
    against an empty database; both index migrations apply cleanly and the
    intended indexes are all present on a fresh install;
  - checked the MySQL `DATE_FORMAT` branch against PHP-computed ground truth
    for monthly revenue and spend, daily collections, a timestamp column
    (proposals), tasks completed per day, MTD and overdue balances — 0
    mismatches;
  - seeded realistic volume (6k invoices, 14k payments, 5k expenses, 3k tasks)
    and measured: dashboard is 41 queries / ~77 ms, with EXPLAIN showing a
    range, index or ref access for every hot filter and no full scans. The
    first pass's single-column `status` index actually made `GROUP BY status`
    slower (5.0 → 9.2 ms); a second guarded migration adds composite/covering
    indexes and drops the redundant singles, bringing that query to ~2.1 ms
    and the whole dashboard from 117 ms to 77 ms;
  - replaced the remaining per-month loops (deal chart, money page) with
    grouped queries and the non-sargable `whereYear`/`whereMonth` calendar
    filters with date ranges. All eight affected pages render byte-identically
    before and after;
  - installed a portable Apache + PHP-FastCGI and ran the full 131-route suite
    through it with the same clean result. This exposed two real defects in the
    compression rules: Apache reports `.js` as `text/javascript`, so the JS
    bundle was being shipped uncompressed and uncached, and `mod_deflate`
    rewrites ETags to `…-gzip`, which a browser can never match, so every
    revalidation returned a full 200. Both are fixed (`text/javascript` added
    to deflate/expires, `FileETag None` so `Last-Modified` drives real 304s).
    Decoded bytes now match the files on disk and cold page weight dropped from
    ~516 KB to ~188 KB per page;
  - these compression/caching rules are Apache `.htaccess`; nginx hosts need
    the equivalent `gzip_types` / `expires` directives for the MIME types
    listed in `public/.htaccess`.

- Performance pass:
  - dashboard aggregates are now grouped queries instead of per-month and
    per-day queries (41 queries instead of 103, with the same data); the
    selected-month average, MTD, deal chart and money page reuse the same
    monthly series;
  - added indexes for the columns used by dashboard and register filters
    (status, due date, paid date, client, stage, etc.) via a guarded migration;
  - the app now ships one variable font (`Onest`) instead of five Inter
    weights plus two Plus Jakarta faces — about 50% fewer bytes per page —
    with a font preload in every layout;
  - `public/.htaccess` enables gzip and long-lived caching for CSS, JS and
    fonts; `composer optimize` caches config, routes, events and views for
    production installs.

- Follow-up on the UI debt:
  - removed the three stacked override layers (old button system, primitive
    unification, tag normalisation) and the legacy badge/chip/tag skins beneath
    them. A single canonical controls/tags block at the end of `app.css` now
    owns the design without `!important` (209 → 118 `!important` declarations
    overall, mostly print and older theme rules);
  - tag dots are now real `::before` pseudo-elements driven by tone variables,
    so no `:has()` support is needed;
  - wide data tables are labelled automatically from their headers and render
    as stacked cards at ≤640px. Module tables with their own mobile layouts
    (registers, leads, money, documents) are skipped;
  - added a PHPUnit suite (`phpunit.xml`, `tests/Unit`, `tests/Feature`) with
    8 tests / 48 assertions covering status helpers and rendered pages, plus
    `mockery/mockery` as a dev dependency for Laravel's database test traits.

- Testing/code-review fixes: the "Back" links on nine detail pages were being
  rendered as literal `route(...)` text because the component prop was passed
  as a plain attribute; they are now bound with `:back`. The overdue chip's
  red tint was restored after the neutral tag base started overriding it.

- A rendered-style audit of every tag in the app found older classes that the
  previous normalisation missed: `.ix-state`, `.cl-status`, `.task-tag`,
  `.ld-stage`, `.kb-kind`, `.ql-sev`, `.ql-state`, `.api-method` and `.delta`
  still had their own padding, font and tint. They now all use the same pill,
  dot, title case and tone mix as `.inv-status` and `.badge`. Task status/
  priority and lead stage cells were moved to `status_tag()` so they cannot
  drift again. Filter chips remain interactive but share the tag typography.

- The primitives themselves are now unified, not just the page shells. A
  final token layer gives every button family (`.btn`, `.icon-btn`, `.ix-act`,
  `.cl-act`, pagination, tabs, pills and the upload label) the same box,
  radius, type scale and hover treatment; every tag (`.badge`, `.chip`,
  `.ix-tag`, `.ix-state`, `.cl-status`, `.inv-status`) the same pill, dot and
  title-case label; every inline link in app content the same accent colour
  and hover underline; and every active/highlighted state (filter chips,
  tabs, segmented controls, selected radio pills, pagination, table rows)
  the same primary treatment. The old cream/glass/uppercase skins can no
  longer leak back in.

- A second, deeper pass covered the rest of the app rather than only the
  sidebar: 131 unique routes (forms, detail pages, ledger/stock/compare,
  activity, notifications, search, trash, HR overview, all settings and
  reports) were rendered at desktop and phone widths in both themes.
  - Every create/edit form now has the shared header with a real `h1`, a
    "Back" action and a single "Details" section heading; the hidden duplicate
    `h1`s and repeated page titles inside cards are gone.
  - Detail pages (contracts, challans, cheques, ledger, compliance, stock,
    proposal comparison, purchase orders, routes) use the same header and
    status pills.
  - Activity, notifications, search, trash, HR overview and recurring lists
    use the shared shell; duplicate card titles no longer repeat the `h1`.
  - The Work dashboard lost its hard-coded dark panel and uppercase task
    badges, and Tasks got a proper page header with a single set of actions.
  - One-argument `d()` calls across all templates now use the short `j M Y`
    format, so raw `2026-09-24` dates no longer appear in any page body.
  - Result: 262 renders, one `h1` per page (except two JSON/route artefacts
    in the audit list), no duplicate IDs, no page overflow and no console
    errors.

- The whole sidebar was audited (60 destinations) and brought onto one design
  language using shadcn's principles — semantic tokens, one header component,
  one metric shape, one register card and one status pill — without adding a
  React/Tailwind stack to this Blade app:
  - a shared `<x-page-header>` component gives every screen the same icon tile,
    `h1`, crumb and action area; the Reports, HR, Compliance, Documents, Import,
    Projects and Proposals screens had no visible page heading at all;
  - `.grid.stats` now uses the compact metric strip from the newer registers
    and the old iOS accent bars are gone; `.card.ix-card` and its tables share
    the same padding, uppercase column labels, row hover and spacing as the
    registers, and legacy badges inside those cards render as the same pill;
  - every date in those screens is displayed as `j M Y`, raw `2026-09-24` dates
    are gone, and `--bad` / iOS hex values in charts and loss figures were
    replaced with the semantic `--dc-*` tokens;
  - the reports pages now have titles, summaries and card sections instead of
    a bare filter card; the Workload, Skills, Attendance, Leave, Shift,
    Holiday, Overtime, Reimbursement, Appraisal, Exit, Advance, Payroll,
    Structure, Loan and Bonus registers all follow the same shell;
  - "Reminder log", "Statutory compliance" and the other sidebar labels now
    match the headings of the pages they open. All 60 destinations render at
    desktop and phone widths in both themes with one `h1`, no duplicate ids,
    no page-level overflow and no console errors.

7 migrations, `?v=168` CSS / `?v=12` dashboard CSS / `?v=86` JS.

- The **Money** overview was rebuilt on the same design tokens:
  - a real page header with the collected / outstanding / overdue summary and
    the two create actions, so the page no longer renders two different titles;
  - the cashflow and target cards sit side by side on desktop and share a
    height; money in is green and money out amber in both themes, the chart
    keeps a baseline and 25% gridlines, and month labels no longer overlap;
  - the target card shows three actual and three forecast months (it used to
    draw three identical forecast bars) with projected-per-month and open
    pipeline totals underneath;
  - the money-position card lists each invoice status once, in a fixed order,
    with percentage and amount beside the label instead of ~800px away, and
    the duplicate progress bar under the donut is gone;
  - invoice tables use short dates (`6 Jun 2026`), keep numbers on one line,
    and drop the five duplicate "… Menu" buttons and their repeated links.
  - phones: tables stay on one line down to 340px, then read as two-line rows
    (number, amount, status) instead of clipping; the four totals sit one per
    row on the smallest screens; the chart scrolls inside its card only.
- Invoice status tags now have one palette and one label set everywhere.
  `invoice_status_label()`, `invoice_status_color()` and `invoice_status_tag()`
  in `app/helpers.php` drive the register, filter chips, invoice detail and
  edit form, client and project invoices, the dashboard, reports, the portal
  and the Money donut. Previously "sent" was amber in the filter chip but
  blue in the table, and appeared as "Sent", "Unpaid" or lowercase "sent"
  depending on the screen; draft and cancelled had their own mismatched
  greys. All tags are now the same pill with the same dot and wording, with
  a darker ink token for label text so light-theme contrast holds.
- Every other accounting status now uses that same pill. `status_tag()` plus
  tone aliases (`st-grey`, `st-blue`, `st-amber`, `st-green`, `st-red`,
  `st-neutral`) replaced the older uppercase badges on cheque, credit-note,
  expense and purchase-order details, and the dot-only text in their
  registers, recurring schedules, reminders, petty-cash close and the invoice
  reminder log. List and detail screens now agree: cheque held/deposited/
  cleared/bounced/cancelled, credit open/applied, expense pending/approved/
  rejected, order draft/sent/received/cancelled, schedule active/paused and
  reminder sent/failed. Category and method labels (expense category, payment
  method, billing frequency, GST "estimated") moved to the compact `ix-tag`
  instead of borrowing a status colour.
- Accounting screens passed the same UI audit: all 29 pages in the group were
  checked at desktop, tablet and phone widths in both themes. Added the missing
  page `h1` on detail and form screens (receipts, credit notes, expenses,
  recurring schedules and the create/edit forms), changed top-level card
  headings from `h3` to `h2` so the outline no longer skips a level, and made
  every displayed date use `j M Y`. The sidebar now calls the reminders page
  "Reminder log", matching its heading.
- `.sr-only` was used by six templates but never defined, so those hidden page
  headings rendered as visible 47px titles duplicating the page name. The
  utility is now a real rule in `app.css`.
- Badges are labels, not tap targets, so the phone rule that forced every badge
  to 34px tall now applies only to interactive chips.

- Full UI hygiene pass using the shadcn audit rubric (semantic tokens, one
  spacing/alignment scale, accessible names and structure, no dead or
  unnecessary UI), checked on the live install at desktop, tablet and phone
  widths in both themes:
  - removed the duplicated dashboard footer, the repeated "overdue work" hint
    and duplicate Settings actions; added the missing Documents page heading;
  - fixed heading levels on cash flow, money, work, tasks, form pages and the
    invoice detail, and normalised all settings card headings to `h2`;
  - `aria-current` on all active filter chips, explicit button types on
    JS-only controls, matching accessible names on card menus, dialog
    descriptions, and mobile touch targets for every chip class;
  - raw status colours replaced with design tokens, a single on-dark text
    token, removed duplicate avatar rules, one focus-visible ring on the
    accent token, visible focus for hidden file inputs and the search palette;
  - form cards now use a `.form-card` class instead of an inline-style
    selector hack; dropdown and sidebar sizing no longer overflow short
    viewports; the mobile drawer footer sits fully inside the panel.

- New **Cash flow & collections** page (`/cashflow`, linked from the dashboard
  cashflow card and the sidebar). It shows a forward 13-week money-in/money-out
  chart built from open invoice due dates and active recurring expenses, a
  running cash position, receivables ageing buckets, and a ranked "who to
  chase" list with one-click reminder buttons that reuse the existing reminder
  endpoint.
- Lists can now save their filters as **named views**. A chip bar appears above
  every AJAX-filtered list; views are per user and per route, can be set as the
  default, and are removed with the × on the chip. The global search palette
  also understands actions — typing "new inv" or "cash" offers direct jumps to
  create screens and the cash-flow page, gated by the same module and
  permission checks as search results.
- New **Renewals** pipeline under Sales. It collects renewal dates from AMC
  contracts, expiry documents and recurring billing into one board with value
  by month, ageing and won/lost tracking. Staff can draft a renewal proposal
  in one click; `renewals:sync` runs nightly and auto-drafts proposals for
  renewals inside 45 days. Drafts are idempotent — repeat runs reuse the
  existing proposal.
- Client portal upgrades:
  - the statement now leads with a **Pay outstanding** action that opens the
    oldest open invoice with its secure pay widget;
  - a shared **Requests** board lets clients open a request and reply in one
    thread, with a staff-side inbox to answer and change status;
  - **Documents** are listed in the portal with download and signature status.
    Staff can request a signature from the document explorer; the client gets
    a token-guarded signing page with a drawn signature, stored against the
    document and shown in both the portal and the explorer.
- Follow-up UI audit over every new screen (main app, portal and public signing
  page) at desktop, tablet and phone widths. Fixed the dark KPI label contrast
  on the cash-flow page, an 87px overflow from the long SMS text on an invoice,
  the portal top-bar wrapping at tablet width, the password form's unlabelled
  fields, and a heading skip on the portal dashboard. Document signing now
  refuses to mark a document signed if the signature image could not be saved.
- Full code review pass with fixes across the new features and the core money
  paths:
  - Razorpay webhooks now require a configured signing secret and always verify
    the signature; empty payment notes fall back to the order's notes. The
    amount recorded on public checkout comes from the server-created order,
    never the browser callback, and gateway payment IDs are unique with a
    deduplicating migration so duplicate deliveries cannot double-credit.
  - Client statements, ledger exports, credit warnings and outstanding totals
    now subtract write-offs, matching invoice balances.
  - Invoice/payment public tokens are minted on creation, so API, recurring,
    webhook and proposal-conversion records all get working pay/receipt links.
  - Number allocation is reserved under the cache lock, and API/recurring
    creators use it instead of hand-rolled `max(id)+1`, preventing duplicate
    invoice/proposal numbers.
  - Renewals no longer overwrite manual edits on nightly sync; draft proposal
    creation is locked against double-clicks and cron races, staff edits are
    preserved, and cron drafts are assigned to an admin so normal staff can
    see them. The "All" filter works.
  - Saved views survive AJAX list refreshes, restore the complete filter set,
    handle empty filters and show errors instead of failing silently; their
    focus rings and tap targets were enlarged.
  - The portal can download its own documents, its request threads stay open
    after a staff reply, and the signing page supports keyboard/typed
    signatures and rotation. Manual invoice edits cannot emit false
    `invoice.paid` webhooks, bulk email posts stock movements, and branding
    colours are validated before entering CSS.

- The installer can now set up a **SQLite** database as well as MySQL/MariaDB.
  Step 2 offers the two side by side: SQLite creates `database/database.sqlite`
  (or a path you choose) after checking the directory is writable, migrates it,
  and only writes `.env` once the migration succeeded, so a failed attempt can
  be retried cleanly. MySQL keeps its existing flow and now switches the live
  connection as well as writing `.env`. Both options are disabled when PHP
  lacks their PDO driver, and the install guide documents the choice.
- The settings sub-tab strip on phones now fades whichever edge has more tabs
  behind it, so the swipeable row reads as swipeable at either end.

- Interface audit pass, checked on every route at 1440, 1024 and 390 px:
  status text on tinted chips now clears 4.5:1 (the amber "Partial",
  "Pending" and "low stock" labels were 1.66:1); muted and faint greys were
  darkened in both themes; the legacy cream panel colours now use the theme
  tokens; 9–9.5px micro labels were raised to 10.5px; icon-only row actions,
  check circles, kanban arrows and link buttons meet the 32px target; every
  search and filter control has an accessible name; page-level card titles are
  `h2`, so the heading outline no longer skips a level; the sidebar scrollbar
  appears on hover only. On phones, client row actions wrap instead of pushing
  the page sideways. The dashboard KPI cards share one five-column grid, the
  hero and big money values scale and wrap instead of clipping, "Deals closed
  by month" is a real six-column chart with month labels, and the weekly
  summary no longer crowds the bars. Form fields whose visible label was
  paired only by position now get an accessible name at runtime, so screen
  readers announce every input on the create and edit screens.
- Phones can reach workspace settings again. The desktop icon rail and the
  account menu (which held the only Settings links) are both hidden below
  1000px, so the navigation drawer now ends with a pinned footer holding
  Notifications, Settings and My account. It stays visible at the foot of the
  drawer instead of hiding below the long section list.
- Deleting a record from its own page no longer lands on a 404. Contracts,
  challans, delivery routes, cheques, expenses, expiry documents, purchase
  orders and payments all redirected "back" after the delete, which pointed at
  the record that had just gone; the AJAX handler then reported "Could not
  delete" even though the row was already in the trash. They now return to
  their list, matching invoices, proposals and payroll.
- Updates can now come from the license server. Settings → Updates has an
  **Automatic updates** card that asks Licensify what this install may run
  (`POST /updates/check`) and shows the release notes, type, publish date and
  changelog link. The install button is hidden when the server says the release
  needs a newer PHP or Laravel, sits outside the licensed major series
  (`new_license_required`), or has no package yet — with the reason spelled out.
  Download & install fetches the short-lived URL from `POST /downloads/request`,
  refuses a non-HTTPS URL, verifies the returned SHA-256 before the file is
  accepted, then hands it to the existing backup → extract → migrate path.
  The verdict is cached so the page does not call the server on every load.
  Manual upload is unchanged and remains the fallback. RESELLER-GUIDE section 8
  and README-INSTALL section 5 document the flow.
- The package-size readiness check only blocks a package that came through the
  browser: a release downloaded from the license server, or dropped into
  `storage/app/updates/` over SFTP, is no longer refused because
  `upload_max_filesize` is smaller than the zip. A relative
  `UPDATE_PACKAGE_DIR` is now anchored to the app root, so it means the same
  path under PHP-FPM as under `artisan serve`.
- A backup now leaves one file, not two. The raw database dump is deleted once
  it is inside the backup zip; updates used to leave a `<stamp>/` folder holding
  an uncompressed database copy beside every archive (and deleting a backup left
  that folder behind). Deleting or pruning a backup now also clears a work
  folder left by an older release.
- A checksum mismatch names the two hashes by their first 12 characters and
  writes the full digests to the application log, so the toast stays on screen;
  toasts also wrap long unbroken tokens instead of running off the edge.
- The confirm dialog focuses its action button when it opens, returns focus to
  the button that opened it, and clears its pending action when dismissed with
  Escape or Cancel. It is a DOM dialog (`#confirm-modal` / `#confirm-ok`), not
  `window.confirm()`, so scripts and screen readers can drive it.

- Phone pass (≤640px): money values no longer clip inside the invoice, payment,
  client and lead metric cards (2-up with a 14px money size, 1-up below 400px);
  dashboard KPI cards sit in an equal two-up grid with a compact `INR 53.1k`
  chase amount; filter bars and inline filter forms stack full width so select
  labels stop truncating; settings tabs become one swipeable row; list chips and
  row actions meet touch-target sizes; long detail values (emails, addresses)
  wrap instead of overflowing; the payroll month form and the quick-add row no
  longer overflow or float over their fields; the branding live-preview table
  reflows without clipping. Every real field is 16px on phones so iOS does not
  zoom on focus.
- Settings → hub: the directory rows now show their icons. The markup was
  escaped, so every tile rendered blank on desktop and phones; it is emitted as
  raw SVG now. Summary cards on Reports, P&L, HR, Projects, attendance, leave
  and salary are compacted on phones (20px values, tighter padding) so a
  three-up summary no longer fills the screen, the Reports range filter goes
  full width instead of leaving a lone Apply button, and knowledge-base rows
  put the kind chip above the title so articles read at full width.
- P&L "Costs by category" no longer needs sideways scrolling on phones: rows
  switch to the two-line register pattern (category and amount on top, entry
  count and share bar underneath), while the table layout stays as-is from
  481px up.
- Updates: the time limit is lifted before extraction, signature checking and
  the backup — previously only before the file copy, so a large package could
  die mid-extract on a 30s host with no message. The pre-update backup now
  really is the "database and file" backup the UI promises: `apply()` wrote only
  a database copy, and `UPDATE_BACKUP_BEFORE_UPDATE` was never read. It now
  writes `crm-backup-<stamp>.zip` (database + uploads), aborts if that fails,
  and prunes to the newest three. Uploading a package larger than the server's
  `post_max_size` now says so instead of "the package field is required".
- Packaging: `deploy/build-package.php` builds all three zips (version from
  `config/version.php`), verifies contents and cache-busters, and can sign the
  update zip with `--sign-key`. RESELLER-GUIDE.md documents building and signing;
  `.env.example` documents `UPDATE_RELEASE_KEY`.
- Client portal: theme is resolved before first paint, so a light OS no longer
  gets a dark sheet with dark text; the mobile nav is one swipeable row and the
  portal tables size columns to content instead of wrapping invoice numbers.
- Settings → Branding rebuilt on the shared design system: header with save and
  back actions, primary/accent/override/logo metrics, identity and logo upload
  tiles, grouped colour-token editors, a live component preview with reset,
  company/tax and email-sender cards, and a save bar. Pickr colour picking,
  live CSS-variable theming, the WCAG contrast warning and reset-to-defaults
  all keep working.
- All remaining Settings pages rebuilt on the shared design system (`General`,
  `Tax`, `Billing`, `Email templates`, `Integrations`, `My account`, `Users`,
  the user form, `Modules`, `Content library`, `Updates`, `License`, `API` and
  the webhook log): consistent headers with back/save actions, summary metrics,
  grouped cards, compact filters, switch/check rows, amount-right tables,
  empty states and responsive mobile layouts. The settings hub is now a grouped
  directory with section counts. Every existing field, route and form name is
  preserved, including the user role-permission script and push-notification
  controls.
- Accounting suite rebuilt on the shared directory design: invoices, payments,
  expenses, credit notes, cheques, petty cash, fixed assets, day-end close,
  purchase orders and payment reminders now
  use the same header summary, metric cards, clickable chips, compact filter bar,
  balanced tables, empty states and mobile card rows.
- Invoices: outstanding/overdue summary, All / Invoiced / Outstanding / Collected
  metrics, status chips (including Unpaid and Partial), balance with due-date or
  overdue cues, and the manager-only assigned column.
- Payments: receipt, received, this-month and average metrics, payment-method
  chips, invoice links and method/reference details.
- Expenses: pending/approved/rejected chips, inline approve for managers,
  approved-spend and monthly totals.
- Credit notes: issued, applied and open-credit metrics, open/applied chips and
  remaining credit per note.
- Cheques: held value, ready-to-deposit, cleared and bounced metrics with state
  chips and due-date cues.
- Petty cash: month navigation, in-hand/added/spent/net metrics, labelled quick
  entry and a running-balance book with an opening row.
- Fixed assets: count, original cost, book value and depreciation metrics, a
  register grid and per-row custody assignment.
- Day-end close: expected petty, cash, open invoices and cheque metrics, checklist
  cards, variance display and a past-closes table with checklist progress.
- Purchase orders: status counts, draft and in-transit values, received-value
  metric, status chips, vendor/expected-date cues and a right-hand total.
- Payment reminders: reminder, failure, follow-up and WhatsApp metrics across the
  three audit logs, with delivery status, inline error detail and grouped tables.
- Registers switch to card rows at 1200px, metrics go 2-up at 1100px, and money
  metrics compact below 480px; all pages styled for dark mode.
- Money columns now sit at the right end of every accounting register, right-aligned
  on desktop, with card rows keeping labels on the left and amounts pushed to the
  right edge, so totals line up page to page.

- Clients directory rebuilt: header summary with total/active/new/outstanding
  metrics, clickable status chips, compact search/filter toolbar and quick-add
  form, a balanced client table with project counts and clear status/outstanding
  indicators, plus a two-row mobile card layout and dark-mode styling.
- Delivery challans, delivery routes, products and AMC & warranty indexes rebuilt
  on the same directory design: header summaries, four metric cards, clickable
  status chips, compact search/filter toolbars, balanced desktop tables and
  card layouts down to mobile widths.
- Challans gained number/client search, draft/issued/cancelled counts and
  dispatched value; routes gained today/planned/on-route/completed counts and
  stop progress; products gained archived totals, average rate and low-stock
  cues while keeping quick-add and bulk actions; AMC gained an unscheduled
  state, expiry countdowns and renewal urgency.
- Leads page redesign: compact pipeline metrics, clickable stage chips, a cleaner
  table with balanced desktop column widths, compact row actions and a mobile
  card layout, plus a fit-to-width kanban board with neutral cards and readable
  stage controls.
- Staff profile pictures: upload/remove from Account and user admin forms,
  stored on the public disk, shown in the top bar, account menu and user list,
  with initials fallback.
- Web Push notifications: self-hosted VAPID keys, per-device subscriptions,
  service worker, test/enable/disable UI, notification avatar icon, sound and
  vibration hints, plus an in-app chime while the CRM is open.
- All database notifications now also dispatch through `WebPushChannel`;
  delivery is deferred and silently skips users without subscriptions.
- Packaging excludes the generated `storage/app/webpush_vapid.json` private
  key; a new key pair is generated per installation.
- Backups are capped at the latest 3 zips; older archives and their working
  directories are pruned automatically after every nightly or manual backup.
- Sidebar groups now render in their declared order; HR sits last, after Data
  Import & Export.
- Settings are loaded once per request and the app version reuses that cache,
  removing roughly 250 repeated database queries from every page; menu
  visibility checks are memoized and the scheduler heartbeat now spawns only
  after the response is sent. Average page render time roughly halved in the
  local benchmark.
- Removed an unused `Payslip` import left over after the payslip action moved
  to a fully-qualified reference.
- Meetings attendees now use a flat checkbox picker matching the form fields
  instead of the native multi-select; selected attendees are listed on upcoming
  and past meetings, choices survive validation errors, and stored IDs are
  normalized.
- Invoice and document printing now always uses the paper/light palette,
  including when the app is in dark mode, so printed invoices and PDFs match
  the light theme.
- Projects now show a plain-language status summary with counts and percentages
  instead of the segmented rainbow bar, and the task/budget meters in each row
  include percentages and clearer colours. Per-project status is now a coloured
  dot and readable label beside the client, instead of a bordered uppercase tag.
- Tasks use the same status summary and compact dot/label tags for status and
  priority; overdue dates show a small caption instead of a red pill, and the
  done strikethrough only applies to the task title.
- Knowledge base rebuilt as a readable article index: page header, compact
  search/filter toolbar, excerpted article rows with kind chips, author and
  updated date, pinned indicators, category counts and a pinned-articles rail.
  Article creation moved into a modal, article pages gained a proper reading
  layout and edit/pin/delete actions, and the Template kind is now editable.
- Quality loop rebuilt: incident rows with severity and status chips, project
  context and inline root-cause/fix editing, plus a kaizen rail for capturing
  ideas and moving them from proposed to doing to done (or dropping them).
  Incident creation now opens in a modal instead of an inline form.
- Meetings rebuilt as an agenda view: upcoming rows with date blocks, time
  range, project, attendee avatars and inline minutes, plus a compact past
  rail. Scheduling moved into a modal with the existing attendee picker, and
  legacy attendee names are resolved alongside stored user IDs.
- Automations and task templates rebuilt on the same directory design:
  header summaries, four metric cards, clickable status chips, compact
  search/filter toolbars and balanced desktop tables with card layouts down to
  mobile widths. Automations gained rule-name search, trigger filtering,
  live/paused tallies, per-rule last-fired ages and a recent-firings table
  while keeping quick-add, pause/resume, delete and run-now. Task templates
  gained a single search across starters and checklist packs, labelled
  quick-add forms, step counts and a two-card grid that stacks on narrow
  screens.
- Quick-add and filter forms now read their `action` attribute instead of the
  form property, so a field named `action` (such as an automation's action
  picker) no longer hijacks the submit URL. Deleting a row on the rebuilt
  directories refreshes the surrounding counters and empty state.

## v1.0.9 — 2026-10-19

On top of v1.0.8. 0 migrations, `?v=107` CSS / `?v=74` JS.

- Design system unified across every staff page against the Dashboard mockup:
  `--dc-*` tokens and dark theme, flat cards (no shadow/hover), full-bleed
  shell, one button/chip/pagination system, uppercase badges, restyled tables,
  forms, filters and empty states.
- Branding now drives the theme: primary colour feeds `--brand-accent`, stored
  surface/text/border/status colours and background/sidebar overrides wire into
  the `--dc-*` tokens (dark mode respects the brand); Pickr colour fields
  unified.
- Dashboards rebuilt on `dc.css`; topbar, account menu, search panel and mobile
  drawer rebuilt (300px rail drawer, mobile title); portal header made
  responsive (no overflow at 390 / 768 px).
- Auth pages share `_head` / `_theme` partials (title, favicon, CSS, theme
  bootstrap); stale `@section('crumb')` blocks removed from all views.
- Cleanup: ~200 dead CSS rules and 79 unused classes removed, dead JS handlers,
  unused imports and duplicate controller helpers removed (new `AssignsRecords`
  trait, `DocumentNumber::isVisibleTo`), unused fonts dropped; `.gitignore`
  hardened (DB, storage, license files).
- Packaging: `.freebuff`, `.gitignore`, generated bootstrap cache and every
  storage/license identity file excluded; required storage dirs ship as
  explicit directory entries.
- Upgrade-path safety: the process-suite migration guards each table, so an
  install left with `workflow_rules` / `automation_firings` by an interrupted
  run completes on retry instead of failing with MySQL error 1050.

## v1.0.8 — 2026-10-13

On top of v1.0.7. 0 migrations, `?v=89` CSS / `?v=70` JS.

- Licensify server licensing (license.shaishad.com): HMAC-signed activate /
  validate / deactivate / status, Ed25519 certificate cache with
  server-controlled offline grace, fail-closed app + token API + client
  portal, mandatory installer activation step, release-slot + check-now flows
  in Settings, `license:check/activate/deactivate` CLI. Old offline
  file/key/Envato drivers and `license:make` removed.
- Dashboards split in three: Analytics (slimmed), Money (cashflow, target &
  forecast, money position, invoices), Work (focus, calendar, tasks, dues).
- UI fixes: Inter/Jakarta numerals (single-line KPIs), zero-week sparkline
  baseline, footer wrapping, mobile table bleed, icon-rail collapse with
  hover-peek, print empty-states hidden, target row spread fix.
- Packaging: `*.bat` / `*.exe` / `*.sh` excluded (server package validator),
  license identity files documented as never-ship.
- Repack: `.env.example` also excluded (validator flags it as sensitive) —
  fresh uploads now seed a baseline `.env` in code; default product code is
  the real `SSCCRM1000V1` so installs activate without extra configuration.
- Repack 2: all `.gitignore` files excluded (validator flags dotfiles) —
  required empty storage dirs ship as explicit directory entries instead.

## v1.0.7 — 2026-10-10

On top of v1.0.6. 0 migrations, `?v=89` CSS / `?v=70` JS.

- Licensify server licensing (license.shaishad.com): HMAC-signed activate /
  validate / deactivate, Ed25519 certificate cache with server-controlled
  offline grace, fail-closed everywhere (app + token API + client portal),
  mandatory activation step in the installer, release-slot flow in Settings.
  Old offline file/key/Envato drivers and `license:make` removed.
- Dashboards split in three: Analytics (slimmed), Money (cashflow, target &
  forecast, money position, invoices), Work (focus, calendar, tasks, dues).
- UI fixes: KPI numerals single-line (Inter/Jakarta rollback), zero-week
  sparkline baseline, footer wrapping, mobile table bleed, icon-rail
  hover-peek, print empty-states hidden.
- Packaging: `*.bat` / `*.exe` / `*.sh` excluded from zips (license-server
  package validator refuses executables); identity files documented.

## v1.0.6 — 2026-10-06

On top of v1.0.5. 0 migrations, `?v=85` CSS / `?v=70` JS.

- Ledger UI: warm paper surfaces with espresso sidebar slab, self-hosted
  Manrope throughout, editorial serif for headings and KPI numerals,
  uppercase stamp badges, double-rule ledger tables, brand spine on hero.
- Navigation: Views group (Leads table/kanban, Tasks calendar), sidebar
  collapses to an icon rail with brand mark (persisted), ⌘K spotlight,
  notifications bell, theme toggle.
- Dashboard analytics: 7-day collections sparkline, won-vs-lost area chart
  (6 months, server-computed), ⋯ menus on every card, open-deals table with
  gap badges and Showing-counts footer.
- Tables everywhere: shared footer (Showing X to Y of Z + numbered pages),
  rows-per-page picker (10–50, remembered per session), N-of-M selected
  footer on bulk tables, icon Table/Kanban and Table/Calendar switchers.
- Print: empty states hidden on paper; invoice/quote output verified clean.
- Fixes: dashboard 500 from a glued Blade directive, per-page override,
  dark-mode sidebar separator, print empty-table states.

## v1.0.5 — 2026-10-05

On top of v1.0.4. 3 migrations (2026_10_02_000009–000011, all add-only), `?v=80` CSS / `?v=67` JS.

- Team: utilization board with tick-and-move rebalancing, skills matrix
  with certifications + training log + digest alerts, GPS field visits that
  log time to tasks, anonymous suggestions + eNPS polls.
- Delivery: dependency-tracked scheduling with Gantt bars, baselines and
  critical path; recurring tasks; task + checklist template libraries;
  no-login client sign-off links; portal work tracking with CSAT;
  incident log with root-cause flow and kaizen board.
- Process: project finance (costs by category, billed ledger, forecast
  profit), automation rules (overdue/stale/expiring → notify, bump,
  reassign with daily throttle), meetings with minutes, searchable
  knowledge base, today's meetings in the digest.
- Navigation: single mega menu (Dashboard + Menu + HR section), proper
  accounting names throughout, responsive icon tier, no-wrap top bar.
- Fixes: user/client mass-assignment gaps (HR fields, currency),
  attendance re-mark crash, proposal/meeting Blade 500s, dark file inputs.

## v1.0.4 — 2026-10-02

On top of v1.0.3. 8 migrations (2026_10_02_000001–000008, all add-only), `?v=79` CSS / `?v=66` JS.

- Sales: win-loss tracking (structured lost reasons + competitors on decline,
  staff mark-declined, analytics tables), lead nurture scores with stale
  flags + one-click +7d bumps + digest section, client portal account
  statement with running balance, scheduled quote follow-up sequences
  (configurable days) plus SMS chase cards.
- Money: split receipts across invoices, manager write-offs, escalating
  dunning ladder, per-line discounts with GST on net, loyalty earn/redeem,
  subscriptions (trials, proration, billing-day snap, pause/cancel),
  foreign-currency invoicing with INR books + snapshot rates.
- Work: project costing (estimates, rates, labor, true margin, bill time as
  invoice), leave + shifts + holidays + overtime + reimbursements with
  payroll integration, half-yearly appraisals, task checklists with
  photo-gated client handover. New HR menu group declutters navigation.
- Insights: dashboard target + 3-month forecast, scheduled sales/
  receivables/P&L reports by email or WhatsApp, token-gated live CSV feeds
  for Sheets/Zoho, signed webhooks (payment, invoice, proposal, lead).
- HR suite: salary structures, monthly payroll runs (attendance-aware, TDS
  192, advance/EMI recovery, books posting, printable payslips), staff
  loans, bonuses, employee profiles + documents + asset custody, exits
  blocked on uncleared dues.
- Fixes: attendance re-mark crash (safe mark), missing task-time relation,
  proposal print 500s from glued Blade directives, dark-mode file inputs,
  responsive icon-only nav tier, every balance display honors write-offs.

## v1.0.3 — 2026-09-28

On top of v1.0.2. 7 migrations (000028–000034, all add-only), `?v=75` CSS / `?v=65` JS.

- Reports: client profitability (cash received vs project costs), P&L
  (revenue vs approved costs by category), receivables ageing buckets,
  collections split by method on Breakdowns.
- Money flows: advance payments adjust against invoices (credit-limit aware),
  recurring invoices auto-send as emailed sent invoices, GSTIN offline
  validation (change-aware, legacy-safe).
- Products: photos with picker thumbnails, invoice send/cancel auto-posts
  and reverses HSN-matched stock, one-click physical audits.
- People: task time logs, attendance calendar, salary advances with owed
  balances, client birthdays (form + 7-day digest flags), custom fields.
- Operations: delivery routes from issued challans (reorder, progress),
  day-close checklist with cash variance, fixed-asset register with
  straight-line book values, invoice cloning, scheduled digest now opens
  with yesterday's collections and today's dues.

## v1.0.2 — 2026-09-27

On top of v1.0.1. 18 migrations (000010–000027, all add-only), `?v=74` CSS / `?v=64` JS, new `bacon/bacon-qr-code` dependency.

- Proposals powerhouse: pitch mode (slides, QR sign CTA, cover art, PDF),
  scope of work + expected results, per-line billing cycles with monthly/
  yearly pricing, auto recurring invoices on convert, scope → project tasks,
  client reply thread, offline acceptance, decline reasons, auto-expire +
  expiry nudges, compare, clone, templates, content library, analytics
  (win rate, funnel, ageing), discount guard, classic/compact themes.
- Money in: PDC cheque tracker (deposit → clear books payment, bounce flow,
  digest alerts), UPI QR + copyable SMS text on invoices, late fees (flat/%,
  once-only, zero-GST line), per-client credit limits with over-limit
  warnings, staff leaderboard (collections, targets, commission) + Tally XML
  export (masters + balanced vouchers).
- Trackers: AMC & warranty, compliance/expiry documents, expense approvals
  (pending stays out of the books), petty cash book (never negative).
- Billing extras: e-way bill numbers on invoices, client price lists,
  invoice themes (classic/compact shared partial).
- Resale-ready licensing: plan presets (starter/pro/complete) in
  `license:make`, buyer license-key self-activation UI, Envato purchase-code
  driver, 17 toggleable modules, signed update packages (`update:sign` +
  `UPDATE_RELEASE_KEY`), RESELLER-GUIDE.md.
- Reliability: scheduler heartbeat (backups/digests run on traffic, no cron
  needed), backup-by-email (20 MB cap), cheque alert window setting.
- Security hardening: settings locked to admins (+ nav gear hidden), upload
  executable blocklist, image-only brand/invoice/proposal art, zip-slip
  guard, security headers, session cookie config, CSV formula guard,
  password-reset throttle, Trash gated to managers+.
- Polish: theme-aware dual logos (brand + invoice, print-safe), crumb
  `@endsection` leak fixed on 8 pages, proposal action row compacted.

## v1.0.1 — 2026-09-24

On top of v1.0.0. 9 migrations (all add-only), `?v=70` CSS / `?v=61` JS.

- Emailable statements: full ledger by email with pay links, editable
  template. Mail outbox log fixed (was silently dead on Laravel 12).
- Purchase orders: draft → sent → received with convert-to-expense,
  Trash coverage. Delivery challans with from-invoice copy + print.
- Project profitability: billed/profit/margin on projects, index + report
  columns, over-budget alerts.
- WhatsApp Cloud API reminders (manual + nightly auto, audit log).
- FY invoice numbering mode (per-FY series, April reset) with centralized
  numbering. Simple inventory (stock ledger, low-stock alerts).
- Dark mode (OS-follow + toggle), Spotlight command palette, custom icons
  per menu, self-hosted Inter + Jakarta fonts, neutral pastel re-theme.
- Invoice document polish: supplier block dedup, compact totals, A4 print
  rules, borderless-print lock, action overflow menu, adaptive logos.

## v1.0.0 — 2026-09-21

First resale release. Standalone self-hosted white-label CRM (Laravel 12,
PHP 8.2+, MySQL/MariaDB or SQLite). `?v=62` CSS / `?v=58` JS.

**Sell**
- Leads with list + kanban pipeline board, stages, sources, follow-ups,
  convert-to-client, bulk actions, import/export.
- Client management with Trash, portal logins, per-client ledger (running
  balance, CSV + print).
- Proposals with signing links, e-signature capture, decline flow, convert
  to invoice, open tracking + expiry follow-ups with audit log.
- Products catalog with invoice/proposal picker, HSN/SAC, GST slabs.
- Simple inventory: opening stock, in/out/adjustment ledger, low-stock
  alerts on products + dashboard.

**Bill**
- GST invoices (intra-state CGST+SGST / inter-state IGST, RCM, discounts,
  HSN-wise lines), recurring profiles, credit notes, Trash-safe numbering.
- Payments (cash/bank/UPI/card/Razorpay/online links), receipts, Razorpay
  checkout + webhooks, public no-login invoice/receipt views.
- TDS full loop: sections + toggle in Tax settings; claim on payments,
  expenses, invoice create/edit, and a Claim action on the invoice page.
  Claimed TDS settles invoices; 26AS register with FY picker + CSV.
  Client PAN field.
- Expenses with vendors, receipts, projects, recurring schedules.

**Collect**
- Overdue engine (nightly flagging) + reminder control center: manual nudge
  with throttle, `reminder_logs` audit, admin log view, nightly auto-nudges
  sharing one sender. Branded email templates with previews + outbox log.

**Report**
- Overview (stats, trend, donut, category bars), Breakdowns, Exports hub
  (all CSVs + ledger picker), GSTR-1 (B2B/B2C/HSN/CDNR + CSVs), TDS
  register. Client portal (dashboard, invoices, proposals, pay online).

**Platform**
- White-label branding (name, tagline, logo, favicon, colours, login copy,
  company + tax profile, mail identity) with empty-safe fallbacks.
- Granular permissions: per-user per-module Full/View/No-access enforced
  in nav, controllers, search and the REST API. Offline signed licensing
  with module toggles and user limits. Self-update packages with backup,
  preflight, downgrade block and migration runner. Guided installer with
  requirements check. Import/export across modules.
