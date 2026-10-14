# 04 – Event-Driven Integration

> Focus: Platform Events, Change Data Capture, Pub/Sub API, empApi/CometD, Outbound Messages, Streaming API (legacy), Event Relay, Salesforce Connect, Heroku Connect, cross-org options including Data Cloud.
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

---

## Table of Contents

**A. Event-Driven Basics**
- Q1. What is event-driven architecture (EDA) and why use it with Salesforce?
- Q2. What is the Salesforce event bus? Publishers, channels, subscribers.
- Q3. Compare Salesforce's event/messaging options (big table).

**B. Platform Events**
- Q4. What is a Platform Event? How is it defined?
- Q5. How do you publish Platform Events (all ways)?
- Q6. Publish After Commit vs Publish Immediately.
- Q7. How do you subscribe to Platform Events (all ways)?
- Q8. High-volume vs standard-volume platform events.
- Q9. What is the Replay ID? Retention?
- Q10. Write a Platform Event trigger, bulk-safe, with retries.
- Q11. `EventBus.RetryableException` – how does it work?
- Q12. `setResumeCheckpoint` – what is it for?
- Q13. What is `PlatformEventSubscriberConfig`?
- Q14. Which user does a PE trigger run as? Why does it matter?
- Q15. Does `EventBus.publish` returning success mean the event was delivered?
- Q16. Publish callbacks – how do you know an async publish failed?
- Q17. What can't you do with Platform Events?
- Q18. Platform Event allocations/limits to know.
- Q19. Is ordering guaranteed? Is delivery exactly-once?
- Q20. Platform Events vs custom object + trigger for integration.
- Q21. Platform-event-triggered Flow vs Apex trigger.

**C. Pub/Sub API & CometD/empApi**
- Q22. What is the Pub/Sub API?
- Q23. Pub/Sub API RPC methods & flow control.
- Q24. Pub/Sub API vs CometD (Streaming API).
- Q25. How does an LWC subscribe to events (`lightning/empApi`)?
- Q26. ReplayId options when subscribing (-1, -2, custom / LATEST, EARLIEST, CUSTOM).

**D. Change Data Capture**
- Q27. What is Change Data Capture?
- Q28. Structure of a change event – the header fields.
- Q29. How do you write an Apex Change Event trigger?
- Q30. Gap events and overflow events.
- Q31. CDC vs Platform Events – when to use which?
- Q32. Custom channels, enrichment and filtering.
- Q33. How do you avoid loops using CDC in bidirectional sync?
- Q34. CDC retention and how a subscriber recovers after downtime.

**E. Outbound Messages & Legacy Streaming**
- Q35. What are Outbound Messages?
- Q36. Outbound Message delivery & retry semantics.
- Q37. Outbound Messages after Workflow Rule retirement.
- Q38. PushTopics & Generic Streaming – status?

**F. Event Relay & AWS**
- Q39. What is Event Relay?
- Q40. How do you set up an Event Relay to Amazon EventBridge?

**G. Salesforce Connect & External Objects**
- Q41. What is Salesforce Connect?
- Q42. Which adapters exist?
- Q43. External lookup vs indirect lookup relationships.
- Q44. Limitations of External Objects.
- Q45. Writing a custom adapter with the Apex Connector Framework.
- Q46. When would you choose Salesforce Connect over sync?

**H. Heroku Connect**
- Q47. What is Heroku Connect and how does it sync?
- Q48. When to use Heroku Connect?

**I. Cross-Org (Salesforce ↔ Salesforce) incl. Data Cloud**
- Q49. What are the options for Salesforce-to-Salesforce integration?
- Q50. What is the legacy "Salesforce to Salesforce" feature?
- Q51. Cross-org via Apex REST + Named Credential (JWT) – how?
- Q52. Cross-org via Platform Events.
- Q53. How does Data Cloud (Data 360) support multi-org data?
- Q54. How did you implement Data Cloud cross-org sync? (experience question)
- Q55. Data Cloud ingestion & activation options relevant to integration.

---

## A. Event-Driven Basics

### Q1. What is event-driven architecture (EDA) and why use it with Salesforce? [Basic]

Systems communicate by publishing **events** (facts: "Invoice Paid") to a bus; interested subscribers react independently. Benefits:
- **Loose coupling** – publisher doesn't know subscribers.
- **Scalability** – many subscribers, async processing.
- **Resilience** – subscriber down? replay retained events later (within retention).
- **Real-time** – no polling.

Trade-offs: eventual consistency, harder debugging, need idempotent subscribers, ordering/duplicate handling.

