# Export Archive Schema — v1.0

Specification for the `.tar.gz` archive produced by the DMA New Relic Export scripts.

---

## Archive Naming

```
dma_export_newrelic_YYYYMMDDTHHMMSSZ.tar.gz
```

Example: `dma_export_newrelic_20260421T140523Z.tar.gz`

When `--anonymize` is used, a second masked archive is produced:

```
dma_export_newrelic_20260421T140523Z_masked.tar.gz
```

---

## Archive Structure

```
dma_export_newrelic_TIMESTAMP/
├── manifest.json                          # Master index (always present)
├── dma-env-summary.md              # Human-readable summary (always present)
├── export.log                             # Execution log (always present)
├── _systeminfo/
│   ├── environment.json                   # Host and script metadata
│   └── accounts.json                      # All accessible accounts
├── _rbac/                                 # Only with --rbac
│   ├── users.json
│   └── groups.json
└── account_<ACCOUNT_ID>/                  # One directory per exported account
    ├── dashboards/                        # Only with --dashboards or --all
    │   └── dashboards.json
    ├── alerts/                            # Only with --alerts or --all
    │   ├── policies.json
    │   ├── nrql_conditions.json
    │   ├── translated_conditions.json     # v1.4.0
    │   ├── compound_conditions.json       # v1.4.0
    │   ├── legacy_channels.json           # v1.4.0
    │   └── notification_channels.json
    ├── synthetics/                        # Only with --synthetics or --all
    │   ├── monitors.json
    │   ├── private_locations.json         # v1.4.0
    │   ├── secure_credentials.json        # v1.4.0
    │   └── downtimes.json                 # v1.4.0
    ├── supplemental/                      # Only with --all, --supplemental or --<type>
    │   ├── ...                            # The 8 types of v1.2.0
    │   ├── logDataPartitionRules.json     # v1.4.0, --data-partitions
    │   ├── logObfuscation.json            # v1.4.0, --log-obfuscation
    │   ├── pipelineCloudRules.json        # v1.4.0, --pipeline-cloud-rules
    │   ├── keyTransactions.json           # v1.4.0, --key-transactions
    │   └── browserApplications.json       # v1.4.0, --browser-apps
    ├── workloads/                         # Only with --workloads or --all
    │   └── workloads.json
    ├── service_levels/                    # Only with --service-levels or --all
    │   └── indicators.json
    └── _usage_analytics/                  # Only with --usage
        ├── dashboard_views_top100.json
        ├── alerts_most_fired.json
        ├── users_most_active.json
        └── ingest_by_data_type.json
```

---

## manifest.json

Master index file. Always present.

```json
{
  "schema_version": "1.0",
  "export_tool_version": "1.0.0",
  "export_tool": "dma-newrelic-export",
  "export_timestamp": "2026-04-21T14:05:23Z",
  "export_end_timestamp": "2026-04-21T14:07:41Z",
  "export_complete": false,
  "incomplete": [
    "account_1234567/alerts/policies.json: policy page 2 failed after retries; later pages not read",
    "account_1234567/alerts/legacy_channels.json: policies.json is incomplete, so channels linked only to the missing policies are left out"
  ],
  "source_system": {
    "platform": "New Relic",
    "region": "US",
    "account_ids": ["1234567", "8901234"]
  },
  "export_options": {
    "dashboards": true,
    "alerts": true,
    "synthetics": true,
    "synthetic_scripts": false,
    "workloads": true,
    "service_levels": true,
    "rbac": false,
    "usage_analytics": false
  },
  "statistics": {
    "accounts": 2,
    "account_1234567": {
      "dashboards": 142,
      "alert_policies": 23,
      "nrql_conditions": 87,
      "synthetic_monitors": 34,
      "workloads": 5,
      "service_level_indicators": 12,
      "translated_conditions": 31,
      "compound_conditions": 2,
      "legacy_channels": 4,
      "synthetic_downtimes": 3,
      "synthetic_private_locations": 1,
      "synthetic_secure_credentials": 6,
      "synthetic_monitors_with_content": 9
    },
    "account_8901234": {
      "dashboards": 67,
      "alert_policies": 11,
      "nrql_conditions": 44,
      "synthetic_monitors": 8,
      "workloads": 2,
      "service_level_indicators": 3
    }
  },
  "accounts": [
    { "id": 1234567, "name": "Production" },
    { "id": 8901234, "name": "Staging" }
  ]
}
```

