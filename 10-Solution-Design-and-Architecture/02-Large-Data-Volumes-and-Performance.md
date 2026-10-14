# Large Data Volumes (LDV) and Performance

LDV questions come up in almost every 3+ year design round: "What happens when this object hits 20 million rows?" This file covers query selectivity, data skew, sharing recalculation, skinny tables, archiving, Bulk API, row locks, async at scale and performance testing.

> **Numbers in this file:** selectivity thresholds and skew guidelines (about 10,000 children/records) come from Salesforce's published LDV and query-optimizer guidance. Some features (skinny tables, deferred sharing, custom indexes on some fields, extra Big Object capacity) are **enabled through Salesforce Support** or need licences. Items marked **(verify)** change between releases.

## Table of Contents

1. [Section A – LDV Fundamentals (Q1–Q3)](#section-a--ldv-fundamentals)
2. [Section B – Indexing and Query Selectivity (Q4–Q8)](#section-b--indexing-and-query-selectivity)
3. [Section C – Data Skew (Q9–Q12)](#section-c--data-skew)
4. [Section D – Sharing Recalculation and Deferral (Q13–Q15)](#section-d--sharing-recalculation-and-deferral)
5. [Section E – Skinny Tables (Q16)](#section-e--skinny-tables)
6. [Section F – Archiving: Big Objects and External Archives (Q17–Q20)](#section-f--archiving-big-objects-and-external-archives)
7. [Section G – Bulk API and Data Loading (Q21–Q23)](#section-g--bulk-api-and-data-loading)
8. [Section H – Row Locks (Q24–Q25)](#section-h--row-locks)
9. [Section I – Async Patterns at Scale (Q26–Q29)](#section-i--async-patterns-at-scale)
10. [Section J – Performance Testing and Monitoring (Q30–Q32)](#section-j--performance-testing-and-monitoring)
11. [LDV Checklist](#ldv-checklist)

---

## Section A – LDV Fundamentals

### Q1. What counts as a "Large Data Volume" in Salesforce? — [Intermediate]

There's no single official cut-off. Salesforce's LDV guidance talks about orgs with **tens of thousands of users, tens of millions of records, or hundreds of GB** of record data. Practically, you start designing for LDV when:

- An object will exceed a **few million records**, or
- A single parent/owner will have **>10,000 children/records** (skew), or
- Data loads of **hundreds of thousands of records** run regularly, or
- Reports/list views/SOQL begin timing out or becoming non-selective.

**Symptoms of LDV problems:** slow list views and reports, `Non-selective query against large object type` errors in triggers, `UNABLE_TO_LOCK_ROW`, long sharing recalculations, data loads taking hours, `QUERY_TIMEOUT`.

> **Tie to your experience:** "I processed 500K+ records with Batch Apex. The query in `start()` used an indexed filter, scope size was tuned, and I avoided locking parents by grouping children by parent."

---

### Q2. What are the main LDV best practices? — [Intermediate]

| Area | Best practice |
|---|---|
| Data model | Avoid unnecessary lookups on huge objects; avoid parents with >10K children; consider whether all data must live in Salesforce at all |
| Queries | Selective filters on indexed fields; avoid leading wildcards, `!=`, `NOT IN`, null filters on custom fields; limit fields |
| Sharing | Public Read/Write or Controlled by Parent where business allows; fewer roles; avoid ownership skew; defer sharing calculations on big loads |
| Loads | Bulk API 2.0; disable/bypass non-essential automation; pre-sort children by parent; load parents first; use external Ids for upsert |
| Reporting | Filter on indexed fields; use report snapshots / Data Cloud / CRM Analytics for heavy analytics |
| Retention | Archive old data (Big Objects, external archive, Data Cloud) and delete from the main object |
| Automation | Change detection; async for heavy work; avoid cascades on hot parents |
| Search | SOSL for text search across objects |

---

### Q3. What's the "Salesforce is not a data warehouse" argument? — [Intermediate]

Storage is relatively expensive, operational queries get slower as tables grow, and sharing rows multiply with data. Keep **operational data** (what users and automation need to act on) in core objects; push **historical/analytical** data to a warehouse, Data Cloud (Data 360), or an archive; surface it on demand via **Salesforce Connect** (external objects), Data Cloud related lists, or LWCs calling APIs.

---

## Section B – Indexing and Query Selectivity

### Q4. Which fields are indexed by default? — [Intermediate]

Standard indexes exist on:
- `Id`, `Name`, `OwnerId`, `CreatedDate`, `SystemModstamp`, `RecordTypeId`
- Lookup and master-detail relationship fields
- Fields marked **External ID** or **Unique**
- Some standard fields on specific objects (e.g. `Email` on Contact/Lead) **(verify per object)**

Note: **`LastModifiedDate` is not indexed — `SystemModstamp` is**. In sync queries ("records changed since X") filter on `SystemModstamp`.

**Custom indexes** can be requested from Salesforce Support on other fields (including **deterministic** formula fields). Certain field types can't be indexed (e.g. long text area, rich text, multi-select picklists, non-deterministic formulas).

---

### Q5. Explain the selectivity thresholds. — [Advanced]

The query optimizer uses an index only if the filter returns fewer rows than a threshold:

| Index type | Threshold | Hard cap |
|---|---|---|
| **Standard index** | 30% of the first 1 million records + 15% of records beyond 1 million | 1,000,000 records |
| **Custom index** | 10% of the first 1 million records + 5% of records beyond 1 million | 333,333 records |

**Worked example:** Object with 5M rows.
- Standard index threshold: 30% × 1M + 15% × 4M = 300K + 600K = 900K → under the 1M cap → 900K.
- Custom index threshold: 10% × 1M + 5% × 4M = 100K + 200K = 300K.

So `WHERE Status__c = 'Open'` (custom-indexed) is selective only if it matches fewer than ~300K rows.

**Combining filters:**
- `AND`: optimizer evaluates each indexed filter; the query can be selective if the *combination* (index intersection) is below threshold — generally if at least one filter is selective, you're fine.
- `OR`: **every** filter in the OR must be indexed and selective, otherwise full scan.

**Non-selective patterns:**
- `!=`, `NOT IN`, `NOT LIKE`, `EXCLUDES`
- `LIKE '%abc'` (leading wildcard)
- Comparing to `null` on custom-indexed fields (nulls are not in custom indexes by default)
- Non-deterministic formula fields
- Functions on fields (e.g. date functions in filters may prevent index use)

**Why it matters in triggers:** a trigger query on an object with >1M records (rule of thumb from the error behaviour; **verify threshold**) that is non-selective throws `System.QueryException: Non-selective query against large object type`.

---

### Q6. How do you check whether a query is selective? — [Intermediate]

- **Query Plan Tool** in the Developer Console (enable in Preferences) — shows candidate plans with `Cost`, `Cardinality`, `Leading Operation Type` (Index, TableScan, Sharing, Other). **Cost < 1** means selective.
- REST: `/services/data/vXX.X/query/?explain=<SOQL>` returns the same plans.
- Look for `TableScan` as the chosen plan — red flag on large objects.

---

### Q7. How would you fix a slow list view / report on a 15M-row Case object? — [Advanced]

1. Check filters: add a filter on an **indexed** field (e.g. `CreatedDate = LAST_N_DAYS:90`, `OwnerId`, `RecordTypeId`).
2. Request a **custom index** on the most-used filter field (e.g. `Status`, a custom `Region__c`).
3. Avoid "All Cases" list views for users; default to "My Open Cases".
4. Consider a **skinny table** if many columns from Case are commonly displayed and joins are slow.
5. Reduce data: archive closed cases older than N years.
6. Sharing: if users see huge volumes via sharing, the **sharing filter** becomes the expensive part — review sharing model.
7. Analytics on all history → CRM Analytics / Data Cloud, not standard reports.

---

### Q8. How do you write a selective query for incremental sync ("records changed since last run")? — [Intermediate]

```apex
Datetime lastRun = Sync_State__c.getOrgDefaults().Last_Run__c;
List<Account> changed = [
    SELECT Id, Name, External_Id__c
    FROM Account
    WHERE SystemModstamp > :lastRun          // indexed
    ORDER BY SystemModstamp
    LIMIT 10000
];
```

Better at very large scale: **Change Data Capture** (push, no polling) or the REST `getUpdated` / `getDeleted` resources for replication.

---

## Section C – Data Skew

### Q9. What is data skew and what types exist? — [Intermediate]

| Type | Definition (Salesforce guidance) | Main problems |
|---|---|---|
| **Account data skew** | One Account with a very large number of child records — guideline **>10,000** (Contacts, Opportunities, Cases, custom children) | Record locking on the parent during child updates; long sharing recalculation when the parent's owner or sharing changes |
| **Ownership skew** | One user owns a very large number of records of an object — guideline **>10,000** | Sharing recalculation when that user's role changes or records are transferred; performance of sharing rules |
| **Lookup skew** | A very large number of records point to the same record via a lookup field | Lock contention on the looked-up record during inserts/updates of the referencing records |

---

### Q10. How do you mitigate account data skew? — [Advanced]

- **Don't create "catch-all" accounts** (e.g. "Unknown Account", "Web Customers") that collect hundreds of thousands of Contacts. Distribute: one account per region/bucket, or use Person Accounts / no account (private contacts) where the business allows.
- For orgs where a legitimately huge customer exists, consider splitting into sub-accounts by business unit.
- **Load children sorted by parent Id** so a batch locks the same parent rather than many batches contending for it.
- Keep **sharing** on children as "Controlled by Parent" only if needed — a parent sharing change then cascades to all children.
- Avoid roll-up summaries / triggers that update the parent for every child change in bulk — use async aggregation.

---

### Q11. How do you mitigate ownership skew? — [Advanced]

- Integration or "default owner" users that own millions of records: **don't give them a role**, or place them in a **separate top-level role** with no hierarchy below/above changes. Salesforce guidance: if the skewed owner must have a role, put it at the top of the hierarchy and don't move it.
- Avoid putting them in public groups used by sharing rules.
- Distribute ownership across several integration users or queues when possible.
- Transfer ownership in batches during low-usage windows.

---

### Q12. How do you mitigate lookup skew? — [Advanced]

- Avoid lookups where a picklist would do (e.g. a lookup to a "Country" record that 5M records reference). A picklist or text field avoids locking.
- If the lookup is needed, **reduce concurrency**: serial loads, or group records by lookup value per batch.
- Remove automation on the referencing object that updates the looked-up record.
- Distribute load across multiple lookup values (e.g. several "Default Pricebook" style records is not always possible — then reduce concurrency).
- Consider the "Clear the value of this field" lookup option vs "Don't allow deletion" — irrelevant to locking, but restrict delete constraints where they cause cascade checks.

---

## Section D – Sharing Recalculation and Deferral

### Q13. What triggers sharing recalculation and why is it expensive? — [Intermediate]

Recalculation happens when: OWD changes, a sharing rule is created/edited, a role hierarchy changes, a user changes role, group membership changes, record ownership changes, territory realignment.

Expensive because Salesforce maintains **share tables** (`AccountShare`, `Custom__Share`) and **group membership tables** that must be updated for every affected record/user. With LDV and deep role hierarchies, this can take hours.

**Design-time choices that reduce sharing cost:**
- Use the most open OWD the business accepts (Public Read Only / Read/Write for non-sensitive objects).
- Flatter role hierarchies; avoid one role per user.
- Prefer **criteria-based sharing rules** or **restriction rules** thoughtfully; avoid hundreds of sharing rules.
- Use **Controlled by Parent** for detail objects (no separate share table).
- Experience Cloud with large external user bases: **sharing sets** (for customer community licences) avoid role-based sharing costs.

---

### Q14. What is "Defer Sharing Calculations" and when do you use it? — [Advanced]

- A feature (typically **enabled by Salesforce Support**) that lets an admin with the **"Manage Users"** permission... more precisely the *Defer Sharing Calculations* permission (verify name in your org) **suspend** sharing rule calculations and/or group membership calculations, make bulk changes (load data, change roles/groups/sharing rules), then **resume and recalculate** once.
- Use it for **big data migrations**, role hierarchy re-orgs, territory changes.
- Run in a maintenance window: while suspended, users may see stale access.

**Related:**
- **Parallel sharing rule recalculation** — sharing rule recalculation runs in parallel async threads.
- **Granular locking** — allows concurrent group-membership and role operations (enabled by default in modern orgs; verify).
- Apex managed sharing for custom objects: implement a **sharing recalculation class** (`Database.Batchable` registered under the object's "Apex Sharing Recalculation") so shares are rebuilt when OWD changes.

---

### Q15. Your data migration of 5M Opportunities is slow. Sharing is involved — what do you do? — [Advanced]

1. Load with owners that **don't trigger heavy sharing** (or assign final owners last).
2. **Defer sharing calculations**, load, then recalc once.
3. Temporarily set OWD more open in a sandbox rehearsal? (In prod, changing OWD triggers recalculation itself — rehearse in a full sandbox and time it.)
4. Bypass automation (Custom Permission), Bulk API 2.0, parents sorted.
5. Validate with record counts and sample checks; run sharing recalc; then enable automation.

---

## Section E – Skinny Tables

### Q16. What is a skinny table? When would you request one? — [Advanced]

A **skinny table** is a custom table Salesforce creates (via **Support request**) containing a subset of fields from one object, to avoid joins between the standard and custom field tables underneath.

| Fact | Detail |
|---|---|
| How to get one | Salesforce Customer Support |
| Objects | Custom objects and some standard objects (Account, Contact, Opportunity, Lead, Case) |
| Columns | Up to **100** columns |
| Cross-object fields | **Not allowed** — only fields from the base object |
| Sync | Kept in sync automatically by Salesforce |
| Sandboxes | Copied to **Full** sandboxes; for other sandbox types, request from Support **(verify)** |
| Maintenance | If you add a field to a report/query that's not in the skinny table, it isn't used; field changes need a new request |
| Used by | Reports, list views, SOQL — the optimizer decides transparently |

**When:** A heavily used report/list view on a multi-million row object is slow even with selective filters, and it reads many custom + standard fields together.

**Not a fix for:** non-selective queries, bad sharing design, or skew.

---

## Section F – Archiving: Big Objects and External Archives

### Q17. What archiving strategies exist? — [Intermediate]

| Strategy | Good for | Access after archive | Notes |
|---|---|---|---|
| **Delete** (after export) | Data with no retention need | None | Hard delete via Bulk API; recycle bin bypass |
| **Custom Big Object** (`__b`) | Billions of rows of audit/history data inside Salesforce | SOQL on index fields; custom LWC; no standard UI/reports | No triggers/flows/sharing; index fixed at creation |
| **Field Audit Trail** (`FieldHistoryArchive` big object) | Long-term field history retention | SOQL | Shield/add-on licence |
| **External archive** (data warehouse, Heroku Postgres, S3) + **Salesforce Connect** | Large history you want visible in Salesforce UI as related lists | External objects (`__x`) | Connect licence; OData or custom adapter; callouts at runtime |
| **Data Cloud (Data 360)** | Historical/engagement data for unified profile, segmentation, AI grounding | Data Cloud related lists, Data Graphs, queries | Consumption-based pricing (credits) |
| **AppExchange archiving tools** / **Salesforce Archive** (Own) | Policy-driven archiving with restore | Vendor UI / integrations | Licence; **verify** current product names |

**Archiving policy design:** retention per object (e.g. Closed Cases > 3 years), legal hold flags, restore process, who can see archived data, compliance (GDPR right-to-erasure applies to archives too).

---

### Q18. Explain custom Big Objects in detail. — [Advanced]

- Defined via Metadata API / Setup with a suffix `__b`.
- **Index (primary key)**: defined at creation, **up to 5 fields**, total length limits apply; cannot be changed after deployment. The index defines uniqueness — inserting a row with an existing index key **overwrites** it (upsert semantics, idempotent).
- **Queries**: SOQL must filter on index fields **in order**, without gaps (you can range-filter only on the last field used). Limited operators.
- **Writes**: `Database.insertImmediate()` in Apex (not part of the transaction — can't roll back), Bulk API, Data Loader.
- **No** triggers, flows, sharing rules, validation; access via object/field permissions.
- **Capacity**: orgs have a default big object record allowance (commonly cited as 1 million records) with more purchasable **(verify)**.
- **Async SOQL** for big objects has been **retired** — design around synchronous SOQL on the index, Batch Apex, or Bulk API queries **(verify retirement status)**.

**Archive flow example (Case → Case_Archive__b):**

```
Nightly Batch (scope 2000)
  start: SELECT ... FROM Case WHERE IsClosed = true AND ClosedDate < :cutoff
  execute:
     map Cases -> Case_Archive__b (index: Account_Id__c, Closed_Date__c, Case_Id__c)
     Database.insertImmediate(archiveRows)
     verify count -> delete Cases (and attachments policy) -> Database.emptyRecycleBin
  finish: log counts
```

Risk: `insertImmediate` isn't rolled back if the delete fails → design **idempotently** (re-inserting same index key overwrites), and delete only after verifying the archive rows exist.

---

### Q19. How would you show archived data back to users? — [Intermediate]

- Big Object: LWC calling Apex that queries `Case_Archive__b` by `Account_Id__c` (first index field) → shown on Account page.
- External archive: Salesforce Connect external object with an **external lookup** / **indirect lookup** to Account → appears as a related list.
- Data Cloud: related list on Account/Contact from a DMO (Data Cloud related lists), or a Data Graph.

---

### Q20. Big Object vs Salesforce Connect vs Data Cloud for 50M historical orders? — [Advanced]

| Criterion | Big Object | External archive + Connect | Data Cloud |
|---|---|---|---|
| Data stays in Salesforce | Yes | No | Yes (Data Cloud storage) |
| Query flexibility | Low (index only) | Depends on the external DB (OData filters) | High (SQL, calculated insights, segments) |
| Standard reports | No | Limited | Via Data Cloud reports/CRM Analytics **(verify)** |
| Cost model | Big object capacity | Connect licence + external DB | Consumption credits |
| Use with AI/segmentation | Limited | Limited | Strong (grounding, segments, activation) |
| Best when | Compliance/audit lookups by key | You already have a warehouse | You need unified profiles/analytics/AI |

---

## Section G – Bulk API and Data Loading

### Q21. Bulk API 1.0 vs Bulk API 2.0 vs REST/SOAP for loading data? — [Intermediate]

| API | Use | Notes |
|---|---|---|
| REST / SOAP (sObject Collections, Composite) | Small, real-time operations (up to 200 records per collection call) | Synchronous; counts API requests |
| **Bulk API 2.0** | Large async loads and queries (100K+ records) | Simpler: upload CSV, Salesforce chunks automatically; ingest & query jobs; **no serial-mode option** |
| Bulk API 1.0 | Large loads needing explicit batch control or **serial mode** | You create batches; parallel or serial concurrency |
| Data Loader | Admin tool on top of SOAP/Bulk | Can use Bulk API (and serial mode for v1) |

**Verify current Bulk API limits** (file size per upload, records per 24h, batch allocations) before quoting numbers.

---

### Q22. Best practices for a large data load. — [Advanced]

1. **Rehearse in a full sandbox**, time each step.
2. **Order**: Users → Accounts → Contacts → Opportunities → children; use **External Id** fields for relationship mapping (`Account__r.Legacy_Id__c`) and upserts (idempotent reruns).
3. **Turn off/bypass**: triggers, flows, validation rules (via Custom Permission bypass), duplicate rules, email deliverability (set to "System email only" or "No access" in sandboxes).
4. **Defer sharing calculations**; owners assigned carefully.
5. **Sort child records by parent Id** to reduce lock contention; serial mode only if locking persists.
6. **Disable/minimise** roll-up summaries on master-detail recalcs where possible; recalc after.
7. Use **Bulk API 2.0**; monitor jobs in "Bulk Data Load Jobs".
8. **Post-load**: re-enable automation, run fix-up batches for fields automation would have set, recalc sharing, validate counts/checksums, spot-check with business.

---

### Q23. Hard delete vs soft delete for 10M records? — [Intermediate]

- Soft delete → Recycle Bin (retained for a period, counts toward recycle bin capacity; can slow some operations).
- **Hard delete** via Bulk API (requires "Bulk API Hard Delete" permission) skips the Recycle Bin.
- In Apex: `delete` then `Database.emptyRecycleBin(records)`.
- Consider **truncate** for custom objects in sandboxes/dev (Setup → Object → Truncate; must be enabled; not for objects referenced by certain features).

---

## Section H – Row Locks

### Q24. What causes `UNABLE_TO_LOCK_ROW` and how do you design around it? — [Advanced]

When a record is updated, Salesforce locks it (and, in some cases, its **parent** — e.g. when inserting/updating children in master-detail, or lookups configured to require the parent; and roll-up targets). If another transaction holds the lock for ~**10 seconds**, the waiting one fails with `UNABLE_TO_LOCK_ROW`.

**Common causes:**
- Parallel Bulk API batches updating children of the same parent (account data skew).
- Many integrations updating the same "hot" record (e.g. a counter record, a shared config row).
- Roll-up summaries updating the same parent from parallel jobs.
- Group membership/sharing operations running concurrently.

**Design fixes:**

| Fix | How |
|---|---|
| Group by parent | Sort data by parent Id; in Batch, query ordered by parent so each scope touches distinct parents |
| Reduce concurrency | Bulk API 1.0 serial mode; fewer parallel Queueables |
| Avoid hot records | Don't keep counters on a single record; compute via aggregate queries or Data Cloud |
| Retry with backoff | Catch `DmlException` with lock error, re-enqueue Queueable with a delay (`AsyncOptions` minimum delay — verify API version) |
| `FOR UPDATE` | Explicitly lock in Apex when you must read-modify-write a record safely (holds lock until transaction ends; keep transactions short) |
| Shorten transactions | Less work per transaction = shorter lock hold |

---

### Q25. When would you use `SELECT ... FOR UPDATE`? — [Intermediate]

To prevent lost updates in read-modify-write sequences (e.g. allocating the next invoice number from a counter record, decrementing inventory). The lock is held until the transaction ends. Use sparingly; it increases lock waits. Can't be used with `ORDER BY` in some contexts and not in aggregate queries.

---

## Section I – Async Patterns at Scale

### Q26. Batch vs Queueable vs Platform Events vs Apex Cursors for 1M+ records. — [Advanced]

| Pattern | Strength | Limit/consideration |
|---|---|---|
| **Batch Apex** with `QueryLocator` | Up to 50M records, automatic chunking, retries per chunk independent, `Database.Stateful` | Max 5 running/queued jobs; start-up latency; scope ≤ 2000 |
| **Queueable chaining** | Flexible, complex types, callouts, Finalizers | One child per execution; you manage chunking/offsets |
| **Apex Cursors** (`Database.getCursor`) | Traverse large result sets in chunks across Queueables, forward/backward | Newer feature — **verify GA status and cursor limits** |
| **Platform Events** | Fan-out, decoupling, retry, external subscribers | Delivery allocations; subscriber batch size (default up to 2,000 events per trigger execution — configurable) **(verify)** |
| **Bulk API (external tool)** | Off-platform ETL at large scale | API limits; transformation outside |
| **Data Cloud** | Aggregations/insights over very large datasets without Apex | Credits; data latency |

> **Tie to your experience:** "For 500K+ records I chose Batch for automatic chunking and per-chunk transactions. Where I needed callouts per record group I used Queueables with a Finalizer to retry failures."

---

### Q27. How do you design a Batch job for 10M records robustly? — [Advanced]

```apex
public class RecalcScoreBatch implements Database.Batchable<SObject>,
        Database.Stateful, Database.RaisesPlatformEvents {

    private Integer processed = 0, failed = 0;  // small state only

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, AccountId, Amount, StageName
            FROM Opportunity
            WHERE Score_Recalc_Needed__c = true      // custom-indexed flag
            ORDER BY AccountId                       // reduce parent lock contention
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Opportunity> scope) {
        for (Opportunity o : scope) { o.Score__c = ScoreService.score(o); o.Score_Recalc_Needed__c = false; }
        Database.SaveResult[] res = Database.update(scope, false);
        for (Integer i = 0; i < res.size(); i++) {
            if (res[i].isSuccess()) processed++; else { failed++; Logger.error(scope[i].Id, res[i].getErrors()); }
        }
        Logger.saveLog();
    }

    public void finish(Database.BatchableContext bc) {
        Logger.info('Recalc done: ' + processed + ' ok / ' + failed + ' failed');
        Logger.saveLog();
    }
}
```

**Design points:** selective start query (flag field indexed or `SystemModstamp`), **idempotent** (flag cleared → re-runnable), partial success, `ORDER BY` parent, small stateful counters only, `RaisesPlatformEvents` for unhandled errors, scope size tuned (smaller if heavy CPU/callouts; callouts limit 100 per execute), no chaining storms (one batch chaining the next from `finish`).

---

### Q28. How do you avoid exhausting org-wide async limits? — [Advanced]

- There is a **daily limit on asynchronous Apex executions** (batch execute calls, queueables, future, scheduled) — documented as the greater of 250,000 or the number of user licences × 200 **(verify)**.
- Don't enqueue a Queueable per record from triggers; aggregate per transaction.
- Use Batch scope sizes that balance number of executions vs per-chunk limits.
- Monitor via `AsyncApexJob`, Event Monitoring, and the `/limits` REST resource.

---

### Q29. Flex Queue — what is it and how does it help? — [Intermediate]

When 5 batch jobs are already active/queued, up to **100** more can wait in the **Apex Flex Queue** with status `Holding`. Admins can reorder them (Setup or `FlexQueue` class). Design implication: check `[SELECT COUNT() FROM AsyncApexJob WHERE JobType='BatchApex' AND Status IN (...)]` before submitting from automation, or use a scheduler that serialises batches.

---

## Section J – Performance Testing and Monitoring

### Q30. How do you performance-test a Salesforce solution? — [Advanced]

1. **Test environment:** a **Full sandbox** (production-like data volumes and sharing). Partial/dev sandboxes don't reveal LDV problems.
2. **Generate volume:** load realistic data via Bulk API (or tools such as Snowfakery for synthetic data).
3. **Scenarios:** peak data loads, concurrent users (UI), integration bursts, batch windows overlapping business hours.
4. **Measure:** debug logs/Apex Log Analyzer for CPU/SOQL per transaction; Query Plan for key queries; **Scale Center** / **ApexGuru** insights where available **(verify licensing/availability)**; Event Monitoring (`ApexExecution`, `LightningPageView`, `ReportExport` event types) for real-world performance.
5. **UI performance:** Lightning Usage App, Experienced Page Time (EPT), Chrome DevTools, LWC best practices (lazy loading, `@wire` caching, pagination).
6. **Load testing:** Salesforce requires notice/approval for load testing in some cases — check their policy before running large load tests against sandboxes **(verify current policy)**.
7. **Define acceptance criteria up front:** e.g. "Order save < 2s at P95; batch of 1M rows < 2h; no lock errors at 50 concurrent integration threads".

---

### Q31. Which code-level performance practices do you check in review? — [Intermediate]

- No SOQL/DML in loops; maps for lookups (O(1)) vs nested loops (O(n²)).
- Query only needed fields; use relationship queries/subqueries.
- `Limits` checks in shared utilities; avoid repeated `Schema.getGlobalDescribe()` (cache describes).
- Avoid string concatenation in big loops (use `List<String>` + `String.join`).
- Heap: clear large collections, use `transient` in VF, avoid deserialising huge JSON fully.
- LWC: `@wire` with `cacheable=true`, debounce inputs, paginate/infinite scroll, avoid huge DOM.

---

### Q32. What monitoring would you set up for an LDV org? — [Intermediate]

| What | Tool |
|---|---|
| Storage growth per object | Storage Usage page, scheduled report on record counts |
| Async job failures | `AsyncApexJob`, `BatchApexErrorEvent` subscriber, logging framework alerts |
| API usage | `/limits` resource, API Usage report, Event Monitoring |
| Slow transactions | Event Monitoring (`ApexExecution`, `ApexUnexpectedException`), Scale Center (verify) |
| Lock errors | Log entries grouped by error type |
| Sharing recalculation | Background Jobs page |

---

## LDV Checklist

```
[ ] Volume estimate per object (now / 1 yr / 3 yrs) and growth rate
[ ] Skew check: any parent > 10K children? any owner > 10K records? hot lookup targets?
[ ] Key queries selective? (Query Plan cost < 1) - custom indexes requested?
[ ] Sharing model: OWD as open as allowed; role hierarchy flat; ownership of integration records
[ ] Automation: change detection, async heavy work, no hot counters
[ ] Loads: Bulk API 2.0, external ids, sorted by parent, bypass, defer sharing
[ ] Archive policy: what, when, where (Big Object / external / Data Cloud), how to view/restore
[ ] Reporting: analytics workload offloaded where needed
[ ] Performance tested in Full sandbox with production-like volumes
[ ] Monitoring and alerting in place
```
