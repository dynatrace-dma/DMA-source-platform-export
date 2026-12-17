# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.5.0] - 2026-12-17

### Added

- **`--estimate` (bash): size an export without extracting anything** ([#33](https://github.com/Dynatrace-Customer-Success/newrelic-to-dynatrace/issues/33)). It counts dashboards, alert policies, all alert conditions, compound conditions, synthetic monitors, workloads, service levels and (when chosen) AI workflows and AI notification destinations for each account, prints the counts with an approximate request total, and exits. It respects `--accounts`, `--region` and the type flags; with no type flag it counts the 5 core types. It fetches no configuration and writes no output directory, log file or archive. It still calls the New Relic API, a few small count queries per account, and needs the API key. Every count is its own query, so one the API refuses is shown as `unknown` (never 0) and left out of the total; a rejected key stops the run with exit code 2. The request total assumes 200 items per list page and counts the main collection calls only; run time is not estimated. Checked against a live US account on 2026-12-17: every count (dashboards, policies, all conditions, compound conditions, monitors, workloads, service levels, AI workflows and destinations) matched what a full export of the same account collected, and none came back `unknown`; the estimate made 9 API requests in about 5 seconds, and the export took about 33 seconds. The PowerShell script has no equivalent. Mocked test: `tests/estimate.test.sh`.

### Changed

- **Walkthrough copies re-synced from dma-platform** (`feature-coverage.md`, `walkthrough.md`), from the branch of dma-platform PR #6370 (stacked on #6366): the Export column names what export script 1.4 collects, compound conditions and secure credentials move to Manual, Pipeline Cloud Rules and metric pruning rules get rows, and the page links the New Relic roadmap.
- **`nr-supplemental-export.sh` v0.2.0 — `.env` credential support**, ported from the main exporter: loads `NEW_RELIC_USER_API_KEY` / `NEW_RELIC_ACCOUNT_ID` / `NEW_RELIC_REGION` from a `.env` file (current directory first, then repo root) with precedence CLI flags > exported environment > `.env`. Usage text updated (env section now documents the `.env` file and comma-separated account IDs).

### Fixed

- **The bash export reported success when it had lost data.** A run with HTTP 401 on every call printed `Export complete!`, exited 0 and wrote an archive of empty files. A failed page of alert policies, NRQL conditions, users or groups ended the loop as if it were the last page, so `policies.json` held page 1 only, the log said `Exported 1 alert policies`, and the legacy channels of the lost policies were left out too. A failed batch of 25 synthetic monitors or workloads was dropped. Muting rules, drop rules, log parsing rules and events-to-metrics rules wrote `null` when their query failed, and wrote a partial result with `errors` as if it were complete. Every cursor loop ran forever if NerdGraph returned the same `nextCursor` again, and the legacy REST channel export stopped at 100 pages but still said `complete: true`. Now:
  - Every collector that loses data records it (`mark_incomplete`): failed pages and batches, query errors and permission denials, a repeated cursor (each cursor loop now stops when a cursor repeats), and the legacy channel page limit. `legacy_channels.json` says `complete: false` at the page limit and when `policies.json` is incomplete.
  - The run ends with `Export finished with problems` and the list, writes it to `dma-env-summary.md`, and exits with code 3. Each archive's `manifest.json` now always has `export_complete` (true or false) and `incomplete` (the problems of that account and of the shared files, `[]` when complete).
  - HTTP 401 or 403 on the first call stops the run with exit code 2 and no archive.
  - A failed single-query supplemental call writes an empty value of the file's usual shape (`[]`, or `{"rules": []}` for drop and events-to-metrics rules), not `null` (also when a successful query returns no value). A partial result with `errors` is kept and listed as incomplete.
  - A failed page of compound conditions no longer replaces the pages already read with `[]`.

  The exit codes are in the usage text, `README.md` and `README-NEWRELIC.md`; the manifest fields are in `EXPORT-SCHEMA.md`. File shapes are otherwise unchanged. The PowerShell script is unchanged.
- **The bash script's CRLF self-fix never ran.** A copy saved with Windows (CRLF) line endings was meant to convert itself and run again, as `README-NEWRELIC.md` promised. But the check was a multi-line `if` block, and with CRLF every line ends in a carriage return, so bash stopped with a syntax error (`load_env_file_if_present() {` on bash 3.2) before the check ran, and the file stayed CRLF. The check is now one line ending in a comment, which absorbs the carriage return, so `bash dma-newrelic-export.sh` converts the file with `tr -d '\r'` and runs it again. A file it cannot rewrite gives a clear error instead of a loop. `./dma-newrelic-export.sh` still fails on the shebang (`bad interpreter`) before any code runs; the troubleshooting section now says to use `bash` or convert the file.
- **`dma-newrelic-export.sh` hung when a value-taking option came last without its value, and kept spaces inside account ids.** `--accounts`, `--api-key`, `--region`, `--output-dir`, `--tag-key` or `--tag-value` as the last argument made `shift 2` fail, so the argument loop never ended. Followed by another option (`--accounts --all`), that option was taken as the value. Now both stop with `ERROR: <option> needs a value` and exit 1. `--accounts "123, 456"` gave the ids `123` and ` 456`, which went into folder names, archive names and queries. `--accounts` and `NEW_RELIC_ACCOUNT_ID` are now split on commas, trimmed, and empty items dropped. An id that is not all digits, or a list with no ids, stops the script with an error that names it.
- **`README-NEWRELIC.md` Known Limitations predated export script 1.4.0** (docs only). Three rows said things 1.4.0 changed: legacy notification channels "not exported", only NRQL conditions exported, and scripted monitors' source "not returned". They now say legacy channels and non-NRQL conditions (in NRQL form) are exported by bash from v1.4.0, and script text with `--synthetic-scripts`. Each row says what is still missing and that the PowerShell script lacks it.
- **`sync-walkthroughs.sh` left links into dma-platform subfolders relative** (for example `./planning/ROADMAP.md`), which broke outside dma-platform. A link to `./DIR/NAME.md` now becomes a GitHub link too, like `./NAME.md`.
- **`nr-supplemental-export.sh`: `NEW_RELIC_REGION` was dead code** — `REGION` is initialized to `US`, so the `[[ -z "$REGION" ]]` env fallback could never fire; the env var the usage text advertised was silently ignored. Now applied whenever `--region` is not passed explicitly (`REGION_EXPLICIT` flag, same pattern as the main script).
- **`nr-supplemental-export.sh`: lowercase region rejected** — `--region eu` failed the case-sensitive `US|EU` validation. Region input is now uppercased via the same POSIX `to_upper` helper as the main script (bash 3.2-safe). Verified on bash 3.2.57.
- **`README-NEWRELIC.md` prerequisites corrected — jq, not python3** (docs only, no script change). The detailed setup guide carried over dynabridge-era instructions telling users to install python3 3.6+ and bash 5; the script actually requires jq and targets bash 3.2. Prerequisites table now lists bash 3.2+/curl/jq/tar with install commands, the NerdGraph example pipes to `jq .` instead of `python3 -m json.tool`, and troubleshooting covers `command not found: jq` plus the CRLF auto-fix instead of the obsolete python3/bash-5 entries. The root `README.md` was already correct. (Redone from abandoned-branch commit `6e62f43`, archived at `archive/feature-parity-with-splunk`.)

## [1.4.4] - 2026-12-09

### Fixed

- **The export summary told users to map workloads to Management Zones.** After every run, `dma-env-summary.md` (bash and `.ps1`) said "Map New Relic workloads to Dynatrace Management Zones", and its Migration Mapping Reference had `Workload | Management Zone`. The README had the same table. Management zones cannot filter Grail data, and DMA turns a workload into a Grail filter segment. The step now says to review workloads, which become Grail filter segments, and to map their entities by hand.
- **Three more rows of that table did not match what DMA produces.** Alert conditions now map to "Davis anomaly detector, or an alert pool entry", service level indicators to "Platform SLO", and notification destinations to "Alert pool channel (created empty)". The wording follows the feature coverage page. Exports are otherwise unchanged; `.ps1` is now v1.0.11.

## [1.4.3] - 2026-12-08

### Fixed

- **Four collectors read only the first page, so large accounts were cut short with no warning.** Each query selected `nextCursor` but never sent it back. They now loop until `nextCursor` is null, through a shared `paged_connection` helper:
  - `alerts/notification_channels.json` (`--alerts`): destinations and channels are now two queries, each paged on its own cursor. The 1.4.2 query had no cursor at all.
  - `supplemental/aiWorkflows.json` (`--ai-workflows`)
  - `supplemental/aiNotificationsDestinations.json` (`--ai-destinations`)
  - `supplemental/entityTags.json` (`--entity-tags`): paged on `results(cursor:)`.

  File shapes are unchanged. Every page's items are merged, `nextCursor` is null, and `totalCount` comes from the first page. `entityTags.json` keeps `{results, count}`, with `count` now the number of merged entities. If a later page fails, the pages already fetched are kept and the log says `export is INCOMPLETE`. `account_scoped_query` declares `$cursor` only when the body uses it, because GraphQL rejects an unused variable.
- **`.ps1` v1.0.10: same fix for notification channels.** `-Alerts` now pages destinations and channels separately. The rest of the `.ps1` is unchanged.

Verified with mocked three-page responses for every collector, plus a failed third page. A live export from a New Relic account produced output identical to 1.4.2 / 1.0.9, and NerdGraph accepted every new `cursor` argument. That account fits on one page, so only the mock covers multiple pages.

## [1.4.2] - 2026-12-06

### Fixed

- **v1.4.1 printed a stale-banner warning at every start.** The header comment still read `Version: v1.4.0` while `SCRIPT_VERSION` was `1.4.1`, so the startup drift check wrote `WARNING: header banner says v1.4.0 but this script runs v1.4.1.` to stderr. Exports were unaffected. The banner and `SCRIPT_VERSION` now both read 1.4.2. The `.ps1` help header (`.SYNOPSIS`) said v1.0.7 while the script ran v1.0.9; it now says v1.0.9. The `.ps1` code is unchanged and stays v1.0.9. The v1.4.1 fixes, which were still under Unreleased, now have their own [1.4.1] section.

## [1.4.1] - 2026-12-06

### Fixed

- **🔴 `dma-newrelic-export.ps1`: dashboards, synthetic monitors and workloads stopped at 200 per account (`.ps1` v1.0.7).** The three `entitySearch` loops passed the cursor on `entitySearch(...)` instead of `results(cursor:)`, the bug bash fixed in v1.3.5, so only the first page of 200 of each type was exported, with no error. The cursor now goes on `results`, and a failed search page logs `<Type> search page N failed — export is INCOMPLETE`, as bash does. Issue #13.
- **🔴 `.ps1`: synthetic monitors had no `locations` (`.ps1` v1.0.7).** NerdGraph has no locations field on `SyntheticMonitorEntity`; a monitor's run locations are only in its `publicLocation` and `privateLocation` tags. `Export-SyntheticsForAccount` now lifts both into `locations: [{label, type}]`, public first, then private, as bash does (v1.3.4, both keys and `type` since v1.3.6). A monitor with neither tag gets `locations: []`. Issue #13.
- **`.ps1`: the dashboard and monitor exports threw on 0 items or on a failed search page.** The same unroll as the v1.0.6 workloads fix: `$pageGuids = if (...) { @(...) } else { @() }` gave `$null` for 0 GUIDs, and StrictMode threw `The property 'Count' cannot be found`, which ended the whole run. Their reads now use `Get-JsonPath` wrapped in `@()`, their accumulators are wrapped in `@()`, and `dashboards.json` and `monitors.json` are always written as arrays (before, 1 item was written as a bare object). A failed monitor detail batch now logs `export is INCOMPLETE`.
- **🔴 `.ps1`: the export stopped with an error on an account with no alert policies, NRQL conditions or notification channels (`.ps1` v1.0.8).** The same unroll: an `if` statement used as a value gives `$null` for 0 items, and StrictMode threw `The property 'Count' cannot be found`, which ended the whole run. It also stopped on 0 accounts, and `--rbac` stopped when the organization has exactly one authentication domain (its id unrolled to a string). Issue #14.
- **`.ps1`: list files held `null` for 0 items or a bare object for 1 item instead of a JSON array (`.ps1` v1.0.8).** `policies.json`, `nrql_conditions.json`, `_rbac/users.json`, `_rbac/groups.json`, `_systeminfo/accounts.json`, the `destinations` and `channels` lists in `notification_channels.json`, and usage-analytics NRQL results are now always arrays, also across pages and when every API call fails. Verified with mocked NerdGraph responses of 0, 1, 2 and 3 items (page size 1) under `Set-StrictMode -Version Latest`. Issue #14.
- **Workload definitions: every batch query was rejected above 6 workloads (bash v1.4.1, `.ps1` v1.0.9).** Phase 3 of the workload export asked for the definitions of 25 workloads in one query. One workload costs 36 NerdGraph fields (3 more for the query root), and NerdGraph rejects a query over 225 fields as too complex, so any account with more than 6 workloads failed each batch, retried it 3 times and then fetched its workloads one at a time. No data was lost, but the run made extra calls and logged a warning per batch. Both scripts now send 5 workloads per definitions query (183 fields), set by `WORKLOAD_DEF_BATCH` / `$WorkloadDefBatch`. Verified with mocked NerdGraph responses that reject a query over 225 fields: for 0, 1, 5, 6, 7, 8 and 13 workloads every workload keeps its definition with no rejected batch (before: 7 or more workloads gave a rejected batch and one query per workload). Issue #17.

## [1.4.0] - 2026-12-06

### Added

- **Non-NRQL alert conditions** (`alerts/translated_conditions.json`). `--alerts` now also exports APM, Browser, Mobile, Infrastructure, Synthetics and multi-location conditions, each rendered as an NRQL condition by `asNrqlConditionsSearch`, with its `sourceProduct`. Infrastructure "host not reporting" conditions come back with empty `terms`, because their threshold is a silence duration.
- **Compound alert conditions** (`alerts/compound_conditions.json`), with their component condition ids and trigger expression.
- **Legacy REST v2 alert channels** (`alerts/legacy_channels.json`). Channels created with the REST API still notify for policies never moved to workflows, and NerdGraph does not return them. The script reads them from REST v2 (its only REST call), writes a channel only when it is linked to a policy exported for that account, and redacts configuration except a short allowlist of non-secret keys; `base_url` keeps only scheme and host.
- **Synthetics content.** `--synthetics` now adds step monitors' `steps` to `monitors.json` and exports `private_locations.json` (no keys), `secure_credentials.json` (names and descriptions only, never values) and `downtimes.json` (schedule and the monitors each downtime covers).
- **`--synthetic-scripts`** adds scripted monitors' script text to `monitors.json`. Scripts can hold hard-coded URLs, user names or other customer detail, so it is off by default and not part of `--all`. The `script { text }` selection is in the NerdGraph schema but not yet verified on a live account.
- **5 more supplemental types (13 in all):** `--data-partitions`, `--log-obfuscation`, `--pipeline-cloud-rules`, `--key-transactions` and `--browser-apps` write `logDataPartitionRules.json`, `logObfuscation.json`, `pipelineCloudRules.json`, `keyTransactions.json` and `browserApplications.json` under `supplemental/`.
- **Docs site on GitHub Pages.** The `Docs site` workflow (`.github/workflows/pages.yml`) builds `newrelic-export/docs_markdown/` with `build-docs.sh --out _site` and publishes it when a docs change lands on `main`. The site adds a landing page (`index.md`) and the three DMA New Relic walkthroughs with their screenshots: the internal DMA web product walkthrough, the tenant app walkthrough, and its reference. `sync-walkthroughs.sh` copies them from a dma-platform checkout, because dma-platform stays their source.
- **Feature coverage page.** `feature-coverage.md` lists New Relic features, whether DMA migrates each one and how confident the conversion is, including what the export cannot collect. `sync-walkthroughs.sh` copies it from dma-platform with the walkthroughs, and the nav and landing page link to it.
- **`build-docs.sh --out DIR`** renders the whole site into another directory and copies the screenshots and logo with it.

### Changed

- `build-docs.sh` reads the docs as GitHub Flavored Markdown, so heading ids keep their leading numbers (`#1-get-ready`), and a pandoc filter (`md-links.lua`) turns links to `.md` pages into links to the rendered `.html` pages.
- The HTML template's nav and footer list the pages that exist. Before, they linked to `INTERACTIVE-WALKTHROUGH.html` and `MANUAL-USAGE-QUERIES.html`, which were never in this repo. The version badge shows the export script version from `README.md` instead of a fixed `1.1.0`. Screenshots fit the page width, and a heading opened from a link is no longer hidden under the sticky nav.
- `manifest.json`: `statistics` and `counts` gain `translated_conditions`, `compound_conditions`, `legacy_channels`, `synthetic_downtimes`, `synthetic_private_locations`, `synthetic_secure_credentials` and `synthetic_monitors_with_content`; `export_options` gains `synthetic_scripts`; the supplemental options and statistics list the 5 new types.
- None of the v1.4.0 additions are in the PowerShell script yet (issue #13). Its v1.0.7 fixes are listed under [1.4.1].

## [1.3.10] - 2026-11-14

### Fixed

- **Stray numbers in the console output of supplemental exports.** Each of the 8 supplemental export functions ended with `echo "$count"` (the lookup-tables one with `echo "0"`), left over from `nr-supplemental-export.sh`. The main loop doesn't capture that output, so a bare number printed after each `✓ <type>: N` line. The echoes are removed. The log lines, the files written and the archive are unchanged. The `.ps1` has no supplemental exports yet, so it isn't affected.

## [1.3.9] - 2026-11-13

### Fixed

- **Workload definitions were never exported (v1.3.8).** The v1.3.8 definitions query selected `remainingEntitiesRule { remainingEntitiesRuleRollup }`, but NerdGraph's field is `rollup`, so it always failed with `Cannot query field "remainingEntitiesRuleRollup" on type "WorkloadRemainingEntitiesRule"`, and every workload was exported as metadata only. Both scripts now select `remainingEntitiesRule { rollup { groupBy strategy thresholdType thresholdValue } }` (bash v1.3.9, `.ps1` v1.0.6). **Archive shape change:** `statusConfig.automatic.remainingEntitiesRule.rollup` (v1.3.8 never produced the old key).
- **Workload definitions are fetched by guid.** Instead of one `workload.collections` list query per account, each script asks for the workloads it found with `workload.collection(guid:)`, 25 per query under GraphQL aliases, and retries a failed batch one workload at a time. One bad workload no longer drops every definition, and only the exported workloads are fetched. Both fields are deprecated in NerdGraph in favour of `WorkloadEntity.healthCriteria` / `collection.definition`; moving to those changes the archive shape and is left for a later release.

### Changed

- **A failed dashboard detail query no longer ends silently with 0 dashboards.** If a batch fails while selecting `variables`, the scripts retry it without them and log a warning; if the retry also fails, they log `Dashboard detail batch N failed after retries — export is INCOMPLETE`. Previously a failed batch was dropped and the run still reported `Exported N dashboards` as a success.

Checked by live NerdGraph introspection and a live run (2026-11-13): 90 dashboards exported with `variables` (NRQL, ENUM and STRING types present), and all 5 workloads exported with definitions. The unfixed v1.3.8 exported the same 90 dashboards but no workload definitions.

## [1.3.8] - 2026-11-13

### Added

- **Dashboard variables and descriptions are exported.** The `DashboardEntity` selection had no `variables` and no dashboard-level `description` (only `pages[].description`). Widget NRQL kept its `{{name}}` placeholders, but the archive carried no definition of what `name` was, so a templated dashboard could not be converted faithfully. Both scripts now select `description` and `variables { name title type isMultiSelection replacementStrategy defaultValues { value { string } } items { title value } nrqlQuery { accountIds query } options { excluded hiddenOnVariablesBar ignoreTimeRange showApplyAction } }` (bash v1.3.8, `.ps1` v1.0.5).

- **Workload definitions are exported.** Workloads were fetched as `WorkloadEntity`, which is metadata only (guid, name, timestamps, permalink, tags), so every exported workload had no entity search queries, no static members and no status rules. After the workload batches, each script now runs one `actor.account(id).workload.collections` query per account and merges `description`, `entitySearchQueries` (default `[]`), `entityGuids` (from `entities[].guid`, default `[]`), `scopeAccounts` and `statusConfig` into each workload by `guid`. The query is skipped for accounts with no workloads.

  This never fails the export. If the query fails, the script logs `Workload definitions query failed — workloads exported WITHOUT entity queries or status rules` and writes the metadata. A workload with no matching definition is logged as a warning (`… had no definition in workload.collections — exported as metadata only`) and keeps the `[]` / `null` defaults; it is not otherwise flagged in the archive.

  Schema traps, noted in the code: `WorkloadEntity.collection` is an `EntityCollection` (a different type without these fields), and `WorkloadRollup` has no `groupBy`, so selecting it fails the whole query. `groupBy` is not selected on the remaining-entities rollup either.

  The new fields are additive and match what `@dma/newrelic-converter`'s `NRWorkload` already reads (`entitySearchQueries: [{query}]`, `entityGuids`, `description`).

### Fixed

- **🔴 `dma-newrelic-export.ps1`: `-All` / `-ServiceLevels` aborted and wrote no archive (`.ps1` v1.0.4).** `Export-ServiceLevelsForAccount` still queried `actor.account(id:).serviceLevel`, which NerdGraph rejects (`Cannot query field serviceLevel on type Account`). With no data, `Merge-Arrays` returned `$null` (a PowerShell function unrolls an empty array), and under `Set-StrictMode -Version Latest` the `.Count` read on it threw `The property 'Count' cannot be found`, ending the whole run.

  Ported the bash entity-based query (v1.3.3): phase 1 finds `SERVICE_LEVEL` entity GUIDs with `entitySearch` (cursor on `results`, per the v1.3.5 fix), phase 2 fetches `... on ExternalEntity { serviceLevel { indicators { ... } } }` in batches of `$EntityFetchBatch`. `service_levels/indicators.json` now has the same shape as the bash export (the old `.ps1` query also selected `events.account`, which bash does not).

  A service-level failure now degrades instead of aborting: the function logs an error, writes whatever it collected (`[]` at minimum) and marks the count `INCOMPLETE`, and the remaining phases and the archive still run. New `Get-JsonPath` helper reads nested response fields without tripping StrictMode on missing or null properties.

  Verified with a parser check (0 errors) and mocked NerdGraph runs under StrictMode: paged search with 3 SLIs, 0 SLIs, exactly 1 SLI, API failure, and an exception mid-run. **Not yet verified live** against a New Relic account.

- **`.ps1` `-Workloads` threw on an account with 0 or 1 workloads.** `$pageGuids = if (...) { @(...) } else { @() }` unrolls the array, so 0 GUIDs gave `$null`, 1 gave a bare string, and StrictMode threw `The property 'Count' cannot be found`. With 0 workloads the error also left a `$null` GUID behind, which was sent as `entities(guids: [""])`. The search and detail reads now use `Get-JsonPath` wrapped in `@()`, both accumulators are wrapped in `@()` against the `Merge-Arrays` unroll, and `workloads.json` is always written as an array.

- **`Get-JsonPath` (added in `.ps1` v1.0.4) now yields nothing for a missing or null value instead of `$null`.** `@(Get-JsonPath …)` on a missing list was `@($null)`, with `Count` 1. Assignment still gives `$null`.

### Changed

- **`EXPORT-SCHEMA.md` workload section corrected.** It documented an `entitySearchQuery` string that the exporter never produced and the converter never read. It now documents `entitySearchQueries`, `entityGuids`, `description`, `scopeAccounts` and `statusConfig`. The dashboard section documents `description` and `variables`.

### Verification

- `bash -n` and the PowerShell parser report no errors.
- Both workload functions were run with mocked NerdGraph responses: definitions merged by `guid` (description, 1 query, 2 static GUIDs, 1 rule), an unmatched workload keeps `[]`/`null` and logs the warning, and a failed or empty definitions query writes metadata only with the warning. The `.ps1` was also run with exactly 1 and 0 workloads, under StrictMode. The `.ps1` service-level tests from v1.0.4 still pass.

### Not verified

- Neither script has been run live against a New Relic account with this change. The `workload.collections` selection is written from the NerdGraph schema as documented, not checked by introspection. Before tagging, run both scripts against an account with workloads and a templated dashboard (see the test plan in issue #1).

## [1.3.7] - 2026-11-05

### Fixed

- **🔴 Alert conditions exported with no thresholds.** The `nrqlConditionsSearch` query selected only `id name description enabled entityGuid policyId nrql expiration`. It never selected `type`, `terms`, `signal`, `runbookUrl` or `violationTimeLimitSeconds`, although `EXPORT-SCHEMA.md` documented all of them. Downstream, every condition read as `threshold: null`, so the converter fell back to threshold `0`, a 60 s duration and the CRITICAL priority. Alert-pool routing never saw `signal.aggregationWindow`, so every condition defaulted to a Davis anomaly detector.

  The query now selects all five fields, plus `baselineDirection` for baseline conditions and `expectedGroups` / `openViolationOnGroupOverlap` for outlier conditions (inline fragments). Applied to both the bash script (v1.3.7) and the PowerShell port (v1.0.3).

  **Verified against NerdGraph** on a test account (47 conditions: 42 static, 5 baseline):
  - the top-level `terms` selection is accepted for every condition type, so no per-type fragments are needed for it
  - all 47 conditions export `terms`, with 0 null thresholds
  - all 47 export `signal.aggregationWindow`
  - all 5 baselines export `baselineDirection`

  The fields are additive; older archives that lack them still parse.

  ⚠️ **Downstream consequence:** a baseline condition's `terms[].threshold` is a number of standard deviations. A converter that treats it as a static threshold produces a wrong detector (for example a LOWER_ONLY baseline at 4 becomes `ABOVE 4`).

- **🔴 `dma-newrelic-export.ps1` did not parse (v1.0.2).** Six `Log-Debug` strings wrote `"$page:"` / `"$batchNum:"`. PowerShell reads `$name:` as a scope-qualified variable, so the whole script failed with a `ParserError` before running anything. Now written as `${page}:` / `${batchNum}:` (`.ps1` v1.0.3).

### Known issues

- **`.ps1` service-level export still fails.** It queries `account.serviceLevel`, which NerdGraph rejects ("Cannot query field serviceLevel on type Account"; the bash script moved to the entity-based shape in v1.3.3). With `-All` or `-ServiceLevels` the script throws after the retries (`The property 'Count' cannot be found`) and writes no archive. Runs with `-Dashboards -Alerts -Synthetics -Workloads` complete.

## [1.3.6] - 2026-08-10

### Fixed

- **🔴 Synthetic monitors on PRIVATE locations still exported with empty `locations`.** v1.3.4 lifted the `publicLocation` tag into a `locations` array, which was correct but incomplete: New Relic records run locations under **two** tag keys, and v1.3.4 read only one. On real customer data this covered **79 of 616 monitors (12.8%)** — every one of the other 537 carried a `privateLocation` tag instead, so the exact symptom v1.3.4 set out to fix persisted at customer scale under a different key. (v1.3.4 looked correct because the test accounts it was verified against are public-location-only: 9/9, 6/6, 1/1.)

  `export_synthetics_for_account()` now lifts **both** keys into `locations: [{label, type}]`, public entries first, then private. Re-derived against the real archives: **616 of 616 monitors (100%)** now carry usable locations, including the one monitor that legitimately runs from both a public and a private location.

  The new `type` discriminator (`"public"` / `"private"`) is additive — existing consumers reading only `.label` (`@dma/newrelic-converter`'s `SyntheticConverter.ts:50`) are unaffected. It exists because the two are **not** interchangeable downstream: a public label can be remapped to a Dynatrace public location at publish time (`SyntheticApiMapper.ts`), whereas a private NR location names a customer-hosted minion with no Dynatrace public equivalent and must be mapped to a DT private synthetic location the customer selects. Publishing a private-location monitor still needs that mapping decision — this change makes the requirement visible instead of silently emitting an unrunnable monitor.

### Changed

- **The header banner now carries the version, and can no longer drift silently.** The banner comment is what a human reads when they open the file, but it was hand-maintained separately from `SCRIPT_VERSION` and showed **v1.3.3 for the entire v1.3.4 release**. The banner now has an explicit `Version: vX.Y.Z` line, and the script compares it to `SCRIPT_VERSION` at startup, warning on stderr if they disagree. Deliberately non-fatal — a stale banner must never block a customer's export.

## [1.3.5] - 2026-08-10

### Fixed

- **🔴 `entitySearch` pagination never advanced past page 1 — dashboards, synthetic monitors, workloads and service levels all silently truncated at 200 per account.** The pagination cursor was passed as an argument to `entitySearch(query: …, cursor: …)`, but NerdGraph accepts the cursor on the nested **`results(cursor:)`** field, not on `entitySearch` itself. The loop therefore read a `nextCursor` it could never use, and exited after one page. **Nothing reported an error** — the collectors logged `Exported 200 dashboards` as a success, so the truncation was invisible in both the log and the archive.

  **How it was caught (2026-08-10):** two unrelated accounts in a customer export reported *exactly* 200 dashboards **and** *exactly* 200 synthetic monitors, while the alert collectors in this same script — which put the cursor in the correct position (`policiesSearch(cursor:)`, `nrqlConditionsSearch(cursor:)`) — returned 336/174 policies and 2,289/2,156 NRQL conditions with no cap. Four round numbers across two accounts and two asset types is not a coincidence; the working alert path was the control.

  **Impact:** any account with more than 200 of a given asset type exported an incomplete archive, and every downstream conversion/deploy-rate metric computed on such an archive used a truncated denominator. **Re-export any account that reported exactly 200 of anything.**

  Fixed in all four collectors — `export_dashboards_for_account` (`:525`), `export_synthetics_for_account` (`:787`), `export_workloads_for_account` (`:905`), `export_service_levels_for_account` (`:1017`). The three that previously ignored a failed query now `log_error` and stop with an explicit **"export is INCOMPLETE"** rather than treating an API failure as a clean end-of-pagination (service levels already did this).

### Known issues

- **`export_entity_tags` has the same truncation, unfixed.** It issues a single `entitySearch` and selects `nextCursor` but has no pagination loop at all, so it caps at one page. Left as-is deliberately: `entity-tags` is one of the 8 `--supplemental` types with zero downstream consumers today (no parsing, no conversion — see the DMA parity backlog), and fixing it means restructuring the function rather than moving an argument. Fix it when supplemental types get real downstream code (M6).
- **The PowerShell port carries the identical bug** — `dma-newrelic-export.ps1` v1.0.2 passes `$cursorArg` to `entitySearch(...)` for dashboards (`:278`) and monitors (`:467`). Not fixed here; the `.ps1` is already behind on supplemental + per-account parity and its in-app download stays hidden until that lands.

## [1.3.4] - 2026-08-07

### Fixed

- **Synthetic monitors export with no usable `locations` field.** `NerdGraph`'s `SyntheticMonitorEntity` has no dedicated locations field — a monitor's run location(s) only ever appear as a `publicLocation` tag (verified live against account 8018100: all 9 monitors carry real location values there, e.g. `["Washington, DC, USA", "Dublin, IE"]`). The export previously wrote `tags` straight through and never lifted this into a proper field, so every exported monitor looked location-less downstream even though the data was present in the archive the whole time — `@dma/newrelic-converter`'s `SyntheticConverter` reads `monitor.locations.map(l => l.label)`, a field this shape never populated. `export_synthetics_for_account()` now post-processes the `tags` array into `locations: [{label: "..."}]` right before writing `monitors.json`, matching the label-based shape the converter already expects (labels get remapped to Dynatrace location IDs at publish time, not export time — see `@dma/newrelic-converter`'s `SyntheticApiMapper.ts`). No GraphQL query change, no new NerdGraph field — the underlying data was already being fetched.

## [1.3.3] - 2026-07-06

### Fixed

- **Service level export: query still failed after the v1.3.1 fix** — `actor.account(id:).serviceLevel` is not a valid field on `Account` at all (confirmed via live NerdGraph introspection against account 8018100: `Cannot query field "serviceLevel" on type "Account"`). Service levels are entities (`type = 'SERVICE_LEVEL'`, `domain = 'EXT'`, concrete GraphQL type `ExternalEntity`) — the entity itself IS the SLI, not a sub-object reachable from the account. Rewrote `export_service_levels_for_account()` to use the same two-phase `entitySearch → entities(guids:)` pattern as `export_dashboards_for_account()`/`export_synthetics_for_account()`/`export_workloads_for_account()`: Phase 1 discovers `SERVICE_LEVEL` entity GUIDs via `entitySearch`; Phase 2 batch-fetches `... on ExternalEntity { serviceLevel { indicators { id name description guid entityGuid createdAt updatedAt events{...} objectives{...} } } }` (introspection confirmed `ServiceLevelDefinition.indicators` is a list — the v1.3.1 query's leaf fields for `events`/`objectives`/`timeWindow.rolling` were already correctly shaped; only the top-level path and one nesting level were wrong). Validated live: account 8018100's 5 real SLOs now export correctly with intact `events` + `objectives`.

## [1.3.2] - 2026-07-06

### Fixed

- **`usage()`/`--help` printed literal `\033[1m` escape codes instead of bold/color text.** The `RED`/`GREEN`/`YELLOW`/`BLUE`/`CYAN`/`WHITE`/`GRAY`/`NC`/`BOLD` variables were defined with single-quoted strings (`RED='\033[0;31m'`) — that stores the four literal characters `\`, `0`, `3`, `3`, not a real ESC byte. `print_color()`/`print_header()` (used everywhere except `usage()`) mask this because they print via `echo -e`, which interprets a literal `\033` as an octal escape. `usage()` prints via a plain `cat <<EOF` heredoc, which does no escape interpretation, so it dumped the raw text. Switched all 9 color variables to ANSI-C quoting (`$'\033[0;31m'`) so they hold a real ESC byte — `cat` now renders correctly, and `echo -e` is unaffected (a real ESC byte passes through untouched). Reported after downloading the script via the DMA New Relic App.

## [1.3.1] - 2026-07-06

### Fixed

- **Service level export: broken GraphQL query.** `export_service_levels_for_account()` requested `events { account { id name } ... }` — the `account` sub-field does not exist on the `events` type in NR's SLI schema, causing a GraphQL schema error (HTTP 200 with `errors` array) on every attempt. Removed the invalid field; all other SLI fields (`validEvents`/`goodEvents`/`badEvents` + `objectives`) are unaffected.
- **Failure masking in `nerdgraph_query()` and `nerdgraph_query_vars()`.** After exhausting retries on repeated GraphQL errors, both functions returned exit code 0 (`return 0`) — indistinguishable from success — so callers wrote `[]` and logged `[OK] 0` even on hard failures. Both now `return 1` (and log `ERROR` instead of `WARN`) so callers can detect and surface the failure. The final-attempt body echo in `nerdgraph_query_vars()` is preserved for diagnostics but now also returns 1.
- **Service level caller now detects query failure.** `export_service_levels_for_account()` checks the return code of `nerdgraph_query` on each page; on failure it logs `ERROR`, writes whatever partial data was collected, and itself returns 1 — preventing the false `[OK] 0 indicators` log line.

## [1.3.0] - 2026-06-30

### Changed

- **One archive per account (was: one combined multi-account archive).** A multi-account run now emits `dma_export_newrelic_<account_id>_<timestamp>.tar.gz` for **each** account, not a single bundle. Rationale: the DMA treats a New Relic account as a Dynatrace-tenant-equivalent (its own org/team/environment — prod vs nonprod), so each account is a distinct migration scope/target and must be imported as its own DMA project. New `create_account_archive()` packages one account: its `account_<id>/` tree + the shared `_systeminfo`/summary/log + a **single-account `manifest.json` sliced from the combined manifest with exact per-account `counts`** (which also sidesteps the multi-account aggregate-`counts` quirk for the shipped output). `main()` loops it per account. No `@dma/newrelic-converter`/app change — each per-account archive is a valid single-account archive (one `account_<id>/` dir) parsed unchanged.

### Known issues (still open)

- The **combined** manifest's top-level `counts` aggregation (jq `reduce ({}; . + $a)` does object-merge/last-wins, not numeric sum) remains buggy, but is now moot for shipped output — per-account archives set `counts` exactly. Fix the combined aggregation if it's ever consumed directly.
- PowerShell `.ps1` lacks both the v1.2.0 supplemental types and the v1.3.0 per-account split.

## [1.2.0] - 2026-06-30

### Added

- **Folded the 8 supplemental object types into the primary exporter (sh only); one tarball.** `dma-newrelic-export.sh` now captures the object types that previously required the standalone `nr-supplemental-export.sh`: AI/incident workflows, AI notification destinations, alert muting rules, NRQL drop rules, log parsing (Grok) rules, lookup tables (placeholder pointing at source CSVs), events-to-metrics rules, and entity tags (tag-filtered). They are written to `account_<id>/supplemental/` inside the existing `dma_export_newrelic_<timestamp>.tar.gz` and recorded under a new `supplemental` block in `manifest.json` (per-type options/flags, per-account `statistics`, flattened `counts`, plus the `entity_tag_filter`). Opt in consistently with the core types: `--all` now captures these 8 along with the 5 core types (so `--all` = the full migration corpus), `--supplemental` enables the whole group, and per-type `--ai-workflows` / `--ai-destinations` / `--muting-rules` / `--drop-rules` / `--log-configs` / `--lookup-tables` / `--events-to-metrics` / `--entity-tags` enable one each; the matching `--no-<type>` and `--no-supplemental` flags subtract from `--all`. New `--tag-key` / `--tag-value` flags control the entity-tag filter (default `team=migration`).
- A new `nerdgraph_query_vars(query, variables)` helper (variables-capable sibling of the existing single-arg `nerdgraph_query`, reusing the same `$GRAPHQL_ENDPOINT`, retry constants, and logging) plus an `account_scoped_query(account_id, body)` string builder support the parameterized supplemental queries. The original single-arg `nerdgraph_query` — the live core-export path — is unchanged.

### Removed

- **`nr-supplemental-export.sh` deleted** — its 8 extractors (v0.2.0) are now part of the primary exporter, so the migration corpus comes from a single script and a single archive. The app's embedded-scripts sync config no longer references it.

### Notes

- The PowerShell port (`dma-newrelic-export.ps1`) does **not** yet include the 8 supplemental object types — that parity work is a separate follow-up.

### Known issues (to fix)

- **🐞 `manifest.json` top-level `counts` aggregate emits all-zeros on real multi-account exports** — both the core `counts` (`dashboards`/`alert_policies`/`synthetic_monitors`/…) **and** the new `supplemental.counts`. Verified on `dma_export_newrelic_20260630T193523Z` (6 accounts): the per-account `statistics` / `supplemental.statistics` blocks are **correct** (e.g. 431 dashboards, 607 synthetics, 522 policies; 440 AI workflows, 572 notification destinations across accounts), but every `counts` value is `0`. The roll-up that should sum `statistics` into `counts` is broken (the core `counts` was already broken pre-combine; the combine's `supplemental.counts` reduce inherits the same problem). **Fix:** populate `counts` by summing the per-account `statistics` (or drop `counts` and have consumers read `statistics`). **Workaround in place downstream:** `dma-newrelic-app` v0.1.90 reads `supplemental.statistics` (summed), not `counts`.

## [1.1.0] - 2026-06-12

### Added

- **`.env` credential support** (sh only). The exporter now loads `NEW_RELIC_USER_API_KEY`, `NEW_RELIC_ACCOUNT_ID`, and `NEW_RELIC_REGION` from a `.env` file (current directory first, then repo root) or from already-exported environment variables. Precedence: CLI flags > process environment > `.env`. The `--api-key` error message now points at the env-var alternative. `.gitignore` gains `.env*` entries so credentials never land in git.
- **`nr-supplemental-export.sh` v0.1.0** — companion extractor covering the 8 NR object types the main exporter does not capture: aiWorkflows (incident routing), notification destinations, muting rules, NRQL drop rules (NR EOL 2026-06-30), log parsing (Grok) rules, lookup tables, events-to-metrics rules, and entity tags. CLI surface mirrors `dma-newrelic-export.sh` for operational consistency.
- **`build-docs.sh`** — pandoc renderer turning `newrelic-export/docs_markdown/*.md` into styled HTML in `newrelic-export/docs_html/` (template and logo tracked; rendered pages git-ignored).

### Fixed

- **`--region` flag now works on macOS default bash (3.2)** (sh only). The argument parser used `REGION="${2^^}"`, a bash 4+ uppercasing expansion that silently does nothing on macOS's `/bin/bash` 3.2, so `--region eu` fell through to the US endpoint. Replaced with a POSIX `tr`-based `to_upper` helper, which the new `NEW_RELIC_REGION` fallback also uses. Verified on bash 3.2.57. Supersedes PR #1 (same fix, different implementation). PowerShell port unaffected (parameter binding is case-insensitive).

## [1.0.3] - 2026-05-08

### Fixed

- **`json_merge_arrays` no longer silently drops large batches** (sh only). The helper used `jq -n --argjson a "$1" --argjson b "$2"` to merge two JSON arrays — `--argjson` passes values via the command line, which is bounded by `ARG_MAX` (~256KB on Linux, ~1MB on macOS). Real-world dashboard exports can return per-batch payloads of several MB once `widget.rawConfiguration` is included, blowing past `ARG_MAX`. The original `2>/dev/null || echo "$1"` fallback then silently returned the first (empty) array, producing an export that reported `Exported 0 dashboards` while the entitySearch-then-batch-fetch logic correctly retrieved 24 dashboard details. Rewrote the helper to pipe both arrays via stdin (`printf | jq -s 'add'`) — no command-line size limit. Same fallback semantics. PowerShell port unaffected (uses native arrays, no shell-arg-size constraint).
- Discovered while exporting an account with 5 terraform-managed dashboards plus their auto-generated child page entities (24 dashboard entities total). Verified post-fix: `Exported 24 dashboards`, tarball size 13KB vs the previous 5KB silent-empty.

## [1.0.2] - 2026-05-05

### Fixed

- **Manifest schema now satisfies `@dma/newrelic-converter` `ManifestParser`.** The DMA New Relic App rejected uploaded archives with `Invalid manifest: Manifest missing "version" field`, then would have rejected for missing `exportedAt`, then `accounts[].region`, then `counts`. The exporter emitted `schema_version`/`export_timestamp`/nested `statistics` and accounts without per-account region. Both `generate_manifest()` (sh) and `Generate-Manifest` (ps1) now emit both naming conventions side-by-side: legacy fields preserved (back-compat for any v1.0.1 reader), plus `version`, `exportedAt`, `accounts[].region`, flattened `counts`, and `files[]` (relative paths under output dir, manifest and log excluded).

## [1.0.1] - 2026-04-22

### Fixed

- **NerdGraph `entitySearch` schema compatibility** — `entitySearch.results.entities` returns `*EntityOutline` types, not the full entity types. Spreading `... on DashboardEntity`/`SyntheticMonitorEntity`/`WorkloadEntity` against the outline union silently returned no fields. Reworked dashboard, synthetic monitor, workload, and service-level indicator exports into a two-phase fetch: `entitySearch` enumerates GUIDs, then `actor.entities(guids:)` (batched at 25 per call) retrieves full details.
- **Service level indicators now discoverable** — SLIs live on `Entity.serviceLevel.indicators`, not on `Account.serviceLevel`. Rewrote the SLI export to probe all entities in an account and collect any that expose an SLI.
- **RBAC export failing with "filter required"** — `customerAdministration.users` now requires `filter: { authenticationDomainId: { eq: ... } }` and `customerAdministration.groups` requires `filter: { organizationId: { eq: ... } }`. Response collection renamed from `users`/`groups` to `items`. Script now discovers the organization id and iterates auth domains before fetching users.
- **Alert NRQL condition query schema** — removed interface-level queries for `terms`/`signal`/`valueFunction`/`violationTimeLimitSeconds` that are only valid on concrete `AlertsNrqlStaticCondition`/`AlertsNrqlBaselineCondition` types. Query now reads only `AlertsNrqlCondition` interface fields; concrete-type detail can be added once each type's schema is verified against live NerdGraph.
- **Empty GraphQL argument lists rejected** — `policiesSearch()` and `nrqlConditionsSearch()` with empty parens returned parse errors. First-page calls now omit the parens entirely.
- **`head -n -N` incompatible with macOS/BSD coreutils** — HTTP response splitting in `nerdgraph_query` replaced `head -n -1` with `sed '$d'` so the Bash script works on macOS.
- **`log_info` and `log_debug` polluting stdout** — helper functions that are invoked inside `$(...)` captures were writing logs to stdout, which got captured into JSON strings. All log functions now route to stderr.
- **Staging directory deleted before final log lines** — `rm -rf "$OUTPUT_DIR"` moved from `create_archive` to the tail of `main()` so completion logging runs before cleanup.
- **PowerShell strict-mode property access errors** — `$response.errors` now probed via `psobject.Properties['errors']` before read; `$_.Exception.Response?.StatusCode?.value__` replaced with a `try/catch` cast for PowerShell 5.1 compatibility.
- **PowerShell `$AccountIdList` collapsing to scalar** — forced array context with `@(...)` around the split so a single comma-less account value doesn't break `.Count` under `Set-StrictMode`.
- **PowerShell JSON serialization of single-item arrays** — `Save-Json` now normalizes empty/single/multi-item collections explicitly (using `-AsArray` for single items) so PowerShell and Bash archives stay byte-compatible.

### Added

- `ENTITY_FETCH_BATCH` / `$EntityFetchBatch` constant (25) — documented batch size for `actor.entities(guids:)` calls.

## [1.0.0] - 2026-04-21

### Added
- Initial release of DMA New Relic Export tool
- Bash export script (`dma-newrelic-export.sh`) for Linux/macOS
- PowerShell export script (`dma-newrelic-export.ps1`) for Windows and cross-platform
- NerdGraph (GraphQL) API integration with cursor-based pagination
- Dashboard export including widget definitions, NRQL queries, and layout
- Alert policy and NRQL condition export with full threshold and signal configuration
- Notification destinations, channels, and AI workflow export
- Synthetic monitor export (browser and scripted API monitors)
- Workload export with entity scope and account relationships
- Service level indicator/objective export
- User and group (RBAC) export via `customerAdministration` API (opt-in)
- Usage analytics generation via NRQL audit queries (opt-in):
  - `dashboard_views_top100.json` — Top viewed dashboards (90 days)
  - `alerts_most_fired.json` — Most fired alert conditions (90 days)
  - `users_most_active.json` — Most active users (90 days)
  - `ingest_by_data_type.json` — Data ingestion by event type (30 days)
- US and EU region support
- Automatic account discovery when no `--accounts` specified
- Retry logic with exponential backoff for API failures
- 50ms rate limiting between paginated requests
- `manifest.json` generation with per-account export statistics
- Human-readable `dma-env-summary.md` with migration guidance
- `--anonymize` flag for producing a second SHA-256-masked export archive
- `--debug` verbose logging mode
- Schema version 1.0 export archive format
- Full documentation suite:
  - `docs_markdown/README-NEWRELIC.md` — Setup guide and prerequisites
  - `docs_markdown/EXPORT-SCHEMA.md` — Archive format specification
  - `docs_markdown/SCRIPT-GENERATED-ANALYTICS-REFERENCE.md` — Analytics files reference