---

### Q2. What is the Salesforce event bus? Publishers, channels, subscribers. [Basic]

```
Publishers                         Event Bus (channels)                 Subscribers
──────────                         ────────────────────                 ───────────
Apex EventBus.publish ─┐                                           ┌─► Apex triggers
Flow Create Records ───┤   /event/Invoice_Paid__e                  ├─► Platform-event-triggered Flows
REST/SOAP API ─────────┼─► /data/ChangeEvents (CDC)   ─────────────┼─► LWC empApi (CometD)
Pub/Sub API Publish ───┤   /data/AccountChangeEvent                ├─► Pub/Sub API clients (gRPC)
Record changes (CDC) ──┘   custom channels                         ├─► CometD clients
                                                                   └─► Event Relay → AWS EventBridge
```
Events are retained (high-volume: 72 hours) and identified by Replay ID.

---

### Q3. Compare Salesforce's event/messaging options (big table). [Intermediate]

| Option | Trigger | Payload | Protocol | Retention/Retry | Status |
|---|---|---|---|---|---|
| Platform Events | Explicit publish | Custom schema | Pub/Sub API, CometD, Apex, Flow | 72h replay | Current |
| Change Data Capture | Automatic on record change | Changed fields + header | Pub/Sub API, CometD, Apex | 72h replay | Current |
| Outbound Messages | Workflow/Flow action | Selected fields, SOAP XML | SOAP HTTP POST | Retries up to 24h | Older but supported |
| PushTopics | SOQL-matched changes | Query fields | CometD | 24h | **Legacy** |
| Generic Streaming | Custom payload string | String | CometD | 24h | **Legacy** |
| Event Relay | PE/CDC | Same as event | → AWS EventBridge | Relay retry | Current |
| Apex callout (async) | Code | Any | HTTP | DIY | Current |

---

## B. Platform Events

### Q4. What is a Platform Event? How is it defined? [Basic]

A special sObject-like message type (API name suffix **`__e`**) defined in Setup → Platform Events with custom fields (Text, Number, Checkbox, Date/Time, Long Text Area…). Not stored as records you can query; published to the event bus.

Standard fields: `ReplayId`, `CreatedDate`, `CreatedById`, `EventUuid` (unique ID for each event).

Definition settings: **Publish Behavior** (Publish After Commit / Publish Immediately), event type (high-volume).

---

### Q5. How do you publish Platform Events (all ways)? [Basic]

- **Apex:** `EventBus.publish(event)` / `EventBus.publish(listOfEvents)`
- **Flow:** Create Records element on the event object
- **REST API:** `POST /services/data/vXX.X/sobjects/Invoice_Paid__e/` (also composite/sObject collections)
- **SOAP API:** `create()`
- **Pub/Sub API:** `Publish` / `PublishStream` RPC (Avro-encoded)

```apex
List<Invoice_Paid__e> evts = new List<Invoice_Paid__e>();
for (Invoice__c inv : paidInvoices) {
    evts.add(new Invoice_Paid__e(Invoice_Id__c = inv.Id, Zoho_Invoice_Id__c = inv.Zoho_Invoice_Id__c, Amount__c = inv.Total__c));
}
List<Database.SaveResult> srs = EventBus.publish(evts);
for (Database.SaveResult sr : srs) {
    if (!sr.isSuccess()) for (Database.Error e : sr.getErrors()) System.debug(e.getStatusCode() + ' ' + e.getMessage());
}
```

---

### Q6. Publish After Commit vs Publish Immediately. [Intermediate]

| | Publish After Commit | Publish Immediately |
|---|---|---|
| When published | Only if the transaction commits successfully | As soon as `publish` is called, regardless of commit/rollback |
| Rolled back? | Yes – not published if transaction fails | No – published even if the transaction rolls back |
| Use case | Business events tied to data ("Order Created") | Logging/monitoring events that must survive failures |
| Risk | — | Subscriber may receive an event for data that doesn't exist (rolled back) |

**Interview gem:** "For integration logging I use a Publish Immediately event so the log survives a rollback; for business events I use Publish After Commit so subscribers never see phantom data."

---

### Q7. How do you subscribe to Platform Events (all ways)? [Basic]

- **Apex trigger** (`after insert` only)
- **Platform event–triggered Flow**
- **LWC** via `lightning/empApi` (CometD under the hood)
- **External clients:** **Pub/Sub API** (gRPC) – recommended; CometD (Streaming API) clients
- **Event Relay** → Amazon EventBridge
- (Process Builder subscriptions – legacy/retired)

---

