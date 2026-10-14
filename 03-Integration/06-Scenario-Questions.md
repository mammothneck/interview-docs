# 06 – Integration Scenario & System-Design Questions

> Target: Salesforce Developer (3+ yrs). These are the "design it on the whiteboard" questions that separate a 2-year developer from a 3+ year one. Interviewers grade **how you reason**: clarify requirements → pick a pattern → name the limits → design failure handling → explain monitoring.
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**
> Section I is a dedicated deep-dive on **your** Zoho Books ↔ Salesforce project. Replace every `[placeholder]` with your real facts before the interview — never guess numbers in front of an interviewer.

**A 5-step answer frame for every scenario (say it out loud):**
1. **Clarify** – direction, volume, latency (real-time vs nightly), system of record, who owns failures.
2. **Pattern** – Request/Reply, Fire-and-Forget, Batch Sync, Remote Call-In, Data Virtualization.
3. **Mechanism** – Apex callout / Queueable / Platform Event / CDC / Bulk API / middleware.
4. **Failure design** – idempotency, retries with backoff, dead-letter, reconciliation.
5. **Operate** – logging, alerting, limits monitoring, security (Named Credentials, least privilege).

---

## Table of Contents

**A. Sync Design & Data Consistency**
- Q1. Design a bidirectional sync with an ERP without infinite loops.
- Q2. How do you prevent duplicates using External IDs and upsert?
- Q3. Both systems edited the same record — how do you resolve conflicts?
- Q4. How do you sync parent-child data in the right order?
- Q5. Design an invoice sync (header, line items, payments) from an ERP into Salesforce.
- Q6. How do you handle deletes across systems?

**B. Volume & Throughput**
- Q7. Load 1 million records into Salesforce every night.
- Q8. A mass update of 50,000 records must each be sent to an external system.
- Q9. Paginate through an external API that returns 200 records per page.
- Q10. The external API allows 100 requests/minute. Design around it.
- Q11. The external response is 15 MB. What breaks and how do you fix it?

**C. Reliability & Error Handling**
- Q12. Build a retry mechanism with a custom log object.
- Q13. The external system is down for 6 hours. What happens to your data?
- Q14. Design an idempotent inbound endpoint.
- Q15. How do you prove both systems are in sync (reconciliation)?
- Q16. Design monitoring and alerting for an integration.

**D. Transaction & Governor Constraints**
- Q17. "You have uncommitted work pending" — callouts after DML.
- Q18. How do you make a callout from a trigger?
- Q19. Batch Apex needs to make callouts for 200,000 records.
- Q20. A user clicks a button and the external API takes 40 seconds.
- Q21. Send real-time order updates from Salesforce to an external system.

**E. Choosing the Right Tool & Token Handling**
- Q22. Platform Events vs Change Data Capture vs Outbound Messages — choose.
- Q23. Salesforce Connect (external objects) vs copying data into Salesforce.
- Q24. Create a parent and its children in one request (Composite API).
- Q25. How do you handle OAuth token expiry/refresh for an external API?

**F. Zoho Books Integration — Deep-Dive on Your Project**
- Q26. Walk me through the architecture of your Zoho Books integration.
- Q27. Why Zoho Flow instead of pure Apex callouts or MuleSoft?
- Q28. Which six objects, which direction, and who is the system of record?
- Q29. Show me how you mapped fields in Deluge.
- Q30. How did Salesforce authenticate to Zoho (OAuth 2.0 / Named Credentials)?
- Q31. How did Zoho call into Salesforce, and how did you design the Apex REST class?
- Q32. How did you prevent infinite update loops between the two systems?
- Q33. What happened when a sync failed? Walk me through error handling and retries.
- Q34. How did you test it (HttpCalloutMock, Zoho side, UAT)?
- Q35. What volumes did you handle, and which limits did you watch?
- Q36. How did the Data Cloud cross-org sync relate to this work?
- Q37. If you rebuilt it today, what would you improve?

---

## A. Sync Design & Data Consistency

### Q1. Design a bidirectional sync with an ERP without infinite loops. [Advanced]

**Clarify first:** Which objects? Which fields are owned by which system (field-level system of record)? Latency (seconds vs minutes)? Volumes?

**The loop problem:**

```
SF Account updated ──► trigger ──► callout to ERP ──► ERP "customer updated" webhook
        ▲                                                        │
        └────────── inbound API updates SF Account ◄─────────────┘   (repeat forever)
```

**Defence in depth — use more than one of these:**

| Layer | Technique | Why it works |
|---|---|---|
| Salesforce trigger | Skip outbound when the running user is the **integration user** (or a custom permission like `Bypass_Outbound_Sync` assigned only to that user) | Inbound writes never echo back |
| Salesforce trigger | **Change detection** – only sync when *mapped* fields changed (`Trigger.oldMap` compare) | Irrelevant edits and no-op writes don't fire callouts |
| Data | **Origin stamp** – `Last_Sync_Source__c = 'ERP'` + `Last_Synced_At__c` set by inbound | Outbound logic can skip changes whose last writer was the ERP |
| Data | **Payload hash** – store SHA-256 of the last payload sent/received; skip if equal | Kills "ping-pong" even when the user check fails |
| External side | ERP/middleware filter: ignore events whose `modified_by` is the Salesforce API user or whose custom field `source = SF` | Breaks the loop from the other side |
| Transaction | Static recursion flag | Only stops re-entry **within one transaction**; it does *not* stop cross-system loops — say this explicitly |

```apex
public with sharing class AccountSyncHandler {
    static final Set<String> SYNCED_FIELDS = new Set<String>{'Name','BillingStreet','BillingCity','Phone'};

    public static void afterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        // 1. Inbound writes run as the integration user with this custom permission
        if (FeatureManagement.checkPermission('Bypass_Outbound_Sync')) return;

        Set<Id> toSync = new Set<Id>();
        for (Account a : newList) {
            Account old = oldMap.get(a.Id);
            for (String f : SYNCED_FIELDS) {
                if (a.get(f) != old.get(f)) { toSync.add(a.Id); break; }   // 2. change detection
            }
        }
        if (!toSync.isEmpty() && !System.isBatch() && !System.isFuture()) {
            System.enqueueJob(new AccountOutboundQueueable(toSync));      // 3. async callout
        }
    }
}
```

In the Queueable, compute a hash of the outbound payload and compare with `Last_Sync_Hash__c` before calling out.

**Interview tip:** Say "field-level ownership" — e.g., ERP owns credit limit and payment terms; Salesforce owns account owner and segment. Fields owned by the other system are read-only in Salesforce (FLS / page layout), which removes most conflicts by design.

**Tie to your experience:** This is exactly the Zoho Books problem — see Q43.

---

### Q2. How do you prevent duplicates using External IDs and upsert? [Intermediate]

1. Create a custom field on the Salesforce object, e.g. `Zoho_Invoice_Id__c`, marked **External ID** and **Unique** (case-insensitive unless you need otherwise). External ID fields are indexed.
2. Every inbound write uses **upsert on that field** — the platform matches → update, no match → insert. Re-sending the same record is harmless (idempotent).
3. Relate children using the parent's external ID — no Salesforce Id lookup query needed.
4. Store the Salesforce Id back in the external system (e.g., Zoho custom field `cf_salesforce_id`) so outbound updates can target the right record.

**Apex:**
```apex
List<Invoice__c> invoices = new List<Invoice__c>();
for (ZohoInvoice z : parsed) {
    Invoice__c inv = new Invoice__c(
        Zoho_Invoice_Id__c = z.invoice_id,
        Name               = z.invoice_number,
        Amount__c          = z.total,
        // relate to parent by its external ID — no SOQL
        Account__r         = new Account(Zoho_Customer_Id__c = z.customer_id)
    );
    invoices.add(inv);
}
Database.UpsertResult[] results =
    Database.upsert(invoices, Invoice__c.Zoho_Invoice_Id__c, false);   // allOrNone = false
```

**REST API (no code):**
```http
PATCH /services/data/v62.0/sobjects/Invoice__c/Zoho_Invoice_Id__c/460000000012345
Content-Type: application/json

{ "Name": "INV-000123", "Amount__c": 1500.00,
  "Account__r": { "Zoho_Customer_Id__c": "460000000000777" } }
```
Returns `201 Created` on insert and `200 OK` (or `204` in older API versions) on update.