The seven counts after `service_level_indicators` were added in v1.4.0. Each is 0 when its file is absent. The flat
`counts` block sums every account's statistics. `synthetic_monitors_with_content` counts monitors that carry `steps`
or `script`. The `supplemental` block holds `options` (one flag per supplemental type, including the v1.4.0
`log_data_partition_rules`, `log_obfuscation`, `pipeline_cloud_rules`, `key_transactions` and `browser_applications`)
and per-account `statistics` (with `log_data_partition_rules`, `log_obfuscation_rules`, `pipeline_cloud_rules`,
`key_transactions` and `browser_applications`).

`export_complete` and `incomplete` (bash, added in v1.5.0) are always present. `export_complete` is
`true` and `incomplete` is `[]` when every collector read all of its data. Otherwise `incomplete` has one string per
problem, `<path in the archive>: <reason>`, for this archive's account and for the shared `_systeminfo/` and `_rbac/`
files. A problem is a page or batch that failed after 3 attempts, a cursor that NerdGraph returned twice, a query that
returned errors, a permission denial, or the 100-page limit of the legacy channel export. The listed file is still
written, with what was read (or an empty list of its usual shape), so `incomplete` says which counts are too low. The
script also exits with code 3 and lists the same problems in `dma-env-summary.md`.

---

## _systeminfo/environment.json

```json
{
  "export_timestamp": "2026-04-21T14:05:23Z",
  "export_tool": "dma-newrelic-export",
  "export_tool_version": "1.0.0",
  "host": {
    "os": "Linux",
    "os_version": "#1 SMP ...",
    "hostname": "export-host-01"
  }
}
```

---

## _systeminfo/accounts.json

Array of all New Relic accounts accessible to the API key.

```json
[
  { "id": 1234567, "name": "Production" },
  { "id": 8901234, "name": "Staging" },
  { "id": 5678901, "name": "Development" }
]
```

---

## account_ACCOUNTID/dashboards/dashboards.json

Array of dashboard entities from NerdGraph `entitySearch(type='DASHBOARD')`.

```json
[
  {
    "guid": "MTIzNDU2N3xWSVp8REFTSEJPQVJEFDE",
    "name": "Application Overview",
    "description": "Golden signals for the checkout services",
    "accountId": 1234567,
    "createdAt": "2024-03-15T10:22:00Z",
    "updatedAt": "2025-11-02T08:45:00Z",
    "permissions": "PUBLIC_READ_WRITE",
    "owner": {
      "email": "user@example.com",
      "userId": 4567890
    },
    "variables": [
      {
        "name": "appName",
        "title": "Application",
        "type": "NRQL",
        "isMultiSelection": true,
        "replacementStrategy": "STRING",
        "defaultValues": [{ "value": { "string": "checkout-api" } }],
        "items": null,
        "nrqlQuery": {
          "accountIds": [1234567],
          "query": "SELECT uniques(appName) FROM Transaction"
        },
        "options": {
          "excluded": false,
          "hiddenOnVariablesBar": false,
          "ignoreTimeRange": false,
          "showApplyAction": false
        }
      }
    ],
    "pages": [
      {
        "guid": "MTIzNDU2N3xWSVp8REFTSEJPQVJEFDE_page1",
        "name": "Overview",
        "description": null,
        "widgets": [
          {
            "id": "widget-1",
            "title": "Transaction Throughput",
            "layout": { "row": 1, "column": 1, "height": 3, "width": 4 },
            "visualization": { "id": "viz.line" },
            "rawConfiguration": {
              "nrqlQueries": [
                {
                  "accountIds": [1234567],
                  "query": "SELECT rate(count(*), 1 minute) FROM Transaction TIMESERIES"
                }
              ]
            }
          }
        ]
      }
    ],
    "tags": [
      { "key": "team", "values": ["platform"] }
    ]
  }
]
```

