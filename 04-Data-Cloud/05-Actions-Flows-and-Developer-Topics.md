# 05 — Actions, Flows and Developer Topics

> **Audience:** Salesforce Developer (~2 yrs, Data Cloud Consultant certified) preparing for 3+ year developer roles.
> **Difficulty tags:** 🟢 [Basic] · 🟡 [Intermediate] · 🔴 [Advanced]
> **Accuracy note:** This is the most release-sensitive file in the folder. API versions, endpoint paths, Apex class signatures, target types and limits change between releases. Anything marked **(verify in current docs)** should be checked against the current *Data Cloud Developer Guide*, *Apex Reference Guide* (ConnectApi namespace) and *Data Cloud Limits and Guidelines* before an interview. Product naming: Data Cloud is now branded **Data 360** (since Dreamforce 2025), but API names still say `cdp`, `ssot` and `a360`.

This file is where a *developer* interview for Data Cloud usually goes: "How did data get **out** of Data Cloud and back into an org? How do you call it from code? How do you push data in from a non-Salesforce system? How do you deploy and monitor it?"

---

## Table of Contents

- [Section A — Data Actions and Data Action Targets](#section-a--data-actions-and-data-action-targets) (Q1–Q10)
- [Section B — Data Cloud-Triggered Flows](#section-b--data-cloud-triggered-flows) (Q11–Q14)
- [Section C — Surfacing Data Cloud data in CRM](#section-c--surfacing-data-cloud-data-in-crm) (Q15–Q16)
- [Section D — Apex access to Data Cloud](#section-d--apex-access-to-data-cloud) (Q17–Q24)
- [Section E — Query API](#section-e--query-api) (Q25–Q27)
- [Section F — Ingestion API](#section-f--ingestion-api) (Q28–Q34)
- [Section G — Permissions and security](#section-g--permissions-and-security) (Q35–Q36)
- [Section H — Deployment with Data Kits](#section-h--deployment-with-data-kits) (Q37–Q38)
- [Section I — Monitoring, troubleshooting and limits](#section-i--monitoring-troubleshooting-and-limits) (Q39–Q40)

---

## The "out" side of Data Cloud at a glance

```
                        ┌──────────────────────────── Data Cloud (home org) ───────────────────────────┐
 Source orgs / APIs ──► │ Data Streams ─► DLOs ─► (Transforms) ─► DMOs ─► IR / CIs / Streaming Insights │
                        └────────────────────────────────────┬──────────────────────────────────────────┘
                                                             │ record / insight changes
              ┌──────────────────────────────┬───────────────┼────────────────────────┬─────────────────────────┐
              ▼                              ▼               ▼                        ▼                         ▼
   Data Cloud-Triggered Flow        Data Action ─► Platform Event        Data Action ─► Webhook     Data Action ─► Marketing Cloud
   (runs in the home org)           (DataObjectDataChgEvent; subscribe    (HTTPS POST to any         (journey entry event)
                                     with PE-triggered Flow / Apex)       endpoint, signed)
              ▲
              │ also: Copy Field enrichments, Data Cloud related lists, Apex (ConnectApi / SOQL on __dlm), Query API
```

Rule of thumb:
- **Segment-level, scheduled, audience** → Activation (covered in file 04).
- **Record-level, near-real-time, operational** → Data Action or Data Cloud-Triggered Flow (this file).
- **Show it to a user in CRM** → Related lists, Copy Fields, or Apex/LWC querying Data Cloud.

---

## Section A — Data Actions and Data Action Targets

### Q1. What is a Data Action? 🟢 [Basic]

**Answer:**
A **Data Action** sends a near-real-time event **out of Data Cloud** when data changes and a condition is met. You define:
1. **Primary object:** the object being watched. Typically a DMO (often in the Engagement or Profile category), a Calculated Insight, or a Streaming Insight **(verify which object types are currently supported)**.
2. **Rules:** which changes qualify (event rules) and which field conditions must be true (action rules).
3. **Enrichment (optional):** extra fields from related objects to include in the payload.
4. **Data Action Target:** where the event goes: **Salesforce Platform Event**, **Webhook**, or **Marketing Cloud** (the three core targets; newer releases may add others, **verify in current docs**).

Data Actions are **event-driven, per-record**. That is the key difference from activation, which is per-segment and scheduled.

---

### Q2. What are the Data Action Target types and when do you use each? 🟢 [Basic]

**Answer:**

| Target | What happens | Typical use |
|---|---|---|
| **Salesforce Platform Event** | Data Cloud publishes a platform event in the Salesforce org (the standard `DataObjectDataChgEvent` event) | Trigger CRM automation: PE-triggered Flow or Apex trigger that creates/updates records, creates tasks, calls out |
| **Webhook** | Data Cloud POSTs a JSON payload to an HTTPS URL you configure, signed with a secret key so the receiver can verify it | Notify an external system (middleware, a serverless function, an LMS, or even another Salesforce org's Apex REST endpoint) |
| **Marketing Cloud** | Sends an event that can be used as a journey entry event in Marketing Cloud Engagement | Real-time journey entry, e.g. "student abandoned an application → start nurture journey" |

**Interview tip:** If the consumer is in Salesforce, use the Platform Event target. If it is outside Salesforce, use a Webhook. If it is a Marketing Cloud journey, use the Marketing Cloud target.

---

### Q3. Walk me through creating a Data Action end to end. 🟡 [Intermediate]

**Answer:**
1. **Create the target first** (Data Cloud Setup → Data Action Targets): choose the type. For a webhook, enter the URL and generate/store the secret key. For a platform event target, select the org.
2. **Create the Data Action:** choose the data space, the primary object and the target.
3. **Event rules:** choose which record changes should fire (for example, created vs updated) **(verify the exact event-rule options in your release)**.
4. **Action rules:** field-level conditions, e.g. `Status__c = 'Enrolled'` or "`Score__c` changed and is greater than 80".
5. **Enrichment:** add related-object fields so the consumer does not need to query back.
6. **Activate**, then test with a known record and confirm the event arrives (Flow debug log, Apex debug log, or webhook receiver logs).
7. **Build the consumer:** PE-triggered Flow or Apex trigger on `DataObjectDataChgEvent`, or the webhook endpoint.

---

### Q4. What does the Platform Event payload look like and how do you consume it? 🔴 [Advanced]

**Answer:**
For the Platform Event target, Data Cloud publishes the standard platform event **`DataObjectDataChgEvent`**. Fields you will commonly use **(verify the full field list in the Platform Events Developer Guide)**:

| Field | Meaning |
|---|---|
| `ActionDeveloperName` | API name of the Data Action that fired. Use it to route, because **every** data action in the org publishes the same event type |
| `SourceObjectDeveloperName` | The object that changed (e.g., the DMO API name) |
| `EventType` | Kind of change |
| `PayloadCurrentValue` | **JSON string** with the current field values (and enrichment fields) |
| `PayloadPrevValue` | JSON string with previous values (for updates) |
| `EventUuid`, `EventCreationDateTime`, `EventPublishDateTime` | Tracing and ordering |

Apex consumer (illustrative; keep the trigger thin and route by action name):

```apex
trigger DataCloudChangeTrigger on DataObjectDataChgEvent (after insert) {
    List<DataObjectDataChgEvent> enrollmentEvents = new List<DataObjectDataChgEvent>();
    for (DataObjectDataChgEvent evt : Trigger.new) {
        if (evt.ActionDeveloperName == 'Sync_Enrollment_To_OrgB') {
            enrollmentEvents.add(evt);
        }
    }
    if (!enrollmentEvents.isEmpty()) {
        EnrollmentSyncHandler.handle(enrollmentEvents);
    }
}
```

```apex
public with sharing class EnrollmentSyncHandler {
    public static void handle(List<DataObjectDataChgEvent> events) {
        List<Course_Enrollment__c> toUpsert = new List<Course_Enrollment__c>();
        for (DataObjectDataChgEvent evt : events) {
            // PayloadCurrentValue is a JSON string. Field keys are the DMO field API names.
            Map<String, Object> payload =
                (Map<String, Object>) JSON.deserializeUntyped(evt.PayloadCurrentValue);
            toUpsert.add(new Course_Enrollment__c(
                Source_Record_Id__c = (String) payload.get('Source_Id__c'),
                Status__c           = (String) payload.get('Status__c'),
                Contact__r          = new Contact(
                    Source_Record_Id__c = (String) payload.get('Student_Source_Id__c'))
            ));
        }
        // Partial success: one bad record must not fail the whole event batch
        Database.UpsertResult[] results =
            Database.upsert(toUpsert, Course_Enrollment__c.Source_Record_Id__c, false);
        // log failures to a custom error object for replay (see file 06)
    }
}
```

**Important:** inspect a real payload in a debug log before writing the parser. The exact JSON shape (nesting, key names for enrichment fields) is release-dependent, so don't hard-code from memory.

---

### Q5. Why route on `ActionDeveloperName`? 🟡 [Intermediate]

**Answer:**
Because all Platform Event-target data actions publish the **same** event type. A PE-triggered Flow or Apex trigger on `DataObjectDataChgEvent` receives events from **every** data action. Without routing, adding a second data action would make the first consumer process records it doesn't understand. In a Flow, put `ActionDeveloperName = '...'` in the start/entry conditions or in a first Decision element. In Apex, use a handler map keyed by action name.

---

### Q6. How does a Webhook target secure its calls? 🔴 [Advanced]

**Answer:**
- When you create a webhook target, Data Cloud provides a **secret key**. Each request carries a **signature** computed from the payload with that key (an HMAC-based signature in a request header), and the receiver recomputes it and rejects mismatches **(verify the header name and algorithm in current docs)**.
- The URL must be **HTTPS**.
- The receiver should also: verify the signature **before** parsing, be **idempotent** (deliveries can repeat), return 2xx fast and process asynchronously, and log the event ID.
- Rotate the secret key periodically; Setup allows regenerating it **(verify)**.

If the receiver is a Salesforce org (e.g., an Apex REST class in Org B), you must also deal with **authentication into that org**. A public Apex REST endpoint via a Site is generally a bad idea. A middleware hop (MuleSoft, a cloud function) that verifies the signature and then calls Org B with OAuth is cleaner.

---

### Q7. What is enrichment in a Data Action, and why use it? 🟡 [Intermediate]

**Answer:**
Enrichment adds fields from **related objects** (via DMO relationships) to the payload. Example: the primary object is `Course_Enrollment__dlm`; enrichment adds the student's external ID and the course offering's code. The consumer then has everything in **one message** and does not need to query Data Cloud back, which saves latency, code and credits.

This is one reason defining correct DMO relationships (file 02) matters: enrichment can only follow relationships that exist.

---

### Q8. Do Data Actions guarantee delivery and ordering? 🔴 [Advanced]

**Answer (design stance; verify current guarantees):**
Treat them as **at-least-once, not strictly ordered**:
- A record can change twice quickly. The consumer may see the events out of order or both at once.
- Platform event subscribers can see **batches** of events and must handle retries (Apex `EventBus.RetryableException`, limited retries).
- Webhook receivers can be called again after transient failures **(verify retry policy)**.

So consumers should be **idempotent** (upsert on an external ID), **last-write-wins on a timestamp** (compare the payload's `LastModifiedDate` with the target record's stored source timestamp before overwriting), and should **log failures** for replay. Don't design a process that breaks if one event is missed: have a periodic **reconciliation** query as a safety net.

---

### Q9. Data Action vs Data Cloud-Triggered Flow: which do you choose? 🟡 [Intermediate]

**Answer:**

| | Data Action | Data Cloud-Triggered Flow |
|---|---|---|
| Where logic runs | Consumer side (PE subscriber, webhook, MC) | Inside a Flow in the home org |
| External systems | Yes (Webhook) | Only via Flow actions (HTTP callout action, Apex action) |
| Marketing Cloud | Yes | No (not directly) |
| Enrichment from related DMOs | Built into the action definition | Read `$Record`, plus whatever Flow can get |
| Builder | Data Cloud Setup + consumer code/flow | Flow Builder only |
| Best for | Fan-out, external targets, Apex-heavy processing | Admin-maintainable CRM record create/update in the home org |

Many projects use both: Flows for simple CRM writes in the home org, Data Actions + Apex for complex or cross-org processing.

---

### Q10. Can a Data Action fire on deletes? 🔴 [Advanced]

**Answer:**
Don't assume it. Whether deletes are a supported event-rule option depends on the release and the primary object **(verify in current docs)**. The robust pattern from file 01 (Q32) applies: model deletes as a **soft-delete field change** (`Is_Deleted__c = true` / `Status = 'Deleted'`) in the source, which is an **update** and reliably fires actions and flows. The consumer then deletes or deactivates the target record.

---

## Section B — Data Cloud-Triggered Flows

### Q11. What is a Data Cloud-Triggered Flow? 🟢 [Basic]

**Answer:**
A Flow type (Flow Builder → **Data Cloud-Triggered Flow**) that starts when records in a **Data Cloud object** (a DMO, and in current releases also Calculated Insight objects, **verify**) are created or updated and meet the entry conditions. It runs in the **Data Cloud home org**, with access to the triggering record as `$Record`, and can then do normal flow things: Get/Create/Update records, Decisions, Loops, subflows, Apex actions, send email, call an HTTP Callout action.

It is the low-code equivalent of "Data Action → Platform Event → PE-triggered Flow", without the platform event hop.

---

### Q12. How do you set one up? 🟢 [Basic]

**Answer:**
1. New Flow → **Data Cloud-Triggered Flow**.
2. Select the **data space** and the **object** (DMO/CI).
3. Set **entry conditions** (e.g., `Status__c Equals 'Active'`, and/or a "field changed" style condition where supported **(verify)**).
4. Build the logic using `$Record.<DMO field API name>`.
5. Save, **debug** with a test record flowing through the pipeline (you can't simply "insert" a DMO record), then activate.

Prerequisites: the DMO and its mappings must exist and the user building it needs Data Cloud permissions plus Flow permissions.


---

### Q13. What are the gotchas of Data Cloud-Triggered Flows in production? 🔴 [Advanced]

**Answer:**
- **Volume:** records arrive in micro-batches from ingestion/transform runs. A backfill or full refresh can fire the flow for thousands of records, so keep the flow lean and bulk-safe (no DML/queries inside loops).
- **Retriggering:** if the flow writes back into CRM and that change flows back into Data Cloud (via a CRM data stream), you can create a loop. Guard with an "origin" field, a "changed by integration" flag or a field-changed entry condition.
- **Timing:** it fires after Data Cloud processes the record, not at the instant of the source DML. Latency is the sum of the stream refresh interval and processing time **(verify in current docs)**.
- **Fault handling:** add fault paths that log to a custom error object. Failed interviews are visible in flow error emails and Flow interview logs, but nothing "retries" a business failure for you.
- **Idempotency:** the same record can trigger the flow more than once, so use upsert on an External ID rather than insert.

**Interview tip:** Mention the loop guard unprompted. It shows you have run a bidirectional integration, not just drawn one.

---

### Q14. How would you pass a Data Cloud record into Apex from a flow? 🟡 [Intermediate]

**Answer:**
Add an **Apex Action** (an `@InvocableMethod`) and pass `$Record` fields (or a collection of IDs) as inputs. Keep the invocable method bulk-safe: it takes `List<Request>` and returns `List<Result>` in the same order.

```apex
public with sharing class StudentSyncAction {
    public class Request {
        @InvocableVariable(required=true) public String externalId;
        @InvocableVariable public String sourceOrg;
    }
    @InvocableMethod(label='Sync Student From Data Cloud')
    public static void sync(List<Request> reqs) {
        Set<String> ids = new Set<String>();
        for (Request r : reqs) { ids.add(r.externalId); }
        List<Contact> existing = [SELECT Id, External_Id__c FROM Contact
                                  WHERE External_Id__c IN :ids WITH USER_MODE];
        // upsert logic here (bulkified)
    }
}
```

**Follow-up:** *Can the flow call Data Cloud back?* Not directly with a standard action; use Apex (`ConnectApi.CdpQuery`) or an HTTP callout to the Query API.

---

## Section C — Surfacing Data Cloud data in CRM

### Q15. What is a Copy Field enrichment? 🟡 [Intermediate]

**Answer:**
A Data Cloud feature that copies a field value from a Data Cloud object (a DMO or a Calculated Insight) onto a CRM object field, so CRM users and reports see it natively. You choose the source object, the target CRM object and field, and the relationship used to match the records.
- **Refresh:** batch-style on a schedule, with an option for near-real-time on some object types **(verify in current docs)**.
- **Use it for:** a score, a lifetime value, a "total enrolled credits" figure.
- **Not for:** large, volatile data sets. It writes into CRM storage and counts against its limits.

---

### Q16. What are Data Cloud related lists and when would you pick them over Copy Field? 🟡 [Intermediate]

**Answer:**
A **Data Cloud related list** is a record-page component that queries Data Cloud live and shows child DMO rows (for example, engagement events) on a CRM record, without copying them into CRM.
- **Related list:** high volume, read-only, always current.
- **Copy Field:** single values you need in reports, list views, validation rules or flows.

Both need a defined relationship between the CRM object and the DMO (via a key such as the Contact ID or the unified individual) and the right permission sets.

---

## Section D — Apex access to Data Cloud

### Q17. How does Apex query Data Cloud? 🟡 [Intermediate]

**Answer:**
There are three routes:
1. **`ConnectApi.CdpQuery`**: the supported Apex wrapper for the Data Cloud Query API. It takes a SQL string (ANSI-style Data Cloud SQL) and returns rows.
2. **SOQL on `__dlm` objects**: the DMO's API name ends in `__dlm` (DLOs end in `__dll`, Calculated Insights in `__cio`). Where the release exposes DMOs to SOQL, you can query them like objects, but it is not equivalent to full SQL **(verify in current docs)**.
3. **HTTP callout to the Query API** using a Named Credential and a token exchange. This is usually only needed for calls from outside the org.

**Interview tip:** Say that SQL (CdpQuery) is the only route that supports joins and aggregates across DMOs.

---

### Q18. Show me an Apex call to `ConnectApi.CdpQuery`. 🔴 [Advanced]

**Answer:**
Class and method names below follow the documented pattern; the exact output type and the paging method are release-dependent **(verify in the Apex Reference Guide, ConnectApi namespace)**.

```apex
public with sharing class StudentDcQuery {
    public static List<Map<String, Object>> enrolmentsFor(Set<String> studentKeys) {
        // Bind safely: Data Cloud SQL has no bind variables, so validate input strictly
        List<String> safe = new List<String>();
        for (String k : studentKeys) {
            if (Pattern.matches('[A-Za-z0-9_\\-]{1,64}', k)) { safe.add('\'' + k + '\''); }
        }
        if (safe.isEmpty()) { return new List<Map<String, Object>>(); }

        ConnectApi.CdpQueryInput input = new ConnectApi.CdpQueryInput();
        input.sql = 'SELECT ssot__Id__c, ssot__Name__c FROM ssot__Individual__dlm '
                  + 'WHERE ssot__Id__c IN (' + String.join(safe, ',') + ') LIMIT 500';

        ConnectApi.CdpQueryOutputV2 out = ConnectApi.CdpQuery.queryAnsiSql(input);
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (Object r : out.data) {
            rows.add((Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(r)));
        }
        return rows;
    }
}
```

**Explanation:** There are no bind variables for Data Cloud SQL, so concatenated values must be validated against a whitelist pattern (injection risk). Always `LIMIT`, and query only the columns you need.

**Follow-ups:**
- *Where is the output paging?* Large results page through a next-batch call or offset; see the Apex reference **(verify)**.
- *Is it a callout?* It runs inside the platform, but it still counts against transaction time and cannot follow DML in the same transaction in some contexts **(verify)**.

---

### Q19. What do the `__dlm`, `__dll`, `__cio` and `ssot__` prefixes mean? 🟢 [Basic]

**Answer:**
| Token | Meaning |
|---|---|
| `__dll` | Data Lake Object (raw ingested data) |
| `__dlm` | Data Model Object |
| `__cio` | Calculated Insight Object |
| `ssot__` | Namespace for standard (Salesforce-owned) DMO and field names, e.g. `ssot__Individual__dlm` |
| `KQ_` | Key Qualifier column (an auto-generated companion for keys, used when merging sources) |

Custom DMOs end in `__dlm` without `ssot__`. In SQL you use these exact API names, and they are case-sensitive in some contexts **(verify)**.

---

### Q20. Can I use SOQL on a DMO from Apex? 🔴 [Advanced]

**Answer:**
For some objects and releases, yes. DMOs appear as `__dlm` objects that SOQL can read in the Data Cloud home org, with restrictions: no arbitrary joins across DMOs, limited aggregates, and not every DMO is queryable **(verify in current docs)**. For anything analytical, use `ConnectApi.CdpQuery` SQL. In an interview, say "I would check the object is exposed in Setup > Object Manager or via `Schema.describe` first, and fall back to the SQL query."

---

### Q21. How do you unit test Apex that calls `ConnectApi.CdpQuery`? 🔴 [Advanced]

**Answer:**
`ConnectApi` methods are not executed with real data in tests, and you can't create Data Cloud rows in a test. The pattern is to hide the call behind a thin **service interface**, then inject a stub.

```apex
public interface DcQueryService { List<Map<String,Object>> run(String sql); }

public with sharing class StudentReport {
    @TestVisible static DcQueryService svc = new LiveDcQueryService();
    public static Integer countActive() {
        return svc.run('SELECT ssot__Id__c FROM ssot__Individual__dlm LIMIT 100').size();
    }
}

@IsTest
private class StudentReportTest {
    class Stub implements DcQueryService {
        public List<Map<String,Object>> run(String sql) {
            return new List<Map<String,Object>>{ new Map<String,Object>{'ssot__Id__c' => 'S1'} };
        }
    }
    @IsTest static void counts() {
        StudentReport.svc = new Stub();
        Assert.areEqual(1, StudentReport.countActive());
    }
}
```

`LiveDcQueryService` is the only class that touches `ConnectApi`, so you exclude it from logic coverage and keep it tiny.

---

### Q22. What governor and runtime limits matter for Apex that reads Data Cloud? 🟡 [Intermediate]

**Answer:**
- Normal Apex limits apply (CPU, heap, 100 SOQL, callout time) on top of Data Cloud query limits (rows returned, query timeout, concurrent query limits **(verify current numbers)**).
- Query results are held in heap, so request only the columns and rows you need and page.
- Don't call Data Cloud inside a loop; build one SQL with `IN (...)` or a join.
- For heavy aggregation, do it in a **Calculated Insight** once and query the result object, instead of grouping raw events at runtime.

---

### Q23. How would you read a Calculated Insight result from Apex? 🟡 [Intermediate]

**Answer:**
A Calculated Insight is exposed as a `__cio` object. Query it with the same SQL route and filter by its dimension key.

```apex
ConnectApi.CdpQueryInput q = new ConnectApi.CdpQueryInput();
q.sql = 'SELECT student_id__c, total_credits__c FROM Student_Credits__cio '
      + 'WHERE student_id__c = \'S-1001\'';
ConnectApi.CdpQueryOutputV2 res = ConnectApi.CdpQuery.queryAnsiSql(q);
```

Measure and dimension API names end in `__c` and follow your CI definition. (`Student_Credits__cio` is a made-up name; use your own.)

---

### Q24. Apex or Flow: how do you decide where to put Data Cloud logic? 🟡 [Intermediate]

**Answer:**
- **Flow** for event-driven, record-by-record reactions that admins can maintain.
- **Apex** for joins, paging, complex mapping, retry logic, or when you need unit tests and strict bulk control.
- A common split: a Data Cloud-Triggered Flow handles the entry condition and calls an invocable Apex method that does the heavy lifting.

---

## Section E — Query API

### Q25. What is the Data Cloud Query API? 🟢 [Basic]

**Answer:**
A REST API that runs **SQL** against Data Cloud objects (DMOs, DLOs, CIs) and returns JSON rows. Two generations exist: the Connect REST one under `/services/data/vXX.X/ssot/query-sql` (the one that `ConnectApi.CdpQuery` mirrors), and the tenant-endpoint `/api/v2/query` style **(verify the current paths and versions)**.

Typical uses: external BI or apps pulling profiles, reconciliation checks, and Apex lookups.

---

### Q26. How does an external system authenticate to the Query or Ingestion API? 🔴 [Advanced]

**Answer:**
Two-step flow:
1. Get a normal Salesforce access token through a **Connected App / External Client App** (OAuth JWT bearer or client credentials), with the Data Cloud scopes such as `cdp_query_api`, `cdp_ingest_api`, `cdp_profile_api`, plus `api` and `refresh_token`/`offline_access`.
2. **Exchange** it for a Data Cloud token and tenant endpoint:

```http
POST https://<my-domain>.my.salesforce.com/services/a360/token
Content-Type: application/x-www-form-urlencoded

grant_type=urn:salesforce:grant-type:external:cdp
&subject_token=<access_token>
&subject_token_type=urn:ietf:params:oauth:token-type:access_token
```

The response contains `access_token` and `instance_url` (the tenant-specific host, like `xxxx.c360a.salesforce.com`) which you use for Query/Ingest calls. Scope names and exchange details are release-dependent **(verify in current docs)**. Never hard-code the tenant host; read it from each response.

---

### Q27. A Query API call is slow or times out. What do you check? 🟡 [Intermediate]

**Answer:**
1. Selecting `*` or too many columns; project only what you need.
2. No filter on a key or date column; add predicates and `LIMIT`.
3. Joining large DMOs; pre-aggregate with a Calculated Insight.
4. Querying a DLO that has not finished its latest refresh.
5. Concurrency limits from many parallel callers; queue them.
6. Result size: page the response.

---

## Section F — Ingestion API

### Q28. What is the Ingestion API and what do you need before using it? 🟢 [Basic]

**Answer:**
A REST API for pushing data from **non-Salesforce systems** (or custom code) into Data Cloud. Setup:
1. Create an **Ingestion API connector** in Data Cloud setup.
2. Upload an **OpenAPI (YAML) schema** that defines each object (name and typed fields, such as string, number, date, dateTime).
3. Create a **Data Stream** for each object from that connector, choosing the category (Profile, Engagement, Other), the primary key and, for engagement, the event time field.
4. Create a Connected App with Ingestion scopes, and map the DLO to a DMO.

Records land in the DLO first, then flow to the DMO via mappings.

---

### Q29. Streaming vs bulk ingestion: how do you choose? 🟡 [Intermediate]

**Answer:**
| | Streaming | Bulk |
|---|---|---|
| Payload | JSON, small batches per request | CSV files uploaded to a job |
| Latency | Near real-time (minutes) | Scheduled or one-off, higher |
| Size | Limited per request (about 200 records per call, about 200 KB **verify**) | Large files, split into parts (limits per file **verify**) |
| Operations | Upsert and delete | Upsert and delete (job `operation`) |
| Use | Events, small CRM-style updates | Initial loads, nightly full refreshes, history |

A good answer: "bulk for the initial backfill, then streaming for ongoing changes."

---

### Q30. Show a streaming ingestion request. 🟡 [Intermediate]

**Answer:**
```http
POST https://<tenant>.c360a.salesforce.com/api/v1/ingest/sources/Student_Source/Enrolment
Authorization: Bearer <dc_access_token>
Content-Type: application/json

{
  "data": [
    {
      "enrolment_id": "ENR-1001",
      "student_id": "S-1001",
      "course_code": "CS101",
      "status": "Active",
      "updated_at": "2026-03-01T10:15:00.000Z"
    },
    {
      "enrolment_id": "ENR-1002",
      "student_id": "S-1002",
      "course_code": "MA201",
      "status": "Dropped",
      "updated_at": "2026-03-01T10:16:30.000Z"
    }
  ]
}
```

- `Student_Source` is the connector's source API name and `Enrolment` is the object name from your schema.
- Success returns HTTP 200/202 with an empty or acknowledgement body: the data is **accepted**, not yet processed, so a 200 does not mean it is in the DMO.
- Use ISO 8601 for dates, and keep field names exactly as in the schema. Path and body shape are documented, but confirm them **(verify in current docs)**.

---

### Q31. Describe the bulk ingestion job flow. 🔴 [Advanced]

**Answer:**
1. **Create job:** `POST /api/v1/ingest/jobs` with `{"object":"Enrolment","sourceName":"Student_Source","operation":"upsert"}`. Returns a job ID with state `Open`.
2. **Upload data:** `PUT /api/v1/ingest/jobs/{id}/batches` with CSV (header row matching the schema). Repeat for multiple files.
3. **Close:** `PATCH /api/v1/ingest/jobs/{id}` with `{"state":"UploadComplete"}` to start processing.
4. **Check status:** `GET /api/v1/ingest/jobs/{id}` until `JobComplete` or `Failed`; `Aborted` is possible with a PATCH to abort.

A new bulk job on the same object waits if one is in progress, so serialise jobs per object. Details **(verify in current docs)**.

---

### Q32. How are upserts and deletes handled in the Ingestion API? 🔴 [Advanced]

**Answer:**
- **Upsert** matches on the **primary key** you set on the data stream. Same key, new payload replaces the row; new key inserts. There is no partial update, so send the complete row.
- **Delete (streaming):** `DELETE /api/v1/ingest/sources/{source}/{object}?ids=ENR-1001,ENR-1002` (key values, limited number per call **verify**). **Bulk:** job with `"operation":"delete"` and a CSV of keys.
- A delete removes the record from the **DLO**; whether the DMO and downstream segments reflect it depends on the next processing run **(verify)**.

---

### Q33. What common errors occur in ingestion and how do you diagnose them? 🟡 [Intermediate]

**Answer:**
| Symptom | Likely cause |
|---|---|
| 401/403 | Expired token, wrong scope, or the tenant host is stale |
| 400 with a schema message | Field not in the schema, wrong type, or bad date format |
| 200 but no data | Not yet processed, wrong source or object name, or the stream is disabled |
| Rows missing in the DMO but present in the DLO | Field mapping missing or primary key blank |
| Duplicate-looking rows | Primary key differs (case, whitespace, or prefix) |

Check the **data stream's refresh history** and the DLO record count first.

---

### Q34. How do you make an Ingestion API client reliable? 🔴 [Advanced]

**Answer:**
- Batch within the request-size limit; retry on 429/5xx with exponential back-off and jitter.
- Make requests **idempotent**: upsert keys mean a replay is safe.
- Refresh the token before it expires (cache the token and tenant host).
- Log the correlation ID of every batch and keep a dead-letter store for rows that get a 400.
- Order by `updated_at` if later versions must win, since arrival order is not guaranteed.

---

## Section G — Permissions and security

### Q35. Which permission sets control Data Cloud access? 🟡 [Intermediate]

**Answer:**
Data Cloud ships standard permission sets and roles. Names and exact bundling vary by release **(verify in current docs)**:
- **Data Cloud Admin**: full setup, including connections and streams.
- **Data Cloud Data Aware Specialist**: manages ingestion, mapping and the model.
- **Data Cloud Marketing Manager / Specialist, and Data Cloud User**: segments, activations and read access.
- Integration users also need the **Connected App scopes** from Q26.

Best practice: clone, then assign the least privilege; give integration users their own permission set.

---

### Q36. How do you secure data inside Data Cloud? 🔴 [Advanced]

**Answer:**
- **Data spaces** partition data and access (for example, by business unit). Permissions are assigned per space.
- **Object- and field-level** permissions on DMOs/DLOs, plus **data classification and policies** (for example, tagging sensitive fields and restricting activation).
- **Consent** and **Privacy** objects in the model drive audience filters.
- **Encryption** (Shield platform encryption support is limited and release-dependent **verify**).
- Use **Named Credentials** and least-privilege scopes for outbound calls, and sign and verify Webhook payloads (see Q6).

---

## Section H — Deployment with Data Kits

### Q37. What is a Data Kit? 🟡 [Intermediate]

**Answer:**
A **Data Kit** is a packaging container for Data Cloud metadata (data streams, DLOs/DMOs and mappings, transforms, calculated insights, segments and more), so you can move configuration between orgs. It is built on the package system (Data Kit components are added to an unmanaged or managed package, or are deployed by Salesforce DevOps tools). The component list and what is included **(verify in current docs)**.

---

### Q38. How do you promote Data Cloud changes from sandbox to production? 🔴 [Advanced]

**Answer:**
1. Build and test in a Data Cloud sandbox (or a separate dev org).
2. Add components to a **Data Kit**, check **dependencies** (a transform needs its DLOs; a segment needs its DMOs).
3. Create a package (or use the metadata API/CLI route supported for Data Cloud types) and install or deploy to the target.
4. **Re-configure what does not travel:** connections and credentials, connector authentication, schedules, and activation targets. Streams must be re-linked to the production source org.
5. Validate with row counts and a smoke-test segment before enabling schedules.

Anything not packageable must be recreated manually, so keep a runbook. **(verify in current docs)**

---

## Section I — Monitoring, troubleshooting and limits

### Q39. How do you monitor a Data Cloud pipeline? 🟡 [Intermediate]

**Answer:**
- **Data Streams** tab: status, last refresh time, rows ingested, errors.
- **Data Transforms:** run history and failures.
- **Identity Resolution:** the last job's status and counts.
- **Segments/Activations:** publish history and counts.
- **Data Cloud Usage / Digital Wallet:** credit consumption by feature **(verify the name)**.
- **Alerting:** pipe flow or platform event failures into an error object and notify through email or Slack; some releases offer Data Cloud monitoring and notification settings **(verify)**.

---

### Q40. Which limits and credit considerations should I raise in a design discussion? 🔴 [Advanced]

**Answer:**
- Data Cloud is **consumption-priced** (credits): ingestion, transforms, queries, identity resolution, segments and activations each consume different amounts. Full refreshes and frequent schedules cost more than incremental ones.
- Design for **incremental** loads, filter early, and avoid ingesting fields you never use.
- Know the limits on: number of data streams, transforms and their runtime, rows per query, segment count and publish frequency, and API rate limits **(verify the current numbers)**.
- Always put the actual numbers on a slide only after checking the *Data Cloud Limits and Guidelines* page.

**Interview tip:** If asked for numbers you can't recall, say which doc you'd check; that beats a wrong figure.