### Q8. High-volume vs standard-volume platform events. [Intermediate]

All **new** platform events are **high-volume** (standard-volume events can no longer be created; legacy ones still work). High-volume: scale to millions of events, published asynchronously, retained **72 hours**, delivered at least once. Standard-volume (legacy) had 24h retention.

---

### Q9. What is the Replay ID? Retention? [Intermediate]

`ReplayId` is a system-assigned, opaque, increasing identifier of an event's position in the stream. Subscribers store the last processed Replay ID and on reconnect resume from it → no data loss if within the **72-hour** retention window. Replay IDs aren't guaranteed to be contiguous; don't do arithmetic on them. Use `EventUuid` for dedupe.

---

### Q10. Write a Platform Event trigger, bulk-safe, with retries. [Intermediate]

```apex
trigger InvoicePaidTrigger on Invoice_Paid__e (after insert) {
    InvoicePaidHandler.handle(Trigger.new);
}

public with sharing class InvoicePaidHandler {
    public static void handle(List<Invoice_Paid__e> events) {
        Set<Id> invoiceIds = new Set<Id>();
        for (Invoice_Paid__e e : events) invoiceIds.add(e.Invoice_Id__c);

        List<Opportunity> opps = new List<Opportunity>();
        for (Invoice__c inv : [SELECT Id, Opportunity__c FROM Invoice__c WHERE Id IN :invoiceIds]) {
            if (inv.Opportunity__c != null) opps.add(new Opportunity(Id = inv.Opportunity__c, Payment_Status__c = 'Paid'));
        }
        try {
            update opps;
        } catch (DmlException ex) {
            if (ex.getDmlType(0) == StatusCode.UNABLE_TO_LOCK_ROW && EventBus.TriggerContext.currentContext().retries < 4) {
                throw new EventBus.RetryableException('Lock contention, retrying: ' + ex.getMessage());
            }
            IntegrationLogger.logFailure('InvoicePaid', ex); // give up, log
        }
        // Queue callouts if required (trigger can't callout)
        // System.enqueueJob(new NotifyErpQueueable(invoiceIds));
    }
}
```

---

### Q11. `EventBus.RetryableException` – how does it work? [Advanced]

Throwing it from a PE trigger causes the **same batch** of events to be redelivered to the trigger (after a delay that grows with each retry). `EventBus.TriggerContext.currentContext().retries` tells you the attempt number. Max **9 retries** (10 attempts); if still failing, the trigger subscription moves to an error state and stops processing until resumed from Setup (Platform Event → Subscriptions). DML done in the failed attempt is rolled back. Always cap retries yourself (e.g., `retries < 4`) and log.

---

### Q12. `setResumeCheckpoint` – what is it for? [Advanced]

`EventBus.TriggerContext.currentContext().setResumeCheckpoint(replayId)` marks the last successfully processed event in the batch. If an uncaught exception or limit hit occurs later in the batch, the trigger resumes **after** the checkpoint with a new batch instead of reprocessing everything. Use it to process events one-by-one in a large batch safely.

```apex
for (Invoice_Paid__e e : Trigger.new) {
    // process e ...
    EventBus.TriggerContext.currentContext().setResumeCheckpoint(e.ReplayId);
}
```

---

### Q13. What is `PlatformEventSubscriberConfig`? [Advanced]

Metadata (deployable via Metadata/Tooling API) configuring a PE Apex trigger subscription: **running user** (instead of Automated Process) and **batch size** (1–2,000; default up to 2,000). Smaller batch sizes help with governor limits/callout fan-out.

```xml
<PlatformEventSubscriberConfig xmlns="http://soap.sforce.com/2006/04/metadata">
    <batchSize>200</batchSize>
    <masterLabel>InvoicePaidTriggerConfig</masterLabel>
    <platformEventConsumer>InvoicePaidTrigger</platformEventConsumer>
    <user>integration.user@company.com</user>
</PlatformEventSubscriberConfig>
```

---

### Q14. Which user does a PE trigger run as? Why does it matter? [Intermediate]

Default: **Automated Process** system user. `CreatedById` on records created = Automated Process; debug logs need a trace flag on Automated Process; it may lack permissions such as **External Credential principal access** for callouts or email sending. Set a specific running user via `PlatformEventSubscriberConfig`. Loop-prevention logic based on user ID must account for this.

---

### Q15. Does `EventBus.publish` returning success mean the event was delivered? [Advanced]

No. For high-volume events, `SaveResult.isSuccess() = true` means the publish request was **queued** successfully; actual publishing happens asynchronously. Final failures (rare) are reported via publish callbacks (Q16). Delivery to subscribers is separate again.