`description` (dashboard level) and `variables` are exported since v1.3.8 (`.ps1`
v1.0.5); earlier archives lack both. Widget NRQL keeps its `{{name}}`
placeholders, and `variables[].name` is what they refer to.

| Field | Values / notes |
|-------|----------------|
| `type` | `NRQL` (options come from `nrqlQuery`), `ENUM` (options are `items[]`, each `{title, value}`), `STRING` (free text) |
| `replacementStrategy` | `DEFAULT`, `IDENTIFIER`, `NUMBER`, `STRING` — how the selected value is substituted into NRQL |
| `isMultiSelection` | `true` when more than one value can be selected |
| `defaultValues[].value.string` | Default selection(s); empty when there is none |
| `options` | `excluded`, `hiddenOnVariablesBar`, `ignoreTimeRange`, `showApplyAction` |

Since v1.3.9 (`.ps1` v1.0.6), if the dashboard query fails with `variables`, the export retries without them and logs `Dashboard detail query failed with variables — retrying without them`; those dashboards have no `variables` field.

---

## account_ACCOUNTID/alerts/policies.json

```json
[
  {
    "id": "123456",
    "name": "Production Critical",
    "incidentPreference": "PER_CONDITION_AND_TARGET"
  }
]
```

`incidentPreference` values: `PER_POLICY`, `PER_CONDITION`, `PER_CONDITION_AND_TARGET`

---

## account_ACCOUNTID/alerts/nrql_conditions.json

```json
[
  {
    "id": "7890123",
    "name": "High Error Rate",
    "type": "STATIC",
    "enabled": true,
    "description": "Fires when error rate exceeds 5% for 5 minutes",
    "policyId": "123456",
    "runbookUrl": "https://wiki.example.com/runbooks/high-error-rate",
    "nrql": {
      "query": "SELECT percentage(count(*), WHERE error IS true) FROM Transaction WHERE appName = 'my-app'"
    },
    "signal": {
      "aggregationWindow": 60,
      "aggregationMethod": "EVENT_FLOW",
      "aggregationDelay": null,
      "aggregationTimer": null,
      "fillOption": "NONE",
      "fillValue": null,
      "slideBy": null,
      "evaluationDelay": null
    },
    "terms": [
      {
        "threshold": 5.0,
        "thresholdDuration": 300,
        "thresholdOccurrences": "ALL",
        "operator": "ABOVE",
        "priority": "CRITICAL"
      }
    ],
    "violationTimeLimitSeconds": 86400,
    "expiration": {
      "closeViolationsOnExpiration": true,
      "expirationDuration": 3600,
      "openViolationOnExpiration": false
    }
  }
]
```

`type` is `STATIC`, `BASELINE` or `OUTLIER`. Type-specific fields:

- **`BASELINE`** adds `baselineDirection` (`UPPER_ONLY`, `LOWER_ONLY`, `UPPER_AND_LOWER`). Its
  `terms[].threshold` is a number of **standard deviations from the baseline**, not a value of the
  query result. Do not convert it as a static threshold.
- **`OUTLIER`** adds `expectedGroups` and `openViolationOnGroupOverlap`.

`terms`, `signal`, `type`, `runbookUrl` and `violationTimeLimitSeconds` are exported from
v1.3.7 (`.ps1` v1.0.3). Earlier archives lack them, so every threshold reads as missing.

---

## account_ACCOUNTID/alerts/translated_conditions.json (v1.4.0)

Every alert condition that is not an NRQL condition (APM, Browser, Mobile, Infrastructure, Synthetics and
multi-location conditions), in the NRQL form that NerdGraph's `asNrqlConditionsSearch` returns. Each item has the
`nrql_conditions.json` shape (`nrql`, `terms`, `signal`, `expiration`) plus `sourceProduct` (`APM`, `BROWSER`,
`INFRASTRUCTURE`, `MOBILE`, `SERVERS` or `SYNTHETICS`). NRQL conditions are not repeated here. An infrastructure
"host not reporting" condition has empty `terms`, because its threshold is a silence duration.

