# Apex Rapid-Fire Q&A (Last-Minute Revision)

Short, accurate answers to the questions most often asked in quick-fire interview rounds for 3+ year Salesforce Developer roles. Read the night before or in the 30 minutes before the interview.

## Table of Contents

1. [Fundamentals (Q1–Q18)](#1-fundamentals)
2. [Triggers (Q19–Q32)](#2-triggers)
3. [SOQL / SOSL (Q33–Q46)](#3-soql--sosl)
4. [Asynchronous Apex (Q47–Q62)](#4-asynchronous-apex)
5. [Governor Limits (Q63–Q74)](#5-governor-limits)
6. [Security (Q75–Q86)](#6-security)
7. [Testing (Q87–Q98)](#7-testing)
8. [Design Patterns (Q99–Q108)](#8-design-patterns)
9. [Integration (Q109–Q120)](#9-integration)
10. [LWC ↔ Apex Interaction (Q121–Q130)](#10-lwc--apex-interaction)
11. [Deployment / DevOps (Q131–Q140)](#11-deployment--devops)

> Limits quoted are per-transaction **synchronous / asynchronous** unless stated otherwise. They're stable across recent releases, but Salesforce occasionally changes limits — check the "Execution Governors and Limits" doc if an interviewer pushes on an exact number.

---

## 1. Fundamentals

### Q1. [Beginner] What is Apex?
A strongly typed, object-oriented, Java-like language that runs on Salesforce servers in a multi-tenant environment. It's compiled and stored as metadata, and governor limits stop any one tenant from monopolising shared resources.

### Q2. [Beginner] Is Apex case-sensitive?
No. Keywords, variable names, class names, and sObject/field API names are case-insensitive. **But** String values compared with `equals()`, and Set/Map String keys, *are* case-sensitive (`==` on Strings is not).

### Q3. [Beginner] What are the primitive data types in Apex?
`Integer` (32-bit), `Long` (64-bit), `Double`, `Decimal` (arbitrary precision — used for currency), `String`, `Boolean`, `Date`, `Datetime`, `Time`, `Id`, `Blob`. Any uninitialized variable is `null`, including Integer and Boolean.

### Q4. [Beginner] List vs Set vs Map?
**List** — ordered, index-based, allows duplicates. **Set** — unordered, unique elements. **Map** — key→value pairs with unique keys. Use Map<Id, sObject> for quick lookups in bulk code.

### Q5. [Beginner] What is the default access modifier in Apex?
`private` (for methods and variables). Top-level classes must be declared `public` or `global`. `global` is needed for managed-package APIs, `@RestResource`, `webservice` methods and some interfaces.

### Q6. [Intermediate] `virtual` vs `abstract` class?
A `virtual` class can be instantiated and extended, and its virtual methods *may* be overridden. An `abstract` class can't be instantiated, and its abstract methods *must* be implemented by subclasses. Overriding requires the `override` keyword.

### Q7. [Beginner] Interface vs abstract class?
An interface has only method signatures (no state, no implementation). A class can implement **many** interfaces but extend only **one** class. Use interfaces for contracts like `Schedulable`, `Queueable`, `Comparable`, or your own strategy interfaces.

### Q8. [Intermediate] How long does a static variable live in Apex?
For **one transaction** only. It's shared by all code (and all trigger chunks) in that transaction, then reset. Statics are *not* kept across transactions or users — use Platform Cache, Custom Settings or records for that.

### Q9. [Intermediate] What do the safe navigation (`?.`) and null-coalescing (`??`) operators do?
`a?.b` returns null instead of throwing an NPE when `a` is null. `x ?? y` returns `y` when `x` is null (GA in Spring '24). Example: `String city = acc?.BillingCity ?? 'Unknown';`

### Q10. [Beginner] What types can a `switch` statement handle?
`Integer`, `Long`, `String`, sObject (type-matching, e.g. `when Account a`), and Enum. Use `when` values, `when null`, and `when else`. String matching in `switch` is case-sensitive.

### Q11. [Beginner] `insert` vs `Database.insert()`?
The `insert` statement is all-or-nothing and throws a `DmlException`. `Database.insert(records, false)` allows **partial success** and returns `List<Database.SaveResult>` to inspect. The Database methods also take an `AccessLevel` and `DMLOptions`.

### Q12. [Intermediate] How does `upsert` decide between insert and update?
It matches on the record `Id`, or on a specified **External ID** (or idLookup) field: `upsert records Account.Ext_Id__c;`. No match → insert. One match → update. Several matches → error (`DUPLICATE_EXTERNAL_ID`).

### Q13. [Intermediate] What does the `transient` keyword do?
It marks an instance variable to be **excluded from serialization** — the Visualforce view state, and the state Batch Apex saves between chunks with `Database.Stateful`. Use it for large or derived data you don't need to persist.

### Q14. [Beginner] What is a wrapper class?
A custom class that groups related data (e.g. an sObject + a Boolean `selected` flag, or a DTO for JSON). It's used for UI tables, JSON (de)serialization and Flow invocable inputs/outputs.

### Q15. [Intermediate] How do you create a class instance dynamically by name?
`Type t = Type.forName('MyStrategyImpl'); MyInterface obj = (MyInterface) t.newInstance();` — common with Custom Metadata-driven strategy/factory patterns. The class needs a public no-arg constructor.

### Q16. [Intermediate] How do you get or set an sObject field generically?
`record.get('Name')`, `record.put('Name', 'X')`, `record.getSObject('Account')`, `record.getSObjects('Contacts')`. For metadata use `Schema.SObjectType.Account.fields.getMap()`, or `Schema.describeSObjects(new List<String>{'Account'})`. Avoid calling `Schema.getGlobalDescribe()` repeatedly — it's expensive.

### Q17. [Beginner] What JSON methods does Apex provide?
`JSON.serialize(obj)`, `JSON.serializePretty`, `JSON.deserialize(str, Type.class)` (ignores unknown fields), `JSON.deserializeStrict` (fails on unknown fields), `JSON.deserializeUntyped` (→ `Map<String, Object>` / `List<Object>`), `JSONGenerator` and `JSONParser` for streaming.

### Q18. [Intermediate] Can a custom exception be named anything you like?
No. It must **extend `Exception`** and its name **must end with "Exception"**. It automatically gets the constructors `()`, `(String)`, `(Exception)` and `(String, Exception)`.

---

## 2. Triggers

### Q19. [Beginner] What are the trigger events?
`before insert`, `before update`, `before delete`, `after insert`, `after update`, `after delete`, `after undelete`. There is **no** before undelete.

### Q20. [Beginner] When do you use a before trigger vs an after trigger?
**Before:** validate data or change fields on the same records (no DML needed — values are saved automatically). **After:** you need the record Id or system fields, or you're working on related/other records (creating children, roll-ups, callouts via async).

### Q21. [Intermediate] Where are Trigger.new / old / newMap / oldMap available?
`new`: insert, update, undelete (editable only in **before**). `old`: update, delete. `newMap`: before update, after insert, after update, after undelete (**not** before insert — there are no Ids yet). `oldMap`: update, delete.

### Q22. [Intermediate] Name the useful trigger context variables.
`isExecuting`, `isBefore`, `isAfter`, `isInsert`, `isUpdate`, `isDelete`, `isUndelete`, `new`, `old`, `newMap`, `oldMap`, `operationType` (a `System.TriggerOperation` enum, e.g. `BEFORE_INSERT`), and `size`.

### Q23. [Intermediate] How many records does a trigger process at once?
Up to **200 per invocation**. A larger DML or API load runs the trigger in 200-record chunks **within the same transaction** (the limits are shared). Platform event triggers can get up to 2,000 events per batch.

### Q24. [Intermediate] How do you prevent trigger recursion?
Do same-record updates in before triggers, compare old vs new values so you only act on real changes, and use a static `Set<Id>` of processed records. Avoid a single static Boolean — it skips records after the first 200-record chunk.

### Q25. [Intermediate] Why "one trigger per object"?
The order in which several triggers on the same object/event run is **not guaranteed**. One trigger delegating to a handler class gives a predictable order, reusable and testable logic, and a central bypass switch.

### Q26. [Beginner] How do you show a validation error from a trigger?
Call `record.addError('message')` or `record.Field__c.addError('message')` on records in `Trigger.new` (or `Trigger.old` for delete). This stops the DML for that record. With all-or-none DML, the whole operation fails.

### Q27. [Intermediate] Can you make a callout from a trigger?
Not synchronously ("Callout from triggers are currently not supported"). Use `@future(callout=true)` or a Queueable that implements `Database.AllowsCallouts`, or publish a Platform Event.

### Q28. [Advanced] Give a short order of execution on save.
Load the record → system validation → **before-save flows** → **before triggers** → custom validation rules → duplicate rules → save (not committed) → **after triggers** → assignment rules → auto-response rules → workflow rules (field updates re-run before/after update triggers once) → escalation rules → **after-save flows** (and processes) → entitlement rules → roll-up summary / cross-object updates on parents → criteria-based sharing → commit → post-commit logic (emails, async jobs, outbound messages).

### Q29. [Intermediate] Which operations do NOT fire triggers?
Some examples: cascade deletes of master-detail children, mass changes some setup tools make (e.g. mass division transfers, some address/Territory changes), and hard deletes after emptying the Recycle Bin. Truncating a custom object also skips triggers. Always say: "check the 'Operations That Don't Invoke Triggers' doc."

### Q30. [Intermediate] Which triggers fire during a merge?
`before/after delete` on the losing records (with `MasterRecordId` set in `Trigger.old`) and `before/after update` on the master. There's no special "merge" event.

### Q31. [Advanced] What is a MIXED_DML_OPERATION error and how do you avoid it?
It happens when DML on setup objects (User, Group, GroupMember, PermissionSetAssignment, etc.) and non-setup objects is done in the same transaction. Fix: move one of them to async (`@future`/Queueable). In tests, wrap one of them in `System.runAs()`.

### Q32. [Intermediate] Can you change field values in an after trigger?
Not on `Trigger.new` — you get `FinalException: Record is read-only`. Either move the logic to a before trigger, or do a separate DML using `new Account(Id = a.Id, ...)` with a recursion guard.

---

## 3. SOQL / SOSL

### Q33. [Beginner] SOQL vs SOSL?
SOQL queries one object (plus its related objects) with exact filters → `List<sObject>`. SOSL is a text search across **multiple objects** using the search index → `List<List<sObject>>`. Use SOSL when you don't know which object or field holds the term.

### Q34. [Beginner] How do you query child-to-parent and parent-to-child?
Child→parent uses dot notation: `SELECT Account.Name FROM Contact` (custom: `Parent__r.Name`), up to 5 levels. Parent→child uses a subquery on the child relationship name: `SELECT Id, (SELECT Id FROM Contacts) FROM Account` (custom: `Children__r`).

### Q35. [Intermediate] Which aggregate functions does SOQL support?
`COUNT()`, `COUNT(field)`, `COUNT_DISTINCT`, `SUM`, `AVG`, `MIN`, `MAX`, with `GROUP BY`, `GROUP BY ROLLUP/CUBE` and `HAVING`. Results come back as `AggregateResult`. Use aliases or `expr0`, `expr1` to read them.

### Q36. [Intermediate] What does `FOR UPDATE` do?
It locks the returned records until the transaction ends, so other transactions trying to update them wait (and time out after about 10 seconds with "UNABLE_TO_LOCK_ROW"). It can't be combined with `ORDER BY`.

### Q37. [Intermediate] What does `ALL ROWS` do?
It includes deleted (Recycle Bin) and archived records in an Apex SOQL query: `SELECT Id FROM Account WHERE IsDeleted = true ALL ROWS`. It can't be used with `FOR UPDATE`.

### Q38. [Intermediate] What makes a query selective, and which fields are indexed by default?
A query is selective when a filter on an indexed field returns fewer rows than the optimizer's threshold. Indexed by default: `Id`, `Name`, `OwnerId`, `CreatedDate`, `SystemModstamp`, `RecordTypeId`, lookup/master-detail fields, External ID fields and Unique fields. Use the **Query Plan** tool to check. Negative filters (`!=`, `NOT IN`), leading `%` wildcards and comparisons with null are usually non-selective.

### Q39. [Intermediate] What are semi-joins and anti-joins?
Filtering by a subquery on Id/reference fields: `WHERE Id IN (SELECT AccountId FROM Opportunity WHERE IsWon = true)` is a semi-join. `NOT IN (...)` is an anti-join. Example: Accounts without Contacts → `WHERE Id NOT IN (SELECT AccountId FROM Contact)`.

### Q40. [Intermediate] How do you query polymorphic fields like `WhatId` / `OwnerId`?
Filter by type: `WHERE What.Type = 'Opportunity'`. Use `TYPEOF What WHEN Account THEN Name, Industry WHEN Opportunity THEN Amount END`. In Apex, check `record.WhatId.getSObjectType() == Account.SObjectType`.

### Q41. [Beginner] Give an example of SOSL in Apex.
`List<List<SObject>> r = [FIND :term IN ALL FIELDS RETURNING Account(Id, Name), Contact(Id, Email WHERE Email != null) LIMIT 50];` The search term must be at least 2 characters. Limits: 20 SOSL queries per transaction, 2,000 rows per query.

### Q42. [Intermediate] Static SOQL vs dynamic SOQL?
Static (`[SELECT ...]`) is checked at compile time and auto-binds variables. Dynamic (`Database.query(string)`) is built at runtime — flexible, but open to injection. Use bind variables or `Database.queryWithBinds(query, bindMap, AccessLevel)`, and whitelist field and object names.

### Q43. [Intermediate] What is the maximum OFFSET in SOQL?
**2,000** rows. For deeper pagination, use keyset pagination (`WHERE Id > :lastId ORDER BY Id LIMIT n`) or a `QueryLocator`/StandardSetController.

### Q44. [Intermediate] Why use a SOQL for loop (`for (Account a : [SELECT ...])`)?
It fetches records in batches of 200 behind the scenes, which keeps **heap** low on large result sets. It also avoids the "Aggregate query has too many rows for direct assignment" error when reading big child subqueries. It still counts toward the 50,000-row limit.

### Q45. [Beginner] Name some common date literals.
`TODAY`, `YESTERDAY`, `LAST_WEEK`, `THIS_MONTH`, `LAST_N_DAYS:30`, `NEXT_N_DAYS:7`, `THIS_FISCAL_YEAR`, `LAST_90_DAYS`. Example: `WHERE CreatedDate = LAST_N_DAYS:90`.

### Q46. [Intermediate] What do `toLabel()`, `FORMAT()` and `convertCurrency()` do?
`toLabel(StageName)` returns the translated picklist label. `FORMAT(Amount)` returns the value formatted for the user's locale. `convertCurrency(Amount)` converts to the user's currency (multi-currency orgs).

---

## 4. Asynchronous Apex

### Q47. [Beginner] What are the types of asynchronous Apex?
`@future` methods, Queueable Apex, Batch Apex, Schedulable Apex, and event-driven async (Platform Event / Change Data Capture triggers). Async transactions get higher limits: 200 SOQL, 12 MB heap, 60 s CPU.

### Q48. [Beginner] What are the restrictions on `@future` methods?
They must be `static void`. Parameters can only be primitives or collections of primitives (no sObjects, because the record could change before the method runs). You can't call a future method from another future method or from a batch. You can't monitor them with a job Id, and the order they run in isn't guaranteed. Limit: 50 per transaction.

### Q49. [Beginner] How do you make a callout from a future method?
Use `@future(callout=true)`. This is the classic way to call out from a trigger, because a trigger can't make a synchronous callout.

### Q50. [Intermediate] Queueable vs `@future`?
Queueable accepts non-primitive state (sObjects, custom classes) through member variables. `System.enqueueJob()` returns a job Id you can monitor in `AsyncApexJob`. It supports chaining and Finalizers. Prefer Queueable for new code. `@future` is simpler but has none of these features.

### Q51. [Intermediate] What are the chaining limits for Queueable?
From a running Queueable you can enqueue **one** child job. Chain depth is unlimited in production orgs (Developer and Trial orgs cap it at 5 including the parent). A synchronous transaction can enqueue up to 50 Queueables. With `AsyncOptions.MaximumQueueableStackDepth` you can set your own depth limit, and `AsyncInfo.getCurrentQueueableStackDepth()` returns the current depth.

### Q52. [Intermediate] What is a Transaction Finalizer?
A class that implements `System.Finalizer` and is attached with `System.attachFinalizer(new MyFinalizer())` inside a Queueable's `execute()`. Its `execute(FinalizerContext ctx)` runs after the job finishes, **even when the job hits an uncatchable limit exception**. Use `ctx.getResult()` (SUCCESS/UNHANDLED_EXCEPTION) and `ctx.getException()` to log the outcome or re-enqueue the job, up to 5 consecutive retries.

### Q53. [Beginner] What are the three methods of Batch Apex?
`start()` returns a `Database.QueryLocator` (up to 50 million records) or an `Iterable`. `execute(BatchableContext, List<sObject> scope)` runs once per chunk, and each chunk is its own transaction with fresh limits. `finish()` runs once at the end and is used for notifications or chaining.

### Q54. [Intermediate] What batch sizes are allowed, and what is the default?
The default is 200 and the maximum is **2,000** when `start()` returns a QueryLocator. With an `Iterable`, there's no hard maximum but it's still bound by limits. Use smaller sizes (for example 50) when each record triggers heavy logic or callouts.

### Q55. [Intermediate] What does `Database.Stateful` do?
It keeps instance variable values between `execute()` chunks (for example running totals or error lists for the `finish()` email). Without it, every chunk gets a fresh copy of the instance. The cost is that state is serialized after every chunk, so keep it small (counters and Ids, not big record lists).

### Q56. [Intermediate] How do you make callouts from Batch Apex?
Implement `Database.AllowsCallouts`. Each `execute()` can make up to 100 callouts (120 s cumulative timeout), so size the batch so that records × callouts per record ≤ 100.

### Q57. [Intermediate] How many batch jobs can be queued or running?
5 can be **active** (queued/processing) at once. Up to 100 more can wait in the **Apex Flex Queue** in `Holding` status, and you can reorder them with `FlexQueue.moveJobToFront()` and similar methods.

### Q58. [Intermediate] How do you chain batch jobs?
Call `Database.executeBatch(new NextBatch())` in `finish()`. You can also start a batch from a Queueable or Schedulable. A batch can't start another batch from `execute()`, and it can't call `@future` methods at all.

### Q59. [Beginner] How do you schedule Apex?
Implement `Schedulable` and call `System.schedule('Job Name', '0 0 2 * * ?', new MyScheduler())`. The cron format is Seconds Minutes Hours Day-of-month Month Day-of-week [Year]. Limit: 100 scheduled Apex jobs per org. `System.scheduleBatch()` schedules a batch to run once after N minutes.

### Q60. [Intermediate] Can a Schedulable make callouts directly?
No, synchronous callouts from a scheduled `execute()` aren't supported. Enqueue a Queueable that implements `Database.AllowsCallouts` (or start a batch with `AllowsCallouts`) from the scheduler.

### Q61. [Intermediate] How do you monitor and abort async jobs?
Query `AsyncApexJob` (Status, JobItemsProcessed, NumberOfErrors, ExtendedStatus) using the Id returned by `enqueueJob`/`executeBatch`. Scheduled jobs live in `CronTrigger`. Abort with `System.abortJob(jobId)`.

### Q62. [Advanced] Which async tool would you use to process 500K+ records nightly?
Use a Schedulable that starts a Batch, with a QueryLocator on a **selective** filter (for example `LastModifiedDate > :lastRun`, or a status flag). Make it `Database.Stateful` only for counters, use partial-success DML (`Database.update(list, false)`) and log errors, and send a summary email or chain the next stage in `finish()`. For external sync, split the callouts into Queueables with Finalizers so they can retry.

---

## 5. Governor Limits

### Q63. [Beginner] Why do governor limits exist?
Apex runs on shared multi-tenant infrastructure. Limits stop any one tenant's code from taking too much CPU, memory or database capacity. Most of them are **hard** exceptions (`System.LimitException`) that you can't catch.

### Q64. [Beginner] What are the key per-transaction limits (sync / async)?
SOQL queries 100/200. Rows retrieved 50,000. DML statements 150. DML rows 10,000. CPU time 10 s/60 s. Heap 6 MB/12 MB. Callouts 100 (120 s total). SOSL 20. Future calls 50 (none from a future or batch context). Queueables enqueued 50 (1 from async). Emails sent with `sendEmail` 10 calls.

### Q65. [Beginner] How do you check limit usage at runtime?
Use the `Limits` class: `Limits.getQueries()` / `Limits.getLimitQueries()`, `Limits.getDmlRows()`, `Limits.getCpuTime()`, `Limits.getHeapSize()`. This is useful for defensive checks before an expensive operation.

### Q66. [Beginner] What is bulkification?
Writing code so it works the same for 1 record or 200: no SOQL or DML inside loops, collect Ids into Sets, query once into Maps, and do a single DML on a List. Triggers receive up to 200 records per chunk.

### Q67. [Intermediate] How do you fix "Too many SOQL queries: 101"?
Move queries out of loops. Use parent-child subqueries and Maps. Cache repeated lookups in static variables (or Platform Cache). Check for recursive triggers re-running queries. Move heavy work to async, which allows 200.

### Q68. [Intermediate] How do you reduce CPU time?
Avoid nested loops (use Map lookups), skip unnecessary `Describe` calls in loops (cache them), add trigger recursion guards, avoid heavy string concatenation and JSON serialization in loops, and move work to async. Note: time spent waiting on the database (SOQL/DML) isn't counted in CPU time.

### Q69. [Intermediate] How do you avoid heap size errors?
Use SOQL for loops instead of loading everything into a List, query only the fields you need, clear large collections when you're done with them (`list = null` or `clear()`), avoid keeping big state in `Database.Stateful`, and process in Batch chunks.

### Q70. [Intermediate] What is the 10,000 DML rows limit, and how do you handle more?
A single transaction can insert/update/delete at most 10,000 records in total. For more, use Batch Apex (each chunk gets fresh limits) or chained Queueables. Bulk API is an option for external loads.

### Q71. [Intermediate] Is there a limit on the number of records a trigger receives?
Triggers run in chunks of 200 records. A DML on 1,000 records fires the trigger 5 times **in the same transaction**, so the limits add up across the chunks. Bulk API 2.0 loads also come in chunks of 200 per trigger invocation.

### Q72. [Advanced] What are the limits on Platform Events published from Apex?
`EventBus.publish()` counts toward DML statements (each call is one DML statement). Publish-after-commit events are only sent if the transaction commits. There are also org-level hourly publishing and daily delivery allocations that depend on edition and add-ons, so check them with `OrgLimits` or the `/limits` REST resource.

### Q73. [Intermediate] Which limits are per-org rather than per-transaction?
Async Apex executions in 24 h (250,000 or 200 × user licenses, whichever is greater), 100 scheduled jobs, 5 active batch jobs + 100 in the flex queue, daily API request allocation, data/file storage, and Platform Event allocations. You can read many of them with `System.OrgLimits.getMap()`.

### Q74. [Advanced] Do managed packages share governor limits with your code?
Mostly no for **certified (AppExchange) managed packages**: each certified namespace gets its own count for most per-transaction limits (SOQL, DML, etc.). But some limits are **shared across all namespaces** in the transaction, including CPU time, heap size, maximum transaction execution time and the number of unique namespaces. Uncertified packages share everything with your code. Debug logs show limit usage per namespace.

---

## 6. Security

### Q75. [Beginner] Does Apex respect user permissions by default?
No. Apex runs in **system mode** by default and ignores object permissions, FLS and (unless `with sharing` is used) record sharing. You have to opt in to enforcement with sharing keywords, `WITH USER_MODE` / `AccessLevel.USER_MODE`, or `Security.stripInaccessible`.

### Q76. [Beginner] `with sharing` vs `without sharing` vs `inherited sharing`?
`with sharing` enforces the running user's record-level sharing. `without sharing` ignores it. `inherited sharing` uses the caller's mode, and runs as `with sharing` when it's the entry point (for example an LWC controller). A class with **no keyword** inherits from its caller but defaults to without sharing as an entry point, so always declare one.

### Q77. [Intermediate] Does `with sharing` enforce CRUD and FLS?
No, it only enforces **record-level** sharing (OWD, roles, sharing rules). Object and field permissions need `WITH USER_MODE`, `Security.stripInaccessible()`, or `Schema` describe checks.

### Q78. [Intermediate] What does `WITH USER_MODE` do, and how is it different from `WITH SECURITY_ENFORCED`?
`WITH USER_MODE` enforces sharing, CRUD and FLS for the running user across the whole query, including WHERE/ORDER BY fields and polymorphic fields. It reports **all** inaccessible fields via `QueryException.getInaccessibleFields()`. `WITH SECURITY_ENFORCED` only checks SELECT-clause fields, doesn't enforce sharing, and throws on the first failure. Salesforce recommends USER_MODE.

### Q79. [Intermediate] How do you run DML in user mode?
`insert as user records;`, `update as user records;` (also `as system`), or `Database.insert(records, AccessLevel.USER_MODE)`. For dynamic SOQL: `Database.query(q, AccessLevel.USER_MODE)` or `Database.queryWithBinds(q, binds, AccessLevel.USER_MODE)`.

### Q80. [Intermediate] What does `Security.stripInaccessible()` do?
`SObjectAccessDecision d = Security.stripInaccessible(AccessType.READABLE, records);` returns copies of the records with fields the user can't access removed, instead of throwing. Use `d.getRecords()` and `d.getRemovedFields()`. This is good for "graceful degradation" in controllers and for sanitising input before DML (`AccessType.CREATABLE` / `UPDATABLE`).

### Q81. [Intermediate] How do you check CRUD/FLS manually?
`Schema.sObjectType.Account.isAccessible()` / `isCreateable()` / `isUpdateable()` / `isDeletable()`, and for fields `Schema.sObjectType.Account.fields.Industry.isAccessible()`. This is verbose and error-prone across 20+ controllers, which is why most teams now standardise on USER_MODE plus stripInaccessible.

### Q82. [Intermediate] How do you prevent SOQL injection?
Use static SOQL or bind variables (`:var`, `Database.queryWithBinds`). Whitelist object and field names against `Schema` describe results. If you really have to concatenate, use `String.escapeSingleQuotes()`. Never concatenate raw user input into a WHERE clause.

### Q83. [Intermediate] How do you avoid XSS in Visualforce/LWC?
LWC escapes template bindings automatically, so avoid `lwc:dom="manual"` + `innerHTML` with untrusted data. In Visualforce, avoid `escape="false"` and use `JSENCODE`, `HTMLENCODE` and `URLENCODE` in the right context. Lightning Web Security / Locker add isolation between namespaces.

### Q84. [Intermediate] How should credentials for an external API (for example Zoho) be stored?
In **Named Credentials** + **External Credentials** (OAuth 2.0, JWT, custom headers) and referenced as `callout:Zoho_API/...`. Access is granted through permission sets on the External Credential principal. Never put secrets in code, Custom Labels or plain custom settings. Protected custom metadata/settings are only acceptable inside managed packages.

### Q85. [Advanced] What does `System.runAs()` do and not do?
It can only be used in test methods. It enforces the user's **record sharing**, but **not** CRUD/FLS for system-mode code. It also lets you avoid mixed DML in tests. It doesn't reset governor limits. To test FLS, combine runAs with code that uses USER_MODE.

### Q86. [Advanced] What is Apex Managed Sharing?
Creating share records programmatically (`AccountShare`, `MyObj__Share`) with `RowCause` set to an Apex sharing reason (custom objects only). This gives access that survives owner changes. Records with `RowCause = Manual` are deleted when the owner changes. The code must run `without sharing` (or as a user who has permission) to insert share rows.

---

## 7. Testing

### Q87. [Beginner] What code coverage does Salesforce require?
At least **75%** org-wide for production deploys, and every trigger needs *some* coverage (at least 1%). Coverage isn't the goal, though: assert behaviour. Many teams aim for 85–90%+ with meaningful asserts.

### Q88. [Beginner] What does `@isTest(SeeAllData=true)` do and why avoid it?
It lets tests see existing org data. Avoid it: tests become dependent on the org's data and break between sandboxes and production. Create data in the test (or `@TestSetup`). Some objects (User, Profile, RecordType, Organization, standard Pricebook Id via `Test.getStandardPricebookId()`) are visible without it.

### Q89. [Beginner] What do `Test.startTest()` and `Test.stopTest()` do?
Code between them gets a **fresh set of governor limits**. `stopTest()` also forces all async work queued since `startTest()` (future, Queueable, batch, scheduled) to run **synchronously**, so you can assert its results straight after.

### Q90. [Beginner] What is `@TestSetup`?
A method that runs once per test class. Each test method gets its own rolled-back copy of the data it creates. It cuts repeated setup time. It isn't available when the class uses `SeeAllData=true`.

### Q91. [Intermediate] Which assertion API should you use in 2026?
The `Assert` class (Winter '23+): `Assert.areEqual(expected, actual, msg)`, `Assert.isTrue`, `Assert.isNotNull`, `Assert.isInstanceOfType`, `Assert.fail('Expected exception')`. `System.assertEquals` still works, but `Assert` reads better and is the recommended API.

### Q92. [Intermediate] How do you test HTTP callouts?
Implement `HttpCalloutMock` (`respond(HttpRequest)`) and register it with `Test.setMock(HttpCalloutMock.class, new MyMock())` before the call. Use `StaticResourceCalloutMock` / `MultiStaticResourceCalloutMock` for canned responses. Tests can't make real callouts; they fail with an exception.

### Q93. [Intermediate] How do you test an exception path?
```apex
try { svc.doWork(null); Assert.fail('Expected exception'); }
catch (MyService.ValidationException e) { Assert.isTrue(e.getMessage().contains('required')); }
```
To force DML failures, insert records that break a validation rule or a required field.

### Q94. [Intermediate] How do you test a Batch job?
Insert no more test records than the batch size, because a test can run only **one** `execute()` chunk. Then call `Database.executeBatch(new MyBatch(), 200)` inside `startTest/stopTest`, and query and assert after `stopTest()`. To cover `finish()`-chained batches, assert on the side effects of the first batch. The chained job doesn't run in the test.

### Q95. [Intermediate] How do you test a Schedulable?
Inside `startTest/stopTest`, call `System.schedule('Test', cron, new MyScheduler())`. After `stopTest()`, query `CronTrigger` for `NextFireTime`/state. The scheduled `execute()` runs at `stopTest()`, but anything *it* enqueues (for example a batch) doesn't run, so call `new MyScheduler().execute(null)` directly to cover the logic.

### Q96. [Intermediate] How do you test code as a different user, or with specific permissions?
Create a User with a minimal-access profile, assign a Permission Set (`insert new PermissionSetAssignment(...)`), then wrap the call in `System.runAs(u) { ... }`. Use USER_MODE in the code under test, so missing FLS actually causes an error you can assert.

### Q97. [Advanced] What is the Stub API, and when would you use it?
`Test.createStub(Type, System.StubProvider)` creates a mock implementation of a non-static class at runtime, so you can unit-test a service without DML or callouts in its dependencies. It's often used together with dependency injection (constructor or factory). Limits: it can't stub static methods, constructors, or system classes.

### Q98. [Intermediate] How did you reach 90% coverage across 20+ controllers without "coverage-only" tests?
A shared `TestDataFactory`, one test class per controller covering the positive, negative/exception and bulk (200 records) paths, `runAs` tests for permission paths, `HttpCalloutMock` for integrations, and `Assert` on outputs and DB state, not just "no exception". CI runs `sf apex run test --code-coverage` on every PR to stop coverage from slipping.

---

## 8. Design Patterns

### Q99. [Beginner] What is the Trigger Handler pattern?
One trigger per object with no logic in it: `trigger AccountTrigger on Account (before insert, ...) { new AccountTriggerHandler().run(); }`. The handler sends each context to a method (`beforeInsert`, `afterUpdate`...). This gives predictable order, a single place for bypass and recursion control, and code you can test.

### Q100. [Intermediate] How do you implement a trigger bypass?
Use a static `Set<String>` of bypassed handlers (`TriggerHandler.bypass('AccountTriggerHandler')`) for code paths, plus a Custom Metadata/Hierarchy Custom Setting flag (for example `Bypass_Triggers__c`) checked in `run()` for data loads and integration users.

### Q101. [Intermediate] What layers does the Separation of Concerns / fflib (Apex Enterprise Patterns) approach use?
**Service** (business operations, transaction boundary), **Domain** (object-specific logic and validation, called from triggers), **Selector** (all SOQL for an object, with consistent fields and security), and **Unit of Work** (collects DML and commits it in the right order in one go).

### Q102. [Intermediate] What is the Unit of Work pattern?
You register new, dirty and deleted records (with parent/child relationships) during the logic, then call `commitWork()` once. It does bulk DML in dependency order inside a savepoint and rolls back on failure. This cuts DML statements and avoids partial commits.

### Q103. [Beginner] How do you implement a Singleton in Apex?
A `private static` instance, a private constructor, and `public static X getInstance() { if (instance == null) instance = new X(); return instance; }`. It only lasts for **one transaction** (statics reset per transaction). It's useful for caching describe results or config.

### Q104. [Intermediate] Where do you use the Strategy pattern in Apex?
When behaviour changes by type, for example different pricing or sync logic per org or region. Define an interface `SyncStrategy { void sync(List<SObject> recs); }`, then pick the implementation at runtime from Custom Metadata with `Type.forName(cmd.Class_Name__c).newInstance()`. This avoids big if/else chains and lets admins change behaviour without a deploy.

### Q105. [Intermediate] What is the Factory pattern, and where do you use it?
A class that creates objects so callers don't hard-code concrete types. In Apex it's used for `TestDataFactory` and for dependency injection (`ServiceFactory.newInstance(IAccountService.class)`) so tests can swap in mocks or stubs.

### Q106. [Intermediate] What is dependency injection in Apex?
Passing dependencies (selectors, HTTP clients) into a class through its constructor or a `@TestVisible` setter instead of creating them inside the class. Tests inject mocks (Stub API or hand-written fakes) so they don't need DML or callouts.

### Q107. [Advanced] How do you design for 20+ controllers that all need FLS, error handling and logging?
A base or utility layer: Selectors that always query `WITH USER_MODE`, a shared `AuraHandledException` wrapper that logs the real error (Platform Event or custom log object) and returns a safe message, and `inherited sharing` / `with sharing` on every controller. Controllers stay thin and delegate to Services.

### Q108. [Intermediate] Why use Custom Metadata Types for configuration?
They're deployable metadata (they move with the code), cached, and **don't count against SOQL limits** when read with `getAll()`/`getInstance()`. Admins can edit them without a deploy. They're good for endpoints, field mappings (for example Zoho field ↔ SF field), feature toggles and strategy class names.

---

## 9. Integration

### Q109. [Beginner] What is a Named Credential?
Setup metadata that holds an endpoint URL plus its authentication (via an External Credential). Apex calls `req.setEndpoint('callout:Zoho_API/crm/v2/Leads')`, and the platform handles the auth headers and token refresh. No Remote Site Setting is needed.

### Q110. [Beginner] Show a basic HTTP callout.
```apex
HttpRequest req = new HttpRequest();
req.setEndpoint('callout:Zoho_API/crm/v2/Leads'); req.setMethod('GET'); req.setTimeout(20000);
HttpResponse res = new Http().send(req);
if (res.getStatusCode() == 200) { Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody()); }
```

### Q111. [Intermediate] What are the callout limits?
100 callouts per transaction, with a default timeout of 10 s each. The maximum per callout is 120 s, and that's also the maximum total for the transaction. Request/response size is 6 MB sync / 12 MB async. You can't call out after uncommitted DML in the same transaction ("You have uncommitted work pending"), so do the callouts first or move them to async.

### Q112. [Intermediate] How do you fix "You have uncommitted work pending. Please commit or rollback before calling out"?
Do all callouts **before** any DML, or move the callout to `@future(callout=true)` / a Queueable with `Database.AllowsCallouts`. A savepoint doesn't help; any pending DML blocks the callout.

### Q113. [Intermediate] How do you expose an Apex REST API?
`@RestResource(urlMapping='/sync/*') global with sharing class SyncApi { @HttpPost global static Response doPost() { RestRequest req = RestContext.request; ... } }`. The endpoint is `/services/apexrest/sync/`. It's secured by the caller's OAuth session and profile/permission set access to the class.

### Q114. [Intermediate] How do you handle JSON in Apex?
Typed: `MyDto d = (MyDto) JSON.deserialize(body, MyDto.class);`. Untyped: `JSON.deserializeUntyped` → `Map<String, Object>`. Serialise with `JSON.serialize(obj, true)` (suppress nulls). For reserved words in keys (for example `"type"`, `"date"`), use untyped maps or `replace` before deserialising, or a `JSONParser`.

### Q115. [Intermediate] How do you handle retries and failures in an outbound integration?
Use a Queueable with `AllowsCallouts` + a **Finalizer** or a retry counter in a custom log object. Use exponential backoff by re-enqueuing with a delay (`System.enqueueJob(job, delayInMinutes)`, 0–10 minutes). Make the operations idempotent (upsert on an External Id). Mark records as `Sync_Status__c = 'Failed'` and alert after N attempts.

### Q116. [Intermediate] Why use External Ids and upsert in integrations?
`upsert records Zoho_Id__c;` matches on the external system's key, so you don't need to query Salesforce Ids first. It's idempotent on retries and avoids duplicates. It also lets you set lookups by external Id: `new Contact(Account = new Account(Zoho_Id__c = 'Z123'))`.

### Q117. [Intermediate] Platform Events vs Change Data Capture?
**Platform Events** are custom event schemas you publish yourself (Apex, Flow, API) for decoupled, event-driven messaging. **CDC** is published automatically by Salesforce when records are created, updated, deleted or undeleted (with the changed fields in `ChangeEventHeader`). Use it to replicate Salesforce data to external systems. Both are subscribed to through Apex triggers, Flows, the Pub/Sub API, or CometD.

### Q118. [Intermediate] Publish Immediately vs Publish After Commit?
A Platform Event setting. **Publish After Commit** only sends the event if the transaction succeeds; use it for "record changed" notifications. **Publish Immediately** sends it even if the transaction rolls back; use it for logging and error events that must survive a rollback.

### Q119. [Advanced] How do you sync data across multiple Salesforce orgs (or with Data Cloud)?
Options: CDC/Platform Events + middleware or the Pub/Sub API, Salesforce Connect (cross-org adapter, OData) for virtual access, Apex REST/Composite API between orgs using Named Credentials, or **Data Cloud** ingesting each org through the CRM connector into data streams, with identity resolution building a unified profile. Key points: idempotency via External Ids, conflict rules (last-write-wins or source of truth per field), and loop prevention (don't re-sync a change that came from the sync user).

### Q120. [Intermediate] What is the Composite API, and why use it?
`/services/data/vXX.X/composite` runs up to 25 subrequests in one call, can reference earlier results (`@{refAccount.id}`), and supports `allOrNone`. `composite/sobjects` handles up to 200 records per call. It saves API calls and round trips in both inbound and org-to-org integrations.

---

## 10. LWC ↔ Apex Interaction

### Q121. [Beginner] How do you make an Apex method callable from LWC?
It has to be `@AuraEnabled` and `public` or `global` `static`, in a class that declares its sharing (for example `with sharing`). Import it with `import getAccounts from '@salesforce/apex/AccountController.getAccounts';`.

### Q122. [Beginner] What does `cacheable=true` do?
`@AuraEnabled(cacheable=true)` stores the result in the Lightning Data Service client cache. It's **required** for `@wire`. The method **can't do DML** (you get an exception). Use `refreshApex()` to refresh the cached data.

### Q123. [Beginner] `@wire` vs imperative Apex calls?
`@wire` is reactive: it runs automatically and re-runs when `$`-prefixed parameters change, and it needs `cacheable=true`. Imperative calls (`getAccounts({...}).then().catch()` or `await`) run when you call them, for example on a button click, and they're **required for DML** methods.

### Q124. [Intermediate] How do you refresh wired data after an update?
Keep the whole wired result (`@wire(getAccounts) wiredResult;`), then call `await refreshApex(this.wiredResult)`. For records changed through LDS/UI API, use `notifyRecordUpdateAvailable(recordIds)` (it replaces the deprecated `getRecordNotifyChange`) so LDS caches update.

### Q125. [Intermediate] How do you return errors from Apex to LWC?
Throw `AuraHandledException`. Its message reaches the client in `error.body.message`. Set it with `e.setMessage()` or the constructor. Other exceptions reach the client as a generic message. Log the real stack trace on the server and send the user a safe message.

### Q126. [Intermediate] How do you pass complex data from LWC to Apex?
Pass a plain JS object whose keys match an Apex class with `@AuraEnabled` public properties, or a `List`/`Map`, or an sObject (`{ sobjectType: 'Account', Name: 'X' }`). Or send a JSON string and `JSON.deserialize` it in Apex. Parameter names must match exactly.

### Q127. [Intermediate] How do you enforce security in an `@AuraEnabled` controller?
`with sharing` on the class, `WITH USER_MODE` on queries, `as user` DML or `stripInaccessible` on input records, validate and whitelist all parameters (never trust client input), and give the Apex class access only through permission sets.

### Q128. [Intermediate] When would you use LDS / UI API instead of Apex?
For single-record CRUD and record forms (`lightning-record-form`, `getRecord`, `updateRecord`): no Apex to write or test, FLS and sharing are handled automatically, and the cache is shared across components. Use Apex for complex queries, aggregates, multi-object transactions and callouts.

### Q129. [Advanced] How do you handle large data volumes in an LWC data table?
Server-side pagination with keyset (`WHERE Id > :lastId ORDER BY Id LIMIT :size`) or `OFFSET` (up to 2,000), infinite loading (`enable-infinite-loading` + `onloadmore`), only the fields you need, and `cacheable=true` with the page parameters in the wire. Don't send 50K rows to the client.

### Q130. [Intermediate] How does an LWC react to server-side events (for example a sync finishing)?
Subscribe to a Platform Event with `lightning/empApi` (`subscribe('/event/Sync_Complete__e', -1, callback)`) or to CDC (`/data/AccountChangeEvent`). Publish the event from the Queueable/Batch `finish()` and refresh the data in the callback.

---

## 11. Deployment / DevOps

### Q131. [Beginner] Which ways can you deploy Apex to production?
Change Sets, Salesforce CLI (`sf project deploy start`), Metadata API tools, DevOps Center, unlocked/managed packages, and third-party CI/CD tools (Copado, Gearset, Flosum, AutoRABIT). Apex can't be edited directly in production.

### Q132. [Beginner] Which test levels can you choose during deployment?
`NoTestRun` (non-production only, or for deploys without Apex), `RunSpecifiedTests` (each class and trigger in the package needs 75%), `RunLocalTests` (the default for production when Apex is included: all tests except managed package tests), and `RunAllTestsInOrg`.

### Q133. [Intermediate] What is a quick deploy?
Validate first (`sf project deploy validate`, or validate a change set). If the validation passes with tests within the last **10 days**, run `sf project deploy quick --job-id <id>` to deploy without running the tests again. This keeps release windows short.

### Q134. [Intermediate] What is a scratch org and when do you use one?
A temporary, source-driven org (1–30 days) created from a `project-scratch-def.json` by a Dev Hub. It's used for feature development and CI test runs with packaging. Sandboxes (Developer, Developer Pro, Partial Copy, Full) are long-lived copies of production metadata (and data, for Partial and Full).

### Q135. [Intermediate] Unlocked packages vs org-based (unpackaged) development?
Unlocked packages group metadata into versioned, installable modules with dependencies, which gives clear ownership and lets you roll back by installing an earlier version. Org-based development deploys loose metadata with change sets or the CLI. It's simpler, but the org itself is the source of truth.

### Q136. [Intermediate] How do you handle environment-specific values (endpoints, IDs) across orgs?
Named Credentials (a different URL per org), Custom Metadata with records set per environment, or Custom Settings. Never hard-code record Ids (query by DeveloperName). CLI string replacements (`replacements` in `sfdx-project.json`) can swap values at deploy time.

### Q137. [Intermediate] What does a typical Salesforce CI pipeline look like?
On PR: static analysis (Salesforce Code Analyzer / PMD), validate the deploy against a sandbox with `RunLocalTests` or specified tests, and a coverage gate. On merge: deploy to QA/UAT. For the release: validate in production, then quick deploy. Source lives in Git (SFDX format), and destructive changes go in `destructiveChanges.xml`.

### Q138. [Intermediate] How do you delete metadata (for example an Apex class) from production?
Deploy with a `destructiveChanges.xml` (or `destructiveChangesPre/Post.xml`) manifest and an empty `package.xml`, for example `sf project deploy start --manifest package.xml --post-destructive-changes destructiveChanges.xml`. Production also needs tests to run and coverage to pass. Change sets can't delete metadata.

### Q139. [Intermediate] Why might tests pass in a sandbox but fail during production deployment?
`SeeAllData` dependence, hard-coded Ids, different validation rules, flows, duplicate rules or required fields in production, missing permission set assignments, picklist values, active triggers from managed packages, or org-wide coverage falling below 75% when all local tests run.

### Q140. [Advanced] What are the API version considerations for Apex classes?
Each class and trigger stores an `apiVersion` in its `-meta.xml`, which controls versioned behaviour (for example some security defaults and SOQL features). Keep them reasonably current, upgrade them in bulk with regression tests, and match `sourceApiVersion` in `sfdx-project.json`. Some features only work when the class's API version is at or above the version that introduced them.

---