**Gotchas:**
- If the external ID matches **more than one** record, upsert fails (`DUPLICATE_EXTERNAL_ID`) — hence the Unique flag.
- **Duplicate Rules / Matching Rules** are a different mechanism (fuzzy, for user-entered data). External IDs are for *system* keys.
- Two concurrent upserts with the same new key can race; one gets `DUPLICATE_VALUE` — retry it and it becomes an update.

---

### Q3. Both systems edited the same record — how do you resolve conflicts? [Advanced]

Options, best first:

1. **Avoid conflicts by design — field-level ownership.** Each field has exactly one writer system. Most real integrations should land here.
2. **Last-write-wins with timestamps.** Send `last_modified_time` from the source; inbound only applies the change if it is newer than `Last_External_Modified__c` stored in Salesforce. This also handles **out-of-order delivery**.
3. **Version numbers / optimistic locking.** The external system sends a version; reject (HTTP 409) if stale, and let the sender re-fetch.
4. **Manual review queue.** For high-value records (e.g., invoice amounts), park conflicts in a `Sync_Conflict__c` record and notify a data steward.

```apex
if (incoming.lastModified <= existing.Last_External_Modified__c) {
    log.skip('Stale update ignored for ' + incoming.id);   // out-of-order or replay
    continue;
}
```

**Interview tip:** Mention clock skew — compare the *external system's own* timestamps with each other, never an external timestamp with Salesforce's `LastModifiedDate`.

---

### Q4. How do you sync parent-child data in the right order? [Intermediate]

Problem: an Invoice arrives before its Customer exists in Salesforce → lookup fails.

Strategies:
- **Order the pipeline:** Account → Contact → Product → Invoice → Line Items → Payments. In middleware, run steps sequentially; in batch loads, run separate jobs in that order.
- **Upsert children with parent external ID** (`Account__r = new Account(Zoho_Customer_Id__c = ...)`). If the parent is missing, the row fails cleanly with `INVALID_FIELD`/"Foreign key external ID not found" → retry later.
- **Just-in-time parent creation:** inbound handler upserts a minimal parent first (only the key + name) in the same transaction, then the children. Mark it `Is_Stub__c = true` so the full sync fills it in.
- **Single atomic request:** Composite / sObject Tree API (see Q24) for creating parent + children together.
- **Retry with delay:** child failures go to the retry queue (Q12); by the next attempt the parent usually exists.

---

### Q5. Design an invoice sync (header, line items, payments) from an ERP into Salesforce. [Advanced]

**Data model:**
```
Account (Zoho_Customer_Id__c, ext ID)
  └── Invoice__c (Zoho_Invoice_Id__c, ext ID)  — Master-Detail or Lookup to Account
        ├── Invoice_Line__c (Zoho_Line_Item_Id__c, ext ID)  — Master-Detail to Invoice
        └── Payment__c (Zoho_Payment_Id__c, ext ID)  — junction if one payment covers many invoices
```

**Key decisions to talk through:**
| Topic | Decision |
|---|---|
| System of record | ERP owns invoices/payments; Salesforce is read-only for them (fields locked by FLS/layout) |
| Trigger for sync | ERP webhook/flow on create/update/void → near real-time; plus nightly reconciliation |
| Line items | Upsert lines by external ID **and delete lines that no longer exist** in the payload (compare ID sets) |
| Status mapping | `draft/sent/overdue/paid/partially_paid/void` → picklist via a mapping CMDT, never hard-coded |
| Currency | Enable multi-currency if needed; store `CurrencyIsoCode`; never convert silently |
| Rounding | Use the ERP's totals as truth; don't recompute tax in Salesforce |
| Rollups | Account "Outstanding Balance" via Roll-up Summary (master-detail) or DLRS/Flow |
| Lock contention | Many invoices for one big Account → parent row locks; process grouped by Account |

**Inbound flow (one invoice):**
```mermaid
sequenceDiagram
    participant ERP as Zoho Books / ERP
    participant MW as Middleware (Zoho Flow)
    participant SF as Salesforce Apex REST
    ERP->>MW: invoice.updated (invoice_id)
    MW->>ERP: GET /invoices/{id} (full line items)
    MW->>SF: POST /services/apexrest/v1/invoices (JSON)
    SF->>SF: upsert Account stub, Invoice, Lines (ext IDs)<br/>delete orphan lines, log result
    SF-->>MW: 200 {salesforceId, status:"UPSERTED"}
    MW->>ERP: update cf_salesforce_id (only if new)
```

**Payload contract:**
```json
{
  "invoice_id": "460000000012345",
  "invoice_number": "INV-000123",
  "customer_id": "460000000000777",
  "status": "partially_paid",
  "currency_code": "INR",
  "total": 11800.00,
  "balance": 5800.00,
  "last_modified_time": "2026-10-12T10:15:30+0530",
  "line_items": [
    { "line_item_id": "460000000099001", "item_id": "460000000055501",
      "name": "Implementation Services", "quantity": 1, "rate": 10000.00, "tax_percentage": 18 }
  ]
}
```

**Tie to your experience:** If Invoices were one of your six objects, use this exact structure in Q39.

---

### Q6. How do you handle deletes across systems? [Intermediate]

- **Prefer soft deletes**: map "void/deleted" in the source to `Status__c = 'Void'` or `Is_Deleted_In_Source__c = true` in the target. Hard deletes destroy audit history and break reporting.
- **Detecting deletes in Salesforce (outbound):** an `after delete` trigger (records are in `Trigger.old`), **CDC** (`DELETE` change events), or `getDeleted()` via the SOAP/REST API (`/sobjects/Account/deleted/?start=...&end=...`; deleted records stay in the Recycle Bin for 15 days).
- **Detecting deletes in the external system:** webhook on delete if offered; otherwise a periodic full-ID comparison (reconciliation, Q15).
- **Merges:** a Salesforce Account merge deletes the losing records and reparents children. Send the external system the `MasterRecordId` of the deleted record so it can merge too.
- **Undelete:** handle `after undelete` if the external side cares.

---

## B. Volume & Throughput

### Q7. Load 1 million records into Salesforce every night. [Advanced]

**Clarify first:** insert-only or upsert? Source (file, database, API)? Window (e.g. 2 hours)? Triggers/flows/validation on the object? Who handles failed rows?

**Choose the tool by volume:**

| Option | Use when |
|---|---|
| **Bulk API 2.0** (ingest job, `upsert` on External ID) | Default for 1M rows. Async, server-side batching, CSV in, success/failure CSVs out |
| Data Loader / ETL (Informatica, MuleSoft, Talend) | Scheduled and monitored by a data team; they call Bulk API underneath |
| Batch Apex pulling from external API | Only if there is no file/bulk interface and you must transform in Apex |
| REST composite / sObject Collections | Small volumes (hundreds/thousands), not millions |

**Bulk API 2.0 flow:**

```
1. POST /services/data/vXX.X/jobs/ingest          {"object":"Invoice__c","operation":"upsert","externalIdFieldName":"Zoho_Id__c","lineEnding":"LF"}
2. PUT  /jobs/ingest/{jobId}/batches              (CSV body, up to 150 MB base64-encoded per upload)
3. PATCH /jobs/ingest/{jobId}                     {"state":"UploadComplete"}
4. GET  /jobs/ingest/{jobId}                      (poll until JobComplete)
5. GET  /jobs/ingest/{jobId}/failedResults        (fix + reload failures)
```

**Performance and safety tuning:**
- **Sort the file by parent ID** (e.g. AccountId) so batches don't contend for the same parent lock (`UNABLE_TO_LOCK_ROW`).
- **Disable or bypass** non-essential automation during the load (custom setting / `Hierarchy` bypass flag checked by triggers and flows), and run heavy post-processing after the load.
- **Defer sharing calculations** for huge loads if the org supports it (verify in current release notes).
- Use an **External ID** so reruns are idempotent (Q2).
- Load parents before children (Q4).
- Check the daily Bulk API limit (`/limits` -> `DailyBulkV2QueryJobs`, ingest uses the shared 15,000 batch/24h historical limit; verify current numbers in docs).