## account_ACCOUNTID/alerts/compound_conditions.json (v1.4.0)

An array of compound conditions: `id`, `name`, `description`, `enabled`, `policyId`, `triggerExpression`,
`thresholdDuration`, `facetMatchingBehavior`, `runbookUrl`, `titleTemplate`, `entityGuid` and `componentConditions`
(`alias`, `id`). Component ids are NRQL condition ids from `nrql_conditions.json`; `triggerExpression` refers to them
by alias.

## account_ACCOUNTID/alerts/legacy_channels.json (v1.4.0)

Legacy alert channels, read from REST API v2 (they are not in NerdGraph):

```json
{
  "complete": true,
  "channels": [
    { "id": 111, "name": "ops-slack", "type": "slack",
      "configuration": { "url": "***REDACTED***", "channel": "#ops" },
      "links": { "policy_ids": [222] } }
  ],
  "unattributed_channels": 1,
  "_note": "..."
}
```

A channel is written only when one of its `policy_ids` is a policy in this account's `policies.json`. Channels linked
to no policy are counted in `unattributed_channels`, not written. Every configuration value is redacted except
`payload_type`, `payload`, `include_json_attachment`, `channel`, `recipients`, `teams`, `tags` and `region`;
`base_url` keeps only its scheme and host. `complete` is `false` when a page failed, when the export stopped at its
100-page limit, or when `policies.json` is incomplete (channels of the missing policies are then missing too).

---

## account_ACCOUNTID/alerts/notification_channels.json

```json
{
  "destinations": [
    {
      "id": "dest-uuid-1",
      "name": "PagerDuty Production",
      "type": "PAGERDUTY_ACCOUNT_INTEGRATION",
      "status": "DEFAULT",
      "isUserAuthenticated": false,
      "properties": [
        { "key": "service_key_id", "value": "pd-service-key-abc123" }
      ]
    }
  ],
  "channels": [
    {
      "id": "channel-uuid-1",
      "name": "PagerDuty Production Channel",
      "type": "PAGERDUTY_ACCOUNT_INTEGRATION",
      "destinationId": "dest-uuid-1",
      "product": "ALERTS",
      "status": "DEFAULT"
    }
  ]
}
```

---

## account_ACCOUNTID/synthetics/monitors.json

```json
[
  {
    "guid": "MTIzNDU2N3xU...",
    "name": "Production API Health Check",
    "accountId": 1234567,
    "monitorType": "SIMPLE_API",
    "period": "EVERY_5_MINUTES",
    "status": "ENABLED",
    "locations": [
      { "label": "Washington, DC, USA", "type": "public" },
      { "label": "Minion A", "type": "private" }
    ],
    "tags": [
      { "key": "env", "values": ["production"] }
    ]
  }
]
```

`locations` is built from the monitor's `publicLocation` and `privateLocation` tags, because NerdGraph has no locations field on `SyntheticMonitorEntity`: public entries first, then private, each with its `type`. A monitor with neither tag has `locations: []`. Bash has written `locations` since v1.3.4 (both tags and `type` since v1.3.6); the `.ps1` since v1.0.7.

`monitorType` values: `SIMPLE`, `BROWSER`, `SCRIPT_BROWSER`, `SCRIPT_API`, `SIMPLE_API`, `CERT_CHECK`, `BROKEN_LINKS`

`period` values: `EVERY_MINUTE`, `EVERY_5_MINUTES`, `EVERY_10_MINUTES`, `EVERY_15_MINUTES`, `EVERY_30_MINUTES`, `EVERY_HOUR`, `EVERY_6_HOURS`, `EVERY_12_HOURS`, `EVERY_DAY`

Since v1.4.0 a monitor can carry two more fields:

- `steps` (`STEP_MONITOR` only): the ordered steps, each with `ordinal`, `type` and `values`. Always exported with `--synthetics`.
- `script` (`SCRIPT_API` and `SCRIPT_BROWSER` only): the script text. Exported **only with `--synthetic-scripts`**. Scripts can hold customer logic, so `--all` does not include them.

---

## account_ACCOUNTID/synthetics/private_locations.json (v1.4.0)

An array of private locations: `guid`, `name`, `accountId` and `tags`. The tags hold `locationId`, `minionCount`,
`shared` and `verifiedScriptExecution`. The key that minions authenticate with is never requested.

## account_ACCOUNTID/synthetics/secure_credentials.json (v1.4.0)

An array of `guid`, `name`, `accountId`, `secureCredentialId`, `description` and `updatedAt`. Monitors refer to a
credential by name (`$secure.NAME`), so the target needs the same names. No value is ever requested; the API cannot
return one.

## account_ACCOUNTID/synthetics/downtimes.json (v1.4.0)

An array of monitor downtimes: `guid`, `name`, `accountId`, the schedule taken from the tags (`type`, `weekDay`,
`startTime`, `endTime`, `timezone` for a weekly downtime), the raw `tags`, and the monitors each downtime covers.

---

## account_ACCOUNTID/workloads/workloads.json

```json
[
  {
    "guid": "MTIzNDU2N3xXTHxXT1JLTE9BRHwx",
    "name": "E-commerce Platform",
    "accountId": 1234567,
    "createdAt": "2024-06-01T09:00:00Z",
    "updatedAt": "2025-10-15T14:30:00Z",
    "permalink": "https://one.newrelic.com/workloads/...",
    "tags": [
      { "key": "team", "values": ["ecommerce"] }
    ],
    "description": "Customer-facing checkout path",
    "entitySearchQueries": [
      { "id": "1001", "query": "type IN ('APPLICATION', 'SERVICE') AND tags.team = 'ecommerce'" }
    ],
    "entityGuids": ["MTIzNDU2N3xBUE18QVBQTElDQVRJT058MTIz"],
    "scopeAccounts": {
      "accountIds": [1234567, 8901234]
    },
    "statusConfig": {
      "automatic": {
        "enabled": true,
        "rules": [
          {
            "id": "2001",
            "entities": [],
            "entitySearchQueries": [{ "id": "3001", "query": "type = 'APPLICATION'" }],
            "rollup": { "strategy": "WORST_STATUS_WINS", "thresholdType": null, "thresholdValue": null }
          }
        ],
        "remainingEntitiesRule": {
          "rollup": { "groupBy": "ENTITY_TYPE", "strategy": "BEST_STATUS_WINS", "thresholdType": null, "thresholdValue": null }
        }
      },
      "static": []
    }
  }
]
```

The first six fields come from the `WorkloadEntity` (metadata only). The rest are
merged in by `guid` from `actor.account(id).workload.collection(guid:)`, since v1.3.9
(`.ps1` v1.0.6):

| Field | Notes |
|-------|-------|
| `description` | `null` when the workload has none |
| `entitySearchQueries` | Membership queries, `[{id, query}]`; `[]` when the workload is defined only by static entities |
| `entityGuids` | Statically added members (from `entities[].guid`); `[]` when none |
| `scopeAccounts.accountIds` | Accounts the workload's queries search |
| `statusConfig` | Health rules: `automatic` (rules plus a rule for the remaining entities) and/or `static` (a fixed status). `automatic.rules[].rollup` has `strategy`, `thresholdType`, `thresholdValue`; `automatic.remainingEntitiesRule.rollup` also has `groupBy` |

Definitions are fetched in batches of 25. If a batch fails, each workload in it is fetched on its own. A workload whose definition cannot be fetched is logged (`N workload(s) exported WITHOUT entity queries or status rules (no definition returned)`) and keeps `entitySearchQueries: []`, `entityGuids: []` and `null` for the rest. Archives before v1.3.9 have metadata only: v1.3.8 (`.ps1` v1.0.5) selected `remainingEntitiesRule { remainingEntitiesRuleRollup }`, which is not in the NerdGraph schema (the field is `rollup`), so its definitions query always failed. The `entitySearchQuery` string documented here earlier was never produced.

