---
name: agent-access
description: Retrieve login credentials, API keys, and secrets from the user's Bitwarden vault via aac. Prefer `aac run` so secrets are injected into subprocess env vars and never printed into chat or logs.
user-invocable: true
metadata: {"openclaw":{"requires":{"bins":["aac"]}}}
---

Use `aac` to fetch credentials (username, password, TOTP, URI, notes) from the user's Bitwarden vault through a trusted paired device.

## Security rule (preferred flow)

- **Always prefer `aac run --env VAR=FIELD -- <command>`** so secrets are injected only into the target subprocess environment and **never** printed into the LLM context, terminal history, or logs.
- **Never** echo, print, `env`, or dump injected secret variables.
- Avoid `aac connect --output json` (or `--output text`) unless the user explicitly needs the raw value displayed.

## Quick start (`aac run`)

```bash
# Inject a specific field for a domain (e.g. GitHub token)
aac run --domain github-personal.invalid --env GH_TOKEN=password -- git push origin main

# Inject multiple fields
aac run --domain example.com --env DB_USER=username --env DB_PASSWORD=password -- psql

# Query by exact Bitwarden item ID instead of domain
aac run --id <ITEM_ID> --env API_KEY=password -- ./deploy.sh
```

Wait for the user to approve the request on their paired AAC User Client (`listen`). Do not retry in a tight loop while waiting for approval.

## Common options for `aac run`

| Flag | Description |
|------|-------------|
| `--domain <DOMAIN>` | Bare domain or virtual domain (e.g. `github.com`, `sops-admin.homelab.invalid`) |
| `--id <ID>` | Exact Bitwarden vault item ID |
| `--env <VAR=FIELD>` | Map field to env var. Valid fields: `username`, `password`, `totp`, `uri`, `notes`, `domain`, `credential_id` |
| `--env-all` | Inject all fields with `AAC_` prefix |
| `--session <HEX>` | Session fingerprint prefix when multiple sessions are cached |
| `--timeout <SEC>` | Timeout waiting for approval (default: `120`) |
| `--ephemeral-connection` | Do not cache the session |
| `--proxy-url <URL>` | Relay URL (default: `wss://ap.lesspassword.dev`) |
| `-v`, `--verbose` | Verbose logging |

## Sessions & pairing

- Check cached sessions: `aac connections list` (or check `aac --help` for subcommands).
- If no session exists, ask the user to run `aac listen` on their trusted device and approve pairing via `aac connect --verify-fingerprint`.
- Do not proceed if there is a fingerprint mismatch; alert the user immediately.

## Virtual domain naming

When a vault item needs a disambiguated or non-web `--domain`, use **`<service>.<scope>.invalid`** (e.g. `microsoft.work.invalid`, `sops-admin.homelab.invalid`, `vaultwarden-admin.homelab.invalid`).

- Use real bare domains (e.g. `github.com`) when a single account is unambiguous.
- Existing flat names (e.g. `github-personal.invalid`) remain valid; do not rename them solely for style.

## Example: `saml2aws`

Inject IdP credentials via `SAML2AWS_USERNAME`/`SAML2AWS_PASSWORD` with `--disable-keychain --skip-prompt`. For `Browser` provider (which ignores `SAML2AWS_MFA_TOKEN` and reads MFA from stdin), pipe `SAML2AWS_TOTP`:

```bash
aac run --domain <IDP_DOMAIN> \
  --env SAML2AWS_USERNAME=username \
  --env SAML2AWS_PASSWORD=password \
  --env SAML2AWS_TOTP=totp \
  -- sh -c 'printf "%s\n" "$SAML2AWS_TOTP" | saml2aws login -a <ACCOUNT> --profile=<PROFILE> --disable-keychain --skip-prompt --browser-executable-path=/usr/bin/chromium'
```

Unpatched upstream `aac 0.11.0` returns `otpauth://` instead of a 6-digit code (`bitwarden/agent-access#170`). Omit `SAML2AWS_TOTP` and the pipe to enter MFA manually. Never print secret env vars.