---

### Q16. Publish callbacks – how do you know an async publish failed? [Advanced]

Implement `EventBus.EventPublishFailureCallback` (and optionally `EventBus.EventPublishSuccessCallback`) and pass the instance to `EventBus.publish(events, callback)`. The callback receives `EventBus.FailureResult`/`SuccessResult` with the `EventUuid`s, letting you retry or log failures. Set `EventUuid` tracking in a map to know which events failed.

```apex
public class InvoicePublishCallback implements EventBus.EventPublishFailureCallback {
    public void onFailure(EventBus.FailureResult result) {
        List<String> uuids = result.getEventUuids();
        // republish or log
    }
}
// EventBus.publish(events, new InvoicePublishCallback());
```

---

### Q17. What can't you do with Platform Events? [Basic]

- Can't query them via SOQL, update, or delete.
- Can't use them in reports/list views.
- Triggers are `after insert` only.
- No sharing/field-level security on event records (FLS applies to who can publish/subscribe via object permissions).
- Can't be rolled back once published (Publish Immediately) / can't "unpublish".
- Workflow rules can't be defined on them.

---

### Q18. Platform Event allocations/limits to know. [Intermediate]

- **Hourly publishing** allocation (varies by edition; add-on licenses increase it).
- **Daily event delivery** allocation for **CometD/Pub/Sub API/empApi** subscribers (Apex triggers and flows don't count toward delivery allocation).
- Max event message size: **1 MB**.
- Apex trigger batch size up to 2,000.
- Monitor via `/limits` (`HourlyPublishedPlatformEvents`, `DailyDeliveredPlatformEvents`) and the `PlatformEventUsageMetric` object.

(Exact numbers differ by edition — quote "depends on edition and add-ons" unless sure.)

---

### Q19. Is ordering guaranteed? Is delivery exactly-once? [Advanced]

- Delivery is **at-least-once** — subscribers may see duplicates (e.g., after retries/reconnects). Design idempotent subscribers (dedupe on `EventUuid` or business key).
- Events are delivered in the order they were published **for a given publisher/stream**, but with parallel subscribers, retries, or multiple publishers you shouldn't rely on global ordering. Include timestamps/versions in payloads.
- For Apex triggers, *parallel subscriptions* (newer feature) can process partitions in parallel — order guaranteed only within a partition key.

---

### Q20. Platform Events vs custom object + trigger for integration. [Intermediate]

| | Platform Event | Custom "staging" object |
|---|---|---|
| Storage | None | Uses data storage |
| Queryable / reportable | No | Yes |
| External subscribers | Native (Pub/Sub) | Need API polling |
| Replay | 72h | Permanent until deleted |
| Retry | RetryableException | Custom |
| Audit trail | No | Yes |

Often combined: event for real-time fan-out + log/staging object for audit & reprocessing.

---

### Q21. Platform-event-triggered Flow vs Apex trigger. [Intermediate]

Flow: declarative, easy for admins, runs as Automated Process user, simpler logic. Apex: bulk control, retry with `RetryableException`, checkpoints, complex logic, unit tests. For integration-critical processing, prefer Apex.

---

## C. Pub/Sub API & CometD/empApi

### Q22. What is the Pub/Sub API? [Intermediate]

A modern API (GA 2022) for **publishing and subscribing** to Platform Events and Change Data Capture events (and real-time event monitoring events), built on **gRPC over HTTP/2** with **Apache Avro**-encoded payloads. Clients in any gRPC-supported language (Java, Python, Go, Node, .NET). Endpoint `api.pubsub.salesforce.com:7443`. Auth via headers: `accesstoken`, `instanceurl`, `tenantid` (org ID).

---

### Q23. Pub/Sub API RPC methods & flow control. [Advanced]

- `Subscribe` – bidirectional stream; client sends `FetchRequest` with `num_requested` (flow control — pull-based, client controls rate), replay preset.
- `ManagedSubscribe` – newer; Salesforce stores the replay position for a named subscription (configured via `ManagedEventSubscription` metadata); client commits processed Replay IDs.
- `Publish` – unary publish of a batch.
- `PublishStream` – bidirectional stream for high-throughput publishing.
- `GetTopic` – topic info/permissions.
- `GetSchema` – fetch Avro schema by schema ID (cache it).

---

### Q24. Pub/Sub API vs CometD (Streaming API). [Intermediate]

| | CometD / Streaming API | Pub/Sub API |
|---|---|---|
| Protocol | Bayeux long-polling over HTTP/1.1, JSON | gRPC over HTTP/2, Avro (binary) |
| Publish | No (separate REST call) | Yes – one API for both |
| Flow control | Server push | Client-pulled (`num_requested`) |
| Efficiency | Lower | Higher (binary, multiplexed) |
| Recommended for new external clients | No | **Yes** |

---

### Q25. How does an LWC subscribe to events (`lightning/empApi`)? [Intermediate]

```javascript
import { LightningElement, api } from 'lwc';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';

export default class InvoiceListener extends LightningElement {
    @api recordId;
    subscription;
    channel = '/event/Invoice_Paid__e';

    connectedCallback() {
        onError(err => console.error('empApi error', JSON.stringify(err)));
        subscribe(this.channel, -1, (msg) => {
            const p = msg.data.payload;
            if (p.Opportunity_Id__c === this.recordId) {
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            }
        }).then(sub => { this.subscription = sub; });
    }
    disconnectedCallback() {
        if (this.subscription) unsubscribe(this.subscription, () => {});
    }
}
```
For CDC: channel `/data/OpportunityChangeEvent`. empApi is supported in Lightning Experience desktop and some other containers, but not everywhere (check docs for Experience Cloud/mobile support). Each subscription counts toward delivery allocation per user session.

---

### Q26. ReplayId options when subscribing. [Intermediate]

- CometD/empApi: **-1** = only new events (tip); **-2** = all retained events (from 72h ago); specific Replay ID = events **after** that ID.
- Pub/Sub API: `ReplayPreset.LATEST`, `EARLIEST`, `CUSTOM` (with replay_id bytes).
Store the last processed replay ID durably (DB/file) to resume after restarts. If the stored ID is older than retention → error; fall back to EARLIEST and reconcile.

---

## D. Change Data Capture

### Q27. What is Change Data Capture? [Basic]

CDC publishes **change events** automatically whenever records of selected objects are **created, updated, deleted, or undeleted**. Enabled in Setup → Change Data Capture (choose standard/custom objects). Subscribers get near-real-time changes to keep external stores in sync — no custom trigger code needed to publish.

Channels: `/data/ChangeEvents` (all selected), `/data/AccountChangeEvent`, `/data/Invoice__ChangeEvent` (custom object: `Invoice__ChangeEvent`), custom channels `/data/MyChannel__chn`.

---

### Q28. Structure of a change event – the header fields. [Intermediate]

```json
{
  "ChangeEventHeader": {
    "entityName": "Account",
    "recordIds": ["001xx000003DGb2AAG"],
    "changeType": "UPDATE",
    "changeOrigin": "com/salesforce/api/rest/62.0;client=ZohoFlow",
    "transactionKey": "0002343d-...",
    "sequenceNumber": 1,
    "commitTimestamp": 1760262000000,
    "commitNumber": 10872334563,
    "commitUser": "005xx000001SwiUAAS",
    "changedFields": ["Name", "LastModifiedDate"],
    "nulledFields": [],
    "diffFields": []
  },
  "Name": "Acme Pvt Ltd",
  "LastModifiedDate": "2026-10-12T10:20:00.000Z"
}
```
- `changeType`: CREATE, UPDATE, DELETE, UNDELETE, and GAP_* / GAP_OVERFLOW variants.
- UPDATE events contain only **changed fields** (plus header); CREATE contains all populated fields.
- `recordIds` can contain multiple IDs when identical changes are made in one transaction.
- `commitUser` and `changeOrigin` are gold for **loop prevention**.

---

### Q29. How do you write an Apex Change Event trigger? [Intermediate]

```apex
trigger AccountChangeTrigger on AccountChangeEvent (after insert) {
    Set<String> toSync = new Set<String>();
    Id integrationUserId = IntegrationConfig.integrationUserId();
    for (AccountChangeEvent ev : Trigger.new) {
        EventBus.ChangeEventHeader h = ev.ChangeEventHeader;
        if (h.commituser == integrationUserId) continue;            // loop prevention
        if (h.changetype == 'UPDATE' && !h.changedfields.contains('Name')
            && !h.changedfields.contains('BillingCity')) continue;    // only mapped fields
        toSync.addAll(h.recordids);
    }
    if (!toSync.isEmpty()) System.enqueueJob(new ZohoCustomerSyncQueueable(toSync));
}
```
Change event triggers run asynchronously after commit (as Automated Process user), `after insert` only, and are a nice alternative to callouts from normal triggers.

---

### Q30. Gap events and overflow events. [Advanced]

- **Gap events** (`GAP_CREATE`, `GAP_UPDATE`, `GAP_DELETE`, `GAP_UNDELETE`): Salesforce couldn't generate a full change event (e.g., internal error, or changes made outside the normal pipeline such as some database-level updates). Header only, no field values → subscriber must **re-fetch the record** via API.
- **Overflow events** (`GAP_OVERFLOW`): a single transaction changed more records than CDC will publish individual events for (over 100,000) → subscriber should **resync** that entity.

---

### Q31. CDC vs Platform Events – when to use which? [Intermediate]

| Need | Choose |
|---|---|
| Mirror record changes to external store with no code | **CDC** |
| Business event with custom payload, possibly not tied to one record | **Platform Event** |
| External system publishes into Salesforce | **Platform Event** |
| Need changed field list & who changed it | **CDC** |
| Want to publish only under specific business conditions | **Platform Event** (or CDC custom channel filter) |

---

### Q32. Custom channels, enrichment and filtering. [Advanced]

- **Custom channels** (`PlatformEventChannel` + `PlatformEventChannelMember` metadata) group selected entities for a subscriber.
- **Enrichment**: add specific fields to every change event even if unchanged (e.g., always include `External_Id__c` so subscribers can map without querying).
- **Stream filtering**: filter expression on channel members (e.g., only Accounts where `Type = 'Customer'`) to reduce delivered events.

---

### Q33. How do you avoid loops using CDC in bidirectional sync? [Advanced]

Skip events where `commitUser` = integration user, or `changeOrigin` contains the integration client identifier (clients can set `Sforce-Call-Options: client=ZohoFlow` header on REST calls; this appears in `changeOrigin`). Also compare changed fields to the mapped field set.

---

### Q34. CDC retention and how a subscriber recovers after downtime. [Intermediate]

Change events are retained for **72 hours (3 days)**. Subscriber resumes using last Replay ID. If down longer than retention: perform a **full or delta resync** using REST/Bulk queries on `SystemModstamp >= lastSyncTime` (and `getDeleted()` / `queryAll` for deletes), then resume streaming from LATEST.

---

## E. Outbound Messages & Legacy Streaming

### Q35. What are Outbound Messages? [Basic]

A declarative action that sends a **SOAP XML message** with selected fields of a record to an external endpoint. Configured in Setup → Outbound Messages; triggered by Workflow Rules (legacy) or **record-triggered Flows** (Flow "Outbound Message" action). The receiver implements a WSDL generated by Salesforce and must return an **acknowledgement** (`<Ack>true</Ack>`).

---

### Q36. Outbound Message delivery & retry semantics. [Intermediate]

- Asynchronous; up to **100 notifications** per message batch.
- If the endpoint doesn't ack, Salesforce **retries with increasing intervals for up to 24 hours**, then drops it (visible in Setup → Outbound Messages queue/failed list).
- At-least-once → may be delivered more than once → receiver must be idempotent (use the notification ID).
- Can include session ID (to call back into Salesforce) – modern designs avoid this in favour of OAuth.
- Only fields of the triggering object (not related objects).

---

### Q37. Outbound Messages after Workflow Rule retirement. [Intermediate]

Salesforce ended support for **Workflow Rules and Process Builder on Dec 31, 2025** (existing ones keep running but are unsupported; no new ones). Outbound Messages remain available via **record-triggered Flow** actions. Migrate workflow-triggered outbound messages to flows.

---

### Q38. PushTopics & Generic Streaming – status? [Basic]

**Legacy.** PushTopics (notifications for SOQL-matched record changes) and Generic Streaming (custom string payloads via `StreamingChannel`) use CometD. Salesforce recommends **CDC** (instead of PushTopics) and **Platform Events** (instead of Generic Streaming); these legacy products are no longer enhanced.

---

## F. Event Relay & AWS

### Q39. What is Event Relay? [Intermediate]

A native, no-middleware feature that **relays Platform Events and Change Data Capture events from Salesforce to Amazon EventBridge** (as a partner event source). From EventBridge, events route to Lambda, SQS, Step Functions, etc. Benefits: no custom subscriber code or middleware, retention-aware replay, managed delivery.

---

### Q40. How do you set up an Event Relay to Amazon EventBridge? [Advanced]

1. Create a **Named Credential** with URL format `arn:aws:<region>:<aws-account-id>` (no External Credential auth needed for this case).
2. (For CDC/custom channel) create a channel with members.
3. Setup → **Event Relays** → New: choose the channel (`/event/Invoice_Paid__e` or CDC channel) and the Named Credential; select replay option (Latest/Earliest).
4. In AWS, **associate the partner event source** with an event bus; create rules → targets.
5. Activate the relay; monitor relay state and errors (`EventRelayFeedback`).

---

## G. Salesforce Connect & External Objects

### Q41. What is Salesforce Connect? [Basic]

A paid add-on that exposes external data as **External Objects** (`__x`) in Salesforce **without copying** it — data is fetched in real time via callouts when users view records, list views, related lists, or run SOQL against the object.

---

### Q42. Which adapters exist? [Intermediate]

- **OData 2.0, OData 4.0, OData 4.01** adapters (any OData producer – SAP Gateway, MuleSoft-exposed OData, etc.)
- **Cross-org adapter** (another Salesforce org via REST API)
- **Custom adapter** via **Apex Connector Framework**
- Other adapters exist for specific sources (e.g., Amazon DynamoDB, SQL via Amazon Athena) in newer releases — mention only if you've checked them.

---

### Q43. External lookup vs indirect lookup relationships. [Intermediate]

| Relationship | Child | Parent | Match on |
|---|---|---|---|
| Lookup | Any | Standard/custom object | Salesforce ID |
| **External lookup** | Standard, custom or external object | **External object** | External object's `ExternalId` |
| **Indirect lookup** | **External object** | Standard/custom object | A **unique, External ID** custom field on the parent |

Example: `Order_History__x` (from ERP) child of Account via indirect lookup on `Account.ERP_Customer_Id__c`.

---

### Q44. Limitations of External Objects. [Intermediate]

- No standard Apex triggers/flows on external data changes (no record-triggered automation; CDC not available for them).
- Limited reporting (can be slow; some report types limited), no roll-up summaries, limited formula support.
- Each access = callout → dependency on external availability & latency; OData callout rate limits per hour apply.
- Search limitations; some SOQL features unsupported (aggregate functions limited).
- Writes possible (writable external objects) but no transactional guarantees with Salesforce data.

---

### Q45. Writing a custom adapter with the Apex Connector Framework. [Advanced]

Implement:
- `DataSource.Provider` – declares capabilities & auth, returns the connection.
- `DataSource.Connection` – `sync()` (returns table metadata → creates external objects), `query(QueryContext)`, `search(SearchContext)`, optionally `upsertRows`, `deleteRows`.
Inside `query`, do HTTP callouts to the external REST API, map results to `List<Map<String,Object>>` rows with `ExternalId` and `DisplayUrl` columns. Useful when the external system has REST but not OData (e.g., Zoho Books invoice history).

---

### Q46. When would you choose Salesforce Connect over sync? [Intermediate]

Large volumes of data rarely accessed (order history, archived invoices), need for real-time accuracy, avoid storage cost, read-mostly. Avoid when you need automation, heavy reporting, offline access, or the source is unreliable.

**Tie to your experience:** "Historical Zoho invoices older than 2 years could be virtualized instead of synced to save storage" — a nice improvement idea to mention.

---

## H. Heroku Connect

### Q47. What is Heroku Connect and how does it sync? [Intermediate]

A Heroku add-on that **bidirectionally syncs Salesforce objects with Heroku Postgres** tables. Apps on Heroku read/write Postgres with SQL; Heroku Connect syncs:
- **Salesforce → Postgres:** polling (configurable interval) or accelerated polling using streaming notifications.
- **Postgres → Salesforce:** writes captured via triggers into a `_trigger_log` table and pushed via Salesforce APIs (SOAP/Bulk), with error tracking in `_trigger_log_archive`.
Mappings define objects/fields; uses Salesforce API calls (consumes API limits).

---

### Q48. When to use Heroku Connect? [Basic]

Customer-facing high-traffic apps (web/mobile) on Heroku needing Salesforce data with low latency and high scale without hitting Salesforce API/user licenses per request; data-heavy processing in Postgres. Not a general ETL tool.

---

## I. Cross-Org (Salesforce ↔ Salesforce) incl. Data Cloud

### Q49. What are the options for Salesforce-to-Salesforce integration? [Intermediate]

| Option | Pattern | Notes |
|---|---|---|
| Apex REST/standard REST with Named Credential + Connected App (JWT/Client Creds) | Request-reply / push | Most flexible |
| Platform Events / CDC consumed by other org (via middleware or Pub/Sub client) | Event-driven | Needs a subscriber process (no native org-to-org subscribe) |
| Salesforce Connect cross-org adapter | Virtualization | Real-time read/write |
| MuleSoft (Salesforce connector to both orgs) | Middleware | Enterprise scale |
| Data Cloud multi-org (CRM connectors, Data Cloud One) | Data unification/analytics | Harmonize profiles across orgs |
| Legacy Salesforce to Salesforce (S2S) | Record sharing between partner orgs | Legacy, limited |
| Org Sync | Retired | — |

---

### Q50. What is the legacy "Salesforce to Salesforce" feature? [Intermediate]

A built-in feature to share records between two Salesforce orgs via "connections" (partner network). Once enabled it can't be disabled; limited object support; manual or Apex-based forwarding (`PartnerNetworkRecordConnection`). Considered **legacy** — prefer APIs/middleware/Salesforce Connect.

---

### Q51. Cross-org via Apex REST + Named Credential (JWT) – how? [Advanced]

Target org: create Connected App/ECA with JWT (upload cert), pre-authorize an integration user, expose Apex REST or use standard REST.
Source org: External Credential with **OAuth 2.0 JWT Bearer** (or Client Credentials) flow, Named Credential URL = target My Domain; permission set for principal access. Code calls `callout:Target_Org/services/data/v62.0/sobjects/...` or `/services/apexrest/...`.

```apex
HttpRequest req = new HttpRequest();
req.setEndpoint('callout:Target_Org/services/data/v62.0/composite/sobjects/Account/External_Id__c');
req.setMethod('PATCH');
req.setHeader('Content-Type', 'application/json');
req.setBody(JSON.serialize(new Map<String,Object>{ 'allOrNone' => false, 'records' => records }));
HttpResponse res = new Http().send(req);
```

---

### Q52. Cross-org via Platform Events. [Advanced]

Org A publishes events; Org B cannot natively subscribe to Org A's bus. Options: middleware/Pub/Sub client subscribes to Org A and publishes into Org B (`POST /sobjects/Event__e` or Pub/Sub Publish); or Org A's PE trigger enqueues a Queueable that calls Org B's REST API to publish an event there. Gives decoupling + replay on each side.

---

### Q53. How does Data Cloud (Data 360) support multi-org data? [Intermediate]

*(Data Cloud was rebranded as **Data 360** in late 2025 — use whichever name the interviewer uses.)*
- **Salesforce CRM connector**: ingest from the home org **and other Salesforce orgs** into Data Cloud data streams (DLOs → mapped to DMOs).
- **Identity resolution** unifies customer profiles across orgs into unified profiles.
- **Data Cloud One** (2025): lets "companion" orgs connect to a single home Data Cloud org and use its data/features without a separate Data Cloud instance.
- **Activation / Data Actions / Data Cloud–triggered Flows** push insights back to CRM orgs; **Copy Field** enrichment and **related lists** expose Data Cloud data on CRM records.
- **Zero-copy** (data federation/sharing) with Snowflake, Databricks, BigQuery, Redshift.

---

### Q54. How did you implement Data Cloud cross-org sync? (experience question) [Advanced]

Model structure (adapt to what you actually built):
> "We had two Salesforce orgs — a sales org and a service org. Data Cloud was provisioned in the home org. I configured the **Salesforce CRM connector** for both orgs, created **data streams** for Accounts, Contacts and Cases, mapped DLOs to standard DMOs (Individual, Contact Point Email, Account), and configured **identity resolution rules** (exact email + fuzzy name) to build unified profiles. To get data *back* into the second org, we used [Data Actions → Platform Event → Apex/Flow in target org] / [Copy Field enrichment] / [Data Cloud–triggered Flow]. Challenges: mapping custom fields consistently, refresh schedules vs streaming latency, and permissions for the Data Cloud integration user in each org."

**Follow-ups to prepare:** DLO vs DMO? (Data Lake Object = raw ingested; Data Model Object = harmonized canonical model). How fresh is the data? (streaming vs batch refresh; CRM connector supports near-real-time for many objects). How do you handle deletes? Why not just Apex REST between orgs? (unification + analytics + segmentation, not transactional sync).

---

### Q55. Data Cloud ingestion & activation options relevant to integration. [Intermediate]

Ingestion: CRM connector, Ingestion API (streaming & bulk, needs Connected App with `cdp_ingest_api` scope + schema YAML), MuleSoft connectors, cloud storage (S3, GCS, Azure), Marketing Cloud connectors, Web/Mobile SDK, zero-copy federation.
Out: Activations (segments to targets), Data Actions (→ Platform Events, webhooks), Query API (`cdp_query_api`) / SQL, Data Cloud–triggered Flows, Copy Fields to CRM.

---

*Next: [05-Testing-and-Security.md](05-Testing-and-Security.md)*
