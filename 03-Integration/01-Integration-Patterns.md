# 01 – Salesforce Integration Patterns & Architecture

> Target: Salesforce Developer (3+ yrs). Focus: choosing the *right* pattern, explaining trade-offs, and backing it with real experience (Zoho Books ↔ Salesforce, Data Cloud cross-org sync).
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

---

## Table of Contents

**A. Fundamentals**
- Q1. What is "integration" in Salesforce terms, and what are the three integration layers?
- Q2. List the standard Salesforce integration patterns.
- Q3. Explain Remote Process Invocation – Request and Reply.
- Q4. Explain Remote Process Invocation – Fire and Forget.
- Q5. Explain Batch Data Synchronization.
- Q6. Explain Remote Call-In.
- Q7. Explain UI Update Based on Data Changes.
- Q8. Explain Data Virtualization.
- Q9. Map each pattern to Salesforce technologies (cheat table).
- Q10. Which pattern(s) did your Zoho Books integration use?

**B. Sync vs Async**
- Q11. Synchronous vs asynchronous integration – how do you choose?
- Q12. What are the risks of synchronous callouts in a user transaction?
- Q13. What async options exist in Apex for outbound integrations?
- Q14. Future vs Queueable vs Batch vs Platform Event for integration.
- Q15. What is "eventual consistency" and how do you explain it to business users?
- Q16. When is near-real-time "good enough" vs true real-time?

**C. Middleware vs Point-to-Point**
- Q17. Point-to-point vs middleware – trade-offs.
- Q18. What does MuleSoft add? Explain API-led connectivity.
- Q19. What is an ESB / iPaaS? Examples.
- Q20. Why might you choose Zoho Flow (or another lightweight iPaaS) over MuleSoft?
- Q21. Hub-and-spoke vs mesh – how does integration count grow?
- Q22. Where should transformation logic live – Salesforce, middleware or target?

**D. Idempotency, Retries, Error Handling**
- Q23. What is idempotency and why does it matter in integrations?
- Q24. How do you make Salesforce inbound operations idempotent?
- Q25. How do you make outbound calls idempotent?
- Q26. Design a retry strategy. What is exponential backoff + jitter?
- Q27. Which errors should be retried and which should not?
- Q28. What is a dead-letter queue and how would you build one in Salesforce?
- Q29. What is a circuit breaker and can you implement one in Apex?
- Q30. How do you handle partial failures (Database.insert with allOrNone=false)?
- Q31. How do you handle ordering problems in async integrations?
- Q32. How do you prevent infinite loops in bidirectional sync?

**E. Logging & Observability**
- Q33. Design an integration logging framework.
- Q34. Why might your log records disappear on error, and how do you avoid it?
- Q35. What do you log – and what must you never log?
- Q36. How do you correlate a request across Salesforce and an external system?
- Q37. How do you alert on integration failures?

**F. Integration Users & Licensing**
- Q38. What is an integration user and why use a dedicated one?
- Q39. What is the "Salesforce Integration" user license?
- Q40. Named Principal vs Per-User authentication – when to use each?
- Q41. What permissions should an integration user have?

**G. API Limits & Monitoring**
- Q42. What API limits matter for integrations?
- Q43. How is the daily API request limit calculated?
- Q44. How do you monitor API usage?
- Q45. What is the concurrent long-running request limit?
- Q46. Strategies to reduce API consumption.
- Q47. What happens when you hit the daily API limit?
- Q48. How do governor limits affect outbound integration design?

**H. Architecture / Design Judgment**
- Q49. How do you pick a "system of record" for each field?
- Q50. Data replication vs data virtualization – trade-offs.
- Q51. How do you design for large data volumes in integrations?
- Q52. How do you version an integration API?
- Q53. How would you migrate a legacy point-to-point integration to event-driven?
- Q54. What questions do you ask before designing any integration?
- Q55. Explain Salesforce's "integration capabilities" at a glance.

---

## A. Fundamentals

### Q1. What is "integration" in Salesforce terms, and what are the three integration layers? [Basic]

Integration is connecting Salesforce with other systems so data and processes flow between them. Salesforce's architecture guidance groups it into three layers:

| Layer | What moves | Examples |
|---|---|---|
| **Data integration** | Records synced between systems | Bulk API loads, CDC, ETL, Heroku Connect |
| **Process (business logic) integration** | A business process spans systems | Apex callout to ERP to create an invoice, Platform Events, orchestration in middleware |
| **User interface (presentation) integration** | Users see/act on external data within Salesforce UI | Canvas, LWC calling external APIs, External Objects, Lightning Out |

**Follow-ups:** "Which layer was your Zoho integration?" → Mostly data + process: Invoices/Payments are created in Zoho Books and must reflect in Salesforce (data), and Opportunity Closed-Won triggers invoice creation in Zoho (process).

---

### Q2. List the standard Salesforce integration patterns. [Basic]

From the Salesforce *Integration Patterns and Practices* guide:

1. **Remote Process Invocation – Request and Reply** (Salesforce calls out and waits)
2. **Remote Process Invocation – Fire and Forget** (Salesforce calls out/sends message, doesn't wait for business outcome)
3. **Batch Data Synchronization** (bulk periodic sync, either direction)
4. **Remote Call-In** (external system calls into Salesforce)
5. **UI Update Based on Data Changes** (Salesforce UI auto-refreshes when data changes)
6. **Data Virtualization** (view external data in real time without storing it)

```
            Salesforce ──────────────► External      (1) Request-Reply / (2) Fire-and-Forget
            Salesforce ◄────────────── External      (4) Remote Call-In
            Salesforce ◄═════bulk═════► External     (3) Batch Data Sync
            Salesforce UI ◄── event ── Salesforce    (5) UI update on data change
            Salesforce ──(view, no copy)──► External (6) Data Virtualization
```

---

### Q3. Explain Remote Process Invocation – Request and Reply. [Intermediate]

Salesforce invokes a remote process **synchronously** and **waits** for the response, then uses the response (updates a record / shows the user).

**Typical use:** credit check, address validation, real-time price/tax quote, "Get Invoice PDF" button.

**Technologies:** Apex callouts (HttpRequest) with Named Credentials, External Services (Flow), LWC → Apex → callout, Continuation for long-running calls from UI.

**Considerations:**
- Response time must be short (callout timeout default 10s, max 120s per callout, 120s cumulative per transaction).
- User waits — bad UX if slow.
- Can't call out after uncommitted DML in the same transaction.
- Failure must be surfaced to the user immediately.

```
User ──click──► LWC ──► Apex ──HTTP──► External API
                         ▲               │
                         └──── response ─┘ (user waits)
```

**Tie to your experience:** "Fetch latest invoice status from Zoho Books" on a button is request-reply.

---

### Q4. Explain Remote Process Invocation – Fire and Forget. [Intermediate]

Salesforce sends a message/request and **does not wait** for the remote process to complete. It may only wait for an acknowledgement of receipt.

**Technologies:**
- Platform Events (external subscriber via Pub/Sub API)
- Change Data Capture
- Outbound Messages (SOAP, built-in retry for 24h) – legacy-ish, tied to workflow/flow
- Async Apex callouts (@future(callout=true), Queueable with `Database.AllowsCallouts`)
- Flow → async path / Platform Event

**Considerations:** need error handling *after* the fact (logging, retry, reconciliation); ordering not always guaranteed; good for decoupling.

**Tie to your experience:** Opportunity Closed-Won → Queueable callout to Zoho Books to create an Invoice — user doesn't wait; failures are logged and retried.

---

### Q5. Explain Batch Data Synchronization. [Intermediate]

Data is periodically synced in bulk (nightly, hourly) between systems. Either direction.

**Technologies:**
- Inbound: Bulk API 2.0 (via ETL – MuleSoft, Informatica, Data Loader CLI, Jitterbit)
- Outbound: Batch Apex with callouts, CDC consumed by middleware, ETL extracting via Bulk API query
- Data Cloud / Data 360 ingestion for analytics/unification

**Considerations:** use External IDs + upsert; load in parent-then-child order; disable/bypass non-essential automation during loads; handle record locking (sort children by parent ID); off-peak scheduling; reconcile counts.

---

### Q6. Explain Remote Call-In. [Intermediate]

An external system **calls into Salesforce** to create/read/update/delete data or invoke logic.

**Technologies:** REST API, SOAP API, Composite API, Bulk API 2.0, Apex REST (`@RestResource`), Apex SOAP (`webservice`), Pub/Sub API (publishing events), UI API.

**Considerations:** authentication via OAuth 2.0 (Connected App / External Client App), API limits, least-privilege integration user, idempotent design (upsert by External ID), bulk-safe endpoints.

**Tie to your experience:** Zoho Flow / Deluge scripts call a custom Apex REST endpoint (`/services/apexrest/zoho/invoice`) to upsert invoices/payments into Salesforce.

---

### Q7. Explain UI Update Based on Data Changes. [Intermediate]

The Salesforce UI must update automatically when data changes (often changed by an integration) without refresh.

**Technologies:** Platform Events / CDC consumed in LWC via `lightning/empApi`; Lightning Data Service auto-refresh for records it caches; `notifyRecordUpdateAvailable()` in LWC; legacy Streaming API PushTopics.

**Example:** Payment arrives from Zoho → Apex publishes `Invoice_Status__e` → LWC on Opportunity page subscribes via `empApi` and refreshes the payment banner.

---

### Q8. Explain Data Virtualization. [Intermediate]

Access external data **in real time without copying it** into Salesforce.

**Technologies:** Salesforce Connect (External Objects) with OData 2.0/4.0/4.01, cross-org adapter, or custom Apex Connector Framework adapter; LWC + Apex callouts for display-only; Data Cloud zero-copy (data federation) for analytics.

**Pros:** no storage cost, always current, no sync jobs.
**Cons:** depends on external availability and latency; limited features (no standard triggers, limited reporting, callout limits); not great for high-volume reporting.

---

### Q9. Map each pattern to Salesforce technologies (cheat table). [Intermediate]

| Pattern | Direction | Timing | Primary tech |
|---|---|---|---|
| Request-Reply | SF → Ext | Sync | Apex HTTP callout, Named Credentials, External Services, Continuation |
| Fire-and-Forget | SF → Ext | Async | Platform Events, CDC, Queueable/@future callouts, Outbound Messages |
| Batch Data Sync | Both | Scheduled | Bulk API 2.0, ETL/MuleSoft, Batch Apex, Data Cloud |
| Remote Call-In | Ext → SF | Sync or async | REST/SOAP/Composite/Bulk APIs, Apex REST/SOAP, Pub/Sub API publish |
| UI Update on Data Change | SF → SF UI | Near real time | empApi (PE/CDC), LDS, Streaming |
| Data Virtualization | SF ↔ Ext (read mainly) | Real time | Salesforce Connect, External Objects, Apex callouts |

---

### Q10. Which pattern(s) did your Zoho Books integration use? [Intermediate]

Model answer:
> "It was a hybrid. **Salesforce → Zoho** was *fire-and-forget*: when an Opportunity hits Closed-Won or an Account/Contact is created, an Apex trigger hands off to a Queueable that calls Zoho Books REST APIs via a Named Credential (OAuth 2.0). **Zoho → Salesforce** was *remote call-in*: Zoho Flows trigger on invoice/payment/customer events, transform data with Deluge, and call our Apex REST endpoint, which upserts using External ID fields (Zoho IDs). For a few on-demand views — like 'Refresh invoice status' — we used *request-reply*. Across 6 objects we also had a *reconciliation batch* to catch anything missed — that's a light Batch Data Sync."

**Follow-up:** "Why not Platform Events for outbound?" → Zoho Books doesn't subscribe to Salesforce events natively; we'd need middleware (CometD/Pub/Sub client). A direct callout was simpler.

---

## B. Sync vs Async

### Q11. Synchronous vs asynchronous integration – how do you choose? [Intermediate]

| Question | If YES → |
|---|---|
| Does the user need the answer *now* to continue? | Sync |
| Is the external API slow/unreliable? | Async |
| Volume high / bulk? | Async (Batch/Queueable/Bulk API) |
| Is it triggered from a trigger/DML context? | Async (callouts not allowed synchronously in triggers) |
| Must Salesforce transaction rollback if external fails? | Sync (but true 2-phase commit is impossible – see below) |
| Need guaranteed delivery with retry? | Async with queue/log + retry |

**Key point:** There is no distributed transaction between Salesforce and an external system. Design for **compensation** (undo/fix later) and **reconciliation**, not two-phase commit.

---

### Q12. What are the risks of synchronous callouts in a user transaction? [Intermediate]

- User waits → poor UX; Lightning may time out.
- Consumes the 120s cumulative callout time limit.
- Inbound callers that wait on your slow Apex REST (> 20s) consume the concurrent long-running API request limit (see Q45).
- External downtime directly breaks Salesforce user flows.
- Cannot do DML before the callout in the same transaction (uncommitted work pending).

Mitigation: Continuation for UI callouts, async processing, caching (Platform Cache), short timeouts with graceful fallback.

---

### Q13. What async options exist in Apex for outbound integrations? [Basic]

- `@future(callout=true)` – simple, primitives only, no chaining, no job ID.
- **Queueable** implementing `Database.AllowsCallouts` – complex types, chaining, job ID, `Finalizer` support.
- **Batch Apex** implementing `Database.AllowsCallouts` – large volumes; callouts per `execute`.
- **Schedulable** – can't call out directly; schedule a Queueable/Batch.
- **Platform Events** – publish, then subscriber (Apex trigger, flow, or external) handles it.
- **Flow** asynchronous paths / scheduled paths invoking HTTP Callout actions or invocable Apex.

---

### Q14. Future vs Queueable vs Batch vs Platform Event for integration. [Intermediate]

| Feature | @future | Queueable | Batch | Platform Event + trigger |
|---|---|---|---|---|
| Callouts | `callout=true` | `Database.AllowsCallouts` | `Database.AllowsCallouts` | Trigger can't callout directly → enqueue Queueable |
| Params | primitives only | any (sObjects, wrappers) | query/iterable | event payload |
| Chaining | no | yes (1 child from async) | `finish` can start next | n/a |
| Monitoring | no ID | Job ID | Job ID | Event bus monitoring |
| Retry | manual | Finalizer → re-enqueue | manual | `EventBus.RetryableException` |
| Volume | small | small-medium | large | high |

**Recommendation for 3+ yrs:** Default to **Queueable + Finalizer** for outbound callouts; Batch for bulk; Platform Events for decoupling multiple subscribers.

```apex
public class ZohoInvoiceSyncJob implements Queueable, Database.AllowsCallouts {
    private Set<Id> oppIds;
    private Integer attempt;
    public ZohoInvoiceSyncJob(Set<Id> oppIds, Integer attempt) {
        this.oppIds = oppIds; this.attempt = attempt;
    }
    public void execute(QueueableContext ctx) {
        System.attachFinalizer(new ZohoSyncFinalizer(oppIds, attempt));
        // build payload & callout via Named Credential
    }
}

public class ZohoSyncFinalizer implements Finalizer {
    private Set<Id> oppIds; private Integer attempt;
    public ZohoSyncFinalizer(Set<Id> ids, Integer attempt) { this.oppIds = ids; this.attempt = attempt; }
    public void execute(FinalizerContext ctx) {
        if (ctx.getResult() == ParentJobResult.UNHANDLED_EXCEPTION && attempt < 3) {
            System.enqueueJob(new ZohoInvoiceSyncJob(oppIds, attempt + 1));
        }
        // log ctx.getException() to Integration_Log__c
    }
}
```

**Follow-up:** "Can you delay a Queueable?" → Yes, `System.enqueueJob(job, delayInMinutes)` (0–10 minutes) — useful for backoff.

---

### Q15. What is "eventual consistency" and how do you explain it to business users? [Intermediate]

The two systems will match *eventually* (seconds/minutes), not at the instant of save. Explain as: "When you mark the deal Closed-Won, the invoice appears in Zoho within a minute. If it fails, we'll retry and you'll see the sync status on the record." Expose a **Sync Status** field (Pending/Synced/Failed) + last error so users are not confused.

---

### Q16. When is near-real-time "good enough" vs true real-time? [Intermediate]

Real-time sync is needed when a decision depends on the other system's state *at that moment* (credit limit, inventory reservation, payment authorization). Near-real-time (seconds–minutes) suffices for status propagation, reporting, invoice creation, notifications. Most "real-time" business asks are actually near-real-time; clarifying this avoids expensive sync designs.

---

## C. Middleware vs Point-to-Point

### Q17. Point-to-point vs middleware – trade-offs. [Intermediate]

| | Point-to-point | Middleware |
|---|---|---|
| Speed to build | Fast for 1–2 systems | Slower initially |
| Cost | Low | License + ops cost |
| Maintainability | Degrades as systems grow (N×(N-1) links) | Centralised mappings, reuse |
| Monitoring | Scattered | Centralised dashboards, alerts |
| Retry/queueing | Build yourself | Built-in |
| Transformation | In Apex | In middleware (DataWeave etc.) |
| Governor limits | Apex limits apply | Offloads heavy lifting |

**Rule of thumb:** ≥3 systems, complex orchestration, high volume or need for reuse → middleware.

---

### Q18. What does MuleSoft add? Explain API-led connectivity. [Intermediate]

MuleSoft Anypoint Platform = integration platform with connectors (including Salesforce), DataWeave transformation, API management, monitoring, and policies.

**API-led connectivity** – three layers:
```
 Experience APIs   (mobile app, partner portal)   ← shape data for a consumer
        │
 Process APIs      (order-to-cash orchestration)  ← business logic, orchestration
        │
 System APIs       (Salesforce, SAP, Zoho, DB)    ← unlock systems of record
```
Benefit: reuse – a "Customer System API" over SAP serves many process APIs.

---

### Q19. What is an ESB / iPaaS? Examples. [Basic]

- **ESB (Enterprise Service Bus):** on-premise style central bus for routing/transformation (e.g., older MuleSoft ESB, IBM Integration Bus, TIBCO).
- **iPaaS:** cloud integration platform – MuleSoft Anypoint (CloudHub), Boomi, Workato, Informatica Cloud, Jitterbit, Zapier/Make (lightweight), **Zoho Flow** (lightweight, Zoho-centric).

---

### Q20. Why might you choose Zoho Flow (or a lightweight iPaaS) over MuleSoft? [Intermediate]

Model answer:
> "Budget and scope. The client was already on Zoho One; Zoho Flow came bundled, has native triggers on Zoho Books events (invoice created, payment recorded) and a Salesforce connector, plus Deluge for custom logic. MuleSoft would have been overkill for 6 objects between two systems. The trade-off: limited monitoring, task-count limits per plan, and weaker error-retry semantics, so we built our own logging and reconciliation on the Salesforce side."

---

### Q21. Hub-and-spoke vs mesh – how does integration count grow? [Basic]

Point-to-point mesh of N systems can need up to N×(N−1)/2 bidirectional links (5 systems → 10). Hub-and-spoke needs N connections (5 systems → 5). That's the core argument for middleware.

---

### Q22. Where should transformation logic live – Salesforce, middleware or target? [Intermediate]

- If middleware exists → transformation there (canonical model, reuse, no governor limits).
- If point-to-point → keep mapping in a single Apex "mapper" class or **Custom Metadata-driven** mapping so admins can change field mappings without deployment.
- Avoid splitting mapping in multiple places (hard to debug).

**Tie to your experience:** "Zoho → SF mapping was in Deluge (Zoho side) and SF → Zoho mapping in Apex. In hindsight I'd centralise field mappings in Custom Metadata to make it configurable."

---

## D. Idempotency, Retries, Error Handling

### Q23. What is idempotency and why does it matter in integrations? [Intermediate]

An operation is **idempotent** if executing it multiple times has the same effect as executing it once. Networks fail mid-flight; the sender doesn't know if the receiver processed the request, so it retries. Without idempotency, retries create **duplicates** (two invoices, double payment).

- GET, PUT, DELETE are idempotent by HTTP semantics; POST is not; PATCH may or may not be.
- Upsert by External ID makes "create" effectively idempotent.

---

### Q24. How do you make Salesforce inbound operations idempotent? [Intermediate]

1. **Upsert by External ID** (`Zoho_Invoice_Id__c`, marked External ID + Unique).
2. **Idempotency key** header (e.g., `Idempotency-Key`) stored in a custom object with a unique field; reject/return previous result on repeat.
3. **Version/timestamp checks**: ignore an update older than `Last_Synced_At__c`.

```apex
@RestResource(urlMapping='/zoho/invoice/*')
global with sharing class ZohoInvoiceResource {
    @HttpPost
    global static void upsertInvoice() {
        RestRequest req = RestContext.request;
        InvoiceDTO dto = (InvoiceDTO) JSON.deserialize(req.requestBody.toString(), InvoiceDTO.class);
        Invoice__c inv = new Invoice__c(
            Zoho_Invoice_Id__c = dto.invoice_id,
            Amount__c = dto.total,
            Status__c = dto.status);
        Database.UpsertResult r = Database.upsert(inv, Invoice__c.Zoho_Invoice_Id__c, false);
        RestContext.response.statusCode = r.isSuccess() ? (r.isCreated() ? 201 : 200) : 400;
    }
    public class InvoiceDTO { public String invoice_id; public Decimal total; public String status; }
}
```

---

### Q25. How do you make outbound calls idempotent? [Intermediate]

- Store the external ID returned on first success (e.g., `Zoho_Invoice_Id__c`); if already set, do **PUT/update** instead of POST/create.
- Send an idempotency key if the target API supports it.
- Search-before-create on a natural key (e.g., invoice reference number = Opportunity Id) when the API lacks idempotency support.
- Mark record "Sync Pending" before callout and "Synced" after – a retry checks status first.

---

### Q26. Design a retry strategy. What is exponential backoff + jitter? [Advanced]

**Exponential backoff:** wait longer after each failure: 1 min, 2, 4, 8… **Jitter:** add randomness to avoid thundering herd when many retries fire simultaneously.

In Salesforce:
- Custom object `Integration_Log__c` with `Status__c` (Pending/Failed/Success/Dead), `Retry_Count__c`, `Next_Retry_At__c`, `Payload__c`.
- Scheduled job (or Scheduled Flow) every 15 min picks `Status = Failed AND Next_Retry_At__c <= NOW AND Retry_Count__c < 5`, enqueues Queueable.
- `Next_Retry_At__c = now + 2^retryCount minutes + random(0..60s)`.
- After max retries → Status = Dead, notify (email/Slack/Custom Notification).
- Or use `System.enqueueJob(job, delayMinutes)` (max 10 min) for short backoffs.

```apex
public static Datetime nextRetry(Integer retryCount) {
    Integer baseMinutes = (Integer) Math.pow(2, retryCount); // 1,2,4,8,16
    Integer jitterSec = (Integer) Math.floor(Math.random() * 60);
    return System.now().addMinutes(baseMinutes).addSeconds(jitterSec);
}
```

---

### Q27. Which errors should be retried and which should not? [Intermediate]

| Retry (transient) | Don't retry (permanent) |
|---|---|
| Timeouts, `CalloutException: Read timed out` | 400 Bad Request (validation) |
| 429 Too Many Requests (respect `Retry-After`) | 401 after a token refresh already attempted |
| 500, 502, 503, 504 | 403 Forbidden |
| `UNABLE_TO_LOCK_ROW` (inbound) | 404 (unless eventual creation expected) |
| Network/DNS errors | 409/422 business rule conflicts → manual review |

401 → refresh token once and retry (Named Credentials handle refresh for OAuth automatically in most configs).

---

### Q28. What is a dead-letter queue and how would you build one in Salesforce? [Advanced]

A DLQ holds messages that failed after all retries, for manual inspection/replay. In Salesforce: `Integration_Log__c` records with `Status__c = 'Dead'`, a list view/report/dashboard, and a "Retry" quick action (or LWC) that resets status and enqueues the job. Include original payload and last error so support can fix data and replay.

---

### Q29. What is a circuit breaker and can you implement one in Apex? [Advanced]

A circuit breaker stops calling a failing service after N consecutive failures (OPEN), waits a cool-down, then allows a test call (HALF-OPEN), resetting to CLOSED on success. Prevents wasting callouts/limits and piling up failures.

Apex implementation: store state in **Platform Cache (Org cache)** or a Custom Setting/Custom Object: `failureCount`, `openedAt`. Before each callout, check state; if OPEN and cool-down not elapsed, skip and queue for later.

```apex
public class CircuitBreaker {
    private static final String KEY = 'local.Integration.zohoCB';
    public static Boolean isOpen() {
        Map<String,Object> s = (Map<String,Object>) Cache.Org.get(KEY);
        if (s == null) return false;
        Datetime openedAt = (Datetime) s.get('openedAt');
        return openedAt != null && openedAt.addMinutes(5) > System.now();
    }
    public static void recordFailure() { /* increment, set openedAt when >= 5 */ }
    public static void recordSuccess() { Cache.Org.remove(KEY); }
}
```
Note: Platform Cache is not guaranteed (can be evicted) – acceptable for a breaker.

---

### Q30. How do you handle partial failures (Database.insert with allOrNone=false)? [Intermediate]

Use `Database.insert/update/upsert(records, false)`, iterate `SaveResult`/`UpsertResult`, collect errors per record (`getErrors()` → `getStatusCode()`, `getMessage()`, `getFields()`), log them, and return per-record status to the caller (e.g., in the Apex REST response). Successful records commit; failed ones are reported.

```apex
List<Database.UpsertResult> results = Database.upsert(invoices, Invoice__c.Zoho_Invoice_Id__c, false);
for (Integer i = 0; i < results.size(); i++) {
    if (!results[i].isSuccess()) {
        for (Database.Error e : results[i].getErrors()) {
            errors.add(new ErrorDTO(invoices[i].Zoho_Invoice_Id__c, e.getStatusCode() + ': ' + e.getMessage()));
        }
    }
}
```

**Follow-up:** Composite API `allOrNone` flag does the same for inbound callers.

---

### Q31. How do you handle ordering problems in async integrations? [Advanced]

Updates can arrive out of order (update #2 processed before #1). Solutions:
- Carry a **source timestamp / version** in payloads (`last_modified_time` from Zoho) and ignore stale updates (`if incoming.modified <= record.Last_Source_Modified__c → skip`).
- Process per-key serially (single Queueable chain per record).
- Platform Events/CDC preserve order within a channel for the publisher, but parallel subscribers or retries can break assumptions – still use versioning.

---

### Q32. How do you prevent infinite loops in bidirectional sync? [Advanced]

The classic "ping-pong": SF update → Zoho update → Zoho webhook → SF update → trigger → Zoho update …

Techniques (combine several):
1. **Integration user check:** In the trigger, skip outbound sync if `UserInfo.getUserId()` is the integration user (the user the inbound API runs as).
2. **Origin flag field:** inbound sets `Last_Updated_By_Integration__c = true` / `Sync_Source__c = 'ZOHO'`; trigger skips and resets flag.
3. **Change detection:** only sync when *mapped fields* actually changed (`Trigger.oldMap` compare), and compare with last synced hash.
4. **Payload hash:** store hash of last sent payload; if new payload hash equals stored hash, skip.
5. **Static recursion guard** – only protects within a single transaction, not across systems.
6. On the external side: Zoho Flow filter "skip if modified by Salesforce integration user/custom field `cf_source = SF`".

```apex
// In handler
if (IntegrationContext.isInboundFromZoho()) return; // set by REST resource
for (Account a : newList) {
    Account old = oldMap.get(a.Id);
    if (a.Name != old.Name || a.BillingCity != old.BillingCity) toSync.add(a.Id);
}
```

**Tie to your experience:** Probably the most likely deep-dive question. See 06-Scenario-Questions Zoho section.

---

## E. Logging & Observability

### Q33. Design an integration logging framework. [Advanced]

**Object `Integration_Log__c`:**
| Field | Purpose |
|---|---|
| `Direction__c` | Inbound / Outbound |
| `System__c` | Zoho Books / Data Cloud / ERP |
| `Operation__c` | CreateInvoice, UpsertPayment |
| `Record_Id__c` | Related SF record |
| `External_Id__c` | Zoho ID |
| `Endpoint__c`, `Http_Method__c` | |
| `Request_Body__c`, `Response_Body__c` | Long Text (truncate to 131,072 chars) |
| `Status_Code__c` | |
| `Status__c` | Success / Failed / Retrying / Dead |
| `Retry_Count__c`, `Next_Retry_At__c` | retries |
| `Correlation_Id__c` | trace id |
| `Duration_Ms__c` | performance |

**Utility class** buffering logs in a static list and inserting once at the end (to avoid DML before callouts). Retention policy: scheduled batch deletes logs older than N days (or keep only failures). For high-volume, publish a **Platform Event** `Log_Event__e` (Publish Immediately) and a trigger inserts logs — survives rollback.

---

### Q34. Why might your log records disappear on error, and how do you avoid it? [Advanced]

If an unhandled exception occurs, the whole transaction rolls back — including inserted log records. Fix: publish a **Platform Event configured "Publish Immediately"** — it is published even if the transaction rolls back — and have a subscriber insert the log. (Also, `Database.rollback(savepoint)` would undo log DML performed after the savepoint unless the log is via PE.)

Also: DML before callout causes "uncommitted work pending" — buffer logs, do all callouts first, then insert logs.

---

### Q35. What do you log – and what must you never log? [Intermediate]

Log: endpoint (path), method, status code, duration, correlation ID, sanitized request/response, record IDs, error message/stack trace.
Never log: access tokens, refresh tokens, client secrets, passwords, Authorization headers, full card numbers, sensitive PII beyond need (mask). Named Credentials keep secrets out of code and logs.

---

### Q36. How do you correlate a request across Salesforce and an external system? [Intermediate]

Generate a correlation ID (e.g., `UUID.randomUUID().toString()` – the `UUID` class exists in Apex since Spring '24) and send it as a header (`X-Correlation-Id`); external system logs it and returns it. Store on `Integration_Log__c`. For inbound, read the caller's header from `RestContext.request.headers`.

---

### Q37. How do you alert on integration failures? [Intermediate]

- Custom Notification (bell/mobile) via Flow or `Messaging.CustomNotification` in Apex.
- Email alert to an integration support queue.
- Report subscription/dashboard on failed logs.
- Slack via Salesforce-for-Slack actions or a webhook callout.
- Middleware alerting (MuleSoft Anypoint Monitoring).
- Apex exception emails (Setup → Apex Exception Email) as a safety net.
- Event Monitoring / Transaction Security for API anomaly detection (Shield add-on).

---

## F. Integration Users & Licensing

### Q38. What is an integration user and why use a dedicated one? [Basic]

A dedicated user account that external systems authenticate as. Benefits:
- Least-privilege access (only needed objects/fields).
- Audit clarity (`CreatedBy/LastModifiedBy = Integration User`) – also enables loop prevention.
- Doesn't break when an employee leaves.
- Separate login policies (IP restrictions, API-only).
- Can be excluded from automations (e.g., validation rules bypass via Custom Permission).

---

### Q39. What is the "Salesforce Integration" user license? [Intermediate]

Introduced in 2023: an API-only user license for system-to-system integrations. Enterprise, Unlimited, and Performance editions include **5 free** Salesforce Integration licenses (more can be purchased). Paired with the **"Minimum Access – API Only Integrations"** profile, and access is granted via the **"Salesforce API Integration"** permission set license + custom permission sets. Users cannot log into the UI.

**Follow-up:** "Can it access all objects?" → Access is granted through permission sets; some objects/features may require additional permission set licenses. Verify per object.

---

### Q40. Named Principal vs Per-User authentication – when to use each? [Intermediate]

- **Named Principal:** all users share one external identity (one Zoho integration account). Simple; audit in external system shows only integration user. Used for system-to-system sync (our Zoho case).
- **Per-User:** each Salesforce user authenticates with their own external credentials (OAuth per user). Use when external system must enforce per-user permissions/audit (e.g., Google Drive files per user).

In the new Named Credential model these are principal types on an **External Credential** (Named Principal / Per User Principal), mapped to users via permission sets.

---

### Q41. What permissions should an integration user have? [Intermediate]

- API Enabled.
- Object/field permissions limited to integration scope (permission set per integration).
- No "Modify All Data"/"View All Data" unless truly needed.
- "API Only User" (or the Integration license).
- Login IP ranges / connected app IP restrictions.
- Custom Permission like `Bypass_Validation_For_Integration` if validations must be bypassed — prefer explicit custom permissions over profile-name checks.
- Access to the External Credential principal (for outbound) via permission set.

---

## G. API Limits & Monitoring

### Q42. What API limits matter for integrations? [Intermediate]

- **Daily API request limit** (rolling 24h, org-wide).
- **Concurrent long-running API requests** (requests > 20s; 25 in prod orgs).
- **Bulk API 2.0** limits (records per 24h; job/file limits).
- **Apex governor limits** inside Apex REST (100 SOQL, 150 DML, 6MB heap sync, 10s CPU).
- **Callout limits**: 100 callouts/transaction, 120s total callout time, 6MB sync / 12MB async request/response size.
- **Platform Event** publishing & delivery allocations (hourly publish, daily delivery to external clients).
- **Streaming/Pub/Sub** concurrent client limits.
- **External system's** rate limits (Zoho Books has per-minute and per-day API call limits per plan/org).

---

### Q43. How is the daily API request limit calculated? [Intermediate]

Edition base + per-license allocation, rolling 24 hours. E.g., Enterprise Edition: 100,000 base + 1,000 per Salesforce user license (other license types add different amounts). Sandboxes have higher fixed limits. It's a **soft** limit — Salesforce may allow temporary overage but can block calls when sustained. Exact numbers vary by edition/license; check *Setup → Company Information* or `/limits`.

---

### Q44. How do you monitor API usage? [Intermediate]

- **Setup → Company Information** (API Requests, Last 24 Hours).
- **System Overview** page.
- **REST `/services/data/vXX.X/limits`** → `DailyApiRequests` {Max, Remaining}.
- **`OrgLimits.getMap()`** in Apex.
- **API Usage Notifications** (Setup → API Usage Notifications) – email when % threshold crossed.
- **"API Usage Last 7 Days" report** (Administrative Reports).
- **Event Monitoring** (API Total Usage event type, Shield/Event Monitoring license; some event types free).
- Response header `Sforce-Limit-Info: api-usage=18/100000` on REST responses.

```apex
System.OrgLimit api = OrgLimits.getMap().get('DailyApiRequests');
System.debug(api.getValue() + ' / ' + api.getLimit());
```

---

### Q45. What is the concurrent long-running request limit? [Advanced]

Two related limits are often confused:
- **Concurrent long-running API requests:** production orgs allow **25** concurrent API requests that run longer than **20 seconds** (lower in Developer Edition/trial). Exceeding → `REQUEST_LIMIT_EXCEEDED` / `ConcurrentRequests`.
- **Concurrent long-running Apex limit:** synchronous Apex transactions running longer than **5 seconds** count toward an org limit of **10** concurrent ones; the 11th fails with `ConcurrentPerOrgLongTxn Limit exceeded`.

Since Winter '20, time spent waiting on **HTTP callouts no longer counts** toward the 5-second long-running Apex threshold, so slow callouts are less dangerous than they once were – but slow SOQL/CPU still are, and the user still waits. Fixes: async processing, selective queries, shorter timeouts, Continuation for UI callouts.

---

### Q46. Strategies to reduce API consumption. [Intermediate]

- Composite API / sObject Collections (one call, up to 200 records / 25 subrequests).
- Bulk API 2.0 for large sets (counted by batches/jobs, not per record).
- Event-driven (CDC/PE via Pub/Sub API) instead of polling.
- Only sync changed fields/records (delta via `SystemModstamp`/`LastModifiedDate`).
- Caching reference data in middleware.
- Apex REST endpoint that does multiple operations in one call (bulk-aware).

**Tie to your experience:** "Instead of Zoho Flow making 6 separate calls (account, contact, invoice, line items…), our Apex REST accepted a nested payload and did the upserts in one transaction."

---

### Q47. What happens when you hit the daily API limit? [Basic]

Further API calls fail with `REQUEST_LIMIT_EXCEEDED` (HTTP 403) until usage rolls off within the 24h window. The UI still works; Apex inside Salesforce isn't API-counted (but outbound callouts aren't counted against SF API limits — they are subject to callout governor limits and target system limits).

---

### Q48. How do governor limits affect outbound integration design? [Intermediate]

- 100 callouts per transaction → bulkify payloads (send many records in one request if API supports it).
- 120s total callout time → set realistic timeouts.
- Heap size (6MB sync / 12MB async) → stream large responses? Not possible; paginate instead.
- No callout after DML in same transaction → order operations: callouts first, DML last; or split into Queueable.
- `@future` 50 per transaction; Queueable 50 enqueued per sync transaction (1 per async).
- Daily async Apex executions limit (250,000 or 200 × user licenses, whichever greater).

---

## H. Architecture / Design Judgment

### Q49. How do you pick a "system of record" for each field? [Intermediate]

Define ownership per **object and field**: e.g., Customer name/address → Salesforce is master; Invoice status, amount paid, balance → Zoho Books is master. Make SF fields mastered elsewhere **read-only** in page layouts/FLS for users; only integration user writes. This prevents conflicting edits and simplifies loop/conflict resolution ("source system wins for its fields").

---

### Q50. Data replication vs data virtualization – trade-offs. [Intermediate]

| | Replication (copy) | Virtualization (External Objects) |
|---|---|---|
| Freshness | Sync lag | Real time |
| Storage | Consumes SF storage | None |
| Reporting/automation | Full | Limited |
| Availability | Works when ext. down | Breaks when ext. down |
| Volume | Large | Large but browsed, not reported |

Choose replication when you need automation/reporting/offline; virtualization for large, rarely-accessed, read-mostly data (e.g., order history in ERP).

---

### Q51. How do you design for large data volumes in integrations? [Advanced]

- Bulk API 2.0 (parallel processing), PK chunking for extracts (Bulk 2.0 handles query chunking automatically).
- Avoid data skew (one parent with >10k children, one owner with >10k records) → lock contention.
- Sort by parent ID to reduce `UNABLE_TO_LOCK_ROW`.
- Defer sharing calculations; bypass non-essential triggers/flows via custom settings/permissions.
- Skinny tables/indexes for queries (via Support), selective SOQL filters.
- Archive old data (Big Objects, external storage).

---

### Q52. How do you version an integration API? [Intermediate]

- Version in URL: `@RestResource(urlMapping='/v1/invoices/*')`, `/v2/...` as separate classes; keep v1 until consumers migrate.
- Standard APIs: pin API version (`/services/data/v62.0/`) in callers; Salesforce supports old versions for years but retires very old ones (versions 30.0 and earlier are retired; 21.0–30.0 were retired in Summer '25).
- Contract-first (OpenAPI spec) and additive-only changes within a version.

---

### Q53. How would you migrate a legacy point-to-point integration to event-driven? [Advanced]

1. Inventory current flows (who calls what, frequency, payloads).
2. Introduce events: replace trigger-based callouts with **CDC** or **Platform Events**.
3. External systems subscribe via **Pub/Sub API** (or middleware does).
4. Run in parallel (dual-write/compare) for a period, reconcile.
5. Cut over, decommission old callouts.
Benefits: decoupling, multiple subscribers, replay capability (72h retention).

---

### Q54. What questions do you ask before designing any integration? [Intermediate]

- Direction & trigger (who initiates, real-time vs batch)?
- Volumes (records/day, peak per minute) and payload sizes?
- System of record per field?
- Latency SLA?
- Auth mechanism supported by the target (OAuth 2.0, API key, mTLS)?
- Target's rate limits, bulk endpoints, idempotency support, webhooks?
- Error handling/ownership – who fixes failed records?
- Existing middleware?
- Security/compliance (PII, encryption, data residency)?
- Monitoring & SLAs, reconciliation?

---

### Q55. Explain Salesforce's "integration capabilities" at a glance. [Basic]

```
Outbound: Apex callouts • Named/External Credentials • External Services • HTTP Callout (Flow)
          Outbound Messages • Platform Events/CDC → Pub/Sub API • Event Relay (AWS EventBridge)
Inbound:  REST • SOAP • Composite • Bulk 2.0 • UI API • GraphQL API • Apex REST/SOAP • Pub/Sub publish
Virtual:  Salesforce Connect (OData, cross-org, custom adapter)
Platform: MuleSoft • Heroku Connect • Data Cloud (Data 360) • Salesforce Connect
```

**Follow-up:** "What's the Flow HTTP Callout action?" → A declarative way (GA Winter '24) to create an External Service-backed callout from Flow Builder using a Named Credential and sample JSON; good for admins, limited for complex auth/error handling.

---

*Next: [02-Outbound-Callouts.md](02-Outbound-Callouts.md)*