**Interview tip:** Say "I'd never loop 1M records through Apex callouts" — it shows you know the limit math: one transaction handles 150 DML statements / 10,000 DML rows, so 1M rows = 100+ transactions minimum.

---

### Q8. A mass update of 50,000 records must each be sent to an external system. [Advanced]

**Math:** 100 callouts per transaction, 10 s average -> a synchronous design is impossible. Also 50,000 callouts/day at one-per-record may hit the external rate limit (Q10).

**Better designs, in order of preference:**
1. **Batch the payload, not the call.** Send 200 records per HTTP request in an array if the API supports bulk endpoints (50,000 / 200 = 250 callouts).
2. **Platform Events / CDC** -> subscriber (middleware) does the fan-out. Salesforce publishes once; the external side scales on its own.
3. **Batch Apex with `Database.AllowsCallouts`**, scope size tuned to callouts-per-execute (scope 50-100 if one callout per record, scope 200 if one bulk callout).
4. **Queueable chain** for smaller sets.

```apex
public with sharing class ErpPushBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {
    private Integer failures = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, Name, Zoho_Id__c, Amount__c FROM Invoice__c WHERE Sync_Status__c = \'Pending\'');
    }

    public void execute(Database.BatchableContext bc, List<Invoice__c> scope) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_Books/books/v3/invoices/bulk'); // Named Credential
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(scope));
        req.setTimeout(60000);
        HttpResponse res = new Http().send(req);

        for (Invoice__c inv : scope) {
            inv.Sync_Status__c = (res.getStatusCode() == 200) ? 'Synced' : 'Failed';
        }
        if (res.getStatusCode() != 200) { failures += scope.size(); }
        update scope;
    }

    public void finish(Database.BatchableContext bc) {
        if (failures > 0) { /* notify / enqueue retry job (Q12) */ }
    }
}
// Database.executeBatch(new ErpPushBatch(), 200);
```

**Note:** a `Database.Stateful` batch cannot hold callouts and DML in the same `execute` in the wrong order. Here the callout happens first, then DML, which is allowed.

**Follow-up:** *Why not a trigger on the mass update?* Triggers fire per 200-record chunk and each chunk would enqueue a Queueable; 250 chunks hits the "50 queueable jobs per transaction" limit only within one transaction, but flooding the async queue is still bad. Prefer one scheduled/batched pickup of `Sync_Status__c = 'Pending'`.

---

### Q9. Paginate through an external API that returns 200 records per page. [Intermediate]

**Three pagination styles to name:** offset/page number (`?page=2&per_page=200`), cursor/token (`next_page_token`), and `has_more_page` flag (Zoho Books uses `page_context.has_more_page`).

**Key constraint:** each callout is separate, max 100 callouts per transaction, and Queueable can chain (one child per execution, depth limit 5 in Developer/Trial orgs, unlimited-but-throttled in production; verify in docs). So use **self-chaining Queueable** — one page per job, pass the cursor forward.

```apex
public with sharing class PullInvoicesQueueable implements Queueable, Database.AllowsCallouts {
    private final Integer page;
    private final Datetime since;

    public PullInvoicesQueueable(Integer page, Datetime since) {
        this.page = page; this.since = since;
    }

    public void execute(QueueableContext ctx) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_Books/books/v3/invoices?per_page=200&page=' + page
            + '&last_modified_time=' + EncodingUtil.urlEncode(since.formatGmt('yyyy-MM-dd\'T\'HH:mm:ssZ'), 'UTF-8'));
        req.setMethod('GET');
        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() != 200) { throw new IntegrationException('Page ' + page + ' failed: ' + res.getStatus()); }

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        List<Object> items = (List<Object>) body.get('invoices');
        List<Invoice__c> rows = new List<Invoice__c>();
        for (Object o : items) {
            Map<String, Object> m = (Map<String, Object>) o;
            rows.add(new Invoice__c(Zoho_Id__c = (String) m.get('invoice_id'),
                                     Total__c = (Decimal) m.get('total')));
        }
        Database.upsert(rows, Invoice__c.Zoho_Id__c, false);

        Map<String, Object> ctxMap = (Map<String, Object>) body.get('page_context');
        if ((Boolean) ctxMap.get('has_more_page') && !Test.isRunningTest()) {
            System.enqueueJob(new PullInvoicesQueueable(page + 1, since));
        }
    }
    public class IntegrationException extends Exception {}
}
```

**Design points:** persist the **last successful page / watermark** (`last_modified_time`) in a custom setting or log record so a failure resumes instead of restarting; upsert on External ID so a re-pulled page is harmless; cap total pages as a safety valve.

---

### Q10. The external API allows 100 requests/minute. Design around it. [Advanced]

**Salesforce has no built-in "sleep" or per-minute throttle, so you design around it:**

1. **Reduce calls:** bulk endpoints, send 200 records per call, cache reference data (Custom Metadata / Platform Cache), skip unchanged records (compare hash/`LastModifiedDate`).
2. **Throttle by design:** a scheduled job runs every minute and dequeues at most N records from a **queue object** (`Outbound_Queue__c`, status `Pending`). N = quota / 2 to leave headroom.
3. **Respect HTTP 429:** read `Retry-After`, mark the row `Retry_After__c = now + seconds`, do not hammer.
4. **Single consumer:** run one batch/Queueable chain rather than many parallel jobs so you control concurrency (`FlexQueue` + `AsyncApexJob` check for running jobs).
5. **Push throttling outside Salesforce:** middleware (MuleSoft rate-limit policy, Azure API Management) with its own queue is the robust answer for high volume.

```apex
global with sharing class OutboundQueueDrain implements Schedulable {
    global void execute(SchedulableContext sc) {
        // Quota 100/min -> take 40 per run, keep headroom
        List<Outbound_Queue__c> rows = [
            SELECT Id, Payload__c, Attempts__c FROM Outbound_Queue__c
            WHERE Status__c = 'Pending' AND (Retry_After__c = null OR Retry_After__c <= :System.now())
            ORDER BY CreatedDate LIMIT 40 FOR UPDATE];
        if (!rows.isEmpty()) { System.enqueueJob(new SendRowsQueueable(rows)); }
    }
}
```

**Tip:** a Salesforce `Schedulable` runs at most once per minute via cron expression workaround (schedule 60 jobs at `0 N * * * ?`) — or chain Queueables with a delay (`System.enqueueJob(job, delayMinutes)`, 0-10 min, available in recent releases; verify).

---

### Q11. The external response is 15 MB. What breaks and how do you fix it? [Advanced]

**What breaks:**
- **Heap limit**: 6 MB sync / 12 MB async. A 15 MB body -> `System.LimitException: Apex heap size too large` as soon as you call `getBody()`.
- **Callout response size cap**: 6 MB sync / 12 MB async for HTTP response (same figure as heap in practice).
- `JSON.deserializeUntyped` multiplies memory use (maybe 3-5x the raw size).

**Fixes, best first:**
1. **Ask for less**: pagination, field filtering (`?fields=id,total`), date windows, `If-Modified-Since`.
2. **Compress**: `Accept-Encoding: gzip` is handled transparently by the platform; check the server honours it.
3. **Stream outside Apex**: have middleware or a Bulk API loader process the payload, not Apex.
4. **Async + smaller chunks**: Queueable gets 12 MB heap; still not enough for 15 MB, so combine with pagination.
5. **Files, not bodies**: have the source deliver a CSV to storage and load via Bulk API 2.0 (Q7).
6. **Typed `JSON.deserialize` into a slim wrapper class** (drops unused fields) rather than `deserializeUntyped`.
7. In streaming contexts, use `HttpResponse.getBodyAsBlob()` — still in heap, so it is not a fix, just a note.

**Interview tip:** the strong answer is "I'd change the contract (pagination/bulk) rather than fight the heap."

---

## C. Reliability & Error Handling

### Q12. Build a retry mechanism with a custom log object. [Advanced]

**Log object `Integration_Log__c`:**

