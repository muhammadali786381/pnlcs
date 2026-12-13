# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

PNLCS — open-source billing & hosting management platform (WHMCS alternative). Laravel 13, PHP 8.4+, MySQL 8.

Fork: `muhammadali786381/pnlcs` with upstream at `Panelica/pnlcs`.

## Commands

```bash
# Dev
composer dev                              # server + queue + logs + vite
npm run dev                               # Vite HMR only

# Build
npm run build                             # Production frontend

# Tests (Pest)
php artisan test                          # All tests
php artisan test --filter=TestName        # Single test by name
php artisan test tests/Feature/SomeTest.php  # Single file
vendor/bin/pest                           # Direct runner

# Code style
vendor/bin/pint                           # Auto-fix (run before committing PHP changes)
vendor/bin/pint --dirty                   # Only changed files

# Static analysis
vendor/bin/phpstan                        # Level 6

# Artisan
php artisan list                          # All commands
php artisan migrate --force               # Run migrations
php artisan tinker                        # REPL
```

## Architecture

**MVC + Services + Contracts.** Not a typical Laravel app — it uses a module system for extensibility.

### Core layers

- `app/Models/` — 125+ Eloquent models. Key: Client, Service, Invoice, Domain, Product, Server, Ticket, Order, Admin.
- `app/Services/` — 88+ service classes. Business logic lives here, not in controllers.
- `app/Contracts/` — 33+ interfaces that modules must implement.
- `app/Http/Controllers/` — Grouped by area: Admin/, Api/, Client/.
- `app/Console/Commands/` — 50+ custom artisan commands for billing, domains, SSL, provisioning.

### Routes (4 areas)

| File | Prefix | Auth | Purpose |
|------|--------|------|---------|
| `routes/admin.php` | `/admin` | `admin.auth`, `admin.2fa`, `admin.permission` | Staff panel |
| `routes/client.php` | `/client` | `client.auth` | Customer portal |
| `routes/api.php` | `/api/v1` | API key/secret headers | REST API (WHMCS-compatible) |
| `routes/web.php` | `/` | None | Public pages, auth |
| `routes/console.php` | — | — | 40+ scheduled tasks |

### Module system (`modules/`)

Modules are pluggable integrations. Each type implements specific contracts:

| Type | Location | Contract | Count |
|------|----------|----------|-------|
| Servers | `modules/Servers/` | `ServerModuleInterface` | 14 (cPanel, Proxmox, Plesk, etc.) |
| Registrars | `modules/Registrars/` | `RegistrarModuleInterface` | 8 (OpenProvider, Namecheap, etc.) |
| Gateways | `modules/Gateways/` | `GatewayModuleInterface` | 8 (Stripe, PayPal, etc.) |
| Addons | `modules/Addons/` | Varies | Feature modules with routes/providers |

**Module anatomy:** A module has a main class implementing the relevant contract, optional `ServiceProvider`, optional `routes.php`, and config fields via `getConfigFields()`.

**Server module lifecycle:** `create()` → `suspend()` → `unsuspend()` → `terminate()`. Modules also expose `testConnection()`, `listPackages()`, `getUsage()`, `changePackage()`.

**Registrar module lifecycle:** `register()` → `renew()` / `transfer()`. Plus `updateNameservers()`, `getWhoisPrivacy()`, `testConnection()`. Modules implementing `SyncsDomainData` are polled by `pnlcs:domain-sync`.

**Gateway module lifecycle:** `capture()` → `refund()`. Gateways handle `webhook()` for async notifications. Some implement `TokenizableGatewayInterface` for card-on-file recurring billing.

### Theme system (`themes/`)

17 built-in themes. Each theme has `theme.json` (metadata, colors, fonts, features) and optional views. Active theme is a database setting. `ThemeManager` service handles discovery, activation, and view path registration.

### Hook system

WHMCS-compatible hooks via `add_hook()` / `run_hook()` in `app/Support/hooks.php`. Addon modules can listen to system events (e.g., `InvoicePaid`, `ServiceActivated`, `DailyCronJob`).

### Billing pipeline (scheduled daily)

Runs sequentially via `routes/console.php`:
1. Currency/tax updates → 2. Generate invoices → 3. Mark overdue → 4. Auto-charge stored cards → 5. Auto-suspend unpaid → 6. Late fees → 7. Auto-terminate → 8. Payment reminders

### Authentication

- **Admin:** Session + 2FA (TOTP). Permission middleware: `admin.permission:{perm}`.
- **Client:** Session + optional social login (Socialite).
- **API:** `X-API-Key` / `X-API-Secret` headers. Rate limited: 300/min per credential.

### MCP server (`mcp/`)

Node.js stdio server for AI assistant integration. Read-only by default, write operations opt-in via `PNLCS_ALLOW_WRITES=1`.

## Key patterns

- **Invoice immutability:** Buyer/seller data is snapshotted at issue time. Never modify issued invoices — create credit notes instead.
- **Module data:** Services store module-specific state in `module_data` JSON column.
- **Encrypted fields:** Server passwords, registrar secrets, gateway tokens are encrypted at rest. Use Laravel's `Crypt` facade.
- **Soft deletes:** Products use `SoftDeletes`. Check before assuming deletion.
- **Domain normalization:** `Domain::normalise()` strips protocols/paths from pasted URLs.

## Customization guidelines

This is a fork. To minimize merge conflicts with upstream:
- Add custom modules in `modules/` — don't modify existing ones.
- Add custom themes in `themes/` — don't modify built-in themes.
- Use hooks (`add_hook()`) for custom behavior instead of editing core files.
- If you must edit core, keep changes minimal and well-commented.
