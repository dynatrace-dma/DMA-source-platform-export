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
8. [Safety, Impact and Data Handling](#safety-impact-and-data-handling)
9. [Troubleshooting](#troubleshooting)
10. [Known Limitations](#known-limitations)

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

## Safety, Impact and Data Handling

This section is for the people who approve the run: your security, platform and New Relic administrators. It
describes the bash script, version 1.5.0.

**In short:** the script only reads configuration from the New Relic API and writes it to a file on the machine that
runs it. It changes nothing in New Relic, sends nothing to Dynatrace or any other party, and does not touch your
applications. It places a small, short load on one machine and a light, steady stream of requests on the New Relic
API. The things to manage are the API key and the archive it produces, not the load.

### What the script does and does not do

| It does | It does not |
|---|---|
| Read dashboards, alerts, synthetic monitors, workloads, service levels and related configuration through the New Relic NerdGraph API, plus one REST v2 call for legacy alert channels | Create, update or delete anything in New Relic. Every request is a query or a read (`GET`); the script contains no mutations |
| Write the results to an archive (`.tar.gz`) on the machine that runs it | Upload the archive anywhere, or send data to Dynatrace or any other host. There is no upload step and no telemetry |
| Contact only `api.newrelic.com` (US) or `api.eu.newrelic.com` (EU) | Contact your applications, hosts or agents, or install anything |
| Run on one machine, one request at a time | Ingest any data into New Relic |

You decide when and whether the archive leaves your environment. `--anonymize` also writes a masked copy meant
for sharing.

### Everything depends on how much you export

The load, run time and archive size grow with the size of your New Relic environment and with the options you
choose. The access pattern and the kinds of data collected do not change with size: a larger environment means
more of the same data.

| What you have | What it affects |
|---|---|
| Accounts | The number of passes the script makes; run time and request count |
| Dashboards | The largest responses (fetched 25 at a time), so memory and CPU; archive size; run time |
| Alert policies and conditions | Request count and archive size |
| Synthetic monitors | Request count and archive size |
| Workloads and service levels | Request count (workloads are fetched in small batches) |

The opt-in options `--rbac`, `--usage` and `--synthetic-scripts` add requests and data.

**To size a run before you start, use `--estimate`.** It counts what the export would collect for the accounts and
types you choose, prints an approximate request total and exits. It collects nothing and writes no archive, but it
still calls the New Relic API (a few small count queries per account) and needs your API key.

```bash
./dma-newrelic-export.sh --all --accounts 1234567 --estimate
```

### What it uses on the machine

The script is light. It needs no server, agent or installation.

| Resource | What to expect |
|---|---|
| CPU | Low. It is single-threaded: `curl` and `jq` run one after another, with no parallel workers |
| Memory | Low. Responses are held briefly in shell variables and parsed by `jq`; the largest are batches of dashboard definitions, several MB each |
| Disk | Temporary working files plus the final archive. The working folder is compressed into the archive and then removed, so allow about twice the archive size while it runs, and make sure `--output-dir` has room |
| Run time | Minutes to tens of minutes. A 500-dashboard account may take 2–5 minutes; large environments with many accounts can take longer |
| Machine | Any workstation or jump host with bash 3.2 or later, `curl`, `jq`, `tar` and outbound HTTPS to the New Relic API |

These figures describe how the script works. They are not benchmarks, so use `--estimate` and a first run on one
account to plan larger ones.

### What it uses on the New Relic API

- **How many requests, and how much traffic.** Both grow with the number of accounts and objects, so there is no
  single figure. `--estimate` gives the count for your accounts: it prints the number of objects of each type and
  an approximate request total, assuming 200 items per page and counting the main collection calls only. The data
  downloaded is your configuration, which the script writes to the archive; what it sends is only small queries. We
  have not measured traffic in bytes.
- **One request at a time.** The script pauses 50 ms between paged calls. After a failed call it retries up to 3
  times, waiting 2 and then 4 seconds.
- **Rate limits are shared.** New Relic's NerdGraph limits are about 25 concurrent requests and about 3,000
  requests per minute per IP. A single sequential client stays far below both, but it uses the same API key limits
  as your other integrations while it runs. Choose a quiet window if those integrations are busy.
- **Your New Relic audit trail.** The API activity may appear there under the key owner's user. A dedicated user
  for the run makes it easy to recognise. The script ingests no events, logs or metrics. Whether the query volume
  has any billing effect on your account has not been assessed.
- **Cost.** The script adds no ingest and needs no infrastructure. `--usage` runs 4 small NRQL queries on audit
  data; leave it out if you want to avoid them.

### Handling the key and the archive

The data the script collects is configuration, and some of it is sensitive. Plan for these points before you run it.

**The API key.**

- Use a User API key (`NRAK-…`), not an ingest or license key. See [Required Permissions](#required-permissions).
  The Admin role is the simplest choice. The table there lists the minimum read permissions for each resource, but
  a role limited to those permissions has not been tested as a complete set, so try it on one account first.
- Create a **dedicated key** for this run, run the script on a **machine you control**, and **revoke the key
  afterwards**.
- The script sends the key only in request headers to the New Relic API. While the script runs, the key is
  visible in the process list on that machine, because it is passed to `curl`, so avoid shared hosts.

**What the archive contains.**

- Owner and creator **email addresses** appear in dashboards, alerts and workloads.
- **Notification destination settings**, such as webhook URLs, are exported as written. A token inside a URL would
  be included, so review `alerts/notification_channels.json` before the archive is shared.
- **Legacy alert channels** have their credentials redacted, and their addresses are reduced to scheme and host.
- **Synthetic secure credentials** are exported by name only, never by value.
- The options you opt in to add more: `--rbac` exports users and groups (personal data), `--synthetic-scripts`
  exports script text, which can contain embedded secrets, and `--usage` returns audit data that includes actor
  email addresses.
- The run log, `export.log`, is not included in the archive.

### Risk assessment

For each area: the expected technical impact, the resources it uses, the risk level and what to do about it. The
levels assume a typical environment and the default scope. **Performance** and **Integrations** rise as the amount
of data you export grows.

| Area | Expected technical impact | Resource consumption | Risk | Recommended mitigation |
|---|---|---|---|---|
| Availability | None. The script reads configuration through the New Relic API and does not touch applications, hosts or agents | None | Low | Run outside change windows if you prefer |
| Performance | Short-lived load on the one machine that runs the script | One sequential process; disk of about twice the archive size while it runs | Low | Use a workstation or jump host, off-peak, with free space in `--output-dir` |
| Database | None. No customer database is accessed, and nothing is written to New Relic: the script only reads | None | Low | None needed |
| Security | The key can read your account's configuration. The archive holds owner emails and, with opt-in options, user lists and script text. Webhook URLs in notification destinations are exported as written | Not applicable | Medium | Dedicated key on a host you control, revoked afterwards; leave out `--rbac` and `--synthetic-scripts` unless you need them; review the archive before it is shared |
| Integrations | Shares the key's API rate limits with your other integrations while it runs | One request at a time, with 50 ms between paged calls | Low to Medium | Run in a quiet window; the script retries with backoff |
| Network traffic | Outbound HTTPS to the New Relic API only; nothing is sent elsewhere | Grows with the size of the environment; use `--estimate` for the request count | Low | Allow only `api.newrelic.com` or `api.eu.newrelic.com` for this host |
| Monitoring | Nothing is written to New Relic as events, logs or metrics. API activity may show in the audit trail under the key owner's user | A local `export.log` | Low | Use a dedicated user so the activity is easy to identify |
| Costs | No ingest and no infrastructure. `--usage` runs 4 small NRQL queries. Any billing effect of query volume has not been assessed | None | Low | Skip `--usage` if you want to avoid those queries |

No area rates High. Security rates Medium, and how you set up the run controls it.

### Recommended first run

1. Create a dedicated User API key for the run, and note its owner and role.
2. Run `--estimate` for the accounts you plan to export, to see the counts and the approximate request total.
3. Export **one representative account** with `--all`, without `--rbac` or `--synthetic-scripts`, on a host you control.
4. Note the run time, archive size and the machine's load, to plan the larger runs.
5. Have your security team review the archive before it leaves your environment. Use `--anonymize` for any copy
   you share.
6. Revoke the key and delete the working folder.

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

Normal. Each resource type requires paginated API calls. A 500-dashboard account may take 2–5 minutes. Use `--debug` to monitor progress, and `--estimate` to size a run before you start ([Safety, Impact and Data Handling](#safety-impact-and-data-handling)).

---

## Known Limitations

| Limitation | Detail |
|---|---|
| Legacy notification channels | Exported from REST API v2 (bash, from v1.4.0) only when linked to an exported policy, with configuration redacted except a few non-secret keys. The PowerShell script does not export them |
| Non-NRQL alert conditions | Exported in NRQL form (bash, from v1.4.0), so the original APM, Browser, Mobile or Infrastructure condition settings are not kept. Infrastructure "host not reporting" conditions have no threshold term. The PowerShell script exports NRQL conditions only |
| Dashboard permissions | Private dashboards owned by other users may return empty widgets |
| Synthetic scripted monitors | Script text is exported only with `--synthetic-scripts` (bash, from v1.4.0; off by default and not in `--all`), because scripts can hold URLs, user names or other customer detail. Not yet verified on a live account |
| Usage analytics accuracy | `NrAuditEvent` retention varies by account tier (typically 30–90 days) |