---

## account_ACCOUNTID/service_levels/indicators.json

```json
[
  {
    "id": "sli-uuid-1",
    "name": "Checkout API Availability",
    "description": "99.9% of checkout requests succeed",
    "slug": "checkout-availability",
    "entityGuid": "MTIzNDU2N3xBUE18QVBQTElDQVRJT058...",
    "createdAt": "2024-09-01T00:00:00Z",
    "updatedAt": "2025-11-30T00:00:00Z",
    "events": {
      "accountId": 1234567,
      "validEvents": {
        "from": "Transaction",
        "where": "appName = 'checkout-service'"
      },
      "goodEvents": {
        "from": "Transaction",
        "where": "appName = 'checkout-service' AND error IS false"
      },
      "badEvents": null
    },
    "objectives": [
      {
        "name": "99.9% availability",
        "description": null,
        "target": 99.9,
        "timeWindow": {
          "rolling": {
            "count": 7,
            "unit": "DAY"
          }
        }
      }
    ]
  }
]
```

---

## _rbac/users.json

Only present with `--rbac`.

```json
[
  {
    "id": "user-uuid-1",
    "name": "Jane Smith",
    "email": "jane.smith@example.com",
    "timeZone": "America/New_York",
    "type": {
      "id": "0",
      "displayName": "Full platform"
    }
  }
]
```

---

## _rbac/groups.json

Only present with `--rbac`.

```json
[
  {
    "id": "group-uuid-1",
    "displayName": "Platform Engineers",
    "users": {
      "users": [
        { "id": "user-uuid-1", "name": "Jane Smith", "email": "jane.smith@example.com" }
      ]
    },
    "roles": {
      "roles": [
        { "roleId": "role-1", "name": "All Product Admin", "type": "ORGANIZATION", "accountId": null }
      ]
    }
  }
]
```

---

## _usage_analytics/ Files

Only present with `--usage`. See [SCRIPT-GENERATED-ANALYTICS-REFERENCE.md](SCRIPT-GENERATED-ANALYTICS-REFERENCE.md) for full descriptions.

| File | NRQL Source | Time Range |
|---|---|---|
| `dashboard_views_top100.json` | `NrAuditEvent WHERE actionIdentifier = 'dashboard.view'` | 90 days |
| `alerts_most_fired.json` | `NrAiIncident` | 90 days |
| `users_most_active.json` | `NrAuditEvent` | 90 days |
| `ingest_by_data_type.json` | `NrConsumption` | 30 days |

---

## account_ACCOUNTID/supplemental/ — v1.4.0 types

| File | Flag | Content |
|---|---|---|
| `logDataPartitionRules.json` | `--data-partitions` | Array of log data-partition rules |
| `logObfuscation.json` | `--log-obfuscation` | `{expressions, rules}`. Reading them needs a role with log obfuscation permission; a denial is recorded in `_error` and the export goes on |
| `pipelineCloudRules.json` | `--pipeline-cloud-rules` | `{rules}`: pipeline cloud rules scoped to this account (they replace NRQL drop rules) |
| `keyTransactions.json` | `--key-transactions` | Array of APM key transactions with `metricName`, `apdexTarget` and `browserApdexTarget` |
| `browserApplications.json` | `--browser-apps` | Array of browser (RUM) application entities with their settings |

---

## Anonymized Archive

When `--anonymize` is used, a second archive is produced with these transformations:

| Field | Transformation |
|---|---|
| User emails | SHA-256 hash (first 16 chars) |
| Dashboard names | SHA-256 hash prefix |
| Account names | `account_<SHA-256[:8]>` |
| Hostnames | `host_<SHA-256[:8]>` |
| NRQL queries | Preserved (contains no PII by convention) |
| GUIDs | Preserved (opaque identifiers) |

The same value always maps to the same hash within a single export run, preserving relationships for analysis.