| Field | Type | Purpose |
|---|---|---|
| `Direction__c` | Picklist | Inbound / Outbound |
| `Object_Name__c`, `Record_Id__c` | Text | Which record |
| `Endpoint__c`, `Http_Method__c` | Text | What was called |
| `Request_Body__c`, `Response_Body__c` | Long Text (store truncated, mask secrets/PII) | Debugging |
| `Status_Code__c` | Number | HTTP result |
| `Status__c` | Picklist | Success / Failed / Retrying / Dead |
| `Attempts__c` | Number | Retries so far |
| `Next_Retry__c` | DateTime | Backoff schedule |
| `Correlation_Id__c` | Text (External ID) | Trace across both systems |

**Classify errors before retrying:**
- **Retry**: timeouts, `CalloutException`, 429, 500, 502, 503, 504, `UNABLE_TO_LOCK_ROW`.
- **Do not retry**: 400, 401 (refresh token once, then fail), 403, 404, 422 validation errors — they will never succeed. Mark `Dead` for human review.

**Exponential backoff with scheduled pickup:**

```apex
public with sharing class RetryService {
    private static final Integer MAX_ATTEMPTS = 5;

    public static void recordFailure(Integration_Log__c log, Integer statusCode) {
        Boolean retryable = statusCode == 0 || statusCode == 429 || statusCode >= 500;
        log.Attempts__c = (log.Attempts__c == null ? 0 : log.Attempts__c) + 1;
        if (!retryable || log.Attempts__c >= MAX_ATTEMPTS) {
            log.Status__c = 'Dead';
        } else {
            Integer minutes = (Integer) Math.pow(2, log.Attempts__c); // 2,4,8,16
            log.Status__c = 'Retrying';
            log.Next_Retry__c = System.now().addMinutes(minutes);
        }
        upsert log Correlation_Id__c;
    }
}

public with sharing class RetryBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Schedulable {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Endpoint__c, Http_Method__c, Request_Body__c, Attempts__c, Correlation_Id__c
            FROM Integration_Log__c WHERE Status__c = 'Retrying' AND Next_Retry__c <= :System.now()]);
    }
    public void execute(Database.BatchableContext bc, List<Integration_Log__c> scope) {
        // re-send each one with the SAME Correlation_Id__c as an idempotency key (Q14), then update log
    }
    public void finish(Database.BatchableContext bc) {}
    public void execute(SchedulableContext sc) { Database.executeBatch(this, 20); }
}
```

**Key principles:** the retry must be **idempotent** (same idempotency key or upsert on External ID); persist the log **outside** the failing transaction (if the main transaction rolls back, your log also rolls back — publish a Platform Event with `PublishImmediately` behaviour or log from a separate Queueable); cap attempts; alert on `Dead` rows.

---

### Q13. The external system is down for 6 hours. What happens to your data? [Advanced]

**Honest answer: it depends on whether you built for it.**

| Design | Outcome after 6 h |
|---|---|
| Synchronous callout from trigger, no persistence | Callouts fail, users see errors or silent data loss. Worst case |
| Queueable + log, retries 5x over ~1 hour | Retries exhausted, rows become `Dead` — recover manually |
| **Outbox pattern: change recorded in Salesforce first, delivered later** | Rows stay `Pending`, drain automatically when the system returns |
| Platform Events / CDC | Replay retention 72 hours (verify), the subscriber resumes from its last `replayId` |

