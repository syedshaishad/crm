<div align="center">

# Shaishad & Co. CRM

**A self-hosted, single-tenant CRM for service businesses** — leads, projects, GST invoices, payments, expenses and HR in one Laravel application that you own, host and control.

[![PHP 8.2+](https://img.shields.io/badge/PHP-8.2%2B-777BB4?logo=php&logoColor=white)](https://docs.shaishad.com/docs/system-requirements)
[![Laravel 12](https://img.shields.io/badge/Laravel-12-FF2D20?logo=laravel&logoColor=white)](https://laravel.com)
[![Version](https://img.shields.io/badge/version-1.0.0-4F46E5)](CRM/CHANGELOG.md)
[![Tests](https://github.com/syedshaishad/crm/actions/workflows/tests.yml/badge.svg)](https://github.com/syedshaishad/crm/actions/workflows/tests.yml)
[![Licence](https://img.shields.io/badge/licence-commercial-111111)](LICENSE)

[**Buy a licence**](https://license.shaishad.com/store/crm) ·
[**Documentation**](https://docs.shaishad.com) ·
[**Screenshots**](#screenshots) ·
[**Install**](#installation) ·
[**Discussions**](https://github.com/syedshaishad/crm/discussions) ·
[**FAQ**](#faq)

</div>

[![Shaishad & Co. CRM — self-hosted dashboard](landing-screenshots/readme-hero.webp)](landing-screenshots/readme-hero.png)

<p align="center"><sub>Dashboard — outstanding, collections, pipeline and weekly performance in one view.</sub></p>

---

## Contents

- [What is this?](#what-is-this)
- [At a glance](#at-a-glance)
- [Features](#features)
- [Screenshots](#screenshots)
- [Requirements](#requirements)
- [Installation](#installation)
- [After installation](#after-installation)
- [Integrations](#integrations)
- [Updates](#updates)
- [Licensing](#licensing)
- [Configuration](#configuration)
- [Testing](#testing)
- [Project structure](#project-structure)
- [Documentation](#documentation)
- [Security](#security)
- [FAQ](#faq)
- [Licence](#licence)

## What is this?

Shaishad & Co. CRM is a **complete, install-it-yourself CRM** for agencies, consultancies, IT services and maintenance businesses that bill in India. It covers the whole job: capture a lead, send a proposal, win the project, track the work, raise a GST invoice, collect the payment, and keep the books and staff records in the same place.

Every customer runs their **own independent installation** — their own files, their own database, their own users. There is no shared SaaS database, no multi-tenancy layer and no vendor server in the request path.

It is built with **Laravel 12 and Blade**, ships as a normal PHP application, and is white-labelled per customer (name, logo, colours, invoice design, mail sender and login copy).

> **Commercial software, not open source.** This repository is public so buyers can review the code, report bugs and follow development. Running the application requires a licence key issued by [Shaishad & Co.](https://license.shaishad.com/store/crm) — the installer will not complete without one. See [Licensing](#licensing) and [LICENSE](LICENSE).

## At a glance

| | |
|---|---|
| **Deployment** | Single-tenant, self-hosted. One installation per customer. |
| **Stack** | PHP 8.2+, Laravel 12, Blade + vanilla CSS/JS. No Node build step. |
| **Database** | MySQL 8 / MariaDB (recommended) or a single SQLite file. |
| **Billing** | INR, GST-ready (CGST/SGST/IGST), HSN, TDS, credit notes, PDC cheques. |
| **Payments** | Cash, bank, UPI, Razorpay checkout and verified webhooks. |
| **Messaging** | SMTP email, WhatsApp via Meta Cloud API **or** AiSensy, Web Push. |
| **Access** | Roles and permissions, TOTP two-factor auth, API tokens, webhooks. |
| **Updates** | Ed25519-signed packages, verified before any file is written. |
| **Mobile** | Responsive UI, card layouts on phones, Web Push per device. |
| **Licence** | Commercial, per installation, activated against `license.shaishad.com`. |

## Features

**Sales**
Leads with a Kanban pipeline, follow-up dates and one-click conversion · client profiles with contacts, portal users, price lists, ledger and statements · proposals with templates, comparison view, e-signature, pitch view and conversion to project/invoice · delivery challans and route planning · products with HSN codes, stock movements and audit · AMC/warranty contracts · renewals · client requests.

**Work**
Projects with budget-vs-cost and profitability · tasks with Kanban, list and calendar views, checklists, dependencies, time entries, templates, handover and public share links · meetings with notes · knowledge base · quality incidents and improvements · automations.

**Accounting**
GST invoices with recurring profiles, late fees, TDS claims, write-offs, duplicate and bulk email · public invoice and payment-receipt pages · payments register with split payments, Razorpay orders and receipts · credit notes · expenses with approvals and recurring profiles · petty cash and day-end close · fixed assets · purchase orders with receiving · cheque (PDC) tracking · reminder log.

**Reports**
Revenue and collections · profit & loss · receivables ageing · GSTR-1 · TDS register · client profitability · proposal and staff performance · CSV exports · scheduled reports by email and WhatsApp.

**People & operations**
HR hub · **people directory and per-employee profiles** · attendance, shifts, holidays, leave (balances, overlap-safe, working-day accurate) and overtime · payroll runs and payslips (manager-run, half-day/unpaid-leave correct, **staff self-service payslips**) · pay structures · salary advances, loans and bonuses · reimbursements · appraisals · skills matrix · workload balancing · site visits · employee voice · exits.

**Platform**
Client portal (invoices, proposals, work, documents, requests, statements, receipts) · documents with e-signature requests · statutory expiry tracking · CSV import/export and sync feeds · global search, saved views, trash and activity log · dark mode · responsive tables and card layouts on phones.

## Screenshots

All screenshots come from the demo workspace. Click any image for the full-size PNG, or open the [browsable gallery](landing-screenshots/index.html) / [contact sheet](landing-screenshots/contact-sheet.png).

| Billing & GST | Sales pipeline |
|:---:|:---:|
| [![Invoices](landing-screenshots/web/12-invoices.webp)](landing-screenshots/12-invoices.png) | [![Leads](landing-screenshots/web/06-leads.webp)](landing-screenshots/06-leads.png) |
| **Projects & work** | **Reports** |
| [![Projects](landing-screenshots/web/09-projects.webp)](landing-screenshots/09-projects.png) | [![Reports](landing-screenshots/web/25-reports-overview.webp)](landing-screenshots/25-reports-overview.png) |
| **HR & payroll** | **Client portal** |
| [![HR](landing-screenshots/web/30-hr-overview.webp)](landing-screenshots/30-hr-overview.png) | [![Client portal](landing-screenshots/web/40-client-portal.webp)](landing-screenshots/40-client-portal.png) |

The folder contains **41 screenshots** at 3200×2000, with web-ready 1600×1000 WebP copies in [`landing-screenshots/web/`](landing-screenshots/web/).

## Requirements

| Component | Requirement |
|---|---|
| **PHP** | 8.2 or newer (8.3 tested) |
| **Extensions** | `openssl`, `sodium`, `pdo`, `mbstring`, `tokenizer`, `xml`, `ctype`, `json`, `bcmath`, `fileinfo`, plus `pdo_mysql` or `pdo_sqlite` |
| **Updates** | `ZipArchive` (ext-zip) is required to apply update packages |
| **Database** | MySQL 8+ / MariaDB 10.6+ (recommended), or SQLite for a small single-team install |
| **Web server** | Apache 2.4+ or Nginx, document root pointed at `public/` |
| **HTTPS** | Required in production for secure cookies, push notifications and payments |
| **Writable** | `storage/`, `bootstrap/cache/`, `public/storage` (and the SQLite folder) |
| **Cron** | One entry running `artisan schedule:run` every minute |
| **Outbound HTTPS** | `license.shaishad.com` (activation and hourly check-ins), plus Razorpay / AiSensy / Meta / Web Push if enabled |

The installer's first step checks PHP, extensions and writable folders and tells you exactly what to fix.

## Installation

### Option A — install the release package (recommended for buyers)

Release packages are attached to the [v1.0.0 release](https://github.com/syedshaishad/crm/releases/tag/v1.0.0) and also delivered from your [order page](https://license.shaishad.com/account) after purchase. They are release assets, not files committed to this repository, and each bundles `vendor/`, so the server does not need Composer. Verify the download against `SHA256SUMS.txt` on the same release page.

1. **Buy a licence** at the [store](https://license.shaishad.com/store/crm) and keep the key and your order's API credentials handy.
2. **Upload and extract** `crm-v1.0.0.zip` outside the web root, for example `/home/USER/crm-app`.
3. **Point the domain** at `crm-app/public/` (preferred), or copy `public/*` into `public_html/` and adjust `public_html/index.php` to load the app from `crm-app`.
4. **Create a database** (MySQL user + database in cPanel, or choose SQLite in the wizard).
5. **Visit `https://your-domain/install`** and complete the wizard: requirements → database → admin → company → mail → integrations → licence → finish. Activation is mandatory and requires the key from step 1.
6. **Add the cron entry** described in [After installation](#after-installation).

Full hosting notes for cPanel, VPS and addon domains: [CRM/README-INSTALL.md](CRM/README-INSTALL.md) · [Installation docs](https://docs.shaishad.com/docs/installation-overview).

### Option B — run from source (development)

Use this to work on the code. The installer still requires a valid licence key to finish.

```bash
git clone https://github.com/syedshaishad/crm.git
cd crm/CRM

cp .env.example .env          # Windows: copy .env.example .env
composer install              # installs dependencies and generates APP_KEY

php artisan serve
```

Open <http://127.0.0.1:8000/install> and complete the wizard. Pick **SQLite** to avoid running a database server; the wizard creates `database/database.sqlite` for you.

If you prefer to configure the environment by hand before installing, edit `.env` first:

```dotenv
APP_URL=http://127.0.0.1:8000
APP_ENV=local
APP_DEBUG=true
APP_INSTALLED=false

DB_CONNECTION=sqlite
DB_DATABASE=/absolute/path/to/crm/CRM/database/database.sqlite
```

> There is **no demo seeder** in this repository. The installer creates the first administrator account; demo data is not shipped. If you run `php artisan migrate` manually, you will still need the installer (or your own user) to sign in.

Prefer a specific host? The documentation has step-by-step guides for [Docker](https://docs.shaishad.com/docs/docker-installation), [cPanel shared hosting](https://docs.shaishad.com/docs/cpanel-shared-hosting-installation), [Ubuntu VPS](https://docs.shaishad.com/docs/ubuntu-vps-installation) and [dedicated servers](https://docs.shaishad.com/docs/dedicated-server-installation).

## After installation

**1. Schedule Laravel's scheduler** (overdue invoices, recurring documents, reminders, scheduled reports):

```cron
* * * * * php /home/USER/crm-app/artisan schedule:run >> /dev/null 2>&1
```

On Windows, create a Task Scheduler entry that runs `php artisan schedule:run` every minute.

**2. Lock down production** in `.env`:

```dotenv
APP_ENV=production
APP_DEBUG=false
APP_URL=https://your-domain.com
SESSION_SECURE_COOKIE=true
```

**3. Cache and verify**:

```bash
php artisan optimize
php artisan storage:link      # only if uploads/logo return 404
php artisan license:check     # shows the active licence and binding
```

**4. First-run checklist**

- Settings → Branding: company name, logo, favicon, colours, invoice footer, GSTIN, mail sender.
- Settings → Billing / Tax: invoice prefix, numbering, GST rates and CGST/SGST split.
- Settings → Users: create staff accounts, assign roles, enable 2FA for admins.
- Settings → Integrations: SMTP, Razorpay, WhatsApp, push notifications.
- Back up `.env` and the database. If you build your own releases, keep `CRM/deploy/keys/` offline and backed up.

## Integrations

Configure these in **Settings → Integrations** (and **Settings → Emails**). All credentials are stored per installation; nothing is shared between customers.

| Integration | What it does | Notes |
|---|---|---|
| **SMTP** | Invoice, proposal, reminder and report email | Test delivery from the same screen |
| **Razorpay** | Online invoice payments and payment links | Set key ID, secret **and** webhook secret; unsigned webhooks are rejected |
| **WhatsApp — Meta Cloud API** | Invoice nudges, nightly reminders, report messages | Needs phone number ID, access token and approved templates |
| **WhatsApp — AiSensy** | Same flows through AiSensy API campaigns | API key is encrypted at rest; one campaign per message type |
| **Web Push (VAPID)** | Browser push notifications per device | Keys auto-generate on first use |
| **API tokens & webhooks** | Build your own integrations | Settings → API; per-token scopes and delivery logs |

Only the selected WhatsApp provider's fields are shown, and changing the provider switches every reminder, report and test send with it.

## Updates

Updates are **signed and verified before anything is written**.

- **From the UI:** Settings → Updates → *Check for updates*, then *Download & install*. The licence server returns the release allowed for your licence and PHP/Laravel versions.
- **Manually:** upload an official `update-v1.0.0.zip` on the same screen (or place it in `storage/app/updates/`).
- Before applying, the app verifies the Ed25519 signature, matches every file hash against the signed manifest, takes a database + uploads backup, then extracts and migrates.
- Unsigned, modified, incomplete or unexpected packages are refused. Package PHP is never `include`d or evaluated.
- The public signing key is pinned in code (`CRM/config/trust_root.php`); no `.env` switch can turn verification off.

See [CRM/README-INSTALL.md](CRM/README-INSTALL.md) and the [signed updates docs](https://docs.shaishad.com/docs/release-building-and-signed-updates).

## Licensing

A licence is **mandatory** — the installer and every protected route fail closed without one. There is no open mode.

1. Buy a licence at the [store](https://license.shaishad.com/store/crm). One licence covers one production installation.
2. Paste the key during installation, or later in **Settings → License → Verify & activate**.
3. The licence server returns a signed certificate bound to this **domain** and **installation ID**. Copying `storage/app` to another server or domain does not transfer the licence.
4. The app checks in hourly. If the server is unreachable it keeps working on the cached certificate until the shorter of the server's grace window and the 7-day offline cap.
5. Moving hosts: use **Release activation** in Settings → License (or `php artisan license:deactivate`) to free the slot, then activate on the new server.

Useful commands:

```bash
php artisan license:check            # status, binding and expiry
php artisan license:check --refresh  # force a live check
php artisan license:activate KEY     # headless activation
php artisan license:deactivate       # release this installation
```

The source is readable, so a server owner can always modify the code. Licensing is a compliance and support mechanism, not unbreakable DRM; signed updates, per-order watermarks and server-side activation limits are the parts that survive casual tampering.

## Configuration

Most day-to-day settings live in the database and are edited in **Settings**. `.env` only seeds the installation and controls infrastructure. The full list with comments is in [CRM/.env.example](CRM/.env.example).

| Variable | Purpose |
|---|---|
| `APP_URL` | Canonical URL. Used for emailed links, portal URLs and CLI licence binding. |
| `APP_ENV`, `APP_DEBUG` | `production` / `false` on live installs. |
| `DB_CONNECTION`, `DB_*` | `mysql` or `sqlite` plus credentials/path. |
| `MAIL_*` | SMTP transport; also editable in Settings → Integrations. |
| `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET` | Online payments; leave empty to disable. |
| `AISENSY_*` | Optional server-side defaults for AiSensy; normally configured in the UI. |
| `LICENSE_*` | Licence server URL and the per-order API credentials supplied with your purchase. |
| `APP_VERSION` | Installed version, advanced automatically by signed updates. |

## Testing

```bash
cd CRM
cp .env.example .env
composer install

php artisan test          # or: ./vendor/bin/phpunit   (Windows: .\vendor\bin\phpunit)
```

The suite uses in-memory SQLite and does not touch your development database. It currently covers helpers, smoke tests, AiSensy, licence hardening (forged keyrings, domain/installation binding, grace caps, module claims, route gating), update safety (signed/unsigned/tampered/smuggled packages, unpinned signers, no PHP execution) and outbound TLS trust (bundled CA store, certificate failures).

**34 tests · 130 assertions.**

## Project structure

```text
.
├── README.md                  ← this page (GitHub landing)
├── LICENSE                    ← proprietary licence terms
├── landing-screenshots/       ← 41 demo screenshots + HTML gallery
└── CRM/                       ← the application
    ├── app/                   ← HTTP layer, middleware, console commands
    ├── modules/               ← 26 domain modules (Clients, Invoices, HR, …)
    ├── routes/                ← web, auth, portal, API and console routes
    ├── resources/views/       ← Blade views and the shared UI components
    ├── public/                ← document root (assets, index.php)
    ├── database/migrations/   ← schema
    ├── config/                ← app, licensing, trust root, modules
    ├── deploy/                ← release builder, signing keys, encoded builds
    ├── tests/                 ← PHPUnit feature and unit tests
    └── README-INSTALL.md      ← hosting, reseller and update guide
```

Domain code is grouped under `CRM/modules/<Name>/` with its own HTTP controllers, models and views; shared UI lives in `resources/views/components` and `public/assets`.

## Documentation

| Document | What it covers |
|---|---|
| [Documentation site](https://docs.shaishad.com) | Install, configuration, every module, licensing, updates, troubleshooting |
| [System requirements](https://docs.shaishad.com/docs/system-requirements) | Supported PHP versions, extensions and hosting |
| [Installation overview](https://docs.shaishad.com/docs/installation-overview) | The wizard, database choices and permissions |
| [CRM/README-INSTALL.md](CRM/README-INSTALL.md) | Self-hosted install and delivery guide |
| [CRM/RESELLER-GUIDE.md](CRM/RESELLER-GUIDE.md) | Reseller workflow, licence issuance and signed releases |
| [CRM/CHANGELOG.md](CRM/CHANGELOG.md) | Version history |
| [CRM/deploy/ENCODED-BUILD.md](CRM/deploy/ENCODED-BUILD.md) | Optional encoded (ionCube/SourceGuardian) build channel |
| [GitHub Discussions](https://github.com/syedshaishad/crm/discussions) | Community questions, configuration help and feature ideas |
| [SUPPORT.md](SUPPORT.md) | Where to ask for help, report bugs and disclose vulnerabilities |

## Security

- Report vulnerabilities privately through [GitHub private vulnerability reporting](https://github.com/syedshaishad/crm/security/advisories/new) or the [support channel](https://license.shaishad.com/support) — please do not open a public issue with exploit details. [SECURITY.md](SECURITY.md) lists supported versions, scope, response targets and safe harbour.
- Keep `APP_DEBUG=false` and the document root on `public/` in production.
- Licence certificates, installation IDs and `.env` files are per-install secrets; never commit or share them.
- Update packages are only accepted with a valid signature from the key pinned in `config/trust_root.php`.

## FAQ

**Is it free?**
No. It is commercial, source-available software. A one-time licence covers one production installation; see the [store](https://license.shaishad.com/store/crm).

**Can I evaluate it before buying?**
You can read and run the test suite. A running installation needs a key — contact [support](https://license.shaishad.com/support) if you need a demo or trial.

**Is it multi-tenant / can I host many customers in one install?**
No. One installation serves one business. Resellers install a separate copy per customer.

**Does it work outside India?**
Yes, but the billing defaults are India-oriented (INR, GST, HSN, TDS). Tax rates, labels and invoice branding are configurable.

**Do I need Composer or Node on the server?**
No for release packages (they bundle `vendor/`). Composer is only needed for source installs. There is no Node build step.

**Activation says "cURL error 60" or "TLS certificate could not be verified"?**
That host has no usable CA trust store. Release packages bundle the Mozilla CA store (`composer/ca-bundle`) and use it automatically; if you run from source, run `composer install` so `composer/ca-bundle` is present, or set `curl.cainfo`/`openssl.cafile` in `php.ini` to a current `cacert.pem`. Do not disable TLS verification.

**Can I use SQLite?**
Yes — good for a small single-team install. Use MySQL/MariaDB for concurrent teams and larger datasets.

**How do I move to a new server?**
Back up the database and `storage/`, copy the files, run `php artisan license:deactivate` on the old server (or release activation in Settings → License), then activate on the new one.

**Can I white-label it?**
Yes. Branding, colours, logo, favicon, invoice design, mail sender and login copy are per installation.

## Licence

Copyright © 2026 Shaishad & Co. All rights reserved. This repository is proprietary; public readability is not a licence grant. See [LICENSE](LICENSE) for the terms, and the licence issued with your order for the governing agreement.

---

<div align="center">

[Store](https://license.shaishad.com/store/crm) ·
[Docs](https://docs.shaishad.com) ·
[Support](https://license.shaishad.com/support) ·
[Discussions](https://github.com/syedshaishad/crm/discussions) ·
[Check a licence](https://license.shaishad.com/licenses/lookup) ·
[shaishad.com](https://shaishad.com)

Screenshots show the demo workspace with sample data.

</div>
