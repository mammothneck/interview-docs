# Asynchronous Apex — Interview Q&A (3+ Years Developer Level)

Everything you'll be grilled on about @future, Queueable, Batch, Schedulable, Platform Events and CDC in Apex — with limits, patterns, and real-world scenarios.

## Table of Contents

1. [Async Fundamentals](#1-async-fundamentals) — Q1–Q4
2. [@future Methods](#2-future-methods) — Q5–Q11
3. [Queueable Apex](#3-queueable-apex) — Q12–Q25
4. [Batch Apex](#4-batch-apex) — Q26–Q40
5. [Schedulable Apex](#5-schedulable-apex) — Q41–Q46
6. [Platform Events & Change Data Capture in Apex](#6-platform-events--change-data-capture-in-apex) — Q47–Q55
7. [Monitoring, Flex Queue & Limits](#7-monitoring-flex-queue--limits) — Q56–Q60
8. [Choosing the Right Tool & Scenarios](#8-choosing-the-right-tool--scenarios) — Q61–Q70

> Limits reflect current documented behavior (late 2026). Features introduced in specific releases are labeled; always double-check the *Apex Developer Guide* "Execution Governors and Limits" page before quoting numbers in a design review.

---

## 1. Async Fundamentals

### Q1. [Beginner] Why use asynchronous Apex at all?

**Answer:**
1. **Higher governor limits** — async transactions get 200 SOQL queries (vs 100), 12 MB heap (vs 6 MB), 60 s CPU (vs 10 s).
2. **Callouts from triggers** — triggers can't make synchronous callouts; you must go async.
3. **Long-running / large-volume work** — process millions of records in chunks (Batch).
4. **Isolation & user experience** — the user's save returns quickly; heavy work happens in the background.
5. **Mixed DML** — separating setup-object DML (User, Group, PermissionSetAssignment) from non-setup DML.
6. **Scheduling** — run jobs at specific times (Schedulable).

Async jobs run when system resources are available — there's **no SLA** on start time.

---

### Q2. [Beginner] What are the four async Apex types and a one-line summary of each?

**Answer:**

| Type | Interface / annotation | One-liner |
|---|---|---|
| **Future** | `@future` static void method | Simplest fire-and-forget; primitive params only; no job chaining or monitoring handle |
| **Queueable** | `implements Queueable` | Object-based job with state, job Id, chaining, finalizers |
| **Batch** | `implements Database.Batchable<T>` | Processes up to 50M records in chunks, each chunk its own transaction |
| **Schedulable** | `implements Schedulable` | Runs at a time defined by a cron expression |

Plus event-driven async: **Platform Event triggers** and **Change Data Capture triggers** run asynchronously in their own transactions.

---

### Q3. [Intermediate] What is the daily asynchronous Apex execution limit?

**Answer:** Per rolling 24 hours, an org can run **250,000 asynchronous Apex method executions, or 200 × the number of user licenses, whichever is greater**. "Method executions" include Batch Apex `start`/`execute`/`finish` invocations, Queueable, future, and Schedulable executions. Certain license types (e.g. Chatter Free, Community/Experience Cloud users, Customer Portal) don't count toward the license multiplier.

Check usage via the REST `/services/data/vXX.X/limits` resource (`DailyAsyncApexExecutions`).

**Tie to your experience:** A 500K-record nightly batch with scope 200 = 2,500 `execute` calls + start + finish — a small fraction of 250K, but if you set scope to 1 for callouts you'd use 500K executions and blow the daily limit. Scope sizing matters.

---

### Q4. [Intermediate] How are governor limits different in synchronous vs asynchronous contexts?

**Answer:**

| Limit | Synchronous | Asynchronous |
|---|---|---|
| SOQL queries | 100 | 200 |
| SOQL rows | 50,000 | 50,000 |
| DML statements | 150 | 150 |
| DML rows | 10,000 | 10,000 |
| Heap size | 6 MB | 12 MB |
| CPU time | 10,000 ms | 60,000 ms |
| Callouts | 100 | 100 |
| Callout total timeout | 120 s | 120 s |
| `@future` calls | 50 | 0 from future/batch; see Q8 |
| `System.enqueueJob` | 50 | 1 (per async transaction) |
| Max execution time per transaction | 10 min | 10 min |

Note SOQL **rows** and DML limits do **not** increase in async — a common misconception.

---

## 2. @future Methods

### Q5. [Beginner] What are the rules for declaring a @future method?

**Answer:**
- Must be **`static`** and return **`void`**.
- Parameters must be **primitive types** (Integer, String, Id, Boolean, Date, etc.), **arrays/collections of primitives** (`List<Id>`, `Set<String>`, `Map<String, String>`… collections of primitives). **No sObjects or Apex objects**.
- Use `@future(callout=true)` to allow HTTP callouts.

```apex
public with sharing class ZohoSyncService {
    @future(callout=true)
    public static void pushContacts(Set<Id> contactIds) {
        // Re-query: data may have changed since the future was enqueued
        List<Contact> cons = [SELECT Id, Email, LastName FROM Contact WHERE Id IN :contactIds WITH USER_MODE];
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v2/Contacts');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(cons));
        HttpResponse res = new Http().send(req);
        // handle response / log errors
    }
}
```

---

### Q6. [Intermediate] Why can't you pass sObjects to future methods?

**Answer:** Because the sObject could **change between enqueue and execution** — the future method would act on stale data. Passing IDs forces you to re-query fresh state. Workaround if you truly need a snapshot: serialize to JSON (`JSON.serialize(records)`) and pass the String, then `JSON.deserialize` inside — but understand you're deliberately using a snapshot.

---

### Q7. [Intermediate] What are the main limitations of @future?

**Answer:**
- **No chaining:** a future method can't call another future method (`System.AsyncException: Future method cannot be called from a future or batch method`).
- **No job Id returned** (method is void) — harder to monitor; you can only find it in `AsyncApexJob` with `JobType = 'Future'`.
- **Primitive params only.**
- **Order not guaranteed** — two futures enqueued in sequence may run in any order.
- **Can't be called from Batch Apex** (execute/start/finish).
- Up to **50 future calls per transaction**.
- Can't be used in Visualforce getters/setters/constructors.

---

### Q8. [Intermediate] Can you call a future method from a Queueable, Batch, Schedulable, or trigger?

**Answer:**
| Caller | Allowed? |
|---|---|
| Trigger / synchronous Apex | Yes (up to 50 per transaction) |
| Another future method | **No** |
| Batch Apex | **No** |
| Queueable | Yes (it's a separate async type) |
| Schedulable `execute` | Yes — and it's a common way to make a callout from a schedule (Queueable is better) |

---

### Q9. [Intermediate] What is the "mixed DML" problem and how does @future solve it?

**Answer:** You can't perform DML on **setup objects** (User, UserRole, Group, GroupMember, PermissionSetAssignment, etc.) and **non-setup objects** (Account, Contact, custom objects) in the same transaction — `MIXED_DML_OPERATION`. Move one of them to a separate transaction:

```apex
public class UserProvisioning {
    public static void onboard(Id contactId, Id userId) {
        update new Contact(Id = contactId, Status__c = 'Onboarded');
        assignPermSet(userId); // separate transaction
    }
    @future
    static void assignPermSet(Id userId) {
        Id psId = [SELECT Id FROM PermissionSet WHERE Name = 'Learner_Portal' LIMIT 1].Id;
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = psId);
    }
}
```

In tests, wrap setup DML in `System.runAs()` to avoid mixed DML in test setup.

---

### Q10. [Intermediate] How do you test a future method?

**Answer:** Enclose the call in `Test.startTest()` / `Test.stopTest()`. All async work queued between them runs synchronously when `stopTest()` executes, so assertions after `stopTest()` see the results. For callouts, set a mock with `Test.setMock(HttpCalloutMock.class, ...)` before the call.

```apex
@IsTest
static void pushContacts_success() {
    Contact c = new Contact(LastName = 'Test', Email = 't@example.com');
    insert c;
    Test.setMock(HttpCalloutMock.class, new ZohoMock(200, '{"data":[{"code":"SUCCESS"}]}'));
    Test.startTest();
    ZohoSyncService.pushContacts(new Set<Id>{ c.Id });
    Test.stopTest();
    Assert.areEqual(0, [SELECT COUNT() FROM Integration_Log__c WHERE Status__c = 'Error']);
}
```

**Tie to your experience:** Mention your `HttpCalloutMock` implementations for Zoho (success, 4xx, 5xx, timeouts) as part of hitting 90% coverage with meaningful assertions.

---

### Q11. [Intermediate] Is @future still recommended for new development?

**Answer:** Generally **Queueable is preferred** — it supports complex params, returns a job Id, can chain, has finalizers and delay/dedupe options. @future remains acceptable for very simple fire-and-forget logic (e.g. mixed DML fix, a single callout) and is still widely seen in existing codebases. A good answer: "I default to Queueable; I'd use @future only for trivial cases or when maintaining legacy code."

---

## 3. Queueable Apex

### Q12. [Beginner] How do you implement and enqueue a Queueable job?

**Answer:**

```apex
public with sharing class EnrollmentSyncJob implements Queueable, Database.AllowsCallouts {
    private final List<ProgramEnrollment> enrollments; // non-primitive state is fine
    private final String targetOrg;

    public EnrollmentSyncJob(List<ProgramEnrollment> enrollments, String targetOrg) {
        this.enrollments = enrollments;
        this.targetOrg = targetOrg;
    }

    public void execute(QueueableContext ctx) {
        Id jobId = ctx.getJobId();
        // ... callout / DML
    }
}

// Enqueue
Id jobId = System.enqueueJob(new EnrollmentSyncJob(records, 'ORG_B'));
```

- `System.enqueueJob` returns the `AsyncApexJob` Id.
- Implement `Database.AllowsCallouts` to make callouts.
- Member variables can be sObjects, lists, maps, custom Apex types — they're serialized with the job.

---

### Q13. [Intermediate] What are Queueable's advantages over @future?

**Answer:**
1. **Non-primitive state** (sObjects, custom classes).
2. **Job Id** → monitor via `AsyncApexJob`.
3. **Chaining** — enqueue the next job from `execute`.
4. **Transaction Finalizers** — run logic after success/failure, including retries.
5. **AsyncOptions** — delay, max stack depth, duplicate signature (newer releases).
6. Can be enqueued from Batch (one per execute), unlike @future.

---

### Q14. [Intermediate] What are the chaining rules for Queueable?

**Answer:**
- From **synchronous** Apex: up to **50** `System.enqueueJob` calls per transaction.
- From an **asynchronous** context (inside a Queueable `execute`, batch `execute`, etc.): only **1** child job can be enqueued per transaction.
- **Chain depth:** no limit in production/sandbox orgs by default; in **Developer Edition and Trial orgs**, max stack depth is **5** (the parent plus 4 chained). Since **Winter '24 (API 59.0)**, you can set your own max via `AsyncOptions.MaximumQueueableStackDepth`.
- In **test context**, a Queueable can't chain another (attempting it throws an `AsyncException`) — guard with `if (!Test.isRunningTest())` or inject a flag.

```apex
public void execute(QueueableContext ctx) {
    processChunk(currentChunk);
    if (!remaining.isEmpty() && !Test.isRunningTest()) {
        System.enqueueJob(new ChunkProcessor(remaining)); // one child only
    }
}
```

---

### Q15. [Advanced] What are Transaction Finalizers and how do you use them?

**Answer:** A **Finalizer** (GA Spring '21) is a class implementing `System.Finalizer` that you attach inside a Queueable's `execute` with `System.attachFinalizer(...)`. It runs **after the Queueable completes — whether it succeeded or failed with an unhandled exception** (including uncatchable governor limit exceptions), in its own separate transaction with fresh limits.

```apex
public class EnrollmentSyncJob implements Queueable, Database.AllowsCallouts {
    private Integer attempt;
    private List<Id> recordIds;
    public EnrollmentSyncJob(List<Id> recordIds, Integer attempt) {
        this.recordIds = recordIds; this.attempt = attempt;
    }
    public void execute(QueueableContext ctx) {
        System.attachFinalizer(new SyncFinalizer(recordIds, attempt));
        // callout + DML that might fail
    }
}

public class SyncFinalizer implements Finalizer {
    private List<Id> recordIds; private Integer attempt;
    public SyncFinalizer(List<Id> recordIds, Integer attempt) {
        this.recordIds = recordIds; this.attempt = attempt;
    }
    public void execute(FinalizerContext ctx) {
        if (ctx.getResult() == ParentJobResult.SUCCESS) return;

        Exception ex = ctx.getException();
        insert new Integration_Log__c(
            Job_Id__c = ctx.getAsyncApexJobId(),
            Message__c = ex?.getMessage(),
            Status__c  = 'Error'
        );
        if (attempt < 3) {
            System.enqueueJob(new EnrollmentSyncJob(recordIds, attempt + 1)); // retry
        }
    }
}
```

**Key facts:**
- `FinalizerContext` methods: `getResult()` (`ParentJobResult.SUCCESS` or `ParentJobResult.UNHANDLED_EXCEPTION`), `getException()`, `getAsyncApexJobId()`, `getRequestId()`.
- Only **one finalizer** per Queueable job; attaching again in the same execution throws.
- The finalizer can enqueue **one** Queueable (e.g. a retry). Salesforce limits failed-job re-enqueue via finalizers to **5 consecutive retries**.
- DML done in the failed Queueable is **rolled back**; the finalizer's own DML commits independently — ideal for error logging.
- Finalizers can make callouts.

**Interview tip:** Finalizers solve the classic problem "how do I log an uncatchable LimitException?" — try/catch can't, a finalizer can.

---

### Q16. [Advanced] What is AsyncOptions and what can it configure?

**Answer:** `System.AsyncOptions` (introduced **Winter '24, API 59.0**, with additions around Spring '24) is passed to `System.enqueueJob(queueable, options)`:

| Property | Purpose |
|---|---|
| `MinimumQueueableDelayInMinutes` | Delay start by **0–10 minutes** |
| `MaximumQueueableStackDepth` | Cap the chain depth for this chain (protects against runaway recursion) |
| `DuplicateSignature` | Prevent enqueuing a duplicate job with the same signature (see Q18) |

```apex
AsyncOptions opts = new AsyncOptions();
opts.MaximumQueueableStackDepth = 10;
opts.MinimumQueueableDelayInMinutes = 2;
Id jobId = System.enqueueJob(new PagingSyncJob(cursorState), opts);
```

Inside the job, `System.AsyncInfo` exposes `getCurrentQueueableStackDepth()`, `getMaximumQueueableStackDepth()`, `hasMaxStackDepth()`, and `getMinimumQueueableDelayInMinutes()`. Exceeding the configured depth throws `System.AsyncException`.

**Interview tip:** Say "verify the exact release in the release notes" if pressed — it shows honesty; the important part is knowing the capability exists.

---

### Q17. [Intermediate] How do you delay a Queueable, and why would you?

**Answer:** Either `System.enqueueJob(job, delayInMinutes)` (0–10) or `AsyncOptions.MinimumQueueableDelayInMinutes`. An org-wide default delay can also be configured in **Setup → Apex Settings**. A delay of 0 means run as soon as possible.

**Use cases:**
- **Back-off retries** after rate-limit (HTTP 429) or transient 5xx errors from an external API like Zoho.
- Polling an external long-running job without hammering it.
- Letting other transactions commit first to reduce lock contention.

```apex
// Retry with simple backoff: 1, 2, 4, 8 minutes (cap at 10)
Integer delay = Math.min(10, (Integer) Math.pow(2, attempt - 1));
System.enqueueJob(new ZohoPushJob(ids, attempt + 1), delay);
```

---

### Q18. [Advanced] How does Queueable duplicate detection work?

**Answer:** Use a **duplicate signature** built with `QueueableDuplicateSignature.Builder` and set on `AsyncOptions.DuplicateSignature`. If a job with the same signature is already queued/running, enqueueing throws `DuplicateMessageException`.

```apex
AsyncOptions options = new AsyncOptions();
options.DuplicateSignature = QueueableDuplicateSignature.Builder()
    .addId(accountId)
    .addString('AccountRollupJob')
    .build();
try {
    System.enqueueJob(new AccountRollupJob(accountId), options);
} catch (DuplicateMessageException ex) {
    // A rollup for this account is already pending — safe to skip
}
```

Builder methods include `addId()`, `addInteger()`, `addString()`; then `build()`. Introduced in the **Winter '24/Spring '24** timeframe — confirm against your org's API version.

**Why it matters:** Prevents trigger storms from enqueuing many identical jobs (e.g. 50 updates to the same Account each enqueuing a recalculation).

---

### Q19. [Intermediate] Can a Queueable make callouts? Any gotchas?

**Answer:** Yes, implement `Database.AllowsCallouts`. Gotchas:
- **Callout after DML in the same transaction** throws `CalloutException: You have uncommitted work pending. Please commit or rollback before calling out`. Do callouts **first**, then DML; or split callout and DML into separate jobs.
- 100 callouts per transaction, 120 s cumulative timeout, default per-callout timeout 10 s (`req.setTimeout(ms)` up to 120,000).
- Use **Named Credentials** (`callout:Name/...`) for auth/endpoint management.

---

### Q20. [Intermediate] How do you monitor a Queueable job?

**Answer:** Query `AsyncApexJob` by the returned Id:

```apex
AsyncApexJob job = [
    SELECT Id, Status, NumberOfErrors, ExtendedStatus, CompletedDate, ApexClass.Name
    FROM AsyncApexJob WHERE Id = :jobId
];
```

Or Setup → Apex Jobs. For Queueables, `ExtendedStatus` holds the first error message.

---

### Q21. [Advanced] How would you process 100,000 records with a chain of Queueables instead of Batch? When is that a good idea?

**Answer:** Each link queries the next slice using **keyset pagination** (not OFFSET), processes it, and enqueues itself with the last Id:

```apex
public class ChunkedQueueable implements Queueable {
    private Id lastId;
    private static final Integer CHUNK = 2000;
    public ChunkedQueueable(Id lastId) { this.lastId = lastId; }

    public void execute(QueueableContext ctx) {
        List<Account> chunk = (lastId == null)
            ? [SELECT Id, Rating FROM Account ORDER BY Id LIMIT :CHUNK]
            : [SELECT Id, Rating FROM Account WHERE Id > :lastId ORDER BY Id LIMIT :CHUNK];
        if (chunk.isEmpty()) return;
        // process & update chunk
        update chunk;
        if (chunk.size() == CHUNK) {
            System.enqueueJob(new ChunkedQueueable(chunk[chunk.size() - 1].Id));
        }
    }
}
```

**Good when:** you need dynamic chunk sizes, callouts with pagination from an external system (e.g. "fetch page N from Zoho, then page N+1"), or you're blocked by the 5-concurrent batch limit. **Batch is better when:** a plain query defines the dataset, you need 50M rows, built-in progress (`JobItemsProcessed`), and less custom plumbing.

---

### Q22. [Intermediate] What happens to Queueable state if the job fails? Is there automatic retry?

**Answer:** No automatic retry. On unhandled exception, the transaction's DML rolls back, `AsyncApexJob.Status = 'Failed'`, and `ExtendedStatus` captures the error. Retries are your responsibility — via a **Finalizer** (preferred), a try/catch that re-enqueues, or a scheduled sweeper that picks up records flagged `Sync_Status__c = 'Failed'`.

---

### Q23. [Intermediate] How do you test Queueables, including finalizers?

**Answer:**

```apex
@IsTest
static void queueable_runs() {
    Test.setMock(HttpCalloutMock.class, new ZohoMock(500, 'Server error'));
    Test.startTest();
    Id jobId = System.enqueueJob(new EnrollmentSyncJob(ids, 1));
    Test.stopTest(); // runs the queueable (and its finalizer) synchronously
    AsyncApexJob j = [SELECT Status FROM AsyncApexJob WHERE Id = :jobId];
    // Assert logs created by finalizer
    Assert.isTrue([SELECT COUNT() FROM Integration_Log__c] > 0);
}
```

- Chained jobs don't run in tests; design so the chain is skipped/injectable.
- To unit-test finalizer logic in isolation, structure the decision logic into a method you can call directly with a mocked result, since `FinalizerContext` is an interface you can implement in a test stub.

---

### Q24. [Advanced] What happens if a Queueable enqueues itself unconditionally? How do you protect against runaway chains?

**Answer:** It becomes an infinite chain consuming the daily async limit and system resources. Protect with:
- A clear termination condition (empty result, max pages).
- A counter/attempt field passed in the constructor.
- `AsyncOptions.MaximumQueueableStackDepth` (Winter '24+).
- A kill switch in Custom Metadata / Custom Setting checked at the start of `execute`.
- `System.abortJob(jobId)` for an emergency stop.

---

### Q25. [Intermediate] Can you enqueue a Queueable from a trigger? What should you watch out for?

**Answer:** Yes — common for callouts on record change. Watch out:
- **Bulk**: enqueue **one** job per trigger invocation with all record Ids, not one per record (50-per-transaction limit, and wasteful).
- **Recursion**: if the job updates the same records, the trigger fires again and enqueues again — use a static flag or check `System.isQueueable()` / `System.isBatch()` / `System.isFuture()` before enqueuing.
- **Async context**: if the trigger fires inside an async transaction (e.g. a batch update), you can enqueue only 1 job — guard with `Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()`.

```apex
if (!System.isBatch() && !System.isFuture() &&
    Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
    System.enqueueJob(new ZohoPushJob(new List<Id>(Trigger.newMap.keySet()), 1));
}
```

---
## 4. Batch Apex

### Q26. [Beginner] What is the structure of a Batch Apex class?

**Answer:**

```apex
public with sharing class ContactCleanupBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, Email FROM Contact WHERE Email_Verified__c = false'
        );
    }

    public void execute(Database.BatchableContext bc, List<Contact> scope) {
        for (Contact c : scope) c.Email = c.Email?.trim().toLowerCase();
        update scope;
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [SELECT Id, Status, NumberOfErrors, JobItemsProcessed, TotalJobItems
                            FROM AsyncApexJob WHERE Id = :bc.getJobId()];
        // notify / log / chain
    }
}

Id jobId = Database.executeBatch(new ContactCleanupBatch(), 200);
```

- **start**: called once; returns a `Database.QueryLocator` or an `Iterable<T>`.
- **execute**: called once per chunk ("scope"), each in its **own transaction** with fresh governor limits.
- **finish**: called once after all chunks; for post-processing, notifications, chaining.

---

### Q27. [Intermediate] QueryLocator vs Iterable in start() — what's the difference?

**Answer:**

| | `Database.QueryLocator` | `Iterable<T>` |
|---|---|---|
| Max records | **50 million** | Bound by normal limits — SOQL in `start()` still limited to **50,000 rows** |
| Data source | A single SOQL query | Anything: list of sObjects, API results, custom objects, computed data |
| Scope max | **2,000** | No documented upper limit (but large scopes hit other limits) |
| Use case | Standard large-volume processing | Complex selection logic, non-sObject data, data from multiple queries |

```apex
// Iterable example: process non-sObject work items
public Iterable<String> start(Database.BatchableContext bc) {
    return new List<String>{ 'ORG_A', 'ORG_B', 'ORG_C' };
}
```

**Interview tip:** Some candidates claim Iterable gets 50M — it doesn't. Only QueryLocator bypasses the 50K row limit.

---

### Q28. [Intermediate] What is the default and max batch size, and how do you choose it?

**Answer:** Default scope = **200**; minimum 1; max **2,000** with a QueryLocator (if you pass more, Salesforce chunks into 2,000-record batches). Choosing:
- **Lower** (e.g. 10–50) when each record triggers heavy logic, callouts, complex triggers/flows, or lock contention.
- **Higher** (up to 2,000) for simple field updates to finish faster with fewer async executions.
- With callouts: scope × callouts-per-record must be ≤ 100 per execute, and stay within the 120 s cumulative timeout.

**Tie to your experience:** "For the Data Cloud sync of 500K+ records, we started with 200, measured CPU and heap in debug logs and reduced scope for the objects with heavy trigger logic."

---

### Q29. [Intermediate] What does Database.Stateful do? What are the pitfalls?

**Answer:** By default, instance variables are **reset** for each `execute` (each chunk gets a fresh deserialized copy of the original state). Implementing `Database.Stateful` preserves **instance (non-static) member variables** across `execute` calls and into `finish`.

```apex
public class SyncBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer successCount = 0;
    private Integer errorCount = 0;
    private List<String> errorSamples = new List<String>();

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator('SELECT Id, Name FROM Account WHERE Needs_Sync__c = true');
    }
    public void execute(Database.BatchableContext bc, List<Account> scope) {
        Database.SaveResult[] results = Database.update(scope, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) successCount++;
            else {
                errorCount++;
                if (errorSamples.size() < 100) errorSamples.add(scope[i].Id + ': ' + results[i].getErrors()[0].getMessage());
            }
        }
    }
    public void finish(Database.BatchableContext bc) {
        System.debug('Success: ' + successCount + ', Errors: ' + errorCount);
    }
}
```

**Pitfalls:**
- **Static variables are never preserved** across chunks — only instance variables.
- State is **serialized/deserialized** between chunks → slower and heap-heavy; don't accumulate big collections (cap them, as above, or write to a log object).
- Not needed if each chunk is independent.

---

### Q30. [Intermediate] Is each execute() chunk its own transaction? What happens if one fails?

**Answer:** Yes. If chunk 7 throws an unhandled exception, **only chunk 7's** DML rolls back; chunks 1–6 are committed and 8+ continue. `AsyncApexJob.NumberOfErrors` increments; `ExtendedStatus` stores the first error. So batch jobs are **not atomic** — design for partial success (idempotent processing, status flags, `Database.update(records, false)` with per-record error handling).

---

### Q31. [Intermediate] How do you make callouts from Batch Apex?

**Answer:** Implement `Database.AllowsCallouts`. Each `execute` can make up to 100 callouts.

```apex
public class ZohoPushBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, LastName, Email, Zoho_Id__c FROM Contact WHERE Zoho_Sync_Status__c = \'Pending\''
        );
    }
    public void execute(Database.BatchableContext bc, List<Contact> scope) {
        // 1) Callouts first (no DML before callout in same transaction)
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v2/Contacts/upsert');
        req.setMethod('POST');
        req.setTimeout(60000);
        req.setBody(ZohoMapper.toPayload(scope)); // one bulk request per chunk
        HttpResponse res = new Http().send(req);

        // 2) Then DML: mark statuses based on response
        for (Contact c : scope) {
            c.Zoho_Sync_Status__c = res.getStatusCode() == 200 ? 'Synced' : 'Failed';
        }
        update scope;
    }
    public void finish(Database.BatchableContext bc) {}
}

Database.executeBatch(new ZohoPushBatch(), 100); // keep scope aligned with API's bulk limit
```

**Key design points:** one bulk API call per chunk (not per record), align scope with the external API's max batch size (Zoho's bulk endpoints cap records per request), callouts before DML, stateless retries via status field.

**Tie to your experience:** Talk through your Zoho integration — Named Credential, bulk payloads, mapping failures back to records, HttpCalloutMock in tests.

---

### Q32. [Advanced] What is Database.RaisesPlatformEvents and BatchApexErrorEvent?

**Answer:** Implementing `Database.RaisesPlatformEvents` makes the platform publish a **`BatchApexErrorEvent`** when the batch encounters an unhandled exception (in start, execute, or finish). Subscribe with a trigger to log or retry.

`BatchApexErrorEvent` fields: `AsyncApexJobId`, `DoesExceedJobScopeMaxLength`, `ExceptionType`, `JobScope` (comma-separated Ids of the failed chunk's records), `Message`, `Phase` (`START`, `EXECUTE`, `FINISH`), `RequestId`, `StackTrace`.

```apex
public class EnrollmentBatch implements Database.Batchable<SObject>, Database.RaisesPlatformEvents {
    // start / execute / finish ...
}

trigger BatchErrorTrigger on BatchApexErrorEvent (after insert) {
    List<Batch_Error_Log__c> logs = new List<Batch_Error_Log__c>();
    for (BatchApexErrorEvent e : Trigger.new) {
        logs.add(new Batch_Error_Log__c(
            Job_Id__c = e.AsyncApexJobId,
            Phase__c = e.Phase,
            Exception_Type__c = e.ExceptionType,
            Message__c = e.Message.left(255),
            Record_Ids__c = e.JobScope,           // retry these Ids later
            Stack_Trace__c = e.StackTrace
        ));
    }
    insert logs;
}
```

**Why it matters:** It catches errors that try/catch can't (governor limit exceptions) and gives you the failed chunk's record Ids to retry. `DoesExceedJobScopeMaxLength = true` means `JobScope` was truncated.

---

### Q33. [Intermediate] How do you chain batch jobs?

**Answer:** Call `Database.executeBatch(...)` (or `System.enqueueJob`) from `finish()`. Common for multi-step pipelines (e.g. extract → transform → notify) or for processing objects in dependency order (Accounts before Contacts).

```apex
public void finish(Database.BatchableContext bc) {
    if (!Test.isRunningTest()) {
        Database.executeBatch(new ContactSyncBatch(this.runId), 200);
    }
}
```

You can also pass state (run Id, watermark) via constructor to the next batch. Starting a batch from a batch's `start` or `execute` method (or from a future method) is **not allowed** — `Database.executeBatch` there throws an `AsyncException`. Chain from `finish`, or enqueue one Queueable from `execute` if you need per-chunk follow-up work.

---

### Q34. [Intermediate] What are the batch concurrency limits and what is the flex queue?

**Answer:**
- Up to **5** batch jobs can be **queued or active** concurrently.
- The **Apex Flex Queue** holds up to **100** additional batch jobs in **`Holding`** status. When a slot frees up, the next job in the flex queue moves to `Queued`.
- If the flex queue is full (100 holding), `Database.executeBatch` throws `AsyncException`.
- Only one batch job's `start` method runs at a time across the org.
- Jobs in the flex queue can be reordered in **Setup → Apex Flex Queue** or programmatically via the `FlexQueue` class (Q57).

---

### Q35. [Intermediate] What can and can't you do inside Batch Apex?

**Answer:**
| Can | Can't |
|---|---|
| Callouts (with `Database.AllowsCallouts`) | Call `@future` methods |
| Enqueue 1 Queueable per transaction | Use `Database.Stateful` to preserve static vars |
| Publish platform events | Exceed 2,000 scope with QueryLocator |
| Start another batch from `finish` | Rely on order of `execute` chunks (they run sequentially but don't assume Id order unless you `ORDER BY`) |
| Use `Database.Stateful` instance vars | Run more than 5 concurrently (others wait in flex queue) |

---

### Q36. [Intermediate] How do you test Batch Apex?

**Answer:**

```apex
@IsTest
private class ContactCleanupBatchTest {
    @TestSetup
    static void setup() {
        List<Contact> cons = new List<Contact>();
        for (Integer i = 0; i < 150; i++) {
            cons.add(new Contact(LastName = 'L' + i, Email = '  USER' + i + '@EXAMPLE.COM '));
        }
        insert cons;
    }
    @IsTest
    static void cleansEmails() {
        Test.startTest();
        Id jobId = Database.executeBatch(new ContactCleanupBatch(), 200);
        Test.stopTest(); // start, one execute, and finish all run here

        Assert.areEqual(0, [SELECT COUNT() FROM Contact WHERE Email LIKE '%EXAMPLE%']);
        AsyncApexJob j = [SELECT Status, NumberOfErrors FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', j.Status);
    }
}
```

**Rules:** In tests, only **one execute** call runs — keep test records ≤ scope size. Chained batches from `finish` don't run in tests. Mock callouts with `Test.setMock`. Cover the error paths (partial failures via `Database.update(..., false)`), and test `BatchApexErrorEvent` handlers separately using `Test.getEventBus().deliver()` or by inserting event instances via `EventBus.publish` in the test.

---

### Q37. [Advanced] How do you avoid UNABLE_TO_LOCK_ROW errors in batch jobs?

**Answer:** Lock contention happens when concurrent transactions update the same records or children of the same parent (parent row locked for roll-ups/sharing).
1. **Order the QueryLocator by parent Id** (`ORDER BY AccountId`) so children of one parent are in the same or adjacent chunks.
2. **Reduce scope size** to shorten lock duration.
3. **Avoid running conflicting jobs concurrently** (serialize via chaining, or check `AsyncApexJob` before starting).
4. **Reduce data skew** (no 10K+ children on one parent).
5. **Retry** failed records later (status flag + re-run) rather than failing the whole chunk; use `Database.update(list, false)`.
6. Minimize trigger work that touches shared parents (roll-up recalcs) during bulk loads — e.g. bypass flags in a Custom Setting.
7. Use `FOR UPDATE` only when you need serialization, not by default.

---

### Q38. [Advanced] How do you abort a running batch or find stuck jobs?

**Answer:**
```apex
for (AsyncApexJob j : [SELECT Id FROM AsyncApexJob
                       WHERE ApexClass.Name = 'SyncBatch'
                       AND Status IN ('Holding','Queued','Preparing','Processing')]) {
    System.abortJob(j.Id);
}
```
Or Setup → Apex Jobs → Abort. `System.abortJob` also works with `CronTrigger` Ids for scheduled jobs. Chunks already committed remain committed.

---

### Q39. [Advanced] How do Batch Apex and the 50M QueryLocator interact with sharing and FLS?

**Answer:** Batch runs as the **user who started it** (or the user who scheduled it). The class's sharing keyword applies: `with sharing` restricts the QueryLocator to records the user can see — often a surprise when an admin schedules a job and later an integration user runs it with less access. FLS/CRUD aren't enforced unless you use `WITH USER_MODE` / `AccessLevel.USER_MODE` (`Database.getQueryLocator(query, AccessLevel.USER_MODE)`). Nightly system jobs are usually `without sharing` (system processes) with clear documentation and an integration user — be ready to justify that choice.

---

### Q40. [Advanced] What's the difference between Batch `execute` running "sequentially" and "in parallel"? Can chunks run concurrently?

**Answer:** Chunks of a **single** batch job are processed **one at a time** in sequence per job (there's no documented parallel execution of chunks within one job). However, up to 5 **different** batch jobs can run concurrently, and those can contend for the same records. Don't assume chunk order corresponds to record order unless the QueryLocator has `ORDER BY`.

---

## 5. Schedulable Apex

### Q41. [Beginner] How do you schedule Apex?

**Answer:**

```apex
public with sharing class NightlySyncScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new DataCloudSyncBatch(), 200);
    }
}

// Every day at 2:00 AM (org's time zone of the scheduling user)
String cron = '0 0 2 * * ?';
Id cronId = System.schedule('Nightly Data Cloud Sync', cron, new NightlySyncScheduler());
```

Also schedulable via **Setup → Apex Classes → Schedule Apex** (UI supports weekly/monthly at hour granularity; cron gives finer control).

---

### Q42. [Intermediate] Explain the cron expression format.

**Answer:** `Seconds Minutes Hours Day_of_month Month Day_of_week [Optional_year]`

| Field | Values | Special chars |
|---|---|---|
| Seconds | 0–59 | None |
| Minutes | 0–59 | None |
| Hours | 0–23 | `, - * /` |
| Day_of_month | 1–31 | `, - * ? / L W` |
| Month | 1–12 or JAN–DEC | `, - * /` |
| Day_of_week | 1–7 (1 = Sunday) or SUN–SAT | `, - * ? / L #` |
| Year (optional) | 1970–2099 | `, - * /` |

- `?` = no specific value; use it in **either** Day_of_month or Day_of_week (one must be `?`).
- `L` = last (`L` in day-of-month = last day), `W` = nearest weekday, `#` = nth weekday (`2#2` = 2nd Monday).

Examples:
| Expression | Meaning |
|---|---|
| `0 0 2 * * ?` | Every day at 02:00 |
| `0 30 22 ? * MON-FRI` | Weekdays at 22:30 |
| `0 0 0 L * ?` | Midnight on the last day of every month |
| `0 0 9 ? * 2#1` | 9 AM on the first Monday of each month |
| `0 0 * * * ?` | Every hour on the hour |

**Follow-up:** "Can you schedule every 5 minutes?" Not with a single cron expression in Apex — the Seconds and Minutes fields accept no special characters (no `*/5`), so the finest single-job repetition is hourly. The usual workaround is scheduling 12 jobs (`0 0 * * * ?`, `0 5 * * * ?`, …) or a self-rescheduling pattern — and consider whether a Platform Event or CDC-driven design is better than polling.

---

### Q43. [Intermediate] What are the limits and gotchas for scheduled Apex?

**Answer:**
- Max **100 scheduled Apex jobs** at one time in an org.
- **Synchronous callouts aren't allowed** from scheduled Apex's `execute` — use a future/Queueable/Batch with callouts.
- Execution may be **delayed** based on service availability — not exact-to-the-second.
- While a class is scheduled, you **can't modify/deploy** it (or classes it references) unless **"Allow deployments of components when corresponding Apex jobs are pending or in progress"** is enabled in Deployment Settings — and even then, ensure compatibility because the serialized scheduled instance is used.
- Keep `execute` thin: delegate to a Batch/Queueable. This avoids the deployment lock on business logic classes in many cases and keeps logic testable.

---

### Q44. [Intermediate] What is System.scheduleBatch?

**Answer:** A shortcut to run a batch **once** after N minutes, without writing a Schedulable class:

```apex
Id cronId = System.scheduleBatch(new DataCloudSyncBatch(), 'Retry Sync', 30, 200);
// (batchable, jobName, minutesFromNow, optional scopeSize)
```

Returns a `CronTrigger` Id. Useful for **delayed retries** of a failed batch run. Counts toward the 100 scheduled jobs limit until it fires.

---

### Q45. [Intermediate] How do you query and manage scheduled jobs?

**Answer:**

```apex
List<CronTrigger> jobs = [
    SELECT Id, CronJobDetail.Name, CronJobDetail.JobType, CronExpression,
           State, NextFireTime, PreviousFireTime, TimesTriggered
    FROM CronTrigger
    WHERE CronJobDetail.JobType = '7'   // '7' = Scheduled Apex
];
System.abortJob(jobs[0].Id); // unschedule
```

`SchedulableContext.getTriggerId()` inside `execute` gives the current `CronTrigger` Id (useful for self-aborting one-time jobs).

---

### Q46. [Intermediate] How do you test a Schedulable class?

**Answer:**

```apex
@IsTest
static void schedulesAndRuns() {
    Test.startTest();
    String cron = '0 0 2 * * ?';
    Id cronId = System.schedule('Test Nightly Sync', cron, new NightlySyncScheduler());
    CronTrigger ct = [SELECT CronExpression, TimesTriggered, NextFireTime FROM CronTrigger WHERE Id = :cronId];
    Assert.areEqual(cron, ct.CronExpression);
    Assert.areEqual(0, ct.TimesTriggered);
    Test.stopTest(); // scheduled execute() runs once here; the batch it enqueues will NOT run
}
```

To test the batch logic, test the batch class separately. You can also call `new NightlySyncScheduler().execute(null)` directly inside `startTest/stopTest` for logic coverage.

---
## 6. Platform Events & Change Data Capture in Apex

### Q47. [Intermediate] How do you publish a Platform Event from Apex?

**Answer:** Define an event object (`Sync_Request__e`) with custom fields, then publish with `EventBus.publish`, which returns `Database.SaveResult`(s).

```apex
List<Sync_Request__e> events = new List<Sync_Request__e>();
for (Id recId : recordIds) {
    events.add(new Sync_Request__e(Record_Id__c = recId, Target_Org__c = 'ORG_B'));
}
List<Database.SaveResult> results = EventBus.publish(events);
for (Database.SaveResult sr : results) {
    if (!sr.isSuccess()) {
        for (Database.Error err : sr.getErrors()) {
            System.debug('Publish failed: ' + err.getStatusCode() + ' ' + err.getMessage());
        }
    }
}
```

- `EventBus.publish` counts toward the **DML statement** limit (150), not DML rows in the usual sense of record DML (but check per-event publishing allocations — hourly/daily event limits depend on edition and add-ons).
- A successful SaveResult means the publish request was **queued**; delivery is asynchronous.

---

### Q48. [Advanced] What's the difference between "Publish After Commit" and "Publish Immediately"?

**Answer:** Set on the platform event definition (**Publish Behavior**):

| | Publish After Commit | Publish Immediately |
|---|---|---|
| When delivered | Only if the publishing transaction **commits successfully** | As soon as `EventBus.publish` runs, **regardless** of rollback |
| Rollback behavior | Rolled back with the transaction | Not rolled back |
| Use case | Business events that must reflect committed data (e.g. "Enrollment completed") | Logging/monitoring events that must survive a failure (e.g. "Error occurred") |
| Default | Yes (default for new events) | — |

**Interview tip:** The classic pattern: an **error-logging platform event with Publish Immediately**, so the log survives even when the transaction is rolled back — then a subscriber trigger inserts the `Error_Log__c` record. This complements finalizers.

---

### Q49. [Intermediate] How do you subscribe to a Platform Event in Apex? What's special about the trigger?

**Answer:** Write an **after insert** trigger on the event object (the only supported event):

```apex
trigger SyncRequestTrigger on Sync_Request__e (after insert) {
    Set<Id> ids = new Set<Id>();
    for (Sync_Request__e e : Trigger.new) {
        ids.add((Id) e.Record_Id__c);
    }
    SyncService.process(ids);
}
```

Characteristics:
- Runs **asynchronously** in its own transaction, separate from the publisher.
- Runs as the **Automated Process** user by default (so `CreatedById` on records it creates is that user) — configurable with **`PlatformEventSubscriberConfig`** (Metadata/Tooling API), which also sets the **batch size** (default and max **2,000** events per trigger invocation).
- Events arrive in publish order within a batch; each event has a `ReplayId`.
- Can't make synchronous callouts directly — enqueue a Queueable/future with callout.

---

### Q50. [Advanced] What does setResumeCheckpoint do?

**Answer:** In a platform event trigger, `EventBus.TriggerContext.currentContext().setResumeCheckpoint(replayId)` records the last successfully processed event. If the trigger then fails (or you intentionally stop to avoid limits), the next invocation **resumes after the checkpoint** instead of reprocessing the whole batch.

```apex
trigger SyncRequestTrigger on Sync_Request__e (after insert) {
    Integer processed = 0;
    for (Sync_Request__e e : Trigger.new) {
        if (processed >= 200) {
            break; // events after the checkpoint are redelivered in a new invocation
        }
        SyncService.processOne(e);
        processed++;
        EventBus.TriggerContext.currentContext().setResumeCheckpoint(e.ReplayId);
    }
}
```

**Why:** Process big event batches safely within limits, and avoid duplicates on failure.

---

### Q51. [Advanced] How does EventBus.RetryableException work?

**Answer:** Throwing `EventBus.RetryableException` from a platform event trigger tells the platform to **re-deliver the same batch** of events after a delay. Use for **transient** failures (row lock, external system unavailable).

```apex
trigger SyncRequestTrigger on Sync_Request__e (after insert) {
    try {
        SyncService.process(Trigger.new);
    } catch (DmlException e) {
        if (EventBus.TriggerContext.currentContext().retries < 4) {
            throw new EventBus.RetryableException('Transient error, retrying: ' + e.getMessage());
        }
        // give up: log for manual handling
        ErrorLogger.log(e);
    }
}
```

- `EventBus.TriggerContext.currentContext().retries` gives the retry count.
- Retries are limited (documented max of **9 retries**); after that, the trigger subscription moves to an **error state** and stops processing until resumed (Setup → Platform Events → subscription → Resume).
- DML done before throwing is **rolled back**; don't combine retry with `setResumeCheckpoint` carelessly — checkpoint + retry semantics should be reasoned through (Salesforce documents that if you set a checkpoint and then throw RetryableException, the resend starts after the checkpoint).
- Make processing **idempotent** — retries re-run the same events.

---

### Q52. [Intermediate] What is Change Data Capture and how is it consumed in Apex?

**Answer:** CDC publishes **change events** whenever records of selected objects are created, updated, deleted, or undeleted. Enable per object in **Setup → Change Data Capture**. In Apex, subscribe with an async trigger on the change event object: `AccountChangeEvent`, `Enrollment__ChangeEvent` (custom: `__c` → `__ChangeEvent`).

```apex
trigger AccountChangeTrigger on AccountChangeEvent (after insert) {
    Set<String> updatedIds = new Set<String>();
    for (AccountChangeEvent evt : Trigger.new) {
        EventBus.ChangeEventHeader header = evt.ChangeEventHeader;
        if (header.changeType == 'UPDATE' && header.changedFields.contains('Rating')) {
            updatedIds.addAll(header.recordIds);
        }
    }
    if (!updatedIds.isEmpty()) {
        System.enqueueJob(new DownstreamSyncJob(updatedIds));
    }
}
```

**ChangeEventHeader fields:** `entityName`, `recordIds` (a single event can cover multiple records), `changeType` (`CREATE`, `UPDATE`, `DELETE`, `UNDELETE`, and `GAP_*` / `GAP_OVERFLOW` variants), `changeOrigin`, `transactionKey`, `sequenceNumber`, `commitTimestamp`, `commitNumber`, `commitUser`, `changedFields`, `nulledFields`, `diffFields`.

- Change event payloads contain **only changed fields** for updates (plus header).
- Like PE triggers, CDC triggers run async, after insert only, as the Automated Process user by default.

---

### Q53. [Advanced] CDC vs custom Platform Events vs Apex triggers for integration — how do you choose?

**Answer:**
| | Apex trigger + async | Custom Platform Event | Change Data Capture |
|---|---|---|---|
| Who defines payload | You | You (event schema) | Platform (record field changes) |
| Effort | Code per object | Publish code + subscribers | Config + subscriber |
| Coupling | Tight | Loose (pub/sub) | Loose |
| Business semantics | Any | Explicit business events ("Order Shipped") | Data-level changes only |
| External subscribers | No | Yes (Pub/Sub API, CometD) | Yes |
| Replay | No | 72-hour retention | 72-hour retention |

Rule of thumb: **CDC** for data replication/sync to external systems; **custom PE** for business process events and decoupling; **trigger + Queueable** for simple in-org logic or point-to-point callouts.

**Tie to your experience:** For Data Cloud multi-org sync you used scheduled batch; be ready to discuss when CDC (near-real-time, change-driven) would be a better fit, and why batch was chosen (volumes, controlled windows, cross-org transformations, cost/allocations).

---

### Q54. [Intermediate] How do you test Platform Event and CDC triggers?

**Answer:**
```apex
@IsTest
static void platformEventTriggerRuns() {
    Test.startTest();
    EventBus.publish(new Sync_Request__e(Record_Id__c = someId));
    Test.stopTest(); // delivers published events to triggers
    // assertions
}

@IsTest
static void cdcTriggerRuns() {
    Test.enableChangeDataCapture();   // enable CDC for all entities in test
    insert new Account(Name = 'Acme');
    Test.getEventBus().deliver();     // deliver change events now
    // assertions
}
```

`Test.getEventBus().deliver()` delivers pending events without ending the test block; `Test.getEventBus().fail()` simulates publish failure for Publish After Commit events.

---

### Q55. [Advanced] Can a platform event trigger publish more events or start async jobs? Any loop risk?

**Answer:** Yes — it can publish events, enqueue Queueables, and run batches. Risk: an event trigger publishing the same event type creates an **infinite loop** consuming event allocations. Guard with a hop counter field on the event (`Hop_Count__c`), or publish a different event type. Also remember each trigger invocation is its own transaction, so static recursion flags don't carry across.

---

## 7. Monitoring, Flex Queue & Limits

### Q56. [Intermediate] What are the important AsyncApexJob fields and statuses?

**Answer:**

| Field | Meaning |
|---|---|
| `Id` | Job Id (returned by `enqueueJob`/`executeBatch`) |
| `ApexClassId` / `ApexClass.Name` | Class |
| `JobType` | `Future`, `Queueable`, `BatchApex`, `BatchApexWorker`, `ScheduledApex`, `SharingRecalculation`, `TestRequest`, … |
| `Status` | `Holding`, `Queued`, `Preparing`, `Processing`, `Completed`, `Failed`, `Aborted` |
| `JobItemsProcessed` / `TotalJobItems` | Batch chunks processed / total |
| `NumberOfErrors` | Chunks that failed |
| `ExtendedStatus` | First error message |
| `MethodName` | Future method name |
| `CreatedBy`, `CreatedDate`, `CompletedDate` | Who/when |
| `ParentJobId` | For `BatchApexWorker` child records |
| `CronTriggerId` | Associated scheduled trigger |

**Status semantics:** `Holding` = in flex queue; `Preparing` = batch `start` running; `Completed` doesn't mean zero errors — check `NumberOfErrors`.

```apex
List<AsyncApexJob> failedToday = [
    SELECT Id, ApexClass.Name, JobType, Status, NumberOfErrors, ExtendedStatus, CompletedDate
    FROM AsyncApexJob
    WHERE CreatedDate = TODAY AND (Status = 'Failed' OR NumberOfErrors > 0)
];
```

---

### Q57. [Intermediate] How do you reorder jobs in the Flex Queue programmatically?

**Answer:** The `System.FlexQueue` class (only for batch jobs in `Holding` status):

```apex
Boolean moved = FlexQueue.moveJobToFront(urgentJobId);
FlexQueue.moveJobToEnd(lowPriorityJobId);
FlexQueue.moveBeforeJob(jobToMoveId, jobInQueueId);
FlexQueue.moveAfterJob(jobToMoveId, jobInQueueId);
```

Each returns `true` if the job moved, `false` if it was already in that position; throws if the job isn't in the flex queue. Also available in **Setup → Apex Flex Queue**.

---

### Q58. [Intermediate] Give a consolidated limits comparison across async types.

**Answer:**

| | @future | Queueable | Batch | Schedulable |
|---|---|---|---|---|
| Max per transaction (from sync) | 50 calls | 50 enqueues | 5 active/queued + 100 in flex queue (org-wide) | 100 scheduled jobs (org-wide) |
| From async context | Not from future/batch | 1 child enqueue | Only from `finish` (or another non-batch async) | — |
| Params/state | Primitives only | Any serializable state | Any; `Database.Stateful` to persist | Any (serialized instance) |
| Job Id | No | Yes | Yes | CronTrigger Id |
| Chaining | No | Yes (1 per execute) | From `finish` | Can start batch/queueable |
| Callouts | `callout=true` | `Database.AllowsCallouts` | `Database.AllowsCallouts` | Not synchronous — delegate |
| Record volume | Small | Small/medium per job | Up to 50M (QueryLocator) | Delegates |
| Retry support | Manual | Finalizers | `BatchApexErrorEvent` / re-run | — |
| Governor limits | Async limits | Async limits | Async limits per chunk | Async limits |

All count against the **daily async executions limit** (250,000 or 200 × licenses, whichever greater).

---

### Q59. [Intermediate] How do you check limits at runtime in async code?

**Answer:** Use the `Limits` class to adapt behavior:

```apex
if (Limits.getCallouts() >= Limits.getLimitCallouts() - 1) {
    // stop and re-enqueue remaining work
}
if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
    System.enqueueJob(next);
}
Integer heapLeft = Limits.getLimitHeapSize() - Limits.getHeapSize();
Integer cpuLeft  = Limits.getLimitCpuTime() - Limits.getCpuTime();
```

Also check context: `System.isBatch()`, `System.isFuture()`, `System.isQueueable()`, `System.isScheduled()`.

---

### Q60. [Advanced] How do you build an operational dashboard / alerting for async jobs?

**Answer:**
1. **Custom log object** (`Integration_Log__c` / `Job_Run__c`): job Id, class, start/end, records processed, success/error counts, error samples, correlation/run Id.
2. Populate from `finish()` (batch), finalizers (queueable), `BatchApexErrorEvent` triggers, and Publish-Immediately error events.
3. A **scheduled monitor** querying `AsyncApexJob` for `Failed`/`NumberOfErrors > 0` and stuck jobs (`Processing` for too long) → email/Slack/Chatter alert.
4. Reports/dashboards on the log object; Event Monitoring / Apex Exception Emails setup for unhandled exceptions.
5. Correlate with a **run Id** across chained jobs.

**Tie to your experience:** Describe how your Data Cloud sync jobs reported counts and failures (what you logged, who got alerted).

---

## 8. Choosing the Right Tool & Scenarios

### Q61. [Intermediate] Give a decision table for choosing an async approach.

**Answer:**

| Requirement | Best choice | Why |
|---|---|---|
| Simple callout from a trigger, few records | Queueable (or @future) | Async callout, low overhead |
| Need to pass sObjects / complex state | Queueable | Non-primitive state |
| Sequential steps (A then B then C) | Queueable chain or Batch chain from `finish` | Ordering guaranteed |
| Process 100K–50M records | Batch Apex | Chunked transactions, QueryLocator 50M |
| Run nightly / at specific times | Schedulable → Batch/Queueable | Cron scheduling |
| One-time delayed batch | `System.scheduleBatch` | No extra class |
| Short delayed retry (≤10 min) | Queueable with delay | `enqueueJob(job, delay)` |
| Need guaranteed error handling incl. limit exceptions | Queueable + Finalizer / Batch + `RaisesPlatformEvents` | Captures uncatchable errors |
| Mixed DML | @future or Queueable | Separate transaction |
| Decoupled, event-driven, external subscribers | Platform Events | Pub/sub |
| Replicate record changes externally / near real-time | Change Data Capture | Platform-generated change events |
| Avoid duplicate jobs for same record | Queueable + DuplicateSignature | Built-in dedupe |

---

### Q62. [Advanced] Scenario: Design a nightly job that processes 500K+ records and syncs them to another org/system. Walk through it.

**Answer (structured answer interviewers love):**

1. **Trigger:** `Schedulable` at 02:00 → starts the batch (thin scheduler).
2. **Selection:** Batch with `Database.QueryLocator` and an **indexed delta filter**: `WHERE SystemModstamp > :watermark AND SystemModstamp <= :runStart ORDER BY ParentId__c` (or `Sync_Status__c = 'Pending'` with a custom index).
3. **Scope:** start at 200; tune by measuring CPU/heap/callout payload; respect external bulk API limits.
4. **Execute:** transform → **one bulk callout per chunk** (callouts before DML) → upsert results/status with `Database.upsert(records, ExternalId__c, false)`.
5. **State:** `Database.Stateful` for counters only (not big lists).
6. **Errors:** per-record errors to a log object; `Database.RaisesPlatformEvents` + `BatchApexErrorEvent` trigger to capture chunk-level failures and Ids (`JobScope`).
7. **Idempotency:** upsert by External ID, status flags, watermark advanced **only** after a successful run in `finish`.
8. **Retry:** `finish` checks errors → `System.scheduleBatch` a retry batch for `Sync_Status__c = 'Failed'` after 30 minutes, with a max-attempts counter.
9. **Locking:** order by parent, avoid concurrent conflicting jobs, bypass heavy triggers via Custom Setting during sync.
10. **Monitoring:** run log + alerting; `AsyncApexJob` query in `finish`.
11. **Limits:** 500K / 200 = 2,500 execute calls — well within daily async limits; 50M QueryLocator cap is irrelevant at this volume.
12. **Testing:** HttpCalloutMock for success/failure, test data ≤ scope, assert logs and statuses.

**Tie to your experience:** This is your Data Cloud multi-org sync — narrate *your* actual numbers (scope, run time, error rates) and one problem you solved (e.g. row locks or heap in Stateful).

---

### Q63. [Advanced] Scenario: An external API (e.g. Zoho) rate-limits you (HTTP 429). How do you design retries?

**Answer:**
- **Classify errors:** retry 429/5xx/timeouts; **don't** retry 4xx validation errors (log and mark failed).
- **Back-off:** Queueable with `enqueueJob(job, delayMinutes)` (0–10 min) increasing per attempt; for longer waits, `System.scheduleBatch` or a scheduled sweeper.
- **Max attempts:** store `Retry_Count__c` on the record or in job state; after N attempts → `Failed` + alert.
- **Respect headers:** read `Retry-After` / rate-limit headers when provided.
- **Bulkify:** fewer, larger requests reduce rate consumption.
- **Finalizer:** guarantees a retry/log path even on uncatchable exceptions.
- **Idempotency:** use external IDs / idempotency keys so a retried POST doesn't create duplicates.

```apex
public void execute(QueueableContext ctx) {
    System.attachFinalizer(new RetryFinalizer(ids, attempt));
    HttpResponse res = ZohoClient.upsertContacts(ids);
    if (res.getStatusCode() == 429 || res.getStatusCode() >= 500) {
        if (attempt < MAX_ATTEMPTS) {
            System.enqueueJob(new ZohoPushJob(ids, attempt + 1), Math.min(10, attempt * 2));
        } else {
            SyncStatusService.markFailed(ids, 'Max retries: ' + res.getStatusCode());
        }
        return;
    }
    SyncStatusService.markSynced(ids, res);
}
```

(Finalizer then only handles unhandled exceptions, not the controlled retry path, to avoid double enqueue — remember only one child enqueue per async transaction.)

---

### Q64. [Advanced] Scenario: How do you make async processing idempotent?

**Answer:** Idempotent = running the same job twice yields the same result.
- **Upsert by External ID** instead of insert.
- **Status fields / processed flags** (`Sync_Status__c`, `Last_Synced_Hash__c`): skip unchanged records.
- **Unique keys** on log/child records (unique External ID field like `JobId_RecordId`) so duplicate inserts fail harmlessly.
- **Watermarks** with fixed upper bounds and advanced only on success.
- **Idempotency keys** on outbound API calls (where the external API supports them).
- **DuplicateSignature** for Queueables; check for running jobs before starting a batch.
- **Platform events:** events may be redelivered (retries) — design subscribers to tolerate duplicates.

---

### Q65. [Advanced] Scenario: A trigger enqueues a Queueable, but in bulk data loads you hit "Too many queueable jobs added to the queue: 2". What's wrong and how do you fix it?

**Answer:** The trigger is running in an **async context** (e.g. inside a batch or another Queueable, where only 1 enqueue is allowed) and enqueues per-record or multiple times (trigger invoked multiple times due to recursion, or per 200-record chunk of a Data Loader/Bulk API load within the same transaction).
**Fixes:** enqueue once per transaction (static flag + collect Ids across invocations), check `Limits.getQueueableJobs()`, skip enqueue when `System.isBatch()`/`System.isQueueable()` and let the batch handle it, or switch to Platform Event publish (PE triggers aggregate up to 2,000 events per invocation).

---

### Q66. [Advanced] Scenario: How do you log errors from async jobs when the transaction rolls back?

**Answer:** Log records inserted in a failing transaction get rolled back too. Options:
1. **Publish Immediately platform event** for errors (survives rollback) → subscriber inserts `Error_Log__c`.
2. **Transaction Finalizer** (Queueable) — runs after rollback in a new transaction.
3. **BatchApexErrorEvent** (Batch with `Database.RaisesPlatformEvents`).
4. **Partial-success DML** (`Database.update(list, false)`) so the transaction doesn't roll back, and log per-record errors.
5. Savepoints (`Database.setSavepoint()` / `Database.rollback(sp)`) to roll back business DML but keep logging after the rollback point.

---

### Q67. [Intermediate] Scenario: A user clicks a button that needs to do a callout and then update 5,000 records. How do you design it?

**Answer:** Don't do it synchronously (callout + DML + 10s CPU). Pattern: LWC calls Apex → enqueue Queueable (callout first) → Queueable processes results and either updates records (if within 10,000 DML rows and limits) or starts a Batch for the update → notify user via **platform event** (LWC subscribes with `lightning/empApi`) or custom notification. Return the job Id to the LWC immediately so the UI can show progress (polling `AsyncApexJob` via an Apex method).

---

### Q68. [Intermediate] Scenario: You must process records in strict order (e.g. financial transactions per account). How?

**Answer:** Async jobs don't guarantee global ordering. Options: a **single Queueable chain** that processes in `ORDER BY` sequence (one chain at a time, enforced with DuplicateSignature or a lock record); Batch with `ORDER BY` on QueryLocator (chunks process sequentially within one job); avoid parallel jobs touching the same accounts; platform events preserve order within a subscriber batch. Use `FOR UPDATE` on a per-account lock record if concurrent writers exist.

---

### Q69. [Advanced] Scenario: Your nightly batch started failing with "Apex heap size too large" after data growth. How do you debug and fix it?

**Answer:**
1. Check if the class implements `Database.Stateful` and accumulates collections (error lists, maps of Ids) → cap or write to a log object per chunk.
2. Reduce **scope size**; heap is per chunk (12 MB async).
3. Select only needed fields (long text fields are heavy); avoid `FIELDS(ALL)`-like patterns in dynamic SOQL.
4. Avoid building large JSON strings — stream per chunk, smaller payloads.
5. Free memory: `list.clear()`, set references to null after use.
6. Inspect with debug logs (`Limits.getHeapSize()` at checkpoints) and a test with production-like volumes in a Full sandbox.

---

### Q70. [Advanced] Scenario: How would you migrate a legacy design that uses @future in triggers to something more robust?

**Answer:**
- Replace `@future(callout=true)` with a **Queueable + Database.AllowsCallouts** enqueued once per transaction.
- Add a **Finalizer** for logging/retry; use **DuplicateSignature** to prevent storms on the same records.
- Add **status fields** and a scheduled **sweeper batch** for records stuck in `Pending`/`Failed`.
- Guard against async contexts (`System.isBatch()`, `System.isFuture()`) — the old future would have thrown when the trigger fired from a batch.
- Add tests with `HttpCalloutMock` for each response class.
- Consider **Platform Events / CDC** if multiple consumers need the change.

**Tie to your experience:** A natural place to talk about refactoring the Zoho integration and raising coverage to 90% with meaningful assertions.

---

## Quick Revision Cheat Sheet

| Item | Value |
|---|---|
| Daily async executions | 250,000 or 200 × user licenses (greater) |
| @future per txn | 50; none from future/batch |
| enqueueJob | 50 sync / 1 async per txn |
| Queueable chain depth | Unlimited (5 in DE/Trial); configurable via AsyncOptions (Winter '24+) |
| Queueable delay | 0–10 minutes |
| Finalizer retries | up to 5 consecutive re-enqueues of a failed job |
| Batch concurrent | 5 queued/active + 100 in flex queue (Holding) |
| Batch scope | default 200, max 2,000 (QueryLocator) |
| QueryLocator | 50M rows in batch start; Iterable → 50K SOQL rows |
| Scheduled jobs | 100 max |
| PE trigger batch | up to 2,000 events |
| PE RetryableException | up to 9 retries, then error state |
| Event retention | 72 hours (high-volume PE & CDC) |
| Async heap / CPU | 12 MB / 60 s |
