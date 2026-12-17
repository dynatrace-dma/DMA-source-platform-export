# DMA New Relic Export — Setup Guide

Complete prerequisites, permissions, and troubleshooting guide for running the New Relic export scripts.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [API Key Setup](#api-key-setup)
3. [Required Permissions](#required-permissions)
4. [Finding Your Account IDs](#finding-your-account-ids)
5. [Running the Export](#running-the-export)
6. [Export Options Reference](#export-options-reference)
7. [Network Requirements](#network-requirements)
8. [Troubleshooting](#troubleshooting)
9. [Known Limitations](#known-limitations)

---

## Prerequisites

### Bash Script (Linux / macOS)

| Requirement | Minimum Version | Check | Install |
|---|---|---|---|
| bash | 3.2+ | `bash --version` | Pre-installed on macOS/Linux |
| curl | 7.0+ | `curl --version` | Pre-installed on macOS/Linux |
| jq | 1.5+ | `jq --version` | `brew install jq` (macOS) / `apt-get install jq` (Linux) |
| tar | any | `tar --version` | Pre-installed on macOS/Linux |
| Disk space | 500MB+ free | `df -h .` | — |

> The script targets bash 3.2 (default on macOS) and works with `set -o pipefail` only — no need to install bash 5.

### PowerShell Script (Windows / Cross-platform)

| Requirement | Minimum Version | Check |
|---|---|---|
| PowerShell | 5.1+ (Windows) or 7.0+ (cross-platform) | `$PSVersionTable.PSVersion` |
| Disk space | 500MB+ free | — |

No additional dependencies required — all JSON handling uses built-in PowerShell cmdlets.

---

## API Key Setup

You need a **New Relic User API Key** (`NRAK-...`). This is different from:
- License keys (`NRLA-...`) — ingest only, cannot query configurations
- Browser keys (`NRBA-...`) — browser monitoring only

### Creating a User API Key

1. Log in to New Relic at [one.newrelic.com](https://one.newrelic.com)
2. Click your user icon (bottom left) → **API keys**
3. Click **Create a key**
4. Set:
   - **Key type:** User
   - **Account:** Any account you have access to
   - **Name:** `dma-export` (or similar)
5. Copy the key — it is only shown once

### Using the API Key

Pass via `--api-key` flag:

```bash
./dma-newrelic-export.sh --api-key "NRAK-XXXXXXXXXXXXXXXXXXXX" ...
```

Or via environment variable (avoids key appearing in shell history):

```bash
export NR_API_KEY="NRAK-XXXXXXXXXXXXXXXXXXXX"
./dma-newrelic-export.sh --api-key "$NR_API_KEY" ...
```

---

## Required Permissions

The API key must belong to a user with sufficient permissions on each account being exported.

### Minimum Required Roles

| Resource | Required Permission |
|---|---|
| Dashboards | `Read` on Dashboards |
| Alert policies | `Read` on Alerts |
| Alert conditions | `Read` on Alerts |
| Synthetic monitors | `Read` on Synthetics |
| Workloads | `Read` on Workloads |
| Service levels | `Read` on Service Levels |
| Users & groups (`--rbac`) | **Organization Manager** or **Authentication Domain Manager** |
| Usage analytics (`--usage`) | `Read` on NRQL (access to `NrAuditEvent`, `NrConsumption`) |

### Recommended Role

For the simplest setup, assign the **Admin** role on each account. This covers all resources without individual permission configuration.

---

## Finding Your Account IDs

### Method 1 — Auto-discovery

Omit `--accounts` and the script will query all accounts your API key has access to:

```bash
./dma-newrelic-export.sh --api-key "$NR_API_KEY" --all
```

### Method 2 — New Relic UI

1. Log in to [one.newrelic.com](https://one.newrelic.com)
2. Click your account name (top left)
3. Account IDs are listed in the account switcher

### Method 3 — NerdGraph query

```bash
curl -s -X POST https://api.newrelic.com/graphql \
  -H "Content-Type: application/json" \
  -H "API-Key: $NR_API_KEY" \
  -d '{"query":"{ actor { accounts { id name } } }"}' \
  | jq .
```

---

## Running the Export

### Minimal Export (dashboards and alerts only)

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567" \
  --dashboards --alerts
```

### Full Export

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567" \
  --all
```

### Full Export with RBAC and Usage Analytics

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567" \
  --all --rbac --usage
```

### Multiple Accounts

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567,8901234,5678901" \
  --all
```

### EU Region

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567" \
  --all --region EU
```

### Debug Mode (verbose logging)

```bash
./dma-newrelic-export.sh \
  --api-key "$NR_API_KEY" \
  --accounts "1234567" \
  --dashboards --debug
```

### Exit Codes (bash)

| Code | Meaning |
|---|---|
| `0` | Export complete. Every archive holds all the data that was asked for. |
| `1` | Bad arguments, missing tools (`curl`, `jq`, `tar`), or the accounts could not be discovered. |
| `2` | New Relic rejected the API key (HTTP 401 or 403) on the first call. Nothing was exported and no archive was written. |
| `3` | The archives were written, but some data could not be read: a page or batch failed after 3 attempts, NerdGraph returned a cursor it had already returned, a query returned errors, or the legacy channel export reached its 100-page limit. The run ends with `Export finished with problems` and a list of what is missing. The same list is in each archive's `manifest.json` (`"export_complete": false` and `"incomplete"`) and in `dma-env-summary.md`. |

On code 3, check `export.log`, fix the cause and run the export again before you upload, if you can. If you
upload the archives anyway, the listed files are missing data. The PowerShell script does not use these codes yet.

---

## Export Options Reference

| Flag | PowerShell | Default | Description |
|---|---|---|---|
| `--api-key KEY` | `-ApiKey KEY` | required | New Relic User API Key |
| `--accounts IDS` | `-Accounts IDS` | auto-discover | Comma-separated account IDs |
| `--region REGION` | `-Region REGION` | `US` | `US` or `EU` |
| `--all` | `-All` | off | Dashboards + alerts + synthetics + workloads + service levels + the 13 supplemental types |
| `--dashboards` | `-Dashboards` | off | Export dashboards |
| `--alerts` | `-Alerts` | off | Export alert policies, NRQL conditions, non-NRQL conditions (as NRQL), compound conditions and legacy channels (redacted) |
| `--synthetics` | `-Synthetics` | off | Export synthetic monitors (with step-monitor steps), private locations, secure credential names and downtimes |
| `--synthetic-scripts` | — | off | Also export scripted monitors' script text. Bash only; not part of `--all` |
| `--workloads` | `-Workloads` | off | Export workloads |
| `--service-levels` | `-ServiceLevels` | off | Export service level indicators |
| `--rbac` | `-Rbac` | off | Users and groups (contains PII) |
| `--usage` | `-Usage` | off | Usage analytics (NRQL queries on audit data) |
| `--supplemental` | — | off | All 13 supplemental types (bash only). One type: `--ai-workflows`, `--ai-destinations`, `--muting-rules`, `--drop-rules`, `--log-configs`, `--lookup-tables`, `--events-to-metrics`, `--entity-tags`, `--data-partitions`, `--log-obfuscation`, `--pipeline-cloud-rules`, `--key-transactions`, `--browser-apps`. Subtract with `--no-<type>` or `--no-supplemental` |
| `--estimate` | — | off | Count what the export would collect and print an approximate request total, then exit. Bash only. Collects nothing and writes no archive; it still calls the API (a few small count queries per account) and needs the API key. With no type flags it counts the 5 core types |
| `--anonymize` | `-Anonymize` | off | Also produce SHA-256 masked archive |
| `--output-dir DIR` | `-OutputDir DIR` | `/tmp/dma_newrelic_...` | Custom working directory |
| `--debug` | `-Debug` | off | Verbose logging |
| `--help` | `-Help` | — | Show usage |

---

## Network Requirements

The scripts only require outbound HTTPS (port 443) to the NerdGraph endpoint:

| Region | Hostname | Port |
|---|---|---|
| US | `api.newrelic.com` | 443 |
| EU | `api.eu.newrelic.com` | 443 |

### Corporate Proxy

If your environment requires a proxy, set standard environment variables before running:

```bash
export HTTPS_PROXY="https://proxy.example.com:8080"
./dma-newrelic-export.sh ...
```

PowerShell uses system proxy settings by default. Override with:

```powershell
$env:HTTPS_PROXY = "https://proxy.example.com:8080"
.\dma-newrelic-export.ps1 ...
```

---

## Troubleshooting

### `401 Unauthorized`

The API key is invalid or expired. Verify it starts with `NRAK-` and was created as a **User** key. When the first
call is rejected, the bash script stops with exit code 2 and writes no archive.

### `403 Forbidden`

The API key's user lacks permissions on the requested account. Check [Required Permissions](#required-permissions).
When the first call is rejected, the bash script stops with exit code 2 and writes no archive.

### `Export finished with problems` (exit code 3)

Some data could not be read, and the run lists each file that is missing data with the reason, for example
`account_1234567/alerts/policies.json: policy page 2 failed after retries; later pages not read`. Common causes are
rate limiting or a network problem (run the export again), and a missing permission (for example log obfuscation
rules, which need a role with log obfuscation permission; leave the type out with `--no-log-obfuscation`, or ask for
the permission). See [Exit Codes](#exit-codes-bash).

### Empty results for a resource type

- The account may not have any resources of that type
- The user key may lack read permission for that resource
- Run with `--debug` to see the raw API responses

### `command not found: jq`

Install jq: `brew install jq` (macOS) or `apt-get install jq` (Linux). The script depends on jq for JSON parsing — there is no Python fallback.

### `$'\r': command not found` or `bad interpreter: /bin/bash^M` (Windows line endings)

The script was saved with Windows (CRLF) line endings, for example by an editor or a Git checkout on Windows.

- Run it with `bash dma-newrelic-export.sh ...`. The script finds the CRLF line endings, rewrites itself with Unix (LF)
  line endings and runs again with the same options.
- `./dma-newrelic-export.sh` cannot fix itself: the system reads the first line as `/bin/bash` followed by a carriage
  return, finds no such program and stops before the script runs (`bad interpreter`). Use `bash dma-newrelic-export.sh`
  once, or convert the file with `tr -d '\r' < dma-newrelic-export.sh > fixed.sh`.
- If the script cannot rewrite the file (for example, it is read-only), it says so and stops.

### Slow export on large environments

Normal. Each resource type requires paginated API calls. A 500-dashboard account may take 2–5 minutes. Use `--debug` to monitor progress.

---

## Known Limitations

| Limitation | Detail |
|---|---|
| Legacy notification channels | Exported from REST API v2 (bash, from v1.4.0) only when linked to an exported policy, with configuration redacted except a few non-secret keys. The PowerShell script does not export them |
| Non-NRQL alert conditions | Exported in NRQL form (bash, from v1.4.0), so the original APM, Browser, Mobile or Infrastructure condition settings are not kept. Infrastructure "host not reporting" conditions have no threshold term. The PowerShell script exports NRQL conditions only |
| Dashboard permissions | Private dashboards owned by other users may return empty widgets |
| Synthetic scripted monitors | Script text is exported only with `--synthetic-scripts` (bash, from v1.4.0; off by default and not in `--all`), because scripts can hold URLs, user names or other customer detail. Not yet verified on a live account |
| Usage analytics accuracy | `NrAuditEvent` retention varies by account tier (typically 30–90 days) |
