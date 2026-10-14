# Apex Governor Limits & Performance: Interview Q&A

Deep-dive Q&A on governor limits, the errors they cause, caching, optimization, debugging and scenario questions, written for a 3+ year Salesforce Developer interview.

> **Accuracy note:** Salesforce sometimes changes limits between releases. The numbers here match the "Execution Governors and Limits" page in the Apex Developer Guide as of recent releases. Check that page (and the release notes) before you quote an edge-case number in an interview. Saying *"last I checked it was X, I'd confirm in the Execution Governors and Limits doc"* comes across as experienced, not unsure.

## Table of Contents

1. [Fundamentals & Limit Tables](#1-fundamentals--limit-tables) (Q1–Q14)
2. [Common Limit Errors: Cause & Fix](#2-common-limit-errors-cause--fix) (Q15–Q30)
3. [Limits Class, Monitoring & Defensive Coding](#3-limits-class-monitoring--defensive-coding) (Q31–Q35)
4. [Caching: Platform Cache, Custom Metadata, Custom Settings, Static Memoization](#4-caching) (Q36–Q42)
5. [Optimization Techniques](#5-optimization-techniques) (Q43–Q53)
6. [Debugging & Performance Tooling](#6-debugging--performance-tooling) (Q54–Q60)
7. [Scenario-Based Questions](#7-scenario-based-questions) (Q61–Q68)

---

## 1. Fundamentals & Limit Tables

### Q1. [Basic] What are governor limits and why does Salesforce enforce them?

Salesforce is multi-tenant: many orgs share the same app servers and database. Governor limits are runtime caps that the Apex runtime enforces **per transaction** (and some per org, per 24 hours) so that one tenant's runaway code can't hurt everyone else.

Key points:
- Most limits are **per transaction**. A transaction is everything that runs from the entry point (a UI save, an API call, a batch `execute`, a Queueable `execute`, etc.) until commit or rollback.
- Going over a limit throws `System.LimitException`, which **cannot be caught**. The whole transaction rolls back (except things that were already committed, such as publish-immediately platform events).
- Limits push you toward bulk-safe design: collections, maps, one query per object per transaction, DML outside loops.

**Interview tip:** Don't stop at "they prevent monopolizing resources." Add that they shape architecture: bulkification, async offloading, selective queries, caching.

---

### Q2. [Intermediate] Give the main per-transaction Apex limits, synchronous vs asynchronous.

| Limit | Synchronous | Asynchronous (Batch execute, Queueable, @future, Scheduled) |
|---|---|---|
| SOQL queries issued | **100** | **200** |
| Records retrieved by SOQL | **50,000** | 50,000 |
| Records retrieved by `Database.getQueryLocator` (outside the batch `start` method) | 10,000 | 10,000 |
| SOSL queries | **20** | 20 |
| Records retrieved by a single SOSL query | 2,000 | 2,000 |
| DML statements issued (incl. `Approval.process`, `Database.emptyRecycleBin`) | **150** | 150 |
| Records processed by DML | **10,000** | 10,000 |
| Stack depth for recursive trigger invocations (insert/update/delete) | 16 | 16 |
| Callouts (HTTP or Web service) | **100** | 100 |
| Max cumulative timeout for all callouts in a transaction | **120 seconds** | 120 seconds |
| Default / max timeout per callout | 10 s default, 120 s max | same |
| Max HTTP request/response size | 6 MB | 12 MB |
| Methods with `@future` | **50** | 0 in batch and future contexts; 50 in Queueable |
| `System.enqueueJob` calls | **50** | **1** (one child job from an async context) |
| `Messaging.sendEmail` invocations | **10** | 10 |
| Heap size | **6 MB** | **12 MB** |
| Max CPU time on Salesforce servers | **10,000 ms** | **60,000 ms** |
| Max execution time per Apex transaction | 10 minutes | 10 minutes |
| Push notification method calls | 10 | 10 |
| Push notifications per push method call | 2,000 | 2,000 |
| `EventBus.publish` calls for **publish-immediately** platform events | 150 | 150 |
| Describes (`getDescribe`, `Schema.getGlobalDescribe`) | **No longer limited** (describe limits were removed) | same |

Points that need more explanation:
- **Publish-after-commit** platform events: each `EventBus.publish` call **counts as a DML statement** against the 150 DML limit. Publish-immediately events have their own counter (`Limits.getPublishImmediateDML()`).
- **Describe calls** used to be capped at 100. That cap is gone, but describes still use **CPU and heap**. `Schema.getGlobalDescribe()` is expensive, so cache it.
- **Batch `start`** with a `QueryLocator` can return up to **50 million** records. That is a batch-specific limit, not the 10,000 shown above.

**Interview tip:** Interviewers usually check four numbers: **100/200 SOQL, 150 DML, 10,000 DML rows, 50,000 query rows, 10s/60s CPU, 6/12 MB heap**. Know these cold.

**Tie to your experience:** "Our Data Cloud sync batch processed 500K+ records. Each `execute` gets a fresh set of async limits (200 SOQL, 60s CPU, 12 MB heap), so I sized the scope so the slowest chunk used well under 50% of CPU."

---

### Q3. [Intermediate] What exactly shares a single set of limits? Do flows, triggers and validation rules share limits with my Apex?

Everything in **one transaction** shares one set of limits:
- Before-save flows, before triggers, validation rules, after triggers, after-save flows, workflow field updates (which re-fire triggers), process builders (legacy), roll-up summary recalculation, and any Apex these call.
- Record-triggered flows' **Get Records** elements count as SOQL, and **Create/Update/Delete Records** count as DML, against the same 100/150 limits.
- Triggers on *other* objects fired by your DML (e.g. you update Contacts and a Contact trigger updates Accounts) run in the same transaction.

What gets **new** limits:
- Each batch `execute` invocation, each Queueable `execute`, each `@future` method, each Scheduled `execute`, each platform event trigger batch.
- With the Bulk API / Data Loader, each chunk of records the platform hands to triggers runs in its own transaction. For example, a Bulk API batch of 10,000 records is processed in 200-record trigger chunks, and those chunks are wrapped in transactions according to the API's behavior.

**Follow-up:** *"Does a trigger running 200 records at a time mean 200 records per transaction?"* No. A single DML on 1,000 records fires the trigger **5 times (200 each) in the same transaction**, so all 5 invocations share the 100-SOQL budget. This is why a "SOQL in trigger without loop" can still blow up when someone does a 1,000-row DML from Apex.

---

### Q4. [Intermediate] Which execution contexts get asynchronous limits?

- **Batch Apex**: each `start`, `execute`, and `finish` runs in its own transaction with async limits.
- **Queueable Apex**: async limits.
- **@future** methods: async limits.
- **Schedulable** `execute`: runs asynchronously. In practice it usually just launches a batch or queueable that does the heavy work.

Synchronous contexts include UI saves, Visualforce controllers, `@AuraEnabled` methods, Apex REST/SOAP services, synchronous API calls, and Anonymous Apex.

**Interview tip:** A common design answer is "the callout or heavy calculation is moved to a Queueable to get 60s CPU, 12 MB heap and 200 SOQL, and to keep the UI responsive."

---

### Q5. [Intermediate] What are the important static / org-wide (non-transaction) Apex limits?

| Limit | Value |
|---|---|
| Async Apex method executions per 24 hours (batch, queueable, future, scheduled) | **250,000** or **200 × number of user licenses**, whichever is greater |
| Batch jobs **queued or active** concurrently | **5** |
| Batch jobs in the **Apex flex queue** (Holding status) | **100** |
| Scheduled Apex jobs at one time | **100** |
| Batch `start` with `QueryLocator`: max records | **50 million** |
| Batch `execute` scope (with QueryLocator) | default 200, max **2,000** (larger values get chunked to 2,000) |
| Max size of a single Apex class or trigger | **1,000,000 characters** |
| Total Apex code in org (excluding comments, test classes and `@IsTest` code) | **6 MB** (characters) |
| Max size of a method (compiled) | **65,535 bytecode instructions** |
| Max SOQL statement length | 100,000 characters (default) |
| Concurrent long-running synchronous requests (> 5 s) per org | **10**. Beyond that you get `ConcurrentPerOrgLongTxn Limit exceeded`. |
| Query cursors open concurrently per user | 50 |
| Query cursors open concurrently per user in Batch `start` | 15 |
| Trigger chunk size | 200 records per trigger invocation (platform event triggers can be larger: up to 2,000 by default) |

Notes:
- The **long-running request** limit measures wall-clock time, and Salesforce has refined how callout wait time is counted. Expect the details to vary by release.
- Daily async limits are visible in **Setup → Company Information** (some), the REST `/limits` resource (`DailyAsyncApexExecutions`), and `OrgLimits.getMap()`.

**Tie to your experience:** "Because our nightly Data Cloud sync used several batch chains, I checked the flex queue and the 5-concurrent rule so we didn't collide with other teams' jobs."

---

### Q6. [Advanced] How do governor limits work for certified managed packages?

Certified managed packages (those that passed AppExchange security review) get **their own namespace-specific set** of most per-transaction limits. A package's SOQL doesn't consume your 100, for example.

There is also a **cumulative cross-namespace limit**, roughly **11×** the per-namespace limit (e.g. **1,100 SOQL queries**, **1,650 DML statements** across all namespaces in one transaction).

Some limits are **not** split by namespace and are shared across the whole transaction, notably **CPU time and heap size**. A heavy managed package can therefore make your trigger hit CPU limits.

**Interview tip:** When you're debugging a CPU timeout, open the debug log's `LIMIT_USAGE_FOR_NS` sections. They list usage per namespace (`(default)` is your code).

---

### Q7. [Intermediate] Describe-call limits were removed. Does that mean describes are free?

No. They're no longer counted, but they still cost:
- **CPU:** `Schema.getGlobalDescribe()` builds a map of every sObject token. Calling it in a loop, or on every trigger invocation, wastes CPU.
- **Heap:** large describe maps live on the heap.

Better patterns:

```apex
// Prefer direct tokens; compiled, cheap
Schema.DescribeSObjectResult acctDescribe = Account.SObjectType.getDescribe();
Schema.DescribeFieldResult nameField = Account.Name.getDescribe();

// If you must go dynamic, cache once per transaction
public class SchemaCache {
    private static Map<String, Schema.SObjectType> globalDescribe;
    public static Schema.SObjectType getType(String apiName) {
        if (globalDescribe == null) {
            globalDescribe = Schema.getGlobalDescribe();
        }
        return globalDescribe.get(apiName);
    }
}

// Or describe only what you need
Schema.DescribeSObjectResult[] results =
    Schema.describeSObjects(new List<String>{ 'Account', 'Contact' });
```

You can also use `Schema.DescribeSObjectResult` with `SObjectDescribeOptions.DEFERRED` (lazy child-relationship/field loading) to cut describe cost. Check the docs for current options.

---

### Q8. [Advanced] What are the query-cursor and QueryLocator limits, and what are Apex Cursors?

- **`Database.getQueryLocator` outside batch `start`** (e.g. in a `StandardSetController`): max **10,000** rows.
- In **batch `start`**: up to **50 million** rows.
- **Query cursors** (server-side cursors for SOQL for loops, QueryLocators): max **50 open per user**, and **15** for batch `start`. Opening more causes the oldest cursor to be deleted.
- **Apex Cursors (`Database.Cursor`)**: a newer feature (introduced as beta and later made GA; check your org's release) that lets you open a cursor on a large SOQL result and **fetch chunks by position** (`cursor.fetch(position, count)`) across multiple Queueable executions. It's an alternative to batch Apex for very large data sets with more flexible chaining. It has its own limits on rows per cursor, fetch calls per transaction, and daily cursor rows. Look up the current numbers.

```apex
// Apex Cursors: confirm availability/GA in your org's API version
public class AccountCursorJob implements Queueable {
    private Database.Cursor locator;
    private Integer position;

    public AccountCursorJob() {
        locator = Database.getCursor('SELECT Id FROM Account WHERE Needs_Sync__c = true');
        position = 0;
    }

    public void execute(QueueableContext ctx) {
        List<Account> scope = locator.fetch(position, 200);
        position += scope.size();
        // ...process scope...
        if (position < locator.getNumRecords()) {
            System.enqueueJob(this);
        }
    }
}
```

**Interview tip:** Only bring up Apex Cursors if you're confident. Frame them as "a newer alternative to batch when I need queueable-style chaining over a huge result set."

---

### Q9. [Intermediate] What limits apply when publishing platform events from Apex?

- **Publish After Commit** events (the default for most use cases): each `EventBus.publish()` call **counts as one DML statement** toward the 150 limit, whether you publish one event or a list. Always publish a list in one call.
- **Publish Immediately** events: limited to **150 `EventBus.publish` calls** per transaction, tracked separately (`Limits.getPublishImmediateDML()` / `getLimitPublishImmediateDML()`). These events are sent **even if the transaction later rolls back**, which makes them the standard pattern for **error logging** that must survive a rollback.
- Org-level allocations also apply: hourly publishing limits and daily/monthly **event delivery** allocations for CometD/Pub/Sub API subscribers. These depend on edition and add-on licenses.

```apex
List<Integration_Log__e> logs = new List<Integration_Log__e>();
for (...) { logs.add(new Integration_Log__e(Message__c = '...')); }
List<Database.SaveResult> srs = EventBus.publish(logs); // ONE DML-equivalent call
```

**Tie to your experience:** "For Zoho sync failures we published a log event so that the failure record persisted even when the main transaction rolled back."

---

### Q10. [Basic] What are the email-related limits in Apex?

- **`Messaging.sendEmail` invocations per transaction: 10.** Each call can send a **list** of messages, so build a `List<Messaging.SingleEmailMessage>` and call `sendEmail` once.
- **Daily single-email limit to external addresses:** **5,000 per org per day** (based on GMT day) for emails sent via Apex/API. Emails to internal users with `setTargetObjectId(userId)` don't count against this limit.
- Mass email has separate daily limits.
- `Messaging.reserveSingleEmailCapacity(n)` checks capacity up front and throws if you would exceed it.

```apex
List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();
for (Contact c : contacts) {
    Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
    m.setTargetObjectId(c.Id);
    m.setTemplateId(templateId);
    m.setSaveAsActivity(false);
    mails.add(m);
}
Messaging.sendEmail(mails, false); // one invocation, allOrNothing=false
```

**Follow-up:** *"Is the email sent if the transaction rolls back?"* No. Emails queued by `sendEmail` go out only on successful commit.

---

### Q11. [Intermediate] Explain the callout limits.

- **100 callouts per transaction** (HTTP + SOAP/WSDL2Apex + external services).
- **Per-callout timeout:** default **10 s**, configurable from 1 ms to **120 s** via `req.setTimeout(ms)`.
- **Cumulative timeout for all callouts in one transaction: 120 s.**
- **Request/response size:** 6 MB sync, 12 MB async. This is effectively bounded by the heap, since the whole body is held in memory.
- **No callouts after DML** in the same transaction unless the DML is committed first. Otherwise you get "You have uncommitted work pending" (see Q26).
- Callouts aren't allowed from triggers synchronously. Use `@future(callout=true)` or a Queueable with `Database.AllowsCallouts`.
- Time spent waiting on a callout response **doesn't count toward CPU time**, but it **does** count toward the long-running request limit in synchronous contexts.

```apex
HttpRequest req = new HttpRequest();
req.setEndpoint('callout:Zoho_CRM/crm/v2/Leads');
req.setMethod('GET');
req.setTimeout(60000); // 60 s
HttpResponse res = new Http().send(req);
```

**Tie to your experience:** "In our Zoho integration we paginated the API (e.g. 200 records per page) inside a chained Queueable. Each execution stayed well under 100 callouts and the 12 MB heap."

---

### Q12. [Intermediate] What are the async-specific limits: future, queueable, batch, scheduled?

| Area | Limit |
|---|---|
| `@future` calls per transaction | 50 (sync); **0** from inside batch or `@future`; 50 from Queueable |
| `System.enqueueJob` per transaction | 50 (sync); **1** from inside an async job (Queueable/batch/future) |
| Queueable chaining depth | **No limit** in production orgs; **Developer Edition and Trial orgs cap the stack depth at 5** (including the parent). You can control depth with `AsyncOptions.MaximumQueueableStackDepth` (newer API versions). |
| Queueable delay | `System.enqueueJob(job, delayInMinutes)` supports 0–10 minutes (newer releases) |
| Batch jobs queued/active | 5 concurrent |
| Flex queue | up to 100 Holding jobs |
| Scheduled jobs | 100 |
| Daily async executions | 250,000 or 200 × user licenses (greater of the two) |
| Batch scope | default 200, max 2,000 (QueryLocator); Iterable start has no fixed upper scope, but you're constrained by heap/CPU |

Each batch `execute` counts as **one async execution** toward the daily limit. A batch over 500K records with scope 200 = 2,500 executions (+ start + finish).

**Follow-up:** *"How do you call a future from a batch?"* You can't. Enqueue a **Queueable** from `execute` or `finish` instead (1 per execution), or publish a platform event.

---

### Q13. [Advanced] What code-size limits exist, and what is "Method too large"?

- **Class/trigger body:** max **1,000,000 characters**.
- **Total org Apex:** **6 MB** of code, excluding comments, test classes, and `@IsTest` classes. Code in managed packages from AppExchange (certified) doesn't count.
- **Method size:** compiled methods must stay under **65,535 bytecode instructions**. Huge generated methods, such as giant `if/else` mapping blocks or massive test data builders, can fail with **"Method too large"** at compile time.

Fixes: split methods; move mapping tables into **Custom Metadata**; use maps instead of long `if/else` chains.

**Interview tip:** If asked "how did you stay under the 6 MB limit," mention deleting dead code, moving config into metadata, and using unlocked/managed packages.

---

### Q14. [Intermediate] What is the difference between "Maximum trigger depth exceeded" and "Maximum stack depth reached"?

- **Trigger depth (16):** when a trigger's DML fires triggers that do DML that fires triggers... more than **16 levels** of recursive trigger invocations results in `Maximum trigger depth exceeded`. A typical cause: an after-update trigger updates the same records with no recursion guard.
- **Apex stack depth (~1,000 frames):** deep **method recursion** (e.g. a recursive function walking a hierarchy without a base case) throws `System.LimitException: Maximum stack depth reached: 1001`.

Fixes:
- For triggers: recursion guards (a static `Set<Id>` of processed IDs, *not* a single static boolean, which breaks bulk chunks > 200), a trigger framework, or moving field updates into **before** triggers (no DML needed).
- For method recursion: convert to **iterative** processing with a queue/stack, or process level-by-level with one SOQL per level.

```apex
public class AccountTriggerHandler {
    private static Set<Id> processed = new Set<Id>();

    public static void afterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        List<Account> toProcess = new List<Account>();
        for (Account a : newList) {
            if (!processed.contains(a.Id) && a.Rating != oldMap.get(a.Id).Rating) {
                processed.add(a.Id);
                toProcess.add(a);
            }
        }
        if (!toProcess.isEmpty()) { /* ... */ }
    }
}
```

**Follow-up:** *"Why is a static Boolean recursion flag bad?"* With 1,000 records the trigger runs in 5 chunks of 200 in the same transaction. A boolean set in chunk 1 causes chunks 2–5 to be **skipped silently**.

---

## 2. Common Limit Errors: Cause & Fix

### Q15. [Basic] "System.LimitException: Too many SOQL queries: 101": causes and fixes?

**Causes:**
1. SOQL inside a `for` loop (the classic case).
2. SOQL inside a method that's called in a loop (hidden; the most common case in real code reviews).
3. Trigger recursion: the same trigger re-runs and re-queries.
4. Many automations on the same object (flows with Get Records + triggers + managed packages) adding up.
5. Bulk loads: one DML of 1,000 rows fires the trigger 5 times in one transaction.

**Fixes:**
- Collect IDs → one query with `IN :ids` → put results in a `Map`.
- Relationship queries (parent-to-child subquery, child-to-parent dot notation) to merge queries.
- Cache reference data in static variables, Custom Metadata, or Platform Cache.
- Recursion guards and one trigger per object with a handler.
- Move non-urgent work to async (200-query budget).

```apex
// BAD
for (Contact c : Trigger.new) {
    Account a = [SELECT Id, Industry FROM Account WHERE Id = :c.AccountId];
}

// GOOD
Set<Id> accIds = new Set<Id>();
for (Contact c : Trigger.new) { if (c.AccountId != null) accIds.add(c.AccountId); }
Map<Id, Account> accounts = new Map<Id, Account>(
    [SELECT Id, Industry FROM Account WHERE Id IN :accIds]
);
for (Contact c : Trigger.new) {
    Account a = accounts.get(c.AccountId);
}
```

**Interview tip:** Mention how you **find** the culprit: debug log → `SOQL_EXECUTE_BEGIN` lines with the line number. Look for the same query repeated, or use the **Execution Overview / Executed Units** in the Developer Console.

---

### Q16. [Intermediate] "Apex CPU time limit exceeded": what counts as CPU time and how do you fix it?

**Counts toward CPU:** Apex code execution, **declarative automation in the same transaction** (workflow, process builder, flows), formula evaluation done by Apex, managed package code (CPU isn't split by namespace), JSON (de)serialization, regex, string manipulation, sorting, describe calls.

**Doesn't count:** time waiting for the **database** (SOQL/DML execution time on the DB server), time **waiting for callouts**, and some platform internals.

**Typical causes:**
- Nested loops over large collections (O(n²)).
- Inefficient string concatenation in loops.
- Recursion re-running the same logic.
- Too many automations on the object (flows + triggers + packages).
- Large JSON parsing with `JSON.deserializeUntyped` and walking huge maps.
- Batch scope too big for the logic per record.

**Fixes:**
- Replace nested loops with maps (Q44).
- Reduce batch scope (e.g. 200 → 50).
- Move logic to async (60s).
- Consolidate automation: one trigger, fewer flows, before-save flows for simple field updates (those are much cheaper than after-save updates).
- Short-circuit: check `oldMap` for whether relevant fields changed before doing work.
- Profile with `Limits.getCpuTime()` checkpoints.

```apex
Integer start = Limits.getCpuTime();
doExpensiveThing();
System.debug(LoggingLevel.ERROR, 'doExpensiveThing CPU ms: ' + (Limits.getCpuTime() - start));
```

**Follow-up:** *"Is the CPU limit hard at exactly 10,000 ms?"* Salesforce documents 10,000 ms sync / 60,000 ms async. The runtime may allow a small, unguaranteed grace before throwing, so never design around it.

---

### Q17. [Intermediate] "Apex heap size too large": causes and fixes?

**Heap** is the memory your transaction uses for objects: collections, query results, strings, blobs, deserialized JSON.

**Causes:**
- Querying too many rows/fields into a list (`SELECT *`-style queries with long text areas).
- Holding large callout responses (`res.getBody()` as a String **plus** the deserialized object graph means the data is in memory twice or more).
- Building large strings (CSV generation) or Blobs (attachments, files).
- Static variables accumulating data across chunks in a trigger.
- Keeping state in `Database.Stateful` batches (state is serialized between executes; large state = heap problems).

**Fixes:**
- **SOQL for loop** (processes in chunks of 200; Q45).
- Query only needed fields; avoid long text/rich text unless required.
- Release references: `bigList = null;` or `.clear()` after use, so objects become eligible for GC.
- Use async (12 MB).
- For callouts: paginate the API, request smaller pages, and use `JSONParser` streaming to pull only needed tokens rather than `deserializeUntyped` on the whole payload.
- Stateful batch: keep only counters/IDs, not records.
- Files: use `ContentVersion` and process them in separate transactions.

```apex
// Streaming parse to avoid building the entire object graph
JSONParser p = JSON.createParser(res.getBody());
while (p.nextToken() != null) {
    if (p.getCurrentToken() == JSONToken.FIELD_NAME && p.getText() == 'id') {
        p.nextToken();
        ids.add(p.getText());
    }
}
```

**Interview tip:** Heap is checked periodically, not on every allocation, so a short spike can sometimes pass while a sustained one fails. Don't rely on that. Measure with `Limits.getHeapSize()`.

---

### Q18. [Basic] "Too many DML rows: 10001": cause and fix?

**Cause:** a single transaction inserts/updates/deletes more than **10,000 records** in total, across all DML statements, including records touched by `Database.emptyRecycleBin` and `Approval.process`. Cascading deletes count too, and so do records updated by your own code in triggers on other objects.

**Fixes:**
- Move bulk processing into **Batch Apex** (each `execute` gets 10,000 rows).
- Chain Queueables, each processing ≤ ~9,000 rows.
- For user-initiated actions over large data (e.g. "Recalculate all enrollments"), kick off a batch and notify on completion.
- Check whether the update is even needed: compare old vs new values and skip unchanged records.

```apex
if (recordsToUpdate.size() + Limits.getDmlRows() > Limits.getLimitDmlRows()) {
    Database.executeBatch(new RecalcBatch(recordIds), 200);
} else {
    update recordsToUpdate;
}
```

---

### Q19. [Basic] "Too many DML statements: 151": cause and fix?

**Cause:** more than 150 DML operations (`insert`, `update`, `upsert`, `delete`, `undelete`, `merge`, `Database.*` methods, `EventBus.publish` for after-commit events, `Approval.process`, `Database.emptyRecycleBin`). Almost always it's **DML in a loop**.

**Fix:** collect records into lists (or `Map<Id, SObject>` to deduplicate) and do one DML per object type. To insert different SObject types together you can use a `List<SObject>` (up to 10 types per call, sorted/chunked by type).

```apex
// Unit of work–style accumulation
Map<Id, Account> accountsToUpdate = new Map<Id, Account>();
List<Task> tasksToInsert = new List<Task>();
for (Opportunity o : opps) {
    accountsToUpdate.put(o.AccountId, new Account(Id = o.AccountId, Last_Won__c = Date.today()));
    tasksToInsert.add(new Task(WhatId = o.Id, Subject = 'Follow up'));
}
update accountsToUpdate.values();
insert tasksToInsert;
```

**Follow-up:** *"Why use a Map for updates?"* It prevents "Duplicate id in list" errors when several child records map to the same parent.

---

### Q20. [Intermediate] What is MIXED_DML_OPERATION and how do you fix it?

**Cause:** in one transaction you do DML on a **setup object** and on a **non-setup object**. Setup objects include `User` (role/profile/active changes, inserts), `UserRole`, `Group`, `GroupMember`, `QueueSObject`, `PermissionSetAssignment`, `PermissionSet`, `ObjectPermissions`, territory objects, and others. Salesforce keeps them separate because changes to them can trigger sharing recalculation.

Error text: `MIXED_DML_OPERATION, DML operation on setup object is not permitted after you have updated a non-setup object (or vice versa)`.

**Fixes:**
- Do the setup DML in **async** (`@future` or Queueable), in a separate transaction.
- In **tests**, wrap one of the DMLs in `System.runAs(user) { ... }`. That starts a new "context" for mixed DML purposes.

```apex
public class UserProvisioning {
    public static void createStudentAndAssignPermSet(Contact c, Id permSetId) {
        insert c;                     // non-setup
        assignPermSetAsync(UserInfo.getUserId(), permSetId); // setup -> async
    }

    @future
    private static void assignPermSetAsync(Id userId, Id permSetId) {
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = permSetId);
    }
}
```

**Tie to your experience:** "In Education Cloud, when a new learner record was created we also had to add the community user to a public group. The group membership DML went into a Queueable to avoid mixed DML."

---

### Q21. [Advanced] What is UNABLE_TO_LOCK_ROW and what strategies reduce it?

**What happens:** when a record is updated, Salesforce takes a **row lock** on it (and often on the **parent** record, e.g. the Account when a Contact/Opportunity is inserted or updated, for roll-up and sharing reasons). Another transaction that needs the same lock waits up to about **10 seconds**, then fails with `UNABLE_TO_LOCK_ROW: unable to obtain exclusive access to this record`.

**Common causes:**
- Parallel batch jobs or Bulk API **parallel mode** updating children of the same parent.
- **Data skew** (Q22): thousands of children under one Account, or one owner.
- Roll-up summary fields and sharing recalcs on hot parents.
- Long transactions holding locks (slow callouts aren't allowed after DML, but slow CPU after DML still holds locks).

**Strategies:**
1. **Order records by parent ID** before processing, so each chunk touches as few parents as possible and parallel chunks don't fight over the same parents.
2. **Smaller batch scope**: shorter transactions hold locks for less time.
3. **Serial mode** for Bulk API / Data Loader on contentious data.
4. **`SELECT ... FOR UPDATE`** to take locks explicitly and in a consistent order when you need read-modify-write safety (Q23).
5. **Retry logic**: catch `DmlException`/`QueryException` with the lock message, then retry via Queueable with backoff. Don't retry forever.
6. **Reduce skew**: spread children across multiple parent records, and distribute record ownership.
7. **Shorten the transaction**: do heavy computation before DML, not after.
8. Use **`Database.update(records, false)`** (partial success) so one locked row doesn't fail the batch. Log and retry the failures.

```apex
// Sort scope by parent so a chunk locks fewer parent rows
List<Contact> scope = [SELECT Id, AccountId FROM Contact WHERE Needs_Update__c = true ORDER BY AccountId];
```

**Tie to your experience:** "Our Data Cloud sync batches updated child records under a few large institutions (Accounts). Ordering by AccountId and dropping scope from 200 to 100 eliminated most of the lock errors. A Queueable retry handled the rest."

---

### Q22. [Advanced] Explain the types of data skew and their performance impact.

1. **Account (parent) data skew:** a single parent record with a very large number of child records. Salesforce guidance uses **more than 10,000 children** as the threshold. Problems: record locking on the parent during child DML, and expensive sharing recalcs.
2. **Ownership skew:** a single user owning **more than ~10,000 records** of an object. Changing that user's role or the sharing rules then forces large sharing recalculations. Mitigation: assign such records to an owner **with no role** or at the top of the hierarchy, or spread ownership across several integration users.
3. **Lookup skew:** a large number of records looking up to the same record (e.g. every Case pointing to one "Default" product record). Updates on the children take locks on the lookup target, which causes lock contention in concurrent loads.

**Mitigations:** distribute children across multiple "bucket" parents, avoid catch-all records, use picklists instead of lookups for low-cardinality reference data, process in serial or ordered fashion during loads, and defer sharing calculations (Defer Sharing Calculations permission, enabled through Salesforce Support) during big data loads.

**Tie to your experience:** "In Education Cloud, a placeholder 'Unknown Institution' Account with thousands of learner contacts is a classic account-skew hotspot. We routed unknowns into several bucket accounts instead."

---

### Q23. [Advanced] How does `FOR UPDATE` work and what are its restrictions?

`SELECT ... FOR UPDATE` locks the returned records for the rest of the transaction. Other transactions trying to lock them wait (up to about 10 s), then fail.

Uses: preventing lost updates in read-modify-write sequences, such as incrementing a counter or allocating seats in a course.

```apex
Course_Offering__c offering = [
    SELECT Id, Seats_Taken__c, Capacity__c
    FROM Course_Offering__c
    WHERE Id = :offeringId
    FOR UPDATE
];
if (offering.Seats_Taken__c < offering.Capacity__c) {
    offering.Seats_Taken__c += 1;
    update offering;
}
```

Restrictions:
- You **can't use `ORDER BY`** in a query with `FOR UPDATE`.
- Locks are released at **commit/rollback** only.
- Not usable in some contexts. For example, Visualforce getter queries holding locks aren't useful because the lock is released at the end of the request.
- Overuse increases lock contention. Lock **in a consistent order** (e.g. by Id) across code paths to avoid deadlocks.

---

### Q24. [Intermediate] "Too many query rows: 50001": cause and fix? Do aggregate queries count?

**Cause:** total records **retrieved** by all SOQL queries in the transaction exceed 50,000. Subquery child rows count too.

**Aggregate queries:** the rows **counted** are all the records **included in the aggregation**, not just the rows returned. `SELECT COUNT() FROM Contact` on 80,000 contacts fails. `COUNT()` and `GROUP BY` don't save you.

**Fixes:**
- Narrow the query with selective filters.
- Batch Apex for large volumes.
- For "how many" questions in a UI, consider a **roll-up summary**, a **DLRS-style** stored count, or an async-maintained counter field instead of counting live.
- Use `LIMIT` when you only need existence: `SELECT Id FROM X WHERE ... LIMIT 1`.
- Read-only context: Visualforce pages with `readOnly="true"` and `@ReadOnly` web service/`@RemoteAction` methods raise the query row limit to **1,000,000** but forbid DML. This is niche but valid.

---

### Q25. [Intermediate] What does "Non-selective query against large object type (more than 200000 rows)" mean?

In **trigger context**, a query on an object with **more than 200,000 rows** that is **non-selective** throws `System.QueryException: Non-selective query against large object type`. The platform blocks full table scans inside triggers.

A query filter is selective when it uses an indexed field and the matching row count is under the threshold:
- **Standard index:** 30% of the first 1 million records + 15% of the remainder, capped at **1 million** rows.
- **Custom index:** 10% of the first 1 million + 5% of the remainder, capped at **333,333** rows.

Indexed by default: `Id`, `Name`, `OwnerId`, `CreatedDate`, `SystemModstamp`, `RecordTypeId`, lookup/master-detail fields, External ID and unique fields. You can request custom indexes from Salesforce Support. Filters that **defeat** indexes include `!=`, `NOT IN`, leading-wildcard `LIKE '%x'`, comparisons with `null` (generally; there are exceptions), and formula fields that aren't deterministic.

**Fix:** add selective filters (indexed fields), mark integration keys as External ID, and use the **Query Plan tool** (Developer Console) to check the **cost** (< 1 is selective).

**Tie to your experience:** "Our sync keys from Data Cloud were stored in an External ID field, so trigger lookups by external key stayed selective even on objects with millions of rows."

---

### Q26. [Intermediate] "You have uncommitted work pending. Please commit or rollback before calling out": why, and how do you fix it?

**Why:** Salesforce doesn't let you perform a callout after DML in the same transaction, because the callout could take a long time while holding DB locks/connections. The same error appears if you call out after `Database.setSavepoint()`.

**Fixes:**
1. **Reorder:** do all callouts first, then DML.
2. **Async:** do the DML now, then enqueue a Queueable (`implements Database.AllowsCallouts`) or `@future(callout=true)` that performs the callout in a new transaction.
3. **Platform event:** publish an event and let a subscriber (trigger → Queueable) do the callout.
4. **Batch:** each `execute` can do callouts then DML (in that order), with `Database.AllowsCallouts`.

```apex
public class ZohoPushJob implements Queueable, Database.AllowsCallouts {
    private Set<Id> leadIds;
    public ZohoPushJob(Set<Id> leadIds) { this.leadIds = leadIds; }

    public void execute(QueueableContext ctx) {
        List<Lead> leads = [SELECT Id, LastName, Company FROM Lead WHERE Id IN :leadIds];
        HttpResponse res = ZohoClient.pushLeads(leads); // callouts first
        // then DML: update sync status
        for (Lead l : leads) { l.Zoho_Sync_Status__c = res.getStatusCode() == 200 ? 'Synced' : 'Failed'; }
        update leads;
    }
}
```

**Tie to your experience:** "Our Zoho integration hit exactly this when a trigger saved records and then tried to push them. Moving the push into a Queueable with `Database.AllowsCallouts` fixed it and made retries easier."

---

### Q27. [Intermediate] Can you catch a `System.LimitException`? How do you defend against limit failures?

**No.** `LimitException` can't be caught. `try/catch (Exception e)` won't intercept it, and the transaction rolls back. Defenses:

1. **Proactive checks** with the `Limits` class before expensive operations (decide to go async or stop processing).
2. **Async handoff** when nearing limits (chain a Queueable with the remaining work).
3. **Transaction Finalizers** (`System.Finalizer`) on Queueables run **after** the job completes, even if it failed with an uncatchable exception. You can log or re-enqueue there.
4. **Batch Apex error events:** implement `Database.RaisesPlatformEvents` on the batch class. Unhandled exceptions (including limit exceptions) in `execute` publish a `BatchApexErrorEvent` you can subscribe to with a trigger for logging/retry.
5. **Publish-immediately platform events** for logging that survives the rollback.

```apex
public class SyncJob implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext ctx) {
        System.attachFinalizer(new SyncJobFinalizer());
        // ... work that might hit a limit ...
    }
}

public class SyncJobFinalizer implements Finalizer {
    public void execute(FinalizerContext ctx) {
        if (ctx.getResult() == ParentJobResult.UNHANDLED_EXCEPTION) {
            insert new Error_Log__c(
                Job_Id__c = ctx.getAsyncApexJobId(),
                Message__c = ctx.getException().getMessage()
            );
            // optionally re-enqueue with smaller chunk
        }
    }
}
```

```apex
public class DataCloudSyncBatch implements Database.Batchable<SObject>, Database.RaisesPlatformEvents {
    // unhandled exceptions in execute publish BatchApexErrorEvent
}

trigger BatchErrorTrigger on BatchApexErrorEvent (after insert) {
    // log ev.AsyncApexJobId, ev.JobScope (IDs in failed chunk), ev.Message, ev.StackTrace
}
```

**Interview tip:** Saying "LimitException is uncatchable, so we used Finalizers / BatchApexErrorEvent for observability" is a strong 3+ year answer.

---

### Q28. [Intermediate] "Too many future calls: 51" / "Too many queueable jobs added to the queue: 2": what do these mean?

- **Future:** more than 50 `@future` invocations in one transaction, or **any** future call from within a batch or another future method ("Future method cannot be called from a future or batch method").
- **Queueable:** in an async context you can enqueue only **1** child job. The error `Too many queueable jobs added to the queue: 2` appears when a Queueable/batch `execute` tries to enqueue 2.

**Fixes:**
- Don't call `@future` per record. Pass a `Set<Id>` to one future call.
- In triggers that might run from a batch, guard: `if (!System.isBatch() && !System.isFuture()) { ... }`, or better, always use a Queueable and check `Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()`.
- To fan out from async work, use **one** Queueable that processes a list and chains itself, or publish platform events.

```apex
if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
    System.enqueueJob(new ZohoPushJob(ids));
} else {
    // fallback: store IDs for a scheduled sweeper, or publish an event
    EventBus.publish(new Sync_Request__e(Record_Ids__c = String.join(new List<Id>(ids), ',')));
}
```

---

### Q29. [Intermediate] "Too many callouts: 101" and "Exceeded maximum time allotted for callout (120000 ms)": fixes?

- **101 callouts:** you're calling out per record. Use bulk/composite endpoints on the external system, batch records per request, or split across async jobs (batch `execute` with small scope, or chained Queueables).
- **Cumulative 120 s:** the sum of all callout durations exceeds 120 s. Reduce per-request time (smaller pages), parallelize across separate async jobs, or use **Continuation** (Visualforce/Aura/LWC) for long-running UI-initiated callouts. Continuations let you make long-running callouts without holding a server thread; each continuation request can wait up to 120 s.

**Tie to your experience:** "Zoho's APIs supported bulk upsert of up to N records per call, so we grouped records into a single callout per chunk instead of one per record."

---

### Q30. [Basic] What other limit-like errors should a developer recognize?

| Error | Meaning / Fix |
|---|---|
| `Maximum view state size limit (170KB) exceeded` | Visualforce view state too big. Use `transient`, fewer component trees, pagination. |
| `Regex too complicated` | The regex backtracked too much on large input. Simplify the pattern or split the input. |
| `String length exceeds maximum: 6000000` | String bigger than heap allows. Stream/chunk the work. |
| `Too many SOSL queries: 21` | SOSL in a loop. Consolidate searches. |
| `ConcurrentPerOrgLongTxn Limit exceeded` | Too many sync requests > 5 s running at once. Optimize the slow transaction or move it async. |
| `Apex CPU time limit exceeded` in **flows** | Flow + Apex share CPU. Consolidate automation, use before-save flows. |
| `Too many Email Invocations: 11` | `sendEmail` in a loop. Send one list. |
| `System.AsyncException: ... maximum number of batch Apex jobs` | Flex queue full (100). Throttle job submission. |
| `Attempt to de-reference a null object` after query | Not a limit, but often comes from assuming `[SELECT ... LIMIT 1]` returns a row. Use a list. |

---

## 3. Limits Class, Monitoring & Defensive Coding

### Q31. [Intermediate] Which `Limits` class methods do you use and how?

The `System.Limits` class returns **current usage** (`getX()`) and the **limit** for the current context (`getLimitX()`). The limit methods automatically reflect sync vs async.

| Usage | Limit |
|---|---|
| `Limits.getQueries()` | `Limits.getLimitQueries()` |
| `Limits.getQueryRows()` | `Limits.getLimitQueryRows()` |
| `Limits.getAggregateQueries()` | `Limits.getLimitAggregateQueries()` |
| `Limits.getSoslQueries()` | `Limits.getLimitSoslQueries()` |
| `Limits.getDmlStatements()` | `Limits.getLimitDmlStatements()` |
| `Limits.getDmlRows()` | `Limits.getLimitDmlRows()` |
| `Limits.getCpuTime()` | `Limits.getLimitCpuTime()` |
| `Limits.getHeapSize()` | `Limits.getLimitHeapSize()` |
| `Limits.getCallouts()` | `Limits.getLimitCallouts()` |
| `Limits.getFutureCalls()` | `Limits.getLimitFutureCalls()` |
| `Limits.getQueueableJobs()` | `Limits.getLimitQueueableJobs()` |
| `Limits.getEmailInvocations()` | `Limits.getLimitEmailInvocations()` |
| `Limits.getPublishImmediateDML()` | `Limits.getLimitPublishImmediateDML()` |

```apex
public class LimitGuard {
    public static Boolean nearLimit(Decimal threshold) { // e.g. 0.8
        return Limits.getQueries()     >= Limits.getLimitQueries()   * threshold
            || Limits.getDmlStatements()>= Limits.getLimitDmlStatements() * threshold
            || Limits.getCpuTime()     >= Limits.getLimitCpuTime()   * threshold
            || Limits.getHeapSize()    >= Limits.getLimitHeapSize()  * threshold;
    }

    public static String snapshot() {
        return String.format('SOQL {0}/{1}, DML {2}/{3}, CPU {4}/{5}ms, Heap {6}/{7}',
            new List<Object>{
                Limits.getQueries(), Limits.getLimitQueries(),
                Limits.getDmlStatements(), Limits.getLimitDmlStatements(),
                Limits.getCpuTime(), Limits.getLimitCpuTime(),
                Limits.getHeapSize(), Limits.getLimitHeapSize()
            });
    }
}
```

**Interview tip:** In tests, use `Test.startTest()` / `Test.stopTest()`. Code between them gets a **fresh set of limits**, and async work is executed synchronously at `stopTest()`. That lets you assert your trigger uses fewer than N queries for 200 records.

```apex
@IsTest
static void bulkInsertUsesFewQueries() {
    List<Contact> cons = TestDataFactory.contacts(200);
    Test.startTest();
    insert cons;
    Integer used = Limits.getQueries();
    Test.stopTest();
    Assert.isTrue(used < 10, 'Trigger should be bulkified, used ' + used);
}
```

---

### Q32. [Advanced] How would you design a self-throttling Queueable that stops before limits and chains the rest?

```apex
public class SelfChainingProcessor implements Queueable {
    private List<Id> remaining;
    private static final Decimal SAFETY = 0.7;

    public SelfChainingProcessor(List<Id> ids) { this.remaining = ids; }

    public void execute(QueueableContext ctx) {
        List<Id> processedNow = new List<Id>();
        Integer chunkSize = 200;

        while (!remaining.isEmpty() && !LimitGuard.nearLimit(SAFETY)) {
            List<Id> chunk = new List<Id>();
            while (!remaining.isEmpty() && chunk.size() < chunkSize) {
                chunk.add(remaining.remove(remaining.size() - 1)); // O(1) remove from end
            }
            processChunk(chunk); // 1 query + 1 DML per chunk
        }

        if (!remaining.isEmpty()) {
            System.enqueueJob(new SelfChainingProcessor(remaining));
        }
    }

    private void processChunk(List<Id> ids) { /* ... */ }
}
```

Design notes:
- Check limits **between chunks**, never mid-DML.
- Remove from the **end** of a list (removing from index 0 is O(n), which adds CPU cost).
- Keep the state passed to the next job small (IDs, not full records).
- Add a **Finalizer** for failure handling, and a max-depth/safety counter to avoid infinite chains.

---

### Q33. [Intermediate] How do you check org-level limits from Apex?

Use the **`OrgLimits`** class (or the REST `/services/data/vXX.X/limits` resource):

```apex
Map<String, System.OrgLimit> limitsMap = OrgLimits.getMap();
System.OrgLimit asyncLimit = limitsMap.get('DailyAsyncApexExecutions');
System.debug(asyncLimit.getName() + ': ' + asyncLimit.getValue() + ' / ' + asyncLimit.getLimit());
```

Common keys: `DailyAsyncApexExecutions`, `DailyApiRequests`, `DailyBulkApiBatches` (name may vary by version), `SingleEmail`, `DataStorageMB`, `FileStorageMB`, `HourlyPublishedPlatformEvents`, and so on. Print `getMap().keySet()` in your org to see the exact names.

**Tie to your experience:** "Before scheduling a new high-frequency sync for Data Cloud, I checked `DailyAsyncApexExecutions` to ensure 2,500 batch executes per run × N runs/day would fit."

---

### Q34. [Intermediate] How do you monitor and manage async jobs?

- **Setup → Apex Jobs**: status, batches processed, failures.
- **Setup → Apex Flex Queue**: reorder Holding batch jobs.
- **`AsyncApexJob`** SOQL: `Status`, `JobItemsProcessed`, `TotalJobItems`, `NumberOfErrors`, `ExtendedStatus`, `JobType`, `ApexClass.Name`.
- **`CronTrigger` / `CronJobDetail`**: scheduled jobs (`State`, `NextFireTime`).
- **`System.FlexQueue`** methods: `moveJobToFront`, `moveJobToEnd`, `moveBeforeJob`, `moveAfterJob`.
- **Abort:** `System.abortJob(jobId)`.

```apex
// Avoid duplicate scheduling / concurrent runs of the same batch
Integer running = [
    SELECT COUNT() FROM AsyncApexJob
    WHERE ApexClass.Name = 'DataCloudSyncBatch'
    AND Status IN ('Holding','Queued','Preparing','Processing')
];
if (running == 0) {
    Database.executeBatch(new DataCloudSyncBatch(), 200);
}
```

**Interview tip:** Mention the **single-instance guard** above. It prevents overlapping runs that cause row-lock errors and duplicate processing.

---

### Q35. [Advanced] How do you build error logging that survives a transaction rollback?

Inserting `Error_Log__c` inside a `catch` works for **caught** exceptions **if the transaction still commits**. If you rethrow, or the transaction later fails, the log is rolled back too.

Pattern: publish a **Publish Immediately** platform event (`Log_Event__e`) and use a subscriber trigger to insert `Log__c` records. Immediate events are published even if the transaction rolls back. (This is roughly how the open-source *Nebula Logger* works.)

```apex
public class Logger {
    public static void error(String source, Exception e, Id recordId) {
        EventBus.publish(new Log_Event__e(
            Source__c = source,
            Message__c = e.getMessage().left(10000),
            Stack__c = e.getStackTraceString().left(10000),
            Record_Id__c = recordId
        ));
    }
}

trigger LogEventTrigger on Log_Event__e (after insert) {
    List<Log__c> logs = new List<Log__c>();
    for (Log_Event__e ev : Trigger.new) {
        logs.add(new Log__c(Source__c = ev.Source__c, Message__c = ev.Message__c,
                            Stack__c = ev.Stack__c, Record_Id__c = ev.Record_Id__c));
    }
    insert logs;
}
```

Caveats: platform event allocations, the subscriber runs as the **Automated Process** user (configurable with `PlatformEventSubscriberConfig`), and this pattern can't capture `LimitException` from the same transaction. Pair it with Finalizers / `BatchApexErrorEvent`.

---
## 4. Caching

### Q36. [Intermediate] What is Platform Cache? Compare Org cache and Session cache.

Platform Cache is an in-memory cache layer for data you'd otherwise query or compute again and again. You allocate capacity into **partitions**, and each partition is split between Org and Session cache.

| | **Org Cache** (`Cache.Org`) | **Session Cache** (`Cache.Session`) |
|---|---|---|
| Scope | Shared by **all users** in the org | Tied to a **single user's session** |
| Lifetime | TTL: default **24 hours**, max **48 hours** | Lives as long as the session; max TTL **8 hours** |
| Available in | Any Apex context | Only where a user session exists (UI, VF, Lightning). **Not available in async Apex** (batch/future/queueable/scheduled have no session). |
| Use cases | Reference data, exchange rates, config, external API tokens (with care), expensive aggregate results | Per-user wizard state, per-user computed permissions, shopping-cart-like data |

Keys must be **alphanumeric** (max 50 characters). Values must be **serializable**. A single cached item can be up to about **100 KB**. Larger values throw `Cache.ItemSizeLimitExceededException`.

**Interview tip:** Always say "**cache is not a database**": items can be evicted at any time (LRU when capacity is full, maintenance, partition changes), so code must handle misses.

---

### Q37. [Intermediate] How are Platform Cache partitions and capacity set up?

- **Setup → Platform Cache** → create a partition (e.g. `local.Integration`) and allocate MB to org and session cache.
- One partition can be the **default partition**. Then `Cache.Org.put('key', v)` without a namespace.partition prefix uses it.
- Capacity comes with some editions: Enterprise and Unlimited/Performance editions include some free capacity. Developer Edition orgs can request trial capacity. Extra capacity is purchasable. Check your edition's current allocation in Setup rather than quoting numbers.
- **Managed packages** can include partitions in their namespace. Use `namespace.partitionName`.

```apex
Cache.OrgPartition orgPart = Cache.Org.getPartition('local.Integration');
orgPart.put('zohoRateTable', rates, 3600); // TTL seconds
Map<String, Decimal> cached = (Map<String, Decimal>) orgPart.get('zohoRateTable');
```

---

### Q38. [Intermediate] Show a correct cache-aside pattern with TTL and miss handling.

```apex
public with sharing class ProgramCatalogService {
    private static final String PARTITION = 'local.Catalog';
    private static final String KEY = 'activePrograms';
    private static final Integer TTL_SECS = 3600;

    public static List<Program__c> getActivePrograms() {
        Cache.OrgPartition part = Cache.Org.getPartition(PARTITION);
        List<Program__c> programs = (List<Program__c>) part.get(KEY);

        if (programs == null) { // cache miss (never cached, expired, or evicted)
            programs = [
                SELECT Id, Name, Code__c, Duration_Months__c
                FROM Program__c
                WHERE Active__c = true
                ORDER BY Name
            ];
            part.put(KEY, programs, TTL_SECS, Cache.Visibility.ALL, false);
        }
        return programs;
    }

    public static void invalidate() {
        Cache.Org.getPartition(PARTITION).remove(KEY);
    }
}
```

Points to call out:
- `put(key, value, ttlSecs, visibility, immutable)`. `Cache.Visibility.ALL` vs `NAMESPACE` controls whether code outside your namespace can read the entry. `immutable = true` prevents other namespaces from overwriting it.
- **Invalidate** on change: e.g. a trigger on `Program__c` calls `invalidate()`.
- **Security warning:** the org cache is shared by all users. If you cache a query result that ran **`with sharing`**, a user with less access could read records they can't see. Cache only non-sensitive reference data, or key the cache per user/role, or use Session cache.

---

### Q39. [Advanced] What is `Cache.CacheBuilder` and why use it?

`Cache.CacheBuilder` is an interface that encapsulates the **"load on miss"** logic. You implement `doLoad(String key)`, and Salesforce calls it automatically when the key is missing, then caches the result.

```apex
public class ExchangeRateCache implements Cache.CacheBuilder {
    public Object doLoad(String currencyCode) {
        // called only on cache miss
        Exchange_Rate__mdt r = Exchange_Rate__mdt.getInstance(currencyCode);
        return r == null ? null : r.Rate__c;
    }
}

// Usage: returns cached value or calls doLoad
Decimal rate = (Decimal) Cache.Org.get(ExchangeRateCache.class, 'EUR');
```

Benefits: less boilerplate, consistent miss handling, and the builder class name is part of the internal key, which avoids collisions. You can also call `Cache.Org.getPartition('local.X').get(ExchangeRateCache.class, 'EUR')`.

Caveats: `doLoad` must return a serializable, non-null value for it to be cached. If it returns `null` the result isn't cached, so the next call loads again. Keys still must be alphanumeric.

---

### Q40. [Intermediate] Why might a cached value be missing even though you just put it, and how do you test cache code?

Reasons for misses:
- **Eviction** (LRU) when the partition is full.
- **Expired TTL.**
- **Partition capacity is 0**, which is common in sandboxes or Developer Edition orgs. `put` then silently does nothing (or throws, depending on the API used).
- **Value too large** (> ~100 KB).
- Session cache used in an **async** context (there's no session).
- Platform maintenance or releases flushing the cache.

Testing: Platform Cache works in Apex tests, but allocated capacity in the org matters. Guard your code so tests (and orgs without capacity) still pass on a miss. Some teams wrap cache access in an interface so tests can inject a fake.

```apex
try {
    Cache.Org.put('local.Catalog.activePrograms', programs, 3600);
} catch (Cache.Org.OrgCacheException e) {
    // capacity/partition problems: log and continue; never fail business logic due to cache
}
```

---

### Q41. [Intermediate] How do Custom Metadata Types and Custom Settings help with performance/limits?

**Custom Metadata Types (CMDT):**
- `MyConfig__mdt.getAll()`, `getInstance(developerName)` and `getInstance(id)` are served from the application cache and **don't consume SOQL queries**.
- SOQL on CMDT is also generally **not counted** against the SOQL query limit. The exception is queries that include **long text area fields**, which do count. Prefer `getAll()`/`getInstance()` anyway.
- Deployable via metadata (change sets, packages, SFDX), so config travels with code.
- Good for: field mappings (e.g. Zoho → Salesforce field mapping), feature toggles, endpoint paths, thresholds like batch size.

**Custom Settings:**
- **Hierarchy** (`getInstance()` resolves user → profile → org defaults; `getOrgDefaults()`) and **List** (`getAll()`, `getInstance(name)`; the list type is legacy, and CMDT is preferred).
- Access via these methods **doesn't consume SOQL**; data is cached.
- Data (not metadata), so values aren't deployed with code. Hierarchy settings are handy for per-user/profile switches such as "Bypass Triggers".

```apex
// No SOQL consumed
Integration_Setting__mdt zoho = Integration_Setting__mdt.getInstance('Zoho');
Integer batchSize = Integer.valueOf(zoho.Batch_Size__c);

Trigger_Settings__c ts = Trigger_Settings__c.getInstance(); // hierarchy: current user
if (ts.Bypass_Account_Trigger__c) return;
```

**Tie to your experience:** "Our Zoho field mappings lived in CMDT. The integration read them with `getAll()` each run, with no SOQL and no hard-coding, and admins could change mappings without a deployment."

---

### Q42. [Intermediate] How do you use static variables as a per-transaction cache (memoization)?

Static variables live for the **duration of the transaction**. They're shared across trigger invocations and classes in that transaction, but not across transactions. That makes them good for "query once per transaction":

```apex
public class RecordTypeCache {
    private static Map<String, Id> byDevName;

    public static Id get(String sObjectName, String devName) {
        if (byDevName == null) {
            byDevName = new Map<String, Id>();
            for (RecordType rt : [SELECT Id, SObjectType, DeveloperName FROM RecordType WHERE IsActive = true]) {
                byDevName.put(rt.SObjectType + '.' + rt.DeveloperName, rt.Id);
            }
        }
        return byDevName.get(sObjectName + '.' + devName);
    }
}
```

Better still for record types: `Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Institution').getRecordTypeId()`, which uses no SOQL at all.

Caveats:
- In **batch Apex**, statics reset for every `execute` (each is a new transaction). Only `Database.Stateful` **instance** variables persist.
- Statics that grow (e.g. maps accumulating records across 5 trigger chunks) consume heap.
- In tests, statics persist across `Test.startTest()`. Reset them when needed.

---

## 5. Optimization Techniques

### Q43. [Basic] What does "bulkification" mean, concretely?

Code must behave correctly and stay within limits when **1 or 200 (or 10,000)** records are processed at once. Rules:
1. No SOQL/DML/callouts inside loops.
2. Operate on `Trigger.new` / `Trigger.newMap` as collections.
3. Gather keys into `Set`s, query once, store in `Map`s.
4. Accumulate DML in lists/maps and execute once per object.
5. Return results for **all** records (e.g. `addError` per record) instead of failing the whole batch with an exception.

```apex
public static void setPrimaryProgram(List<Contact> students) {
    Set<Id> accIds = new Set<Id>();
    for (Contact s : students) accIds.add(s.AccountId);

    Map<Id, Account> accs = new Map<Id, Account>(
        [SELECT Id, Default_Program__c FROM Account WHERE Id IN :accIds]
    );
    for (Contact s : students) {
        Account a = accs.get(s.AccountId);
        if (a != null && s.Primary_Program__c == null) {
            s.Primary_Program__c = a.Default_Program__c; // before trigger: no DML needed
        }
    }
}
```

---

### Q44. [Intermediate] How do you eliminate nested loops?

Nested loops over two lists of 10,000 items = 100 million iterations, which guarantees a CPU timeout. Index one side by a key in a `Map`:

```apex
// BAD: O(n*m)
for (Contact c : contacts) {
    for (Account a : accounts) {
        if (c.AccountId == a.Id) { c.Region__c = a.Region__c; }
    }
}

// GOOD: O(n + m)
Map<Id, Account> accById = new Map<Id, Account>(accounts);
for (Contact c : contacts) {
    Account a = accById.get(c.AccountId);
    if (a != null) c.Region__c = a.Region__c;
}

// Grouping children by parent: Map<Id, List<SObject>>
Map<Id, List<Contact>> contactsByAcc = new Map<Id, List<Contact>>();
for (Contact c : contacts) {
    if (!contactsByAcc.containsKey(c.AccountId)) {
        contactsByAcc.put(c.AccountId, new List<Contact>());
    }
    contactsByAcc.get(c.AccountId).add(c);
}
```

Also use a **parent-child subquery** (`SELECT Id, (SELECT Id FROM Contacts) FROM Account`) when you need the grouping anyway.

---

### Q45. [Intermediate] What is a SOQL for loop and when should you use it?

```apex
// List-batch form: retrieves 200 records per iteration, using query cursors (queryMore internally)
for (List<Enrollment__c> chunk : [SELECT Id, Status__c FROM Enrollment__c WHERE Term__c = :termId]) {
    for (Enrollment__c e : chunk) { /* ... */ }
    // DO NOT put DML here per chunk unless you're sure the number of chunks is small
}

// Single-record form: also retrieves in batches under the hood, but iterates one at a time
for (Enrollment__c e : [SELECT Id FROM Enrollment__c WHERE Term__c = :termId]) { }
```

- **Benefit:** lower **heap**, because the full result set isn't held in memory at once.
- **Doesn't help:** the **50,000 query rows** limit still applies. It's still **1 SOQL** query (no extra queries are consumed for each 200 batch).
- If you query a **subquery** in a SOQL for loop, access the child records with a nested for loop over the relationship. Accessing too many children directly can throw `QueryException: Aggregate query has too many rows for direct assignment`.

```apex
for (Account a : [SELECT Id, (SELECT Id FROM Contacts) FROM Account WHERE Id IN :ids]) {
    for (Contact c : a.Contacts) { } // safe iteration over child rows
}
```

---

### Q46. [Advanced] How do you make SOQL queries selective and fast?

1. **Filter on indexed fields:** Id, Name, OwnerId, CreatedDate, SystemModstamp, RecordTypeId, lookups, External IDs, unique fields, custom indexes (request via Support).
2. **Avoid negative filters** (`!=`, `NOT IN`, `NOT LIKE`), **leading wildcards** (`LIKE '%abc'`), and filtering on **non-deterministic formula fields**.
3. **Null checks:** filtering `= null` generally can't use standard indexes. Prefer a boolean/flag field that is indexed (e.g. `Needs_Sync__c = true` with a custom index), or a skinny table.
4. Use the **Query Plan tool** (Developer Console → Help → Preferences → Enable Query Plan). Look at **Cost** (< 1 means selective), **Cardinality**, and **Leading Operation Type** (`Index` vs `TableScan`).
5. **Skinny tables** (requested from Salesforce Support) for very large objects with frequently used field sets.
6. `LIMIT` and **ordering by an indexed field** for pagination. Don't use `OFFSET` beyond 2,000 (the OFFSET max is 2,000). Use **keyset pagination** (`WHERE Id > :lastId ORDER BY Id LIMIT 200`).
7. Select **only needed fields**. Long text/rich text fields make queries slower and heavier.

```apex
// Keyset pagination (good for large sync jobs)
List<Account> page = [
    SELECT Id, Name FROM Account
    WHERE Id > :lastSeenId AND LastModifiedDate >= :since
    ORDER BY Id
    LIMIT 200
];
```

**Tie to your experience:** "For Data Cloud multi-org sync we used `SystemModstamp >= :lastRun` (indexed) as the delta filter, not a formula field. That kept the batch's start query selective at hundreds of thousands of rows."

---

### Q47. [Intermediate] What is lazy loading and how does it save limits?

Lazy loading means don't query or compute until something actually needs it, then cache the result for the rest of the transaction.

```apex
public class StudentContext {
    private Id contactId;
    private List<Course_Connection__c> enrollments; // not loaded yet

    public StudentContext(Id contactId) { this.contactId = contactId; }

    public List<Course_Connection__c> getEnrollments() {
        if (enrollments == null) {
            enrollments = [SELECT Id, Course_Offering__c FROM Course_Connection__c WHERE Contact__c = :contactId];
        }
        return enrollments;
    }
}
```

In LWC, lazy loading also means loading data only when a tab is opened, or using infinite scrolling instead of fetching everything up front.

---

### Q48. [Intermediate] Why is string concatenation in a loop expensive, and what's the alternative?

Strings are immutable. `s += x` in a loop creates a new String every iteration and copies everything so far, which is O(n²) in CPU and heap. Build a `List<String>` and `String.join` once:

```apex
// BAD
String csv = '';
for (Account a : accounts) { csv += a.Id + ',' + a.Name + '\n'; }

// GOOD
List<String> lines = new List<String>{ 'Id,Name' };
for (Account a : accounts) {
    lines.add(a.Id + ',' + a.Name.escapeCsv());
}
String csv = String.join(lines, '\n');
```

Related tips: avoid `JSON.serializePretty` for large payloads (extra whitespace), and avoid repeated `String.format` / `debug` of large objects in hot loops. `System.debug` arguments are **evaluated even when the log level is off**, so they cost CPU.

---

### Q49. [Intermediate] What does the `transient` keyword do and where does it help?

In **Visualforce**, controller state is serialized into the **view state** (max **170 KB**) and sent back and forth on each postback. Instance variables marked `transient` aren't saved in view state, which cuts its size and serialization CPU.

```apex
public with sharing class ReportController {
    public transient List<AggregateResult> chartData { get; private set; } // recomputed each request
    public String selectedTerm { get; set; } // persisted in view state
}
```

`transient` also excludes fields from serialization in **`Database.Stateful` batch** instance state and in `Serializable` objects. Static variables are never part of view state anyway. It **doesn't** reduce per-transaction heap. The data is still in memory during the request.

LWC has no view state. The equivalent concern is the payload size returned from `@AuraEnabled` methods. Return only the fields the UI needs (DTOs).

---

### Q50. [Advanced] What are common hidden CPU consumers and how do you optimize them?

| Hidden cost | Optimization |
|---|---|
| `Schema.getGlobalDescribe()` per call | Cache in a static; use direct tokens |
| `Trigger.new` loop with repeated `oldMap.get()` and many field comparisons | Loop once and pre-filter "changed" records into a list |
| `System.debug` with large collections | Remove or guard; logs are expensive even at low levels |
| Flows on the same object (after-save) | Convert to before-save flows/triggers; consolidate |
| Managed package triggers | Check `LIMIT_USAGE_FOR_NS`; talk to the vendor; bypass custom settings if supported |
| `JSON.deserializeUntyped` on large payloads | Typed deserialization into Apex classes is usually faster; or a streaming `JSONParser` |
| `List.contains()` inside loops (O(n)) | Use `Set.contains()` (O(1)) |
| `List.remove(0)` in loops | Iterate by index or remove from the end |
| Sorting large lists with a `Comparable` that does heavy work | Precompute sort keys; use `Comparator` (newer API versions) with simple comparisons |
| Recursive trigger re-entry | Recursion guard keyed by Id + context |

---

### Q51. [Intermediate] How does a trigger framework help performance and limits?

- **One trigger per object** → deterministic order, one place for bulk queries.
- Handler methods per context (`beforeInsert`, `afterUpdate`, etc.).
- **Bypass mechanism** (CMDT or hierarchy custom setting) to disable automation for data loads or integration users. That's a major win for 500K-record migrations.
- **Recursion control** keyed by record Id + operation.
- **Shared query cache** across handlers (e.g. load related Accounts once for multiple handlers).

```apex
trigger ContactTrigger on Contact (before insert, before update, after insert, after update) {
    if (TriggerControl.isBypassed('Contact')) return;
    new ContactTriggerHandler().run();
}
```

```apex
public class TriggerControl {
    private static Set<String> runtimeBypass = new Set<String>();
    public static void bypass(String obj) { runtimeBypass.add(obj); }
    public static void clear(String obj) { runtimeBypass.remove(obj); }

    public static Boolean isBypassed(String obj) {
        if (runtimeBypass.contains(obj)) return true;
        Trigger_Bypass__mdt cfg = Trigger_Bypass__mdt.getInstance(obj); // no SOQL
        return cfg != null && cfg.Bypass__c;
    }
}
```

**Tie to your experience:** "During our sync batches we programmatically bypassed downstream automation that wasn't needed for synced data (`TriggerControl.bypass('Contact')`). That noticeably cut CPU per execute."

---

### Q52. [Intermediate] When do you choose @future vs Queueable vs Batch vs Platform Events for performance?

| Need | Choose |
|---|---|
| Simple fire-and-forget, primitive params, callout from a trigger | `@future(callout=true)` (legacy-ish; Queueable preferred) |
| Complex params (sObjects, objects), chaining, job ID, Finalizers | **Queueable** |
| Process 50K → 50M records with chunking, resumable | **Batch Apex** |
| Recurring time-based runs | **Schedulable** (launching batch/queueable) |
| Decoupled, event-driven processing, cross-system, retries | **Platform Events** (+ triggers with `EventBus.RetryableException`) |
| Large result set, flexible chunking without batch overhead | **Apex Cursors** + Queueable (newer feature; check availability) |

Performance considerations:
- Batch has overhead (start query, finish) and only **5 concurrent** jobs. Queueables are lighter.
- Platform event triggers process up to **2,000 events per batch** by default (configurable with `PlatformEventSubscriberConfig` batch size), and run as the Automated Process user unless configured otherwise.

---

### Q53. [Intermediate] How can relationship queries and aggregates reduce limit usage?

```apex
// One query instead of two: parent + children
List<Account> institutions = [
    SELECT Id, Name,
        (SELECT Id, Status__c FROM Program_Enrollments__r WHERE Status__c = 'Active')
    FROM Account
    WHERE Id IN :accIds
];

// Child-to-parent: no separate Account query needed
for (Contact c : [SELECT Id, Account.Name, Account.Owner.Email FROM Contact WHERE Id IN :ids]) { }

// Aggregate instead of loading rows into Apex (but remember: aggregated rows count against 50k)
for (AggregateResult ar : [
    SELECT Account__c acc, COUNT(Id) total
    FROM Program_Enrollment__c
    WHERE Account__c IN :accIds
    GROUP BY Account__c
]) {
    Id accId = (Id) ar.get('acc');
    Integer total = (Integer) ar.get('total');
}
```

Limits to know: up to **5 levels** of child-to-parent traversal. Parent-to-child subqueries: up to 20 subqueries per query. Newer API versions allow deeper parent-to-child nesting in some contexts (version-dependent; verify).

---

## 6. Debugging & Performance Tooling

### Q54. [Basic] Explain debug log levels, categories and trace flags.

**Trace flags** (Setup → Debug Logs) say **who/what** to log (a user, an Apex class or trigger, or the Automated Process user / platform integration), **for how long** (max **24 hours** per trace flag), and **which debug level** to use.

A **debug level** sets a log level per **category**:

| Category | What it covers |
|---|---|
| Apex Code | Apex execution, `System.debug` |
| Apex Profiling | Cumulative limits/profiling info |
| Callout | HTTP/web service callouts |
| Database | SOQL/DML |
| Validation | Validation rules |
| Workflow | Workflow, Process Builder, Flows |
| Visualforce | VF events, view state |
| System | System methods (e.g. `System.debug` from system calls) |
| NBA | Einstein Next Best Action |
| Wave | CRM Analytics |

**Levels** (least to most verbose): `NONE`, `ERROR`, `WARN`, `INFO`, `DEBUG`, `FINE`, `FINER`, `FINEST`.

`System.debug(LoggingLevel.ERROR, msg)` only appears if the Apex Code category is at ERROR or more verbose.

**Interview tip:** For performance analysis, set **Apex Profiling = FINEST** and **Apex Code = INFO/DEBUG** (not FINEST). FINEST Apex Code logs every statement, which inflates the log and the execution time.

---

### Q55. [Intermediate] What are the debug log size and retention limits?

- **Max size per log: 20 MB.** If a log exceeds that, it's **truncated**: older lines are removed (you see `*** Skipped ... bytes of detailed log`). The useful part may be gone, so lower the verbosity of unneeded categories.
- **Org storage:** up to **1,000 MB** of debug logs. When it fills, older logs are deleted.
- **Retention:** system debug logs are retained for **24 hours**; monitoring logs for **7 days**.
- If too many logs are generated (e.g. >1,000 MB in 15 minutes), trace flags can be disabled temporarily.
- Logs are captured only while a trace flag is active (or for the Developer Console user).

---

### Q56. [Intermediate] Which Developer Console features help with performance?

- **Logs tab → Log Inspector:** *Execution Overview* panel with **Timeline**, **Executed Units** (methods, queries, DML, workflow, with duration and count), **Limits**, and **Stack Tree**.
- **Query Editor + Query Plan** (enable in preferences): checks selectivity before deploying.
- **Checkpoints:** set on a line in Apex; on execution, a **heap dump** is captured. You can inspect objects and symbols (variable values) and see heap usage by type. Only a limited number of checkpoints can be active at a time (a small number, documented as 5).
- **Anonymous Apex** with `Limits` snapshots for micro-benchmarking.

---

### Q57. [Intermediate] What is the Apex Replay Debugger?

A free VS Code feature (Salesforce Extension Pack) that **replays a debug log** like a live debugging session:
1. Set breakpoints/checkpoints in VS Code.
2. Turn on replay debugger logging (`SFDX: Turn On Apex Debug Log for Replay Debugger`).
3. Reproduce the issue (UI action, test run, anonymous Apex).
4. `SFDX: Get Apex Debug Logs`, open the log, `Launch Apex Replay Debugger with Current File`.
5. Step through, inspect variables, view call stack.

It's not truly live (that's the **Interactive Apex Debugger**, a paid add-on / limited availability for sandboxes). Variable values in heap dumps are only available at **checkpoints**. Logs must be at **FINEST** for Apex Code / Visualforce to give enough detail. Large logs can be slow.

**Tie to your experience:** "I used Replay Debugger to trace why a Data Cloud sync record mapped to the wrong Education Cloud Program. Stepping through the mapping logic showed a CMDT key mismatch."

---

### Q58. [Advanced] How does Event Monitoring help analyze Apex performance in production?

**Event Monitoring** (part of Salesforce Shield or the Event Monitoring add-on; a few event types are free with limited retention) provides **Event Log Files** and **Real-Time Event Monitoring**. Relevant event types:
- **ApexExecution:** each Apex execution with CPU time, run time, DB time, entry point, quiddity.
- **ApexTrigger:** trigger execution timing.
- **ApexCallout:** callout durations, URL, response size, success.
- **ApexUnexpectedException:** unhandled exceptions.
- **ApexSoap / ApexRestApi:** inbound API calls.
- **LightningPageView / LightningInteraction** for UI performance.

Access via the `EventLogFile` object (REST/SOQL), the Event Monitoring Analytics App, or partner tools. Log files are typically generated daily; hourly is available with Shield/add-on.

```apex
// Query available log files (requires permission "View Event Log Files")
List<EventLogFile> files = [
    SELECT Id, EventType, LogDate, LogFileLength
    FROM EventLogFile
    WHERE EventType = 'ApexExecution' AND LogDate = LAST_N_DAYS:2
];
```

**Interview tip:** Debug logs show a single transaction. Event Monitoring shows **trends** across all users in production, e.g. which `@AuraEnabled` method is slowest at peak hours.

---

### Q59. [Advanced] What are Scale Center and ApexGuru?

- **Scale Center:** a Salesforce performance-analysis tool that shows org-level performance metrics (e.g. CPU usage, row-lock errors, concurrent long-running Apex errors, slow transactions) and lets you run investigations. Availability depends on edition and licensing (e.g. Unlimited Edition and certain sandboxes/Full-copy environments). Check what your org has.
- **ApexGuru:** an AI-powered capability surfaced in Scale Center that analyzes runtime profiling data to flag Apex **antipatterns** (e.g. SOQL/DML in loops, expensive schema lookups, unused code, inefficient patterns) with recommended fixes. Availability and capabilities have evolved over recent releases, and it's not available in every org.

**Interview tip:** Don't overclaim. Say "I'm aware of Scale Center and ApexGuru for production performance insights; in my projects we primarily used debug logs, Limits instrumentation and the Query Plan tool." That's honest and still shows awareness.

---

### Q60. [Intermediate] Walk through how you'd profile a slow transaction end-to-end.

1. **Reproduce** with a trace flag on the user (Apex Code = DEBUG, Apex Profiling = FINEST, Database = INFO, Workflow = INFO).
2. **Read the bottom of the log**: `CUMULATIVE_LIMIT_USAGE` / `LIMIT_USAGE_FOR_NS`. Is it SOQL count, CPU, heap, or a namespace?
3. **Execution Overview → Executed Units:** sort by duration. Find the top methods/queries and repeated SOQL.
4. Check **Workflow/Flow** time. Flows often dominate.
5. **Query Plan** for slow queries; look at `SOQL_EXECUTE_END` rows and duration.
6. Add **`Limits.getCpuTime()` instrumentation** around suspects (temporarily).
7. Fix, then **verify with a bulk test** (200+ records) asserting query counts, and compare CPU before and after.
8. In production, watch **Event Monitoring ApexExecution** trends after the fix.

---

## 7. Scenario-Based Questions

### Q61. [Advanced] Scenario: your batch processing 500K records starts failing with "Apex CPU time limit exceeded" on some executes. What do you do?

**Diagnose:**
- Which chunks fail? With `Database.RaisesPlatformEvents`, `BatchApexErrorEvent.JobScope` gives the failing record IDs.
- Is it data-dependent (e.g. some parents with thousands of children making some chunks heavier)?
- Are triggers/flows firing on the records the batch updates? Those consume the **same** 60s CPU.

**Fix options (layered):**
1. **Reduce scope** (200 → 50) for heavy chunks. Make scope configurable via CMDT so you can tune without deploying.
2. **Bypass unneeded automation** for the batch's DML (trigger framework bypass, or flow entry criteria checking a "system process" flag).
3. **Optimize per-record logic:** maps instead of nested loops, cached describes, no JSON round-trips.
4. **Pre-compute** in the `start` query: fetch only the fields needed and filter out records that don't need work (delta processing via `SystemModstamp`).
5. **Split responsibilities:** one batch transforms, another (chained in `finish`) performs downstream updates.
6. **Retry failures** with a smaller scope: a failure handler re-runs failed IDs with scope 10.
7. Add **observability**: log `Limits.getCpuTime()` per execute to a custom object or event.

```apex
public class DataCloudSyncBatch implements Database.Batchable<SObject>, Database.Stateful, Database.RaisesPlatformEvents {
    private Integer processed = 0; // keep Stateful state tiny

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Datetime since = SyncState.getLastRun();
        return Database.getQueryLocator([
            SELECT Id, External_Key__c, Status__c, Account__c
            FROM Program_Enrollment__c
            WHERE SystemModstamp >= :since
            ORDER BY Account__c
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Program_Enrollment__c> scope) {
        TriggerControl.bypass('Program_Enrollment__c');
        try {
            SyncMapper.apply(scope);           // map-based, no nested loops
            Database.update(scope, false);     // partial success
            processed += scope.size();
        } finally {
            TriggerControl.clear('Program_Enrollment__c');
        }
    }

    public void finish(Database.BatchableContext bc) {
        SyncState.setLastRun(System.now());
    }
}

// Scope from config
Integer scopeSize = Integer.valueOf(Integration_Setting__mdt.getInstance('DataCloud').Batch_Size__c);
Database.executeBatch(new DataCloudSyncBatch(), scopeSize);
```

**Tie to your experience:** this is your strongest story. Give the numbers: records, original scope, new scope, CPU before/after, and how failures were retried.

---

### Q62. [Intermediate] Scenario: during a Data Loader import of 50,000 Contacts, the trigger fails with "Too many SOQL queries: 101". The trigger looks bulkified. Why?

Likely reasons:
1. **SOQL inside a helper** called per record (hidden in a utility method).
2. **Recursion:** the trigger updates Contacts → the trigger fires again → re-queries. Without a guard, each re-entry adds queries.
3. **Multiple automations:** a flow with Get Records + another trigger on Account (fired by the Contact trigger's Account update) + a managed package.
4. **Data Loader batch size:** with the Bulk API, Data Loader might send batches larger than 200, which the platform splits into 200-record trigger chunks within the same transaction. A trigger that uses 25 queries per 200 records fails at 5 chunks.

**Approach:** check the debug log for repeated `SOQL_EXECUTE_BEGIN` lines with the same line number, make the helper bulk (take collections), add static caches and recursion guards, consolidate flows, and for one-time migrations use a **bypass** for the integration user plus a reduced Data Loader batch size.

**Follow-up:** *"How do you prove it's fixed?"* A unit test inserting **200+** (ideally 1,000 via a single DML) records asserting `Limits.getQueries()` stays under a small constant.

---

### Q63. [Advanced] Scenario: your Zoho integration Queueable fails with "Apex heap size too large" when Zoho returns a big page. Fix?

- **Request smaller pages** from Zoho (per-page parameter) and chain the Queueable per page (pass the page token/number).
- **Parse streaming** with `JSONParser`, extracting only needed fields. Or deserialize into a **typed wrapper** with only the needed properties (unknown fields are ignored by `JSON.deserialize`, which makes for a smaller object graph than `deserializeUntyped`).
- **Release the body:** after parsing, set `res = null; body = null;` before building sObjects.
- **Don't store raw payloads** on records unless required. If you must, store them as `ContentVersion` in a separate job.
- Async already gives you 12 MB. If it's still too big, the response design must change (fields filter, pagination).

```apex
public class ZohoLeadPage {
    public List<ZohoLead> data;
    public Info info;
    public class ZohoLead { public String id; public String Last_Name; public String Email; }
    public class Info { public Boolean more_records; public Integer page; }
}

ZohoLeadPage pageResult = (ZohoLeadPage) JSON.deserialize(res.getBody(), ZohoLeadPage.class);
res = null; // help GC
if (pageResult.info != null && pageResult.info.more_records) {
    System.enqueueJob(new ZohoPullJob(pageResult.info.page + 1));
}
```

---

### Q64. [Advanced] Scenario: two scheduled sync jobs (Data Cloud inbound and Zoho outbound) run at the same time and you see UNABLE_TO_LOCK_ROW. How do you resolve it?

1. **Stagger schedules**, or **chain** them: one job's `finish` launches the next. That removes concurrency on the same records.
2. **Single-instance guard** (query `AsyncApexJob` before starting).
3. **Order by parent** in both jobs, and lower scope.
4. **Partial success + retry queue:** `Database.update(scope, false)`, capture `UNABLE_TO_LOCK_ROW` failures into a retry object/event, and reprocess in a later run.
5. **Reduce lock footprint:** avoid updating the parent Account unless a value actually changed. Roll-ups on hot parents can be replaced by async-calculated fields.
6. Consider **platform events** to serialize updates per record key.

**Interview tip:** Always mention both prevention (ordering, scheduling) and resilience (retry), not just one.

---

### Q65. [Advanced] Scenario: nightly you must process 5 million records and make a callout for each record's group to an external system. Design it within limits.

- **Batch Apex** with `Database.AllowsCallouts`. The `start` QueryLocator handles up to 50M rows.
- Scope chosen so **callouts per execute ≤ 100** and the cumulative callout time stays < 120 s. If the API supports bulk payloads, scope 200 with **one bulk callout per execute**.
- Executions: 5M / 200 = 25,000 async executions. Check the daily async limit (250K or licenses × 200) and other jobs.
- Callouts first, then DML (status/flags) in each execute.
- `Database.Stateful` only for counters. Failed IDs go into a log object, not stateful lists (heap).
- `Database.RaisesPlatformEvents` for error capture; `finish` emails a summary or launches a retry batch for failures.
- Consider **Bulk API from the external side** (pull model) or an ETL/middleware (MuleSoft) if volume and SLAs exceed what Apex can comfortably do. Apex isn't always the right tool.

---

### Q66. [Intermediate] Scenario: an LWC on the Student record page takes 6 seconds to load. Investigate and optimize.

- **Measure:** browser DevTools network tab (which `@AuraEnabled` call is slow), debug log for that user, Event Monitoring `LightningInteraction`/`ApexExecution`.
- **Apex side:** reduce queries (one call returning a composite DTO instead of 5 separate calls), selective queries, avoid `getGlobalDescribe`, `@AuraEnabled(cacheable=true)` for read-only data (client-side caching via Lightning Data Service cache), and Platform Cache for shared reference data.
- **Client side:** `@wire` with Lightning Data Service (`getRecord`) for simple fields (no Apex at all), lazy-load secondary tabs, paginate related lists, avoid re-render loops.
- **Payload:** return only needed fields. Large payloads hurt serialization time and the network.

---

### Q67. [Intermediate] Scenario: an integration user loads records via Bulk API and gets "Apex CPU time limit exceeded" in triggers, but manual edits work fine. Why?

Manual edits process 1 record. Bulk API sends chunks of up to 200 records per trigger invocation, so per-record logic that costs 50 ms × 200 = 10 s exceeds the synchronous CPU limit. Triggers fired by API loads run with **synchronous** limits.

Fixes: optimize per-record cost, bypass non-essential automation for the integration user (hierarchy custom setting keyed to the integration user's profile), reduce the client-side batch size, or move heavy post-processing to async (enqueue one Queueable with the IDs).

---

### Q68. [Advanced] Scenario: your org is close to the daily async Apex execution limit. How do you reduce consumption?

- **Increase batch scope** where CPU allows (200 → 500 or 1,000 → fewer executes). Each `execute` counts as one execution.
- **Consolidate** `@future` calls: one per transaction with a Set of IDs, not per record.
- **Avoid unnecessary chaining**: process more per Queueable, using limit-aware loops (Q32).
- **Delta processing**: only process changed records (`SystemModstamp`).
- **Remove redundant schedules** (e.g. jobs running every 5 minutes that find nothing; check with a cheap `COUNT()` first, or trigger on events instead).
- Monitor `OrgLimits.getMap().get('DailyAsyncApexExecutions')` and alert at 80%.
- Note the limit = max(250,000, 200 × licenses). Adding licenses raises it for large orgs, but optimization is the answer you should give.

**Tie to your experience:** "Moving the Data Cloud sync from full-table to delta processing cut executes per run by over 90%."

---

*Reminder: verify any numeric limit against the latest "Execution Governors and Limits" page before quoting it in an interview, especially newer features (Apex Cursors, Queueable delays/stack depth options, Scale Center/ApexGuru availability).*
