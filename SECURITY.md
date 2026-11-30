# Security Policy

Shaishad & Co. CRM is self-hosted software: every installation runs on the
customer's own server, so we treat the application code, the licensing gate and
the update channel as the security boundary we are responsible for.

## Supported versions

| Version | Supported |
| ------- | --------- |
| 1.0.x   | :white_check_mark: |
| < 1.0   | :x: |

Security fixes ship in the newest 1.0.x package. There are no long-term
branches yet; upgrade with a signed update package or a fresh release zip.

## Reporting a vulnerability

**Do not open a public issue for a security problem.**

- Preferred: [GitHub private vulnerability reporting](https://github.com/syedshaishad/crm/security/advisories/new)
- Alternatively: the [support channel](https://license.shaishad.com/support)

Please include:

1. Affected version (`php artisan license:check` or Settings → License) and the
   readable or encoded build.
2. PHP, web server and database versions.
3. A description of the issue, the steps to reproduce it, and the impact you
   believe it has.
4. Any proof-of-concept, request/response capture or log line — with licence
   keys, API secrets, customer data and `.env` values removed.

## What to expect

| Stage | Target |
| ----- | ------ |
| Acknowledgement | 2 business days |
| Initial assessment (severity, affected versions) | 5 business days |
| Fix for critical / high issues | 30 days |
| Fix for medium / low issues | next scheduled release |

We will tell you what we found, whether we consider it in scope, and when a fix
is expected. Credit is given in the changelog unless you ask to stay anonymous.

## Scope

In scope:

- the application code in this repository (controllers, models, policies,
  middleware, Blade views, migrations, console commands);
- authentication, authorisation and tenancy boundaries — including the client
  portal, API tokens and role/permission checks;
- the licensing gate: certificate verification, installation binding, offline
  grace handling, and anything that lets an unlicensed install run or a
  licensed install escape its domain/installation binding;
- the update channel: signature verification, manifest handling, package
  extraction and anything that could execute unsigned code;
- injection, file upload, SSRF, XSS, CSRF, IDOR, privilege escalation and
  secrets exposure in the shipped code.

Out of scope:

- vulnerabilities in third-party services (Razorpay, Meta, AiSensy, mail
  providers). Report those upstream; tell us if the CRM's integration makes the
  impact worse;
- issues that require an already-compromised server, database or `.env`, or
  administrator-level access to the application;
- missing hardening headers or TLS configuration on the customer's own web
  server, and shared-hosting misconfiguration;
- volumetric denial of service, spam or social engineering;
- reports produced solely by an automated scanner without a demonstrated
  impact;
- reverse engineering or defeating the encoded build for the purpose of
  redistribution. We are interested in *bypasses that grant unlicensed use* —
  send those privately — but they are not eligible for public disclosure.

## Safe harbour

We will not pursue legal action against researchers who:

- test against their own installation, not a customer's;
- avoid accessing, modifying or exfiltrating other people's data;
- give us reasonable time to fix an issue before publishing;
- do not run denial-of-service tests, spam campaigns or automated scans against
  installations they do not own.

## Disclosure

We prefer coordinated disclosure: we publish the fix and credit the reporter,
then you may publish your write-up. If we cannot agree on a timeline, tell us
and we will work something out rather than see a fix delayed.
