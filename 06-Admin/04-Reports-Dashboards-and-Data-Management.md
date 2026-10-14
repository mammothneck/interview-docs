# 04 – Reports, Dashboards & Data Management

> Developers are expected to know reporting well enough to (a) design data models that are reportable, (b) answer "why can't I report on X", and (c) handle data quality and large-data-volume (LDV) performance.
> Tags: **[Basic] [Intermediate] [Advanced]**

---

## Table of Contents

1. [Report Types](#1-report-types) – Q1–Q7
2. [Report Formats & Features](#2-report-formats--features) – Q8–Q21
3. [Dashboards](#3-dashboards) – Q22–Q29
4. [Reporting Snapshots & Historical Data](#4-reporting-snapshots--historical-data) – Q30–Q33
5. [Data Quality, Duplicate & Matching Rules](#5-data-quality-duplicate--matching-rules) – Q34–Q42
6. [Data Skew](#6-data-skew) – Q43–Q48
7. [Large Data Volumes (LDV)](#7-large-data-volumes-ldv) – Q49–Q60
8. [Backup, Archival & Storage](#8-backup-archival--storage) – Q61–Q65

---

## 1. Report Types

### Q1. What is a report type? [Basic]

A template defining **which objects (primary + related) and fields** are available to a report, and the record set relationship (**"with"** = inner join, **"with or without"** = outer join). Every report is built on exactly one report type.

- **Standard report types**: auto-created for standard objects and for custom objects (with "Allow Reports") and their MD/lookup relationships.
- **Custom report types (CRT)**: admin-defined.

---

### Q2. When do you need a custom report type? [Intermediate]

- Show "A **with or without** B" combos not available in standard types (e.g., *Students with or without Applications*).
- Up to **4 levels** of objects (A → B → C → D) following relationships.
- Add fields via **lookup** from related objects (up to ~1,000 fields? — the "Add fields related via lookup" feature lets you pull parent fields).
- Control field layout/labels per report type for usability.
- Report on objects that have no standard report type in combination (e.g., custom junction with both parents).
- Report on **Activities with custom objects**, **Files**, **Field history** combos, etc.

---

### Q3. Explain "A with B" vs "A with or without B". [Basic]

| Option | SQL analogy | Example |
|---|---|---|
| A **with** at least one B | INNER JOIN | Accounts with Opportunities → only accounts having opps |
| A **with or without** B | LEFT OUTER JOIN | Accounts with or without Opportunities → all accounts; opp columns blank if none |

To find "A **without** B" (e.g., accounts with no opportunities), use **"with or without"** report type + a **cross filter** "Accounts *without* Opportunities", or a filter on a blank B field.

---

### Q4. What's a cross filter? [Intermediate]

A report filter on related records: "Accounts **with** Cases" / "Accounts **without** Cases", optionally with sub-filters (e.g., without Cases where Status = Open). Up to 3 cross filters per report. Very useful for "find X lacking Y" (e.g., Students without Enrollment this term).

---

### Q5. A user says a field isn't available in the report builder. Why? [Intermediate]

1. Field not added to the **custom report type** layout (new fields aren't auto-added to CRTs!).
2. User lacks **FLS** read.
3. Wrong report type (field on an object not in the type).
4. Field type not reportable in that context (e.g., long text area can't be filtered/grouped; some encrypted fields restrictions).
5. Object "Allow Reports" unchecked.

---

### Q6. Can a report type's primary object be changed after saving? [Basic]

No. The primary object can't be changed once the CRT is saved. You can add/remove secondary objects (with restrictions if reports use them) and change deployment status (In Development hides it from users).

---

### Q7. Can you report across unrelated objects? [Intermediate]

Not directly. Options: **joined reports** (blocks share a common parent/"common fields"), custom report type via a shared parent, **CRM Analytics** (Tableau CRM) dataflows/recipes, **Data Cloud** + Tableau, or a custom LWC aggregating via Apex.

---

## 2. Report Formats & Features

### Q8. What are the report formats? [Basic]

| Format | Description | Use |
|---|---|---|
| **Tabular** | Simple list (like a spreadsheet) | Exports, lists; can be used in dashboards only when row-limited (with limit + sort) |
| **Summary** | Grouped by rows (up to 3 levels) with subtotals | Most common; charts |
| **Matrix** | Grouped by rows **and** columns (up to 2 each) | Cross-tab: Cases by Status × Priority |
| **Joined** | Multiple report blocks (up to 5), each with its own report type & filters, grouped by common fields | Compare related datasets side by side (e.g., Opportunities and Cases per Account) |

---

### Q9. How many rows does a report display? [Basic]

Lightning report run page displays up to **2,000 rows** (more via export "Details Only"). Dashboards source report charts use aggregated data. Printable view/export can produce more rows (export limits apply).

---

### Q10. What is a bucket field? [Intermediate]

A report-level field that **categorizes** values without creating a custom field: e.g., bucket `Amount` into Small (<10k)/Medium/Large, or group picklist values ("Engineering" = CSE + ECE + IT branches). Supports numeric, picklist, and text types. Limit: ~5 bucket fields per report, ~20 buckets per field. Bucket fields exist only in that report.

---

### Q11. What are summary formulas (custom summary formulas)? [Intermediate]

Formulas calculated on **summary-level** values (sums, averages, counts) at grouping levels. Examples:
```text
/* Win rate */
Opportunity.Closed_Won_Count__c:SUM / RowCount

/* % of grand total */
RowCount / PARENTGROUPVAL(RowCount, GRAND_SUMMARY)

/* Month-over-month change */
AMOUNT:SUM - PREVGROUPVAL(AMOUNT:SUM, CLOSE_DATE)
```
- `PARENTGROUPVAL` – value from a parent grouping.
- `PREVGROUPVAL` – value from the previous group (trend).
- Up to ~5 summary formulas per report (more in Lightning? — treat limits as "a handful"; verify).

---

### Q12. What is a row-level formula? [Intermediate]

A formula evaluated **per row** in the report (e.g., days between created and closed: `CLOSED_DATE - CREATED_DATE`). Lightning reports allow **one** row-level formula per report. Useful to avoid creating custom formula fields for one-off analysis.

---

### Q13. What are report filters and filter logic? [Basic]

- Standard filters (Show Me: My/My team's/All; Date field & range).
- Field filters with operators (equals, contains, starts with, greater than, includes for multi-select).
- **Filter logic**: `(1 AND 2) OR 3`.
- **Relative date** values (`LAST_N_DAYS:30`, `THIS_FISCAL_QUARTER`).
- **Cross filters**, **row limit filters** (Top N for tabular), **field-to-field filters** (compare two fields, e.g., `Close Date > Last Modified Date`) available in Lightning.

---

### Q14. What are joined reports good for and limitations? [Intermediate]

Good for: side-by-side comparisons from different report types grouped by a common field (e.g., Accounts: Opportunities block + Cases block + Activities block).

Limitations: up to 5 blocks; grouping only on fields common to all report types; some features (e.g., bucket fields per block support, cross-block formulas exist but are limited, conditional formatting, row-level formulas) are restricted; can be used as dashboard source with limitations (charts supported for joined reports in Lightning with constraints).

---

### Q15. What is conditional formatting in reports? [Basic]

Highlights summary values with colors based on ranges (e.g., red if Win Rate < 20%). Available for summary/matrix reports on summary fields (and on rows in Lightning).

---

### Q16. How do report subscriptions work? [Basic]

Users subscribe to receive the report via email on a schedule, optionally only when conditions are met (e.g., Record Count > 0). Run as the subscriber (their data access). Limits on number of subscriptions per user (e.g., 7 report subscriptions in Lightning, editions vary — verify).

---

### Q17. What is "Historical Trend Reporting"? [Intermediate]

Enable for Opportunities, Cases, Forecasting items, and up to a few custom objects; tracks up to 8 fields' daily values for the past 3 months; build "Historical Trending" report types to see how values changed (e.g., pipeline changes week over week).

---

### Q18. Report data security: does a report show data the user can't access? [Basic]

No. Reports always run as the **viewer** (except dashboard "run as specified user"): record sharing + FLS apply. Report **folder** sharing (Viewer/Editor/Manager) controls access to the report definition only.

---

### Q19. What's the difference between Report folder access levels? [Basic]

| Access | Can |
|---|---|
| Viewer | Run reports, view |
| Editor | Viewer + edit/move reports in folder |
| Manager | Editor + share folder, rename, delete |

Folders shared with users, groups, roles, roles & subordinates. **Private reports** folder is personal (admins can access private reports via "Manage All Private Reports" permission? — admins with appropriate permissions can view/manage private reports in Lightning).

---

### Q20. How can you report on fields from a grandparent or lookup? [Basic]

In a custom report type, click **"Add fields related via lookup"** to add fields from parent objects (via lookups, up to several levels) without adding the objects as related objects.

---

### Q21. Can you report on field history? [Basic]

Yes — when field history tracking is enabled, an "[Object] History" report type is available (standard objects/custom objects). Shows old/new values, edited by, date. Retention 18 months (unless Field Audit Trail).

---

## 3. Dashboards

### Q22. What is a dashboard and what components exist? [Basic]

A visual display of key metrics from **source reports**. Components: bar, column, stacked, line, donut, pie, funnel, scatter, gauge, metric, table, Lightning tables (with up to several columns from report). Each component has its own source report (summary/matrix, or tabular with row limit), except **Visualforce/LWC components** in Classic/limited contexts.

---

### Q23. What is a dynamic dashboard? [Intermediate]

A dashboard that runs as the **logged-in user** ("Run as: The dashboard viewer") so each viewer sees data per their own access. Contrast:

| Running User | Behavior |
|---|---|
| Specified user (static) | All viewers see data as that user sees it — **can expose data** viewers normally can't see |
| Dashboard viewer (dynamic) | Each user sees their own data |
| "Let authorized users change running user" | Users with permission can view as others |

Limits: number of dynamic dashboards per org by edition (e.g., Enterprise 5, Unlimited/Performance 10 — verify for your edition). Dynamic dashboards can't be scheduled for refresh (in Classic) / have refresh constraints, and can't be saved in personal folders.

---

### Q24. Why would a CEO's dashboard show different numbers to a sales rep viewing it? [Basic]

If it's dynamic, each sees data per their own access (rep sees fewer opps). If it's static (run as CEO), the rep sees the CEO's view (all data) — a security concern.

---

### Q25. What are dashboard filters? [Intermediate]

Up to 3 filters per dashboard (each with up to 50 values in Lightning) that viewers use to filter all components (where the source reports contain the filter field). E.g., filter by Program, Term.

---

### Q26. How often do dashboards refresh? [Basic]

On demand (Refresh button; data cached), or **scheduled refresh** (Enterprise+: daily/weekly/monthly; and email to subscribers). Shows "As of" timestamp. Dashboard subscriptions also available in Lightning.

---

### Q27. How do you show a chart on a record page? [Basic]

Use the **Report Chart** component on a Lightning record page, filtered by the current record (e.g., Account's open cases chart). Requires a summary/matrix report with a chart and a filter field matching the record ID.

---

### Q28. When would you use CRM Analytics / Tableau instead of standard reports? [Intermediate]

When you need: combining large datasets across objects/sources, complex calculations, predictive (Einstein Discovery), long-term history, millions of rows, embedded analytics with actions. Standard reports suffice for operational reporting. With Data Cloud, Tableau/CRM Analytics can query unified profiles.

---

### Q29. What's a "dashboard component limit"? [Basic]

Lightning dashboards support up to about **25 components** per dashboard? — treat it as "a couple dozen" and verify; best practice is to keep it to ~10–15 focused components for performance and clarity.

---

## 4. Reporting Snapshots & Historical Data

### Q30. What is a reporting snapshot? [Intermediate]

Captures data from a **source report** (tabular or summary) on a schedule and loads it into a **target custom object** — giving historical trend data (e.g., daily open case count per queue).

Steps:
1. Create custom target object with fields matching the data.
2. Create source report (tabular/summary).
3. Setup → Reporting Snapshots → New → map source columns to target fields.
4. Schedule (daily/weekly/monthly) with a running user.
5. Report on the target object over time.

Limits: source report up to **2,000 rows** inserted per run; up to ~100 fields mapped; runs as the specified running user (their access).

---

### Q31. Reporting snapshot vs historical trend reporting vs field history? [Intermediate]

| Tool | Granularity | Retention | Use |
|---|---|---|---|
| Field history | Every change of tracked field | 18 mo (FAT longer) | Audit |
| Historical trend reporting | Daily snapshot of up to 8 fields | 3 months | Pipeline trend |
| Reporting snapshot | Scheduled aggregated or row-level data | As long as records kept | Long-term KPIs |

---

### Q32. A reporting snapshot failed. Where to look? [Basic]

Reporting Snapshot detail page → "Run History" shows failures (e.g., running user lost access, field mapping invalid, >2000 rows, validation rule on target object). Also check target object required fields/validation rules.

---

### Q33. How would you build "Monthly enrollment trend for the last 3 years"? [Intermediate]

If `Enrollment__c` has a `Start_Date__c`, a summary report grouped by calendar month suffices (no snapshot needed). Snapshots only needed for **point-in-time states** that change (e.g., "count of *active* students as of each month-end"). For many years and large data, consider CRM Analytics or Data Cloud calculated insights.

---

## 5. Data Quality, Duplicate & Matching Rules

### Q34. What is a matching rule vs a duplicate rule? [Basic]

| | Matching Rule | Duplicate Rule |
|---|---|---|
| Purpose | Defines **how** records are compared (fields + exact/fuzzy matching methods) | Defines **what happens** when duplicates are found |
| Actions | — | **Allow** (with alert, report) or **Block**, separately for create and edit |
| Standard | Standard Account, Contact, Lead matching rules | Standard duplicate rules for Account, Contact, Lead |
| Cross-object | Can compare e.g. Lead against Contacts | A Lead duplicate rule can use a Contact matching rule |

---

### Q35. What matching methods exist? [Intermediate]

**Exact** and **Fuzzy** (fuzzy methods include first name (nickname-aware), last name, company name, street, phone, city, ZIP, title, etc.). Matching rules are evaluated using a **match key** for indexing; custom matching rules can use custom fields (Exact or Fuzzy depending on field type).

---

### Q36. How do you prevent duplicate Leads? [Intermediate]

1. Activate a **matching rule** (standard Lead matching rule or custom on Email + Company/Phone).
2. **Duplicate rule** on Lead: on create → **Block** (or **Allow with alert**) when matched; include cross-object match against **Contacts** to catch existing customers.
3. Duplicate rules apply to UI, API, and Apex — for Apex/API you can control behavior with `Database.DMLOptions.DuplicateRuleHeader.allowSave` (and `runAsCurrentUser`).
4. Web-to-Lead: duplicate rules with block won't show an error to the web visitor — leads may be rejected silently; prefer "Allow + Report" + merge process.
5. Normalize data (lowercase emails, standard phone formats) via before-save flow to improve matching.
6. Periodic cleanup: **Duplicate Record Sets** report, merge (Lead merge up to 3 at a time), or tools like DemandTools/Cloudingo.
7. Unique External ID / unique `Email__c` for strict uniqueness (only if business allows).

---

### Q37. Do duplicate rules run in Apex inserts? [Intermediate]

Yes, in the order of execution after validation rules. In Apex you can catch `DuplicateError` in `Database.SaveResult` errors and inspect `Datacloud.DuplicateResult` / `MatchResult`. To bypass, set `dmlOptions.DuplicateRuleHeader.allowSave = true` (only works for rules set to "Allow" with alert; **Block** rules still block).

```apex
Database.DMLOptions dml = new Database.DMLOptions();
dml.DuplicateRuleHeader.allowSave = true;
dml.DuplicateRuleHeader.runAsCurrentUser = true;
Database.SaveResult sr = Database.insert(leadRec, dml);
```

You can also proactively find duplicates with `Datacloud.FindDuplicates.findDuplicates(records)`.

---

### Q38. Do duplicate rules work for Data Import Wizard and Data Loader? [Intermediate]

Duplicate rules are enforced for API operations (Data Loader) per their settings. The Data Import Wizard has its own matching options (match by Name/Email/ID) and also respects duplicate rules for supported objects. Bulk API loads can be impacted by duplicate rule evaluation time.

---

### Q39. What are duplicate rule limits? [Advanced]

Approximate: up to **5 active duplicate rules per object**, up to **3 matching rules per duplicate rule** (each on different object), and a limited number of active matching rules per object/org. Matching rules don't support all field types (e.g., not long text, encrypted with some schemes). Verify current limits.

---

### Q40. What tools help with data quality besides duplicate rules? [Basic]

- Validation rules, required fields, restricted picklists, global value sets.
- Before-save flows to normalize (trim, upper-case codes).
- State & Country picklists.
- Lookup filters.
- Data Quality dashboards (AppExchange "Data Quality Analysis Dashboards").
- **Data Cloud** identity resolution (match & reconcile rules) for unified profiles across sources (from your Data Cloud project — distinguishes CRM dedupe from cross-system identity resolution).
- Data enrichment tools; Einstein Duplicate Management for some objects.

---

### Q41. How do you merge records? [Basic]

UI: merge up to **3** Accounts/Contacts/Leads at a time (Person Accounts too). Apex: `Database.merge(master, duplicates)` (max 3 records: master + 2). Merge reparents related records and deletes losers (to Recycle Bin). Triggers: merges fire delete triggers on losing records (with `MasterRecordId` set) and update triggers on the master.

---

### Q42. Data Cloud identity resolution vs CRM duplicate rules? [Advanced]

| | CRM Duplicate Rules | Data Cloud Identity Resolution |
|---|---|---|
| Scope | One org, one object (plus cross-object) | Many sources (multiple orgs, web, ERP) |
| Action | Block/alert at entry time | Builds **Unified Individual** profiles without changing source data |
| Rules | Matching rule (exact/fuzzy) | Match rules (exact, fuzzy, normalized, party identifier) + **reconciliation rules** for which value wins |
| Use | Prevent dupes in operational CRM | 360° profile for segmentation, insights, AI grounding |

Mentioning your multi-org Data Cloud project here: "We had student records duplicated across orgs; identity resolution unified them without merging in source orgs."

---

## 6. Data Skew

### Q43. What is data skew? [Intermediate]

When a large number of child records are associated with a **single parent** or **single owner**, causing **record locking** and **sharing recalculation** performance issues. Salesforce's guidance threshold: **more than ~10,000 child records per parent/owner**.

---

### Q44. What is account data skew? [Intermediate]

One Account with >10,000 child records (Contacts, Opportunities, Cases, custom children). Problems:
- **Record locking**: updating a child locks the parent (to maintain integrity/rollups/sharing). Parallel bulk updates of children → `UNABLE_TO_LOCK_ROW`.
- **Sharing recalculation**: changing the account owner or sharing recalculates access for all children — slow.

Example: "Unassigned Students" placeholder account holding 300k contacts.

Mitigation:
- Distribute children across multiple accounts (e.g., by region/alphabet/term).
- Avoid "catch-all" accounts; for Person Account models this is naturally avoided.
- Run bulk loads in **serial mode** or sort by parent ID so batches don't contend for the same parent.
- Make sharing on children independent where possible (lookup vs MD).

---

### Q45. What is ownership skew? [Intermediate]

One **user** owns >10,000 records of an object (often an integration user or "default owner"). Owner changes or role changes for that user trigger massive sharing recalculations (group membership & share table updates).

Mitigation:
- Assign skewed owner **no role** (or a role at the top of a separate, isolated branch with no subordinates? — Salesforce recommends **no role** or a role at the top of hierarchy) so role-based sharing doesn't propagate.
- Don't put that user in public groups used in sharing rules.
- Distribute ownership across several integration users if needed.
- Use **Defer Sharing Calculations** for bulk ownership changes.

---

### Q46. What is lookup skew? [Advanced]

Many records (>10k) pointing via a **lookup** to the same record (e.g., all Cases referencing one "Default Product__c" record). When child records are inserted/updated, Salesforce locks the looked-up record → lock contention under concurrency.

Mitigation:
- Avoid generic default lookup values; leave blank or distribute across multiple records.
- Use a picklist instead of lookup for low-cardinality reference data.
- Reduce automation/rollups on the looked-up object.
- Serialize loads; retry logic in integrations.

---

### Q47. How do you diagnose `UNABLE_TO_LOCK_ROW` errors? [Advanced]

- Identify concurrent processes touching same parent (batch jobs, integrations, triggers updating parent).
- Check for data skew on the parent/lookup target.
- Check roll-up summaries/triggers updating the same parent from many children.
- Fixes: serial batches, ordering by parent, `FOR UPDATE` in Apex for deterministic locks, retries with backoff, reduce batch size, move parent updates to async aggregated jobs.

---

### Q48. What is "granular locking"? [Advanced]

A Salesforce behavior (enabled by default in modern orgs) that locks only the portions of the group membership tables needed during sharing changes (role/group membership operations), allowing more concurrent sharing operations. Previously, Support had to enable it. Mention as context for group membership lock errors.

---

## 7. Large Data Volumes (LDV)

### Q49. What counts as LDV? [Intermediate]

No exact number — generally objects with **millions** of records (e.g., >1–5M), or tens of thousands of users, or >100 GB data, where query/sharing/report performance becomes a concern.

---

### Q50. What is a selective query and what are the thresholds? [Advanced]

The query optimizer uses an index when a filter is **selective** — i.e., returns under a threshold of the object's records:

| Index type | Selectivity threshold |
|---|---|
| **Standard index** | < 30% of the first 1M records + 15% of records beyond 1M, capped at **1,000,000** records |
| **Custom index** | < 10% of the first 1M records + 5% beyond 1M, capped at **333,333** records |

Fields indexed by default: `Id`, `Name`, `OwnerId`, `CreatedDate`, `SystemModstamp`, `RecordTypeId`, lookup/MD fields, External ID & unique fields, `Email` (Contact/Lead), `Division`.

Non-selective patterns: `!=`, `NOT LIKE`, leading wildcard `LIKE '%abc'`, `NULL` comparisons (null values generally not indexed unless Support enables), formula fields (non-deterministic), complex `OR`s across non-indexed fields.

In triggers: queries against objects with >200,000 records that are **non-selective** throw `System.QueryException: Non-selective query against large object type`.

Use **Query Plan Tool** (Developer Console → Query Plan) to see cost; cost < 1 means selective.

---

### Q51. How do you get a custom index? [Intermediate]

- Mark a field **External ID** or **Unique** (auto-indexed).
- Raise a case with Salesforce Support to create a custom index on a field (including certain deterministic formula fields), or two-column indexes.

---

### Q52. What are skinny tables? [Advanced]

Support-created tables containing a **subset of frequently used fields** from an object (standard + custom fields stored together), avoiding joins between standard and custom field tables → faster reports/list views/queries. Limitations: max ~100 columns, can't include fields from other objects, need Support to add fields, copied to Full sandboxes only (others need request), kept in sync automatically.

---

### Q53. What is PK chunking? [Advanced]

A Bulk API option for **extracting** huge tables: splits a query into chunks by record Id ranges (default 100,000 records per chunk, max 250,000), each run as a separate batch — avoids full table scans/timeouts. Header: `Sforce-Enable-PKChunking: chunkSize=250000`. In Bulk API 2.0 query jobs, chunking is handled automatically.

---

### Q54. LDV best practices for data loads? [Advanced]

- Bulk API 2.0; parallel unless lock contention, then serial.
- Disable/bypass triggers, flows, validation for migration user; recompute afterwards.
- **Defer sharing calculations**; load with OWD/public settings planned, then recalc.
- Load parents before children; sort children by parent Id.
- Use external IDs for upsert/relationships.
- Minimize fields; avoid lookups to skewed parents.
- Insert rather than upsert when possible (upsert is slower — it must match).
- Test throughput in Full sandbox.

---

### Q55. LDV best practices for reports and list views? [Intermediate]

- Filter by indexed fields; avoid "All Time" date ranges.
- Limit to needed columns; avoid cross filters on huge objects.
- Archive old data.
- Use skinny tables.
- Consider CRM Analytics for heavy analytics.

---

### Q56. LDV considerations for SOQL in Apex? [Advanced]

- Selective `WHERE` on indexed fields; avoid leading wildcards.
- Use SOQL `FOR` loops for large result sets (processes in chunks of 200, less heap).
- Batch Apex with `Database.QueryLocator` (up to 50M records).
- Avoid `OFFSET` beyond 2,000; use keyset pagination (`WHERE Id > :lastId ORDER BY Id LIMIT 200`).
- Use `COUNT()` aggregates carefully (still scan).
- `WITH USER_MODE` queries add sharing joins — expected cost with Private OWD.

---

### Q57. How does sharing affect LDV performance? [Advanced]

With Private OWD, every query joins the **share tables** & group membership → more rows = slower. Problems scale with complex role hierarchies, many sharing rules, many groups. Mitigation: flatter hierarchy, fewer rules, appropriate OWD (Public Read Only where acceptable), avoid ownership skew, use View All on objects for system users.

---

### Q58. How do you delete millions of records efficiently? [Intermediate]

Bulk API (Data Loader **Hard Delete** with Bulk API, or Batch Apex with `Database.emptyRecycleBin`), in serial mode if cascade deletes cause locks; delete children before parents; consider truncating custom objects (**Truncate** – Setup option for custom objects not referenced in lookups, irreversible, fast) in sandboxes.

---

### Q59. What's the Recycle Bin capacity? [Basic]

Deleted records stay **15 days**. Capacity = **25 × your storage capacity in MB** records (e.g., 1 GB storage → 25,000 records). When exceeded, oldest are permanently deleted (at least 2 hours after deletion).

---

### Q60. What is "Defer Sharing Calculations"? [Advanced]

A permission (feature enabled via Support) allowing admins to **suspend** sharing rule & group membership calculations during large changes (role/group/sharing rule edits), then resume and recalculate once. Use during migrations and reorganizations.

---

## 8. Backup, Archival & Storage

### Q61. What storage types does Salesforce have? [Basic]

- **Data storage** – records (most records count ~**2 KB** each regardless of fields; some exceptions like Person Accounts count as 4 KB? — Person Account = Account + Contact = 2 records).
- **File storage** – Files, attachments, documents, Chatter files.
- **Big object storage** – separate capacity (records count).
- Data Cloud has its own consumption/credits model.

View in Setup → **Storage Usage**.

---

### Q62. What backup options exist? [Intermediate]

- **Salesforce Backup** (Own from Salesforce, the paid product after Salesforce acquired Own Company in 2024) — automated backup & restore.
- Weekly **Data Export Service** (Setup → Data Export; CSV, weekly/monthly).
- Data Loader exports, ETL tools.
- Metadata in Git (source-driven development is your metadata backup).
- Sandboxes are **not** backups.

---

### Q63. What's your archival strategy for 10 years of enrollment data? [Advanced]

- Define retention policy with business/compliance (e.g., keep 3 years active).
- Archive older closed records to **big objects** (searchable by key from an LWC), or to external storage via ETL and expose via **Salesforce Connect** if needed, or **Salesforce Archive** product.
- Data Cloud for analytics on historical data.
- Delete archived records from operational objects in batches (hard delete).
- Keep summary metrics (rollups/snapshots) for reporting continuity.

---

### Q64. How do you estimate storage needs for a new object? [Intermediate]

~2 KB per record × expected record count × growth rate. 5M Enrollment records ≈ 10 GB data storage → significant cost; consider big objects or external storage for logs/history.

---

### Q65. How can you reduce data storage? [Basic]

Delete/archive old records (tasks, logs, cases), clean up Error/Integration log objects with scheduled batch purge, avoid storing logs as records forever, move attachments to Files with external storage, use big objects for logs, empty recycle bin.

---

### Quick Revision

| Topic | Remember |
|---|---|
| Report formats | Tabular, Summary, Matrix, Joined (≤5 blocks) |
| CRT | Up to 4 objects; with vs with or without; new fields not auto-added |
| Bucket field | Ad-hoc grouping without custom field |
| Summary formula | `PARENTGROUPVAL`, `PREVGROUPVAL` |
| Row-level formula | One per report |
| Dynamic dashboard | Runs as viewer; limited count per edition |
| Reporting snapshot | Source report → target object; ≤2,000 rows per run |
| Duplicate mgmt | Matching rule = how; Duplicate rule = action (allow/block) |
| Skew | >10k children per parent/owner/lookup target |
| Selectivity | Standard 30%/15% cap 1M; custom 10%/5% cap 333,333 |
| LDV tools | Indexes, skinny tables, PK chunking, Bulk API 2.0, defer sharing |
| Recycle bin | 15 days; 25 × storage MB records |