**Recommended design:**
1. **Outbox**: the business transaction writes `Outbound_Queue__c` (or flags the record `Sync_Status__c = 'Pending'`). Delivery is a separate step. Data is never lost because it is already committed in Salesforce.
2. **Circuit breaker**: after N consecutive failures, a Custom Metadata/Custom Setting flag `Integration_Paused__c = true` stops further calls (don't burn callout limits and logs). A scheduled health check (GET `/ping`) flips it back.
3. **Backoff**: retry gaps of minutes, then a slow drain on recovery to avoid a thundering herd, respecting rate limits (Q10).
4. **Ordering**: replay in `CreatedDate` order per record; or send only the **latest state** per record, not every intermediate change.
5. **Alerting**: email/Slack when the circuit opens; dashboard of `Pending` count.
6. **Reconciliation** after recovery (Q15) as a safety net.

**Follow-up:** *What if users keep editing during the outage?* Fine: updates coalesce — mark the record `Pending` again, and send current state when the system returns.

---

### Q14. Design an idempotent inbound endpoint. [Advanced]

**Idempotent** = calling it N times has the same effect as calling it once. Needed because senders retry on timeouts, and webhooks are delivered "at least once".

**Techniques:**
1. **Upsert on an External ID** (natural idempotency for create/update).
2. **Idempotency key** header (`Idempotency-Key` / `X-Request-Id`) stored in a unique External-ID field on a log/receipt object; if it already exists, return the stored result.
3. **Version/timestamp guard**: ignore an event older than what you already applied (`last_modified_time` <= stored value) so out-of-order delivery doesn't regress data.
4. **Return the same status and body** for a duplicate (200, not 409), so the sender stops retrying.

```apex
@RestResource(urlMapping='/zoho/invoices/v1/*')
global with sharing class ZohoInvoiceInbound {

    global class Result { public String status; public String message; public Id recordId; }

    @HttpPost
    global static Result upsertInvoice() {
        RestRequest req = RestContext.request;
        String idemKey = req.headers.get('X-Request-Id');
        Result r = new Result();

        if (String.isBlank(idemKey)) {
            RestContext.response.statusCode = 400;
            r.status = 'error'; r.message = 'X-Request-Id required'; return r;
        }
        // 1. Have we seen this request?
        List<Integration_Log__c> seen = [SELECT Id, Status__c, Record_Id__c FROM Integration_Log__c
                                         WHERE Correlation_Id__c = :idemKey LIMIT 1];
        if (!seen.isEmpty() && seen[0].Status__c == 'Success') {
            r.status = 'duplicate'; r.recordId = (Id) seen[0].Record_Id__c; return r;
        }
        try {
            InvoiceDto dto = (InvoiceDto) JSON.deserialize(req.requestBody.toString(), InvoiceDto.class);
            Invoice__c inv = new Invoice__c(Zoho_Id__c = dto.invoice_id, Total__c = dto.total,
                                            Last_Zoho_Modified__c = dto.last_modified_time);
            // 2. Stale-event guard
            List<Invoice__c> existing = [SELECT Id, Last_Zoho_Modified__c FROM Invoice__c
                                         WHERE Zoho_Id__c = :dto.invoice_id LIMIT 1];
            if (!existing.isEmpty() && existing[0].Last_Zoho_Modified__c >= dto.last_modified_time) {
                r.status = 'ignored_stale'; return r;
            }
            Database.UpsertResult ur = Database.upsert(inv, Invoice__c.Zoho_Id__c, true);
            insert new Integration_Log__c(Correlation_Id__c = idemKey, Status__c = 'Success',
                                          Record_Id__c = ur.getId(), Direction__c = 'Inbound');
            r.status = 'ok'; r.recordId = ur.getId();
        } catch (Exception e) {
            RestContext.response.statusCode = 500;   // sender may retry
            r.status = 'error'; r.message = e.getMessage();
        }
        return r;
    }
    public class InvoiceDto { public String invoice_id; public Decimal total; public Datetime last_modified_time; }
}
```

**Status codes:** 2xx = do not retry; 4xx (bad payload) = sender must fix; 5xx = retry. Return 200 for duplicates.

**Race:** two identical requests arrive simultaneously — a unique External ID on the log insert makes the second fail; catch `DUPLICATE_VALUE` and return the duplicate response.

---

### Q15. How do you prove both systems are in sync (reconciliation)? [Intermediate]

1. **Counts and totals** per object per day (e.g. invoices created yesterday: 1,204 in Zoho vs 1,204 in Salesforce; sum of `Total__c` equals).
2. **Compare IDs**: pull the list of External IDs from both sides, diff them: missing in SF, missing in Zoho, orphaned.
3. **Compare hashes/modified timestamps** for a sample or a full set (`SHA-256` of key fields) to detect silent drift.
4. **Automate nightly**: a scheduled batch writes a `Reconciliation__c` row (Object, Date, SF_Count, Ext_Count, Missing_Ids__c, Status). Mismatch triggers an alert.
5. **Self-heal**: re-queue the missing records into the normal sync path (idempotent upsert makes this safe).
6. Include **deletes** (soft-delete flag) and records filtered out by design, otherwise counts never match.

**Tip:** Reconciliation is what catches the failures your retry logic missed. Mention it unprompted.

---

### Q16. Design monitoring and alerting for an integration. [Intermediate]

**What to measure:** success rate, error rate by code, `Pending`/`Retrying`/`Dead` backlog, end-to-end latency (created -> synced), API and callout limit consumption, token-refresh failures.

**Salesforce toolbox:**
- `Integration_Log__c` + list views/reports/dashboard (failed in last 24 h by object and error).
- **Flow/Apex alert**: when `Status__c` changes to `Dead`, send an email / Slack / Platform Event.
- **Event Monitoring** (`ApiEvent`, `RestApiEvent`, `LoginEvent`, `ApexCallout`, add-on licence, verify) for inbound/outbound traffic.
- **Setup -> Apex Jobs / Scheduled Jobs / Platform Event usage**; `/limits` REST resource for API usage; `Limits.getCallouts()` logged per transaction.
- **Debug logs / Apex Exception Emails** for unhandled exceptions; **Nebula Logger** or similar for structured logging.
- **Health-check job** pinging the external API every few minutes.

**Alert thresholds example:** >2% failures over 15 min, any `Dead`, backlog older than 30 min, API usage >80% of daily limit.

**Operate:** a runbook per alert (who, what to check, how to replay), and a replay button (Flow/LWC re-queues `Dead` rows).

---

## D. Transaction & Governor Constraints

### Q17. "You have uncommitted work pending" — callouts after DML. [Intermediate]

**Error:** `System.CalloutException: You have uncommitted work pending. Please commit or rollback before calling out.`

**Why:** a callout holds the transaction open waiting for a response; Salesforce disallows it if there are uncommitted DML changes in the same transaction (database locks and rollback semantics).

**Fixes:**
1. **Callout first, DML after** (reorder) — works when the DML depends on the response.
2. **Move the callout to async**: `@future(callout=true)` or, better, **Queueable with `Database.AllowsCallouts`**, enqueued after the DML.
3. **Platform Event / CDC** -> subscriber does the callout.
4. **Separate transactions via Batch** (callout in `execute`, each execute is its own transaction).

```apex
// BAD
insert acc;
HttpResponse res = new Http().send(req);   // CalloutException

// GOOD
insert acc;
System.enqueueJob(new AccountSyncQueueable(new List<Id>{ acc.Id }));
```

**Gotchas:**
- The restriction applies to any DML earlier in the transaction, including DML in other classes or triggers.
- Queueable from a trigger passes **IDs**, then re-queries fresh data.
- In tests, `Test.startTest()/stopTest()` runs the queued job; set the mock before `startTest()`.
- Callout then DML then callout again is also blocked after the first DML.

---

### Q18. How do you make a callout from a trigger? [Intermediate]

You **cannot** callout synchronously from a trigger (the DML is uncommitted, Q17, and the trigger would block the user's save). Do it async:

```apex
trigger AccountTrigger on Account (after insert, after update) {
    if (TriggerControl.isBypassed('Account')) { return; }   // loop/bypass guard (Q1)
    AccountSyncService.enqueue(Trigger.newMap.keySet());
}

public with sharing class AccountSyncService {
    public static void enqueue(Set<Id> ids) {
        if (ids.isEmpty()) { return; }
        // Guard: one queueable per transaction batch, avoid 50-job limit
        if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            System.enqueueJob(new AccountSyncQueueable(ids));
        }
    }
}

public with sharing class AccountSyncQueueable implements Queueable, Database.AllowsCallouts {
    private final Set<Id> ids;
    public AccountSyncQueueable(Set<Id> ids) { this.ids = ids; }
    public void execute(QueueableContext ctx) {
        List<Account> accts = [SELECT Id, Name, Zoho_Id__c FROM Account WHERE Id IN :ids WITH USER_MODE];
        // one bulk callout, then update Sync_Status__c via DML AFTER the callout
    }
}
```

**Rules:**
- **Bulkify**: one job for all records in `Trigger.new` (not one job per record).
- **Pass IDs**, not sObjects, so the job reads fresh data.
- **Avoid re-entrancy**: Queueable -> DML on Account -> trigger fires again -> Queueable... Use a static flag and a "changed fields" check (compare `Trigger.oldMap`).
- Alternatives: `@future(callout=true)` (cannot be called from batch/future, takes primitives only), **Platform Event** published from the trigger (decoupled, replayable), **CDC** (no trigger at all).
- **Trigger-published Platform Events** avoid per-transaction async limits (max 50 queueables, 50 futures/transaction... 100 in newer docs for sync contexts; verify).

---

### Q19. Batch Apex needs to make callouts for 200,000 records. [Advanced]

- Implement **`Database.AllowsCallouts`** on the batch class.
- **Limits per `execute`:** 100 callouts, 120 s cumulative callout time, 12 MB heap. 200,000 / scope 100 = 2,000 `execute` calls, each one callout per record needs scope <= 100 (or use a bulk endpoint, scope 200).
- **Callouts then DML** inside each `execute` (Q17 order).
- **`Database.Stateful`** only if you need counters across batches (it serialises state each time, so keep it small).
- **Throughput:** at ~1 s per callout and scope 100, one execute ~100 s; 2,000 executes run sequentially (one batch job is serial), ~55 hours. Fixes: bulk endpoint (scope 200, 1 callout each), split into several parallel batch jobs by key range, or move to Bulk API / middleware.
- **At most 5 batch jobs** run concurrently, the others queue in the Flex Queue (up to 100 holding).
- Keep the **queries selective**; `QueryLocator` supports up to 50 million rows.
- Make it resumable: mark `Sync_Status__c`/`Last_Synced__c` as you go so a rerun skips finished rows.

**Interview tip:** do the math out loud — it shows you design to limits, not by hope.

---

### Q20. A user clicks a button and the external API takes 40 seconds. [Intermediate]

**Problems:** sync Apex callout limit is 120 s total but the **default timeout is 10 s** (set it explicitly, max 120,000 ms); a user staring at a spinner for 40 s is bad UX; **Visualforce/Aura/LWC controller** requests also hold a long-running-request slot (concurrent limit 10 requests running >5 s per org: "Concurrent Apex request limit"; ApexClass long-running requests).

**Better: make it asynchronous with feedback.**
1. Button -> Apex (`@AuraEnabled`) enqueues a **Queueable** and returns immediately with a job/record Id.
2. Update a status field (`Sync_Status__c = 'In Progress'`).
3. Queueable makes the callout, writes result and sets `Completed/Failed`.
4. UI gets notified via **Platform Event / empApi** (LWC `lightning/empApi`) or **Pub/Sub** — or just refreshes with `getRecordNotifyChange` / `refreshApex`; show a toast on completion.

```javascript
// LWC
import { subscribe, onError } from 'lightning/empApi';
connectedCallback() {
    subscribe('/event/Sync_Result__e', -1, (msg) => {
        if (msg.data.payload.Record_Id__c === this.recordId) { /* toast + refresh */ }
    });
}
```

**If it must be synchronous:** set `req.setTimeout(60000)`, use **Continuation** (Visualforce/Aura/LWC `@AuraEnabled(continuation=true)`) which frees the server thread while waiting (up to 3 callouts, 120 s).

---

### Q21. Send real-time order updates from Salesforce to an external system. [Intermediate]

**"Real-time" means seconds, not milliseconds — clarify.** Options:

| Option | Pros | Cons |
|---|---|---|
| **Record-triggered Flow -> HTTP Callout action** (asynchronous path) | No code, Named Credential, quick | Limited retry/logging, complexity at volume |
| **Trigger -> Queueable callout** | Full control, bulkified, custom retry/log | Per-transaction async limits, you build the plumbing |
| **Platform Event** (trigger/Flow publishes `Order_Update__e`) -> middleware subscribes (CometD/Pub-Sub API) | Decoupled, replay 72 h, scales | Needs a subscriber |
| **CDC on Order** -> subscriber | No code in Salesforce, includes changed fields, covers UI/API/Flow changes | Entity must support CDC, 3-day retention, allocation limits |
| **Outbound Message** | Declarative, built-in retry up to 24 h | SOAP only, fixed fields |

**My default recommendation:** CDC (or a Platform Event if I need a curated payload) with a subscriber that calls the ERP, because it **decouples** order saving from ERP availability and survives outages by replay. For a small project with no middleware: Flow/trigger -> Queueable + `Integration_Log__c` retries (Q12).

**Mention:** filter so you only send meaningful changes (`Status` changed), include a **correlation ID** and **idempotency key**, and send the **latest state** rather than a delta if ordering is uncertain.

---

## E. Choosing the Right Tool & Token Handling

### Q22. Platform Events vs Change Data Capture vs Outbound Messages — choose. [Intermediate]

| | **Platform Events** | **CDC** | **Outbound Message** |
|---|---|---|---|
| Triggered by | You publish explicitly (Apex, Flow, API) | Automatically on create/update/delete/undelete of enabled objects | Workflow rule (legacy) / Flow, on record criteria |
| Payload | Custom fields you define | Changed fields (+ header with `changeType`, `commitUser`, `recordIds`) | Fixed field list in SOAP envelope |
| Protocol | CometD, Pub/Sub API (gRPC), Apex triggers, Flow | Same | SOAP/HTTPS to an endpoint, WSDL-based |
| Retention/replay | 72 h (high-volume events) | 3 days | Retries for up to 24 h (queue) |
| Best for | Business events ("OrderShipped"), decoupled messaging, inbound events too | Data replication to warehouse/ERP/another org | Simple legacy push to SOAP endpoint, no code |
| Needs a subscriber | Yes | Yes | Endpoint must accept SOAP and ack |

**Rule of thumb:**
- "Tell me **whenever data changes**" -> **CDC**.
- "Tell me **something happened**, with my own payload, maybe from outside SF too" -> **Platform Event**.
- "Quick no-code push to a **SOAP** endpoint" -> **Outbound Message** (legacy; prefer Flow HTTP callout/PE for new work).

**Gotchas:** PE publish counts against hourly/daily allocation; CDC events are delivered after commit; PE `PublishAfterCommit` vs `PublishImmediately` behaviour matters on rollback; subscribers should be idempotent (at-least-once). Verify allocations in current release notes.

---

### Q23. Salesforce Connect (external objects) vs copying data into Salesforce. [Intermediate]

**Salesforce Connect** exposes external data as **External Objects (`__x`)** via OData 2.0/4.0, a Cross-Org adapter, or a custom Apex adapter. Data stays in the source and is fetched live on demand.

| Factor | Salesforce Connect (virtualise) | Copy / replicate |
|---|---|---|
| Data freshness | Always current | As fresh as your sync |
| Storage | None | Consumes storage |
| Speed | Each view = a live callout, depends on source | Fast, local |
| Reporting | Limited (no standard report joins on big data, no history) | Full reporting, formulas, roll-ups |
| Automation | Limited triggers (only via events/Apex on external objects with restrictions), no workflow on `__x` | Full |
| Search | Limited SOSL | Full |
| Offline source | Unavailable | Still works |
| Cost | Separate licence | Integration development |
| Relationships | Indirect/external lookups | Real lookups/master-detail |

**Decide:** virtualise **large, rarely used, reference** data you must always see fresh (e.g. a 50M-row order history, shown on the Account); copy **data you report on, automate on, or must have when the source is down** (e.g. invoices for revenue dashboards).

**Hybrid:** copy a summary (balance, last invoice date) and virtualise the detail.

**Limits:** callouts for external objects count against limits (verify); OData source needs good filtering/paging support.

---

### Q24. Create a parent and its children in one request (Composite API). [Advanced]

**Why:** one HTTP request instead of many (saves API calls and round trips), optionally in **one transaction (`allOrNone`)**.

**Composite resource (up to 25 subrequests), referencing earlier results with `@{referenceId.id}`:**

```json
POST /services/data/v62.0/composite
{
  "allOrNone": true,
  "compositeRequest": [
    { "method": "POST", "url": "/services/data/v62.0/sobjects/Account", "referenceId": "newAcct",
      "body": { "Name": "Acme Ltd", "Zoho_Id__c": "460000000000777" } },
    { "method": "POST", "url": "/services/data/v62.0/sobjects/Contact", "referenceId": "newCon",
      "body": { "LastName": "Rao", "AccountId": "@{newAcct.id}" } },
    { "method": "POST", "url": "/services/data/v62.0/sobjects/Opportunity", "referenceId": "newOpp",
      "body": { "Name": "Acme Deal", "StageName": "Prospecting", "CloseDate": "2026-12-31",
                "AccountId": "@{newAcct.id}" } }
  ]
}
```

**Alternatives:**
- **sObject Tree** (`/composite/tree/Account`): nested parent-with-children JSON, up to 200 records, one transaction, all-or-none; no cross-object references beyond the tree.
- **Composite Graph** (`/composite/graph`): multiple independent graphs of up to 500 nodes, each atomic.
- **sObject Collections** (`/composite/sobjects`): up to 200 records of the same/mixed types, no references.
- **External-ID relationship** without Composite: `"Account": {"Zoho_Id__c": "460..."}` links a child to a parent by External ID in a single call (Q4).
- **Batch** (`/composite/batch`): up to 25 independent subrequests, no references, not atomic.

**In Apex callouts to Salesforce** (e.g. org-to-org) the same endpoints apply. **Mention:** each subrequest still counts toward governor limits in its own execution (subrequests run as separate DML contexts, verify), and a failure with `allOrNone=true` rolls back everything.

---

### Q25. How do you handle OAuth token expiry/refresh for an external API? [Intermediate]

**Best answer: let the platform do it.** Use a **Named Credential + External Credential** (OAuth 2.0 Authorization Code / Client Credentials / JWT Bearer). Salesforce stores tokens encrypted, fetches the access token, **refreshes it automatically** with the refresh token, and injects `Authorization: Bearer ...` into `callout:Name/...` requests. Your Apex never sees the token.

```apex
HttpRequest req = new HttpRequest();
req.setEndpoint('callout:Zoho_Books/books/v3/invoices?organization_id=' + orgId);
req.setMethod('GET');
HttpResponse res = new Http().send(req);   // token added and refreshed by platform
```

**When you must manage it yourself (legacy/custom auth):**
1. Store `access_token`, `refresh_token`, `expires_at` **encrypted** (Protected Custom Metadata/Custom Setting, or Platform Cache with Protected scope; never in plain fields).
2. Before each call, check `expires_at`; if within e.g. 60 s, refresh.
3. On **401**, refresh once and retry once; if it fails again, log and alert (don't loop).
4. **Don't DML to store the new token before a callout** (Q17) — keep it in Platform Cache or save after callouts, or refresh in a separate Queueable.
5. **Concurrency:** parallel jobs may refresh at once; some providers (Zoho) **limit active access tokens per refresh token** (about 10 per 10 minutes, verify), so serialise refresh or cache the token.

**Zoho specifics:** access tokens last 1 hour; refresh tokens do not expire unless revoked; data-centre-specific domains (`accounts.zoho.in` vs `.com`) — wrong DC causes `invalid_client`. Say [your DC and scopes] in the interview.

**Failure mode to mention:** a refresh token revoked (user removed, password reset, app re-authorised) = all callouts 401 until re-authenticated — monitor and alert on 401s.

---

## F. Zoho Books Integration — Deep-Dive on Your Project

> Replace every `[placeholder]` with your real facts. Answers are written in first person so you can rehearse them aloud. Keep each answer to 60-90 seconds, then stop and let them probe.

### Q26. Walk me through the architecture of your Zoho Books integration. [Intermediate]

**Model answer:**
"I built a bidirectional integration between Zoho Books and Salesforce covering six objects: [Account/Customer, Contact, Item/Product, Invoice, Payment, Estimate — replace with your six]. There are two paths.

**Salesforce -> Zoho:** a [record-triggered Flow / Apex trigger] fires on create or update, and an async [Queueable / Zoho Flow webhook] calls the Zoho Books REST API through a **Named Credential** using OAuth 2.0. Zoho's response gives me the Zoho record ID, which I store in an External ID field on the Salesforce record.

**Zoho -> Salesforce:** Zoho Books fires a webhook/Custom Function into **Zoho Flow**, where a **Deluge** script maps the fields and calls my **Apex REST** endpoint, authenticated as a dedicated integration user via OAuth. Apex upserts on the Zoho ID so the call is idempotent.

I protected against loops with [an `Integration_Source__c`/`Last_Synced_By__c` flag and a last-modified comparison], and every call writes to [`Integration_Log__c`] with retries for transient errors. On top of that I built a **Data Cloud cross-org sync** for [purpose], and wrote **HttpCalloutMock** tests for the outbound side."

```
Salesforce ──(Flow/Queueable, REST, Named Cred, OAuth2)──► Zoho Books API
Salesforce ◄──(Apex REST, Connected App/OAuth)── Zoho Flow (Deluge mapping) ◄── Zoho Books webhooks
                         └── Integration_Log__c  (status, retries, correlation Id)
```

**Follow-up to expect:** "Draw it." Practise sketching this in 60 seconds.

---

### Q27. Why Zoho Flow instead of pure Apex callouts or MuleSoft? [Intermediate]

**Model answer:**
"Zoho Books can't call Salesforce natively with complex transformation, and Zoho Flow is already licensed with Zoho One/Books [verify: your licence], so it was the natural no-extra-cost integration layer on the Zoho side. It gives me triggers on Zoho events (invoice created, payment recorded), Deluge for field mapping, built-in connectors for authentication, and a run history UI the finance team can read.

I did not use MuleSoft because [budget / volume of about [N] records per day / team skills]. At that volume the cost and ops overhead of an enterprise ESB wasn't justified. I kept the Salesforce-to-Zoho direction in Apex/Flow because I wanted full control of retries, logging and transaction behaviour inside Salesforce.

The **trade-offs** I accepted: Flow has execution/task limits [plan-based, [N] tasks/month], less version control and testing than code, and debugging spans two platforms. If volume grew 10x or we added more systems, I'd move to middleware or an event-driven design."

**Tip:** Showing you know when your choice stops being right is the senior signal.

---

### Q28. Which six objects, which direction, and who is the system of record? [Intermediate]

**Model answer:**
"The six objects are [list]. I decided ownership per object, not per integration:

| Object | Direction | System of record | Key |
|---|---|---|---|
| Account <-> Customer | Bidirectional | [Salesforce for master data] | `Zoho_Customer_Id__c` |
| Contact <-> Contact Person | Bidirectional | [Salesforce] | `Zoho_Contact_Id__c` |
| Product <-> Item | [SF -> Zoho or Zoho -> SF] | [Zoho Books (finance)] | `Zoho_Item_Id__c` |
| Invoice | [Zoho -> SF] (read-only in SF) | Zoho Books | `Zoho_Invoice_Id__c` |
| Payment | [Zoho -> SF] | Zoho Books | `Zoho_Payment_Id__c` |
| [Estimate/Quote or Credit Note] | [direction] | [system] | [key] |

Rule: **financial documents belong to Zoho Books**, because that's the accounting source of truth; Salesforce shows them for sales visibility. **Customer master data** is created in Salesforce and pushed to Zoho. For conflicts on bidirectional objects I used [last-modified-wins / field-level ownership]."

**Linked concepts:** conflict resolution (Q3), parent-child ordering (Q4), invoice structure (Q5).

---

### Q29. Show me how you mapped fields in Deluge. [Intermediate]

**Model answer:**
"In Zoho Flow I used a custom function in Deluge that takes the Zoho webhook payload, builds a map shaped like my Apex DTO, handles nulls and data types, and posts it to my Apex REST endpoint."

```javascript
// Deluge custom function in Zoho Flow
response = Map();
inv = invoiceData.get("invoice");               // payload from the Zoho Books trigger
payload = Map();
payload.put("invoice_id", inv.get("invoice_id"));
payload.put("invoice_number", inv.get("invoice_number"));
payload.put("customer_id", inv.get("customer_id"));
payload.put("status", inv.get("status"));
payload.put("total", inv.get("total").toDecimal());
payload.put("balance", inv.get("balance").toDecimal());
payload.put("last_modified_time", inv.get("last_modified_time"));

lines = List();
for each li in inv.get("line_items")
{
    row = Map();
    row.put("line_item_id", li.get("line_item_id"));
    row.put("item_id", li.get("item_id"));
    row.put("quantity", li.get("quantity").toDecimal());
    row.put("rate", li.get("rate").toDecimal());
    lines.add(row);
}
payload.put("line_items", lines);

headers = Map();
headers.put("Content-Type", "application/json");
headers.put("X-Request-Id", inv.get("invoice_id") + "-" + inv.get("last_modified_time"));  // idempotency key

resp = invokeurl
[
    url :"[https://yourInstance.my.salesforce.com/services/apexrest/zoho/invoices/v1/]"
    type :POST
    parameters :payload.toString()
    headers :headers
    connection :"[salesforce_connection_name]"
];
info resp;
return resp;
```

"Things I handled: **date formats** (Zoho returns ISO with offset; I converted to UTC), **number types** (`toDecimal()` so strings don't break Apex), **null-safe** gets, **status mapping** (Zoho `sent/overdue/paid` -> my picklist values), and **picklist/currency differences**. I kept the mapping in one place so changes didn't touch Apex."

**Follow-up:** *Where does the mapping live — Deluge or Apex?* "[Shape/transform in Deluge, business rules and validation in Apex, so Apex stays the single gatekeeper.]"

---

### Q30. How did Salesforce authenticate to Zoho (OAuth 2.0 / Named Credentials)? [Intermediate]

**Model answer:**
"I registered a **Server-based client** in the Zoho API Console and requested scopes like `ZohoBooks.invoices.ALL`, `ZohoBooks.contacts.ALL` [list yours] — least privilege. In Salesforce I created an **Auth Provider / External Credential** with the Zoho authorize and token URLs [data centre: `accounts.zoho.[in/com/eu]`], the client ID/secret, and a **Named Credential** pointing at `https://www.zohoapis.[dc]`. A **Permission Set** grants access to the External Credential principal, so only the integration user and the classes that need it can call.

Apex just uses `callout:Zoho_Books/books/v3/...`. Salesforce adds the Bearer token and **refreshes it automatically** using the refresh token, so I had no token handling or secrets in code. The `organization_id` is passed as a query parameter [stored in Custom Metadata].

Issues I hit: [wrong data centre domain, scope missing causing 401/`invalid_scope`, refresh token revoked when the API client was regenerated — pick the real one]."

**Follow-up:** *Why not a Remote Site Setting + stored token?* "Because it stores secrets in data, needs custom refresh logic, and fails the security review. Named Credentials give encrypted storage and managed refresh." See Q25.

---

### Q31. How did Zoho call into Salesforce, and how did you design the Apex REST class? [Advanced]

**Model answer:**
"Zoho Flow calls `/services/apexrest/zoho/<object>/v1/` with an OAuth access token from a **Connected App** [Client Credentials / JWT / web server flow] mapped to a dedicated **integration user** with a permission set limited to the six objects and the Apex class.

Design points:
- **One class per object domain**, `@RestResource(urlMapping='/zoho/invoices/v1/*')`, versioned in the URL so I can change contracts.
- `with sharing`, and **DML in `USER_MODE`/permission-checked** [verify which you used].
- **DTO classes** with typed `JSON.deserialize` and validation, returning a standard response `{status, message, recordId, errors[]}`.
- **Idempotent**: upsert on the Zoho External ID, plus a stale-event guard on `last_modified_time`, and `X-Request-Id` logged (Q14).
- **Bulk-safe**: accept an array, `Database.upsert(rows, field, false)`, return per-record results so one bad record doesn't fail the batch.
- Correct **HTTP status codes**: 200 success/duplicate, 400 bad payload, 500 transient so Zoho retries.
- **Parent resolution** by External ID (Account before Invoice, Invoice before Payment) [and what I did if the parent hadn't arrived yet: [queued/retried/created a placeholder]]."

```apex
@RestResource(urlMapping='/zoho/payments/v1/*')
global with sharing class ZohoPaymentInbound {
    @HttpPost
    global static ZohoResponse receive() {
        List<PaymentDto> dtos = (List<PaymentDto>) JSON.deserialize(
            RestContext.request.requestBody.toString(), List<PaymentDto>.class);
        // map, upsert by Zoho_Payment_Id__c with Database.upsert(..., false), build per-row results
        return ZohoResponse.from(/* results */);
    }
}
```

---

### Q32. How did you prevent infinite update loops between the two systems? [Advanced]

**Model answer:**
"A change in Salesforce is pushed to Zoho, Zoho then fires its own 'updated' event, which comes back to Salesforce and would trigger another push. I broke the cycle at several layers:

1. **Source marker**: inbound updates from Zoho set `Last_Sync_Source__c = 'Zoho'` [or a hidden checkbox `Skip_Outbound__c`]; the outbound Flow/trigger skips records where that marker is set and then clears it.
2. **Changed-fields filter**: the outbound path only fires when synced fields actually change (`ISCHANGED` in Flow, or comparing `Trigger.oldMap`), so a no-op write doesn't push.
3. **Timestamp comparison**: the inbound endpoint ignores an event with `last_modified_time` <= the stored value, and outbound skips if the Zoho copy is already identical (hash of mapped fields).
4. **Integration-user check**: outbound logic doesn't run when `UserInfo.getUserId()` is the integration user.
5. **Static recursion guard** within a single transaction.

I tested it by editing a record in each system and checking the log showed exactly one hop."

**Linked:** Q1 for the full pattern. Be ready to say which layer you actually used: [your choice].

---

### Q33. What happened when a sync failed? Walk me through error handling and retries. [Advanced]

**Model answer:**
"Every outbound call goes through a service class that writes an `Integration_Log__c` row [fields: object, record Id, direction, request, response, status code, attempts, next retry]. I classify the failure:

- **Transient** (timeouts, 429, 5xx, row lock): status `Retrying`, exponential backoff, picked up by a scheduled [Batch/Queueable] up to [5] attempts.
- **Permanent** (400/422 validation, missing mandatory Zoho field, duplicate customer name, 404): marked `Failed` immediately with the Zoho message, and surfaced to [the finance/ops team via a list view + email alert].
- **Auth** (401): refresh handled by the Named Credential; if it still fails, alert, since someone must re-authorise.

On the Zoho -> Salesforce side, Flow's own run history showed failures, and the Apex endpoint returned a 5xx for transient errors so that Zoho would retry, and 200 with an error list for per-record data problems.

Examples I saw: [e.g. Zoho rejected an invoice because the customer didn't exist yet — fixed by ordering Account sync first; or 'Invalid value passed for tax_id']. I also did a [weekly/nightly] reconciliation comparing counts and IDs."

**See:** Q12, Q13, Q15, Q16.

---

### Q34. How did you test it (HttpCalloutMock, Zoho side, UAT)? [Intermediate]

**Model answer:**
"On the Salesforce side, I wrote **`HttpCalloutMock`** implementations that return Zoho-shaped JSON for success, 400 validation error, 429, 500 and timeout cases, and a `MultiStaticResourceCalloutMock`/custom mock for flows that make several calls. Tests set the mock before `Test.startTest()`, run the Queueable between `startTest`/`stopTest`, then assert the log row, status fields and retry date with `Assert.areEqual`. For the inbound Apex REST, I built a `RestRequest`/`RestResponse` in the test, set `RestContext`, called the method, and asserted idempotency by posting the same payload twice. Coverage was [N]%, but I focused on meaningful assertions, bulk (200 records) and negative paths."

```apex
@IsTest
private class ZohoCalloutTest {
    private class ZohoMock implements HttpCalloutMock {
        private final Integer code; private final String body;
        ZohoMock(Integer code, String body) { this.code = code; this.body = body; }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code); res.setHeader('Content-Type', 'application/json'); res.setBody(body);
            return res;
        }
    }
    @IsTest static void createsInvoiceAndStoresZohoId() {
        Test.setMock(HttpCalloutMock.class, new ZohoMock(201, '{"code":0,"invoice":{"invoice_id":"460001"}}'));
        Invoice__c inv = new Invoice__c(Name = 'Test');
        insert inv;
        Test.startTest();
        System.enqueueJob(new ZohoInvoiceQueueable(new List<Id>{ inv.Id }));
        Test.stopTest();
        Assert.areEqual('460001', [SELECT Zoho_Id__c FROM Invoice__c WHERE Id = :inv.Id].Zoho_Id__c);
    }
}
```

"On the Zoho side I tested Deluge functions with sample payloads in the Flow editor and a **Zoho Books sandbox/test organisation** [verify what you used], then ran **UAT** with finance on [scenarios: partial payments, credit notes, multi-currency]. I couldn't unit-test the real Zoho API, so I covered it with contract examples copied from real responses."

---

### Q35. What volumes did you handle, and which limits did you watch? [Intermediate]

**Model answer:**
"Typical volume was [N] records/day per object, with peaks of [N] during [month-end invoicing / initial data load]. The limits I watched:

- **Salesforce:** 100 callouts per transaction and 120 s cumulative; async limits (50 queueable jobs per transaction); the 'uncommitted work pending' rule; inbound API request limit (24-hour) for the integration user; Apex CPU and heap for large payloads.
- **Zoho Books API:** about [100 requests/minute per organisation, and a daily cap by plan — verify your plan] and 429 handling; page size 200; per-organisation request throttling.
- **Zoho Flow:** task/execution allowance on our plan.

How I coped: sent only changed records, used bulk endpoints/arrays where Zoho allowed it, throttled the drain job, and ran the **initial load** separately [via Data Loader/Bulk API with External IDs] rather than through the live integration."

**Link:** Q7, Q8, Q10.

---

### Q36. How did the Data Cloud cross-org sync relate to this work? [Advanced]

**Model answer:**
"The Zoho integration fed [Org A] with finance data. I then built a **Data Cloud** based sync so [Org B] could see [the same Account/Invoice data / a unified customer profile]. In Data Cloud I [ingested the Salesforce objects through the Salesforce CRM connector, mapped them to Data Model Objects, and shared/activated them to the second org via [Data Share / Data Cloud-triggered flow / Activation target — state what you used]].

The reason for using Data Cloud instead of a point-to-point org-to-org callout was [volume / need for a unified profile / no custom code / Salesforce Connect cost]. The key design points were [identity resolution keys, refresh schedule (batch vs streaming), and handling updates so the second org doesn't push back into Zoho — the same loop-prevention idea]. The limitation was [latency of N minutes / credits consumption]."

**Be careful:** Data Cloud features are release-dependent (verify in current release notes). If asked beyond what you built, say "I'd have to check; here's how I'd approach it".

**Alternatives you should name:** Salesforce Connect cross-org adapter, Platform Events/CDC + Pub/Sub API subscriber, REST/Composite API with Named Credentials, MuleSoft (Q23, Q22, Q24).

---

### Q37. If you rebuilt it today, what would you improve? [Intermediate]

**Model answer:**
"Four things:

1. **Event-driven outbound**: use **CDC or Platform Events** with a subscriber instead of record-triggered Flow/Queueable per record. It decouples Salesforce from Zoho outages and gives replay.
2. **Central integration framework**: one service class for logging, retry, backoff, circuit breaker and correlation IDs, instead of per-object code, plus a replay UI for support.
3. **Automated reconciliation and monitoring dashboard** from day one, rather than finding drift manually.
4. **Better testing and deployment**: version-control the Deluge scripts and Flow exports, add contract tests against recorded Zoho responses, and use Named Credentials per environment so a sandbox refresh never calls production.

If volume had grown, I'd evaluate middleware (MuleSoft/Workato) for transformation and rate limiting."

**Behavioural closers to prepare:** biggest mistake, how you worked with finance stakeholders, how you documented the integration, what you'd tell a new teammate maintaining it: [your stories].
