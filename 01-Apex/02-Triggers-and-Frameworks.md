# Apex Triggers & Trigger Frameworks – Interview Q&A (3+ Years Level)

Trigger questions and answers covering context, recursion, frameworks, bypass, order of execution, and full coding scenarios.

## Table of Contents

1. [Trigger Basics & Context Variables](#1-trigger-basics--context-variables) (Q1–Q12)
2. [Recursion Control](#2-recursion-control) (Q13–Q18)
3. [Trigger Handler Frameworks](#3-trigger-handler-frameworks) (Q19–Q27)
4. [Bypass Mechanisms](#4-bypass-mechanisms) (Q28–Q32)
5. [Bulkification & Mixed DML](#5-bulkification--mixed-dml) (Q33–Q39)
6. [Order of Execution (Full Detail)](#6-order-of-execution-full-detail) (Q40–Q47)
7. [addError, Undelete & Edge Cases](#7-adderror-undelete--edge-cases) (Q48–Q54)
8. [Coding Scenarios](#8-coding-scenarios) (Q55–Q68)

---

## 1. Trigger Basics & Context Variables

### Q1. [Basic] What is a trigger and what events can it run on?

A trigger is Apex code that runs before or after DML on a record. The events are:
`before insert`, `before update`, `before delete`, `after insert`, `after update`, `after delete`, `after undelete`.

```apex
trigger ContactTrigger on Contact (before insert, before update, before delete,
                                   after insert, after update, after delete, after undelete) {
    new ContactTriggerHandler().run();
}
```

There is **no `before undelete`**.

Triggers fire for DML from any source: UI, API, Apex, Data Loader, flows, and Bulk API. Some operations **don't** fire triggers. Examples: cascade deletes of child records in a master-detail relationship (the children's delete triggers don't fire), mass address updates, mass division transfers, renaming or replacing picklist values, and changing a custom field's data type. The docs list them in "Operations That Don't Invoke Triggers".

---

### Q2. [Basic] List the trigger context variables.

| Variable | Meaning |
|---|---|
| `Trigger.isExecuting` | `true` if the current context is a trigger (useful in shared classes) |
| `Trigger.isInsert / isUpdate / isDelete / isUndelete` | Operation |
| `Trigger.isBefore / isAfter` | Timing |
| `Trigger.new` | `List<sObject>` of new versions |
| `Trigger.newMap` | `Map<Id, sObject>` of new versions |
| `Trigger.old` | `List<sObject>` of old versions |
| `Trigger.oldMap` | `Map<Id, sObject>` of old versions |
| `Trigger.operationType` | `System.TriggerOperation` enum: `BEFORE_INSERT`, `AFTER_UPDATE`, etc. |
| `Trigger.size` | Total number of records in this trigger invocation, old and new |

---

### Q3. [Intermediate] Which context variables are available in which events?

| Event | `new` | `newMap` | `old` | `oldMap` |
|---|---|---|---|---|
| before insert | Yes (editable) | **No** (no Ids yet) | No | No |
| after insert | Yes (read-only) | Yes | No | No |
| before update | Yes (editable) | Yes | Yes | Yes |
| after update | Yes (read-only) | Yes | Yes | Yes |
| before delete | **No** | No | Yes | Yes |
| after delete | No | No | Yes | Yes |
| after undelete | Yes (read-only) | Yes | No | No |

Memory aid: `newMap` needs Ids, so it doesn't exist in before insert. `old` exists only where a previous version exists (update and delete).

---

### Q4. [Intermediate] What are the read-only rules for trigger records?

- In **before** triggers you can change field values on `Trigger.new` directly. The change is saved with no extra DML.
- In **after** triggers, `Trigger.new` records are **read-only**. Assigning a field throws `System.FinalException: Record is read-only`.
- `Trigger.old` is **always** read-only.
- You **can't** run DML (update or delete) on the same records in `Trigger.new` during a **before** trigger. For example, `update Trigger.new` in before update throws an error. Deleting the record being inserted is also not allowed.
- To change the same records after save (for example, when you need the Id or an autonumber value), do DML on **new instances**: `new Account(Id = a.Id, Field__c = ...)`. Guard this against recursion.

```apex
// after insert: build fresh instances
List<Account> toUpdate = new List<Account>();
for (Account a : (List<Account>) Trigger.new) {
    toUpdate.add(new Account(Id = a.Id, Account_Code__c = 'ACC-' + a.AutoNumber__c));
}
update toUpdate; // fires update triggers, so you need a recursion guard
```

---

### Q5. [Basic] When do you use before vs after triggers?

**Before triggers:**
- Validate data and call `addError`.
- Set or default fields on the **same** record. This is cheaper because no DML is needed.
- Note that the Id is not yet available on insert.

**After triggers:**
- You need the record **Id** or system fields (`CreatedDate`, autonumber, roll-up values).
- Create, update, or delete **related** records (children, parents, Tasks).
- Callouts (via async), platform events, sharing records (`__Share` needs the Id).

Rule: **same-record field updates belong in before. Related-record work belongs in after.**

---

### Q6. [Intermediate] Why does `Trigger.new` in before insert not have Ids, and how do you correlate records?

In before insert the records are not yet saved, so `Id` is null. To relate them to other data, use **list index position** or a **natural key** (for example email or an external Id). In after insert, use `Trigger.newMap`.

---

### Q7. [Basic] What is `Trigger.size` and the chunk size for triggers?

Triggers process records in **chunks of 200**. If 1,000 records are inserted in one DML call (for example through the API or Data Loader), the trigger runs 5 times, each with up to 200 records, **in the same transaction**. Governor limits are shared across all chunks, and static variables persist across chunks.

(Bulk API jobs split data into batches, and each batch is its own transaction. Within a batch, triggers still see chunks of 200.)

**Tie to your experience:** When the Data Cloud sync batch updates 200 records per execute, the trigger runs once per execute. With a scope of 2,000, it runs 10 times in one transaction, so trigger code must be efficient with limits.

---

### Q8. [Intermediate] What does `Trigger.isExecuting` let you do?

It tells a shared utility class whether it is running inside a trigger. Example: a service called from LWC and from a trigger can skip `update` on records already being saved in a before trigger, or avoid starting a future call from a future context.

```apex
if (Trigger.isExecuting && Trigger.isBefore) {
    // records will be saved automatically
} else {
    update records;
}
```

Related: `System.isFuture()`, `System.isBatch()`, `System.isQueueable()`, `System.isScheduled()`.

---

### Q9. [Intermediate] Why use `Trigger.operationType` with a switch?

It replaces nested `if (Trigger.isBefore && Trigger.isInsert)` checks with one readable switch on an enum, and the compiler catches invalid values.

```apex
switch on Trigger.operationType {
    when BEFORE_INSERT  { handler.onBeforeInsert(Trigger.new); }
    when BEFORE_UPDATE  { handler.onBeforeUpdate(Trigger.new, Trigger.oldMap); }
    when BEFORE_DELETE  { handler.onBeforeDelete(Trigger.old, Trigger.oldMap); }
    when AFTER_INSERT   { handler.onAfterInsert(Trigger.new, Trigger.newMap); }
    when AFTER_UPDATE   { handler.onAfterUpdate(Trigger.new, Trigger.oldMap); }
    when AFTER_DELETE   { handler.onAfterDelete(Trigger.old); }
    when AFTER_UNDELETE { handler.onAfterUndelete(Trigger.new); }
}
```

---

### Q10. [Basic] Why "one trigger per object"?

- Salesforce **does not guarantee the execution order** of multiple triggers on the same object and event.
- One trigger gives a single, predictable entry point, and you control the order inside the handler.
- It is easier to bypass, debug, and test.
- The trigger contains **no logic**. It only delegates to a handler class.

**Follow-up:** *"What about managed package triggers?"* You can't control them. They run in an unspecified order relative to yours. Flows have **Flow Trigger Explorer** and trigger order values, but Apex triggers have no ordering setting.

---

### Q11. [Intermediate] Why keep logic out of the trigger body?

- You can't call trigger code from anywhere else, and you can't unit-test it in isolation.
- Code in a trigger body can't be called from other classes, so it can't be reused.
- A handler or service can be called from batch, LWC, and REST.
- One trigger per object plus a handler makes code coverage and ownership clear.

---

### Q12. [Intermediate] How do you detect that a specific field changed in an update trigger?

Compare the new and old values from `Trigger.oldMap`:

```apex
for (Opportunity o : (List<Opportunity>) Trigger.new) {
    Opportunity old = (Opportunity) Trigger.oldMap.get(o.Id);
    if (o.StageName != old.StageName && o.StageName == 'Closed Won') {
        // process only the actual transition
    }
}
```

A generic helper:

```apex
public static Boolean isChanged(SObject newRec, SObject oldRec, Schema.SObjectField f) {
    return oldRec == null || newRec.get(f) != oldRec.get(f);
}
```

Always process only records whose **relevant fields changed**. This saves CPU time and is the first line of defense against recursion.

Note: `!=` on Strings is case-insensitive, so 'abc' to 'ABC' is not detected as a change. Use `.equals()` if case matters.

---

## 2. Recursion Control

### Q13. [Intermediate] What causes trigger recursion?

A trigger does DML that, directly or indirectly, fires the same trigger again. Examples:
- An after update trigger on Account updates the same Accounts.
- An Account trigger updates Contacts, and the Contact trigger updates Accounts.
- A workflow field update re-fires update triggers once.
- A flow or process updates the record.

Without a guard, this ends in `Maximum trigger depth exceeded` (a depth of 16 for recursive trigger invocations) or in limit exceptions.

---

### Q14. [Intermediate] What is wrong with the static Boolean recursion pattern?

```apex
public class TriggerGuard {
    public static Boolean firstRun = true;
}
// trigger
if (TriggerGuard.firstRun) {
    TriggerGuard.firstRun = false;
    handler.process(Trigger.new);
}
```

Flaws:
1. **It skips records beyond the first chunk of 200.** A 1,000-record load runs the trigger 5 times in one transaction. After the first chunk the flag is `false`, so 800 records are **silently not processed**. This is the biggest bug, and interviewers look for it.
2. It blocks **legitimate** second updates in the same transaction. Example: a workflow field update re-fires the trigger and your logic should re-evaluate the new value.
3. With `allOrNone=false` retries, the flag doesn't reset when the runtime rolls back and retries.
4. One flag for every event: if before update sets it, after update logic is skipped too.

---

### Q15. [Intermediate] What is the better pattern: a static Set of processed Ids?

Track **which records** have been processed for a specific event or operation:

```apex
public class RecursionGuard {
    private static Map<String, Set<Id>> processed = new Map<String, Set<Id>>();

    // Returns only records not yet processed for this key and marks them processed
    public static List<SObject> filterUnprocessed(String key, List<SObject> records) {
        if (!processed.containsKey(key)) processed.put(key, new Set<Id>());
        Set<Id> done = processed.get(key);
        List<SObject> result = new List<SObject>();
        for (SObject r : records) {
            if (r.Id != null && !done.contains(r.Id)) {
                done.add(r.Id);
                result.add(r);
            }
        }
        return result;
    }
    @TestVisible static void reset() { processed.clear(); }
}

// In the AccountTriggerHandler afterUpdate
List<Account> toProcess = (List<Account>) RecursionGuard.filterUnprocessed(
    'Account.afterUpdate.syncContacts', Trigger.new);
```

Why it is better:
- Chunks 2 to 5 contain **different Ids**, so they are still processed.
- Records are processed once per transaction for each piece of logic.

Limitations:
- Before insert records have no Id. Use a different key (index or a natural key), or rely on field-change checks.
- If a later update in the same transaction **legitimately** changes a value again, it is skipped. Combine the guard with **field-change detection** where needed. Some teams key on `Id + field value hash`.

---

### Q16. [Advanced] What is the most robust recursion strategy overall?

Use layers:
1. **Field-change detection**: act only when relevant fields changed (`old != new`). That is often enough by itself, because the second pass sees no change.
2. **Idempotent logic**: running it twice produces the same result. For example, compare before updating, and skip DML when the value is already correct.
3. **Processed-Id sets** per operation, for logic that is expensive or has side effects (callouts, Task creation).
4. A **framework-level max loop count** (Kevin O'Hara's `setMaxLoopCount`) as a safety net that throws instead of looping.
5. **Bypass** (Q28–Q32) when your own code updates records and you deliberately don't want triggers to fire.

---

### Q17. [Intermediate] Does a workflow field update cause triggers to fire again? How many times?

Yes. If a workflow rule field update changes the record, the before update and after update triggers run **one more time** (only once, even if the original operation was an insert). Custom validation rules, duplicate rules, and flows don't run again in that pass. In the re-fired pass, `Trigger.old` holds the values from **before the initial update**, not the values right before the workflow field update. So a field-change check (`old != new`) still sees the original change, and the logic can run twice. Use a processed-Id guard for side-effecting logic.

(Workflow rules are legacy and Salesforce ended support at the end of 2025. Many orgs still have them, so this still comes up in interviews.)

---

### Q18. [Advanced] How do you test recursion handling?

- Insert or update more than 200 records (for example 250) in a test to make sure the second chunk is processed. Test DML runs in chunks of 200, just as in production.
- Run a scenario where the trigger's DML would re-enter, and assert that the side effects (for example the number of Tasks) happened exactly once.
- Reset guards between operations inside one test method if needed, using a `@TestVisible` reset method.

```apex
@IsTest
static void processesAllChunks() {
    List<Account> accs = new List<Account>();
    for (Integer i = 0; i < 250; i++) accs.add(new Account(Name = 'A' + i));
    insert accs;
    Test.startTest();
    for (Account a : accs) a.Rating = 'Hot';
    update accs;
    Test.stopTest();
    Assert.areEqual(250, [SELECT COUNT() FROM Task WHERE WhatId IN :accs]);
}
```

---

## 3. Trigger Handler Frameworks

### Q19. [Intermediate] Why use a trigger framework at all?

- **Consistency**: every object follows the same structure.
- **One entry point**: one trigger per object and predictable order.
- **Bypass**: you can disable handlers for data loads, tests, or integrations.
- **Recursion control** in one place.
- **Testability**: handler methods are plain Apex.
- **Separation of concerns**: the trigger routes, the handler decides, and services do the work.

---

### Q20. [Intermediate] Explain the Kevin O'Hara (sfdc-trigger-framework) TriggerHandler.

It is a lightweight virtual base class. Each object handler extends it and overrides only the events it needs.

```apex
trigger OpportunityTrigger on Opportunity (before insert, before update, before delete,
        after insert, after update, after delete, after undelete) {
    new OpportunityTriggerHandler().run();
}

public with sharing class OpportunityTriggerHandler extends TriggerHandler {
    private List<Opportunity> newList;
    private Map<Id, Opportunity> oldMap;

    public OpportunityTriggerHandler() {
        this.newList = (List<Opportunity>) Trigger.new;
        this.oldMap  = (Map<Id, Opportunity>) Trigger.oldMap;
        this.setMaxLoopCount(5); // throws if run() is called more than 5 times in a transaction
    }
    public override void beforeUpdate() {
        OpportunityService.validateStageChange(newList, oldMap);
    }
    public override void afterUpdate() {
        OpportunityService.rollupAmounts(newList, oldMap);
    }
}
```

Key features:
- `run()` checks the context and calls `beforeInsert()`, `afterUpdate()`, etc. These are `protected virtual` with empty bodies by default.
- **Bypass**: the static `TriggerHandler.bypass('OpportunityTriggerHandler')`, `clearBypass(name)`, `isBypassed(name)`, and `clearAllBypasses()`.
- **Loop count**: `setMaxLoopCount(n)` and `clearMaxLoopCount()`. Exceeding the count throws an exception, which stops runaway recursion.
- It validates that `run()` is called from a trigger context.

Example use of bypass:

```apex
TriggerHandler.bypass('AccountTriggerHandler');
update accountsFromIntegration;
TriggerHandler.clearBypass('AccountTriggerHandler');
```

**Limitation:** Bypass is static and per transaction, and it is set **in code**. Admins can't toggle it without a deployment unless you add a metadata or permission check.

---

### Q21. [Intermediate] Write a minimal trigger handler base class from scratch.

Interviewers often ask you to write your own.

```apex
public virtual class BaseTriggerHandler {
    private static Set<String> bypassed = new Set<String>();
    private static Map<String, Integer> loopCounts = new Map<String, Integer>();
    @TestVisible private Integer maxLoops = 5;

    public void run() {
        if (!Trigger.isExecuting) throw new TriggerHandlerException('Not in trigger context');
        String name = getHandlerName();
        if (bypassed.contains(name) || isDisabledByConfig(name)) return;
        incrementLoop(name);

        switch on Trigger.operationType {
            when BEFORE_INSERT  { beforeInsert(); }
            when BEFORE_UPDATE  { beforeUpdate(); }
            when BEFORE_DELETE  { beforeDelete(); }
            when AFTER_INSERT   { afterInsert(); }
            when AFTER_UPDATE   { afterUpdate(); }
            when AFTER_DELETE   { afterDelete(); }
            when AFTER_UNDELETE { afterUndelete(); }
        }
    }

    private void incrementLoop(String name) {
        String key = name + ':' + Trigger.operationType;
        Integer c = (loopCounts.get(key) ?? 0) + 1;
        if (c > maxLoops) throw new TriggerHandlerException('Max loop count exceeded: ' + key);
        loopCounts.put(key, c);
    }

    private String getHandlerName() {
        return String.valueOf(this).substringBefore(':');
    }

    protected virtual Boolean isDisabledByConfig(String name) {
        return TriggerBypassService.isBypassed(name); // metadata, custom permission, or setting
    }

    public static void bypass(String name)      { bypassed.add(name); }
    public static void clearBypass(String name) { bypassed.remove(name); }

    protected virtual void beforeInsert() {}
    protected virtual void beforeUpdate() {}
    protected virtual void beforeDelete() {}
    protected virtual void afterInsert() {}
    protected virtual void afterUpdate() {}
    protected virtual void afterDelete() {}
    protected virtual void afterUndelete() {}

    public class TriggerHandlerException extends Exception {}
}
```

Notes:
- `String.valueOf(this)` returns `ClassName:[fields...]`, which is a common trick for getting the class name (O'Hara's framework uses it). An explicit abstract `getName()` method is more robust.
- The loop count with a 200-record chunking caveat: a 1,000-record load calls `run()` 5 times for the same event, so set `maxLoops` with that in mind. Some frameworks count per Id set instead.

---

### Q22. [Advanced] Explain the fflib (Apex Enterprise Patterns) Domain-layer approach to triggers.

In fflib, the trigger delegates to a **Domain class** that wraps the list of records for an object:

```apex
trigger Opportunities on Opportunity (after delete, after insert, after update,
        after undelete, before delete, before insert, before update) {
    fflib_SObjectDomain.triggerHandler(Opportunities.class);
}

public inherited sharing class Opportunities extends fflib_SObjectDomain {
    public Opportunities(List<Opportunity> records) { super(records); }

    public override void onApplyDefaults() { /* before insert defaults */ }
    public override void onValidate() { /* insert validation */ }
    public override void onValidate(Map<Id, SObject> existingRecords) { /* update validation */ }
    public override void onBeforeUpdate(Map<Id, SObject> existingRecords) { }
    public override void onAfterInsert() { }

    public class Constructor implements fflib_SObjectDomain.IConstructable {
        public fflib_SObjectDomain construct(List<SObject> records) {
            return new Opportunities(records);
        }
    }
}
```

Characteristics:
- The Domain is the place for **object behavior**: defaults, validation, and calculations over `Records`.
- It works with the **Service** (business processes), **Selector** (SOQL), and **Unit of Work** (`fflib_ISObjectUnitOfWork` registers new, dirty, and deleted records and commits them in dependency order) layers.
- The **Application factory** (`fflib_Application`) allows mocking with `fflib_ApexMocks`.
- Tradeoff: strong separation of concerns and testability, but a steeper learning curve and more boilerplate. It suits large enterprise and ISV codebases.

**Interview tip:** You don't need to have used fflib in production, but know its four layers (Domain, Service, Selector, Unit of Work) and why they help.

---

### Q23. [Advanced] What is a metadata-driven trigger framework?

Handler registration and order are stored in **Custom Metadata** (or custom settings or objects) instead of being hard-coded. The trigger dispatcher queries the configuration for the object and event, instantiates the classes with `Type.forName()`, and runs them in the configured order.

Real examples:
- **Trigger Actions Framework** (Mitch Spano, open source): `sObject_Trigger_Setting__mdt` per object and `Trigger_Action__mdt` records per action, with order, bypass permission, and support for Flow actions.
- **TDTM (Table-Driven Trigger Management)** in Salesforce.org's **EDA** (Education Data Architecture) and NPSP: a `Trigger_Handler__c` record per class, object, action, and load order, with the ability to deactivate handlers.

Simplified dispatcher:

```apex
public interface ITriggerAction { void execute(List<SObject> newList, Map<Id, SObject> oldMap); }

public inherited sharing class MetadataTriggerDispatcher {
    public static void run(String sObjectName) {
        String evt = String.valueOf(Trigger.operationType); // e.g. 'BEFORE_INSERT'
        for (Trigger_Action__mdt cfg : [
                SELECT Apex_Class__c, Bypass_Permission__c
                FROM Trigger_Action__mdt
                WHERE SObject__c = :sObjectName AND Event__c = :evt AND Active__c = true
                ORDER BY Order__c]) {
            if (String.isNotBlank(cfg.Bypass_Permission__c)
                    && FeatureManagement.checkPermission(cfg.Bypass_Permission__c)) continue;
            ITriggerAction action = (ITriggerAction) Type.forName(cfg.Apex_Class__c).newInstance();
            action.execute(Trigger.new, Trigger.oldMap);
        }
    }
}
```

Benefits: admins can reorder, deactivate, or add actions **without code changes**. Each action is a small single-responsibility class. Custom metadata is deployable and queryable, and **SOQL on custom metadata types doesn't count toward the SOQL query limit** (unless the query includes long text area fields).

**Tie to your experience:** Education Cloud orgs often have EDA heritage. Mentioning that you understand TDTM-style table-driven handlers is a strong signal for education-sector roles.

---

### Q24. [Intermediate] How do you choose between these frameworks?

| Need | Choice |
|---|---|
| Small or medium org, quick adoption | O'Hara-style TriggerHandler |
| Large enterprise or ISV, strong layering, mocking | fflib Domain/Service/Selector/UoW |
| Many teams, admin-configurable ordering and bypass, mixing flow and Apex actions | Metadata-driven (Trigger Actions Framework or similar) |

The best framework is the one the team **consistently** uses. Consistency matters more than the specific choice.

---

### Q25. [Intermediate] Where should FLS/CRUD and sharing be enforced in a trigger context?

- Triggers run in **system context**. The trigger body ignores CRUD, FLS, and sharing.
- The handler's sharing keyword controls its SOQL. Many teams use `without sharing` (or `inherited sharing`) for handlers, because data integrity logic such as rollups and duplicate checks must see all records.
- User-facing CRUD and FLS enforcement belongs in the **entry point**: controllers, REST, invocables. Trigger logic is about integrity, not user permission.

**Tie to your experience:** You enforced FLS/CRUD in 20+ controllers, which is the correct layer. Be ready to explain why you did **not** add FLS checks inside trigger handlers that maintain rollups.

---

### Q26. [Advanced] How do you structure handler code so it scales to many requirements on one object?

- Use a handler **per object** that calls focused **service methods** (one method per requirement), each taking the records and the old map.
- Each method first **filters** to the records relevant to it (field changed, record type, status) and returns early when the filtered list is empty.
- Share queries: if several methods need parent Accounts, query once and cache in a static map for the transaction.
- Do DML in bulk at the end, or use a Unit of Work to combine DML across methods.

---

### Q27. [Intermediate] How do record types factor into trigger logic?

Filter by `RecordTypeId` using describe, not hard-coded Ids (Ids differ between orgs):

```apex
Id studentRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                     .get('Student').getRecordTypeId();
for (Contact c : (List<Contact>) Trigger.new) {
    if (c.RecordTypeId == studentRt) { /* student-only logic */ }
}
```

Use `getRecordTypeInfosByDeveloperName()` instead of `ByName`, because labels can be translated or renamed.

---

## 4. Bypass Mechanisms

### Q28. [Intermediate] Why do you need trigger bypass mechanisms?

- **Data migrations and bulk loads**: skip heavy automation and run it later in batch.
- **Integrations**: an inbound sync (Zoho, Data Cloud) shouldn't trigger outbound callbacks to the same system, which would create loops.
- **Tests**: isolate the logic under test.
- **Production incidents**: disable a failing handler without an emergency deployment.

---

### Q29. [Intermediate] How do you bypass using Custom Metadata?

```apex
// Trigger_Setting__mdt: DeveloperName = 'Account', Is_Active__c (Checkbox)
public inherited sharing class TriggerBypassService {
    public static Boolean isObjectActive(String objectName) {
        Trigger_Setting__mdt s = Trigger_Setting__mdt.getInstance(objectName);
        return s == null || s.Is_Active__c;
    }
}

// In the handler run()
if (!TriggerBypassService.isObjectActive('Account')) return;
```

- `getInstance(developerName)` and `getAll()` on custom metadata don't use SOQL queries.
- It is **org-wide** and deployable. You can change it in Setup without a code change (editing custom metadata records in production is allowed).
- It is **not user-specific**, so it isn't ideal when only the integration user should be bypassed.

---

### Q30. [Intermediate] How do you bypass using Custom Permissions?

```apex
if (FeatureManagement.checkPermission('Bypass_Account_Triggers')) return;
```

- Create a Custom Permission, assign it through a **Permission Set** to the integration user or data-migration user.
- `FeatureManagement.checkPermission(apiName)` returns `true` if the running user has it.
- It is **user-specific**, admin-manageable, auditable, and doesn't need a code change.
- In tests, assign a permission set that includes the custom permission (`PermissionSetAssignment` inside `System.runAs`), or test with and without it.

**Tie to your experience:** For the Zoho integration user, a "Bypass_Outbound_Sync" custom permission stops inbound updates from triggering outbound pushes back to Zoho, which prevents ping-pong loops.

---

### Q31. [Intermediate] How do you bypass using Hierarchy Custom Settings?

```apex
// Bypass_Settings__c (Hierarchy) with checkbox fields: Bypass_Triggers__c, Bypass_Validation__c
Bypass_Settings__c bs = Bypass_Settings__c.getInstance();  // user, then profile, then org default
if (bs != null && bs.Bypass_Triggers__c) return;
```

- `getInstance()` resolves **user, then profile, then org default** values automatically.
- Reading it **doesn't count toward SOQL** (it is cached).
- The same setting can be referenced in **validation rules and flows** (`$Setup.Bypass_Settings__c.Bypass_Validation__c`). That is a key advantage, because one switch can bypass Apex, validation rules, and flows.
- You can toggle it for a single user at runtime, and even in Apex for one transaction with an upsert, though that is rarely a good idea.

---

### Q32. [Advanced] Compare the bypass options.

| Mechanism | Scope | Change without deploy | Usable in VR/Flow | Notes |
|---|---|---|---|---|
| Static variable (`TriggerHandler.bypass`) | Current transaction, set in code | No | No | Good for "my own code updates X, skip Y" |
| Custom Metadata | Org-wide | Yes (Setup) | Yes (in formulas/flows via `$CustomMetadata`) | Deployable configuration, versioned |
| Custom Permission | Per user (via perm set) | Yes | Yes (`$Permission`) | Best for integration and migration users |
| Hierarchy Custom Setting | Org / profile / user | Yes | Yes (`$Setup`) | Classic approach, very flexible |

Many mature frameworks **combine** them. For example, a custom metadata action has a `Bypass_Permission__c` field, and the code also supports static bypass.

---

## 5. Bulkification & Mixed DML

### Q33. [Basic] What does "bulkify a trigger" mean?

Write the trigger so it handles **1 to 200 records per chunk** (and many chunks per transaction) within governor limits:
- **No SOQL or DML inside loops.**
- Collect Ids into Sets, query once, and use Maps for lookups.
- Collect records to change into Lists, then do one DML per object.
- Avoid code that assumes `Trigger.new[0]` is the only record.

```apex
// Bad
for (Contact c : Trigger.new) {
    Account a = [SELECT Id, OwnerId FROM Account WHERE Id = :c.AccountId];
    c.OwnerId = a.OwnerId;
}

// Good
Set<Id> accIds = new Set<Id>();
for (Contact c : (List<Contact>) Trigger.new) if (c.AccountId != null) accIds.add(c.AccountId);
Map<Id, Account> accs = new Map<Id, Account>([SELECT Id, OwnerId FROM Account WHERE Id IN :accIds]);
for (Contact c : (List<Contact>) Trigger.new) {
    Account a = accs.get(c.AccountId);
    if (a != null) c.OwnerId = a.OwnerId;
}
```

---

### Q34. [Intermediate] Beyond SOQL/DML in loops, what other bulkification issues come up?

- **CPU time** (10s sync): nested loops over large collections (O(n²)). Use maps instead of nested loops.
- **Heap**: querying unnecessary fields or large text fields.
- **Query rows (50,000)**: aggregate queries count every row they aggregate. A rollup on an Account with 60K Contacts can hit the limit, so consider batch recalculation instead.
- **Future and queueable limits**: enqueueing one Queueable per record. The limit is 50 per sync transaction, so enqueue one job for the whole set.
- **Callouts**: you can't call out directly from a trigger. Use `@future(callout=true)` or a Queueable with `Database.AllowsCallouts`, and batch the records into one call where the API allows it.
- **Email limits**: `Messaging.sendEmail` called inside a loop. There is a limit of 10 `sendEmail` invocations per transaction.

---

### Q35. [Intermediate] Why can't you make a callout directly from a trigger, and what is the pattern?

A synchronous callout would hold the database transaction open while waiting on an external system, so Salesforce blocks it (`CalloutException: Callout from triggers are currently not supported`). Pattern:

```apex
// AFTER insert/update handler
Set<Id> changed = new Set<Id>();
for (Contact c : newList) {
    Contact old = oldMap?.get(c.Id);
    if (old == null || c.Email != old.Email) changed.add(c.Id);
}
if (!changed.isEmpty() && !System.isBatch() && !System.isFuture()) {
    System.enqueueJob(new ZohoContactSyncQueueable(changed));
}
```

The Queueable implements `Database.AllowsCallouts`. It re-queries the records, sends them in batches to the API, upserts the status or external Id back, and logs failures. Consider a **Transaction Finalizer** for retry handling.

Note: inside batch or future contexts you can't call a future method. Queueables can be enqueued from batch, but only one child job per execute. Guard against that, or route through a Platform Event.

**Tie to your experience:** This is the Zoho integration pattern. Talk about avoiding loops (the integration user bypass) and making retries idempotent with an upsert on the external Id.

---

### Q36. [Intermediate] What is the Mixed DML error?

`MIXED_DML_OPERATION: DML operation on setup object is not permitted after you have updated a non-setup object (or vice versa)`.

Salesforce separates **setup objects**, which affect user access, from **non-setup objects** (business data). They can't be modified in the same transaction because sharing recalculation for setup changes must happen separately.

Common setup objects: `User`, `UserRole`, `Group`, `GroupMember`, `QueueSObject`, `PermissionSet`, `PermissionSetAssignment`, `ObjectPermissions`, `FieldPermissions`, `Territory`/`UserTerritory` (and Territory2 objects), `SetupEntityAccess`.

Common exceptions to the rule:
- You can **insert** a `User` together with non-setup DML only if `UserRoleId` is null. Inserting a User **with a role** is mixed DML.
- You can **update** a `User` together with non-setup DML unless the update also changes fields such as `UserRoleId`, `IsActive`, `ProfileId`, `Username`, `IsPortalEnabled`, or `ForecastEnabled`.
- You can only insert and update a `Group` in a transaction with other sObjects. Other DML on it, such as delete, isn't allowed there.

---

### Q37. [Intermediate] How do you fix mixed DML in production code?

Put one of the two operations in a **separate transaction**:

```apex
// Trigger: when a Contact becomes a Student, add the related user to a public group
public class GroupMembershipService {
    @future
    public static void addUsersToGroup(Set<Id> userIds, Id groupId) {
        List<GroupMember> gms = new List<GroupMember>();
        for (Id uid : userIds) gms.add(new GroupMember(UserOrGroupId = uid, GroupId = groupId));
        insert gms;
    }
}
```

Options: `@future` (only primitive parameters, so pass Ids), **Queueable**, or a **Platform Event** whose subscriber does the setup DML.

---

### Q38. [Intermediate] How do you fix mixed DML in test classes?

Wrap the setup-object DML in `System.runAs()`. In tests, `runAs` starts a separate context for setup DML.

```apex
@IsTest
static void testEnrollmentCreatesGroupMember() {
    User u;
    User admin = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(admin) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User'];
        UserRole r = new UserRole(Name = 'Advisor');
        insert r;
        u = new User(Alias = 'adv', Email = 'adv@test.edu', EmailEncodingKey = 'UTF-8',
            LastName = 'Advisor', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p.Id, UserRoleId = r.Id, TimeZoneSidKey = 'America/New_York',
            UserName = 'adv' + DateTime.now().getTime() + '@test.edu');
        insert u;
    }
    Account a = new Account(Name = 'University');
    insert a;   // non-setup DML outside runAs, so no mixed DML
    // ...
}
```

`System.runAs` is available **only in tests**. It also enforces the user's **record sharing**, but **not** their CRUD or FLS (except where user-mode DML or SOQL is used).

---

### Q39. [Advanced] How would you process 10,000+ records arriving at a trigger efficiently?

- Keep synchronous trigger work **light**: field defaults and validations only.
- Push heavy logic (recalculations over many related records, callouts) to **async**. Enqueue **one** Queueable with all Ids. For very large volumes, start a **Batch** from a Queueable or a scheduled job.
- In handlers, use **aggregate SOQL** and **maps**, and avoid per-record queries.
- Consider a **Platform Event** fan-out pattern. Event triggers process in batches of up to 2,000 by default and run as the Automated Process user unless configured otherwise.
- During large loads, **bypass** the non-essential handlers and recalculate later in a batch.

**Tie to your experience:** For 500K+ record Data Cloud syncs, explain that you bypassed or simplified triggers during the load and relied on Batch Apex (scope sized for CPU and heap) for the heavy work.

---

## 6. Order of Execution (Full Detail)

### Q40. [Advanced] Describe the complete order of execution when a record is saved.

When you save a record with an insert, update, or upsert, Salesforce does the following in order:

1. **Loads the original record** from the database, or initializes a new record for an insert.
2. **Loads the new field values** from the request and overwrites the old values.
   - From the **UI**: runs **system validation**, such as layout-specific required fields, valid field formats, maximum field length, valid picklist values for restricted picklists, and foreign key checks.
   - From other sources (API, Apex): validates only foreign keys and restricted picklists, then proceeds. (Before executing a trigger, Salesforce also checks that custom foreign keys don't refer to the object itself.)
3. Runs **record-triggered flows configured to run before the record is saved** (before-save, "Fast Field Updates").
4. Runs **all before triggers**.
5. Runs **most system validation steps again**, such as verifying required fields have values and checking field formats, and runs **custom validation rules**. (Layout-specific rules are not re-run if the request came from the UI.)
6. Runs **duplicate rules**. If a duplicate rule identifies the record as a duplicate and the action is Block, the record isn't saved and no further steps run (no after triggers, no workflow).
7. **Saves the record to the database, but doesn't commit yet.**
8. Runs **all after triggers**.
9. Runs **assignment rules** (Lead, Case).
10. Runs **auto-response rules**.
11. Runs **workflow rules**. If there are workflow **field updates**:
    - Updates the record again.
    - Runs system validations again. Custom validation rules, flows, duplicate rules, processes, and escalation rules are **not** run again.
    - Runs **before update and after update triggers one more time** (only once), regardless of whether the original operation was an insert or an update.
12. Runs **escalation rules**.
13. Runs these Flow automations, in no guaranteed order: **processes (Process Builder)**, flows launched by processes, and flows launched by workflow rules. When one of these does DML, the affected record goes through the whole save procedure.
14. Runs **record-triggered flows configured to run after the record is saved** (after-save).
15. Runs **entitlement rules**.
16. If the record has a **roll-up summary** field or is part of a **cross-object workflow**, calculates and updates the roll-up summary field in the **parent** record. The parent goes through its own save procedure.
17. If the parent record is updated and a **grandparent** has a roll-up summary field or cross-object workflow, calculates and updates the grandparent, which goes through its own save procedure.
18. Runs **Criteria-Based Sharing** evaluation.
19. **Commits all DML operations to the database.**
20. Runs **post-commit logic**: sending emails, running enqueued asynchronous Apex jobs (queueables and future methods), and running asynchronous paths in record-triggered flows.

**Interview tip:** You don't need to recite all 20 steps. Know the ordering of **before-save flow, before trigger, validation rules, duplicate rules, save, after trigger, assignment/auto-response/workflow (one re-fire), processes, after-save flow, entitlements, roll-up to parent and grandparent, sharing, commit, post-commit**, and be ready to explain consequences such as those in Q41–Q46.

---

### Q41. [Intermediate] Before-save flows run before before triggers. What are the consequences?

- A before trigger **sees values set by the before-save flow**.
- If both set the same field, the **before trigger wins**, because it runs later.
- Neither does DML for same-record updates. Both are the fast option.
- Validation rules run **after** both, so they validate the final values.

---

### Q42. [Intermediate] Why can a validation rule not stop changes made in an after trigger?

Validation rules run at step 5. After triggers run at step 8, and **same-record** values can't change there. If an after trigger updates the same record with a new DML, that DML goes through the **full save procedure again**, including validation rules. Validation rules do apply to records your trigger updates through DML.

---

### Q43. [Advanced] How do roll-up summary fields interact with triggers?

At step 16 the **parent** record is updated by the platform to recalculate the roll-up summary. The parent's **update triggers fire** (and its flows and validation rules run). Consequences:
- Inserting one Opportunity can fire Account update triggers. That surprises people, and it can cause recursion.
- Account **validation rules** can make an Opportunity save fail if the Account is currently invalid.
- Roll-up summary values are **not available in the child's after trigger**, because the recalculation happens later.

---

### Q44. [Intermediate] When do emails and async jobs actually execute?

**After commit** (step 20). If the transaction rolls back, enqueued Queueables and future methods **don't run**, and emails queued with `Messaging.sendEmail` are **not sent**. That is a good thing: you won't send an email for a record that never saved. It also means you can't rely on async work running "now".

---

### Q45. [Intermediate] Where do duplicate rules fit, and how do they interact with Apex?

They run at step 6, **after** before triggers and validation rules and **before** the save.
- With an "Alert" action, Apex DML **fails** by default with `DUPLICATES_DETECTED` unless you set `Database.DMLOptions.DuplicateRuleHeader.allowSave = true`.
- With "Block", the save fails with a `DuplicateError` in `Database.Error` (you can inspect the `Datacloud.DuplicateResult`).
- Duplicate rules don't run again after workflow field updates.

---

### Q46. [Advanced] Can you control the order between Apex triggers and flows on the same object?

- **Before-save flows always run before before triggers.** **After-save flows run after after triggers** (and after workflow and processes).
- Among record-triggered flows on the same object, you can set a **Trigger Order** (1–2000) and see it in **Flow Trigger Explorer**.
- Among **multiple Apex triggers** on the same object, the order is **not guaranteed**, which is why you use one trigger per object.
- To make Apex logic run "after" a flow, call it from the flow as an **invocable action**, or move the flow logic into the handler.

---

### Q47. [Advanced] Where do Platform Event triggers and Change Data Capture fit relative to the save?

- A Platform Event published with **"Publish After Commit"** behavior is delivered only after the transaction commits. With "Publish Immediately", it is delivered even if the transaction later rolls back, which is useful for logging.
- **Change Data Capture** events are published after commit.
- Their triggers (`after insert` on the event or ChangeEvent) run in a **separate transaction**, by default as the Automated Process user (configurable with `PlatformEventSubscriberConfig`).

**Tie to your experience:** For Data Cloud multi-org sync, CDC or platform events are an alternative to polling batches for near-real-time change propagation. Know the tradeoffs: event retention, replay IDs, and allocation limits.

---

## 7. addError, Undelete & Edge Cases

### Q48. [Basic] How does `addError` work?

`addError` marks a record as failed. The DML for that record fails and **no changes are committed** for it. With `allOrNone=true` (the default for DML statements), the whole DML operation fails.

```apex
// Record-level error, shown at the top of the page
acc.addError('Accounts with open opportunities cannot be deleted.');

// Field-level error, shown next to the field in the UI
c.Email.addError('A contact with this email already exists.');

// Field-level error with a field token or field name (newer overloads)
c.addError(Contact.Email, 'Duplicate email');
c.addError('Email', 'Duplicate email');

// Disable HTML escaping (use carefully)
acc.addError('<b>Blocked</b>', false);
```

Rules:
- It works on records in `Trigger.new` (insert, update, undelete) and `Trigger.old` (delete). In **before delete**, call it on the `Trigger.old` / `Trigger.oldMap` record.
- It works in **before and after** triggers. In after triggers it still rolls back that record's save.
- Calling it on records that are **not** part of the trigger has no effect on the DML.
- Code keeps running after `addError`. It isn't like `throw`. Use `continue` if needed.
- It is also usable outside triggers on sObjects in Visualforce, where it shows on the page.

---

### Q49. [Intermediate] `addError` vs throwing an exception in a trigger: which is better?

- `addError` is **per record**. With `Database.insert(list, false)`, only the flagged records fail and the others commit. Users see a clean message.
- An **unhandled exception** fails the **entire** chunk or transaction, and users see a stack-trace-like message.
- Use `addError` for business validation. Throw only for unexpected states.

---

### Q50. [Intermediate] What is an undelete trigger and when do you need one?

`after undelete` fires when records are restored from the Recycle Bin (`undelete` DML or the UI). `Trigger.new` and `Trigger.newMap` contain the restored records.

You need it whenever you maintain **derived data** that the delete changed:
- Rollup counts and sums (contact count, opportunity totals). These must be recalculated on undelete, or the counts drift.
- External system sync: re-create or reactivate the record in Zoho or the other org.
- Uniqueness checks: an undeleted record could now duplicate a record created while it was deleted.

Only objects that support undelete fire this event. Records in the Recycle Bin are kept for 15 days.

---

### Q51. [Intermediate] What happens to children when a parent is deleted? Do their triggers fire?

- **Master-detail** children are cascade-deleted. **Their delete triggers don't fire**. Cascade-deleted records don't invoke triggers.
- **Lookup** children: the lookup field is cleared (or delete is blocked, depending on the lookup's delete option). The children's update triggers do **not** fire for the automatic clearing of the lookup.
- On **undelete** of the parent, master-detail children are restored with it.

So rollup logic on a grandparent that depends on child triggers may need to run in the **parent's** delete trigger.

---

### Q52. [Intermediate] How does `Trigger.new` behave for an upsert or merge?

- **Upsert** fires insert triggers for new records and update triggers for existing ones, in the same call.
- **Merge** fires **delete** triggers on the losing records, **update** triggers on the master, and update triggers on reparented children. In the delete trigger, the losing records have the `MasterRecordId` field set, so you can detect a merge with `old.MasterRecordId != null`.

---

### Q53. [Intermediate] Can you call a future method or enqueue a Queueable from a trigger fired by a batch?

- `@future` **can't** be called from a batch or another future context (`AsyncException`). Guard with `System.isBatch()` and `System.isFuture()`.
- A Queueable can be enqueued from a batch `execute`, but only **one** per execute transaction. A trigger fired by batch DML counts toward that limit.
- Safer patterns: collect Ids and handle them in the batch's `finish`, or publish a Platform Event.

**Tie to your experience:** Your Data Cloud sync batches update records that have triggers. If a trigger enqueues async work, a batch run can fail with `Too many queueable jobs added to the queue`. This is a realistic production story to tell.

---

### Q54. [Advanced] What are common trigger anti-patterns you have seen in code reviews?

1. Logic inside the trigger body. Multiple triggers on one object.
2. SOQL or DML in loops.
3. Static Boolean recursion flags.
4. Hard-coded Ids (record types, users, queues).
5. `Trigger.new[0]` (handles only one record).
6. DML on `Trigger.new` in before triggers. Field assignment in after triggers.
7. Callouts directly from triggers.
8. Querying the same data in several handler methods.
9. No bypass, which makes data loads painful.
10. Tests that insert only one record (no bulk or negative tests).

---

## 8. Coding Scenarios

> All scenarios follow the same structure: a thin trigger, a handler, bulk-safe logic, and change detection. In an interview, say your assumptions out loud: which fields exist, sharing mode, and whether partial success is expected.

### Q55. [Intermediate] Maintain a contact count on Account (`Number_of_Contacts__c`), handling insert, update (reparent), delete, and undelete.

Key points interviewers check:
- On **reparent**, recalculate **both** the old and the new Account.
- Handle **delete** and **undelete**.
- Use an **aggregate query** to recount, which is self-healing, instead of +1/-1 arithmetic, which drifts.
- Set the count to **0** for Accounts that now have no Contacts. The aggregate returns no row for them.
- Lookup relationships can't use roll-up summary fields, which is why Apex (or a flow, or DLRS) is needed here.

```apex
trigger ContactTrigger on Contact (after insert, after update, after delete, after undelete) {
    ContactTriggerHandler.handle();
}

public without sharing class ContactTriggerHandler {
    // without sharing: the count must include contacts the running user can't see

    public static void handle() {
        Set<Id> accountIds = new Set<Id>();

        switch on Trigger.operationType {
            when AFTER_INSERT, AFTER_UNDELETE {
                for (Contact c : (List<Contact>) Trigger.new) {
                    if (c.AccountId != null) accountIds.add(c.AccountId);
                }
            }
            when AFTER_DELETE {
                for (Contact c : (List<Contact>) Trigger.old) {
                    if (c.AccountId != null) accountIds.add(c.AccountId);
                }
            }
            when AFTER_UPDATE {
                Map<Id, Contact> oldMap = (Map<Id, Contact>) Trigger.oldMap;
                for (Contact c : (List<Contact>) Trigger.new) {
                    Contact old = oldMap.get(c.Id);
                    if (c.AccountId != old.AccountId) {          // reparent only
                        if (c.AccountId != null)   accountIds.add(c.AccountId);
                        if (old.AccountId != null) accountIds.add(old.AccountId);
                    }
                }
            }
        }
        if (!accountIds.isEmpty()) recalculate(accountIds);
    }

    public static void recalculate(Set<Id> accountIds) {
        Map<Id, Integer> counts = new Map<Id, Integer>();
        for (Id accId : accountIds) counts.put(accId, 0);       // default 0

        for (AggregateResult ar : [
                SELECT AccountId accId, COUNT(Id) cnt
                FROM Contact
                WHERE AccountId IN :accountIds
                GROUP BY AccountId]) {
            counts.put((Id) ar.get('accId'), (Integer) ar.get('cnt'));
        }

        List<Account> toUpdate = new List<Account>();
        for (Account a : [SELECT Id, Number_of_Contacts__c FROM Account WHERE Id IN :accountIds]) {
            Integer newCount = counts.get(a.Id);
            if (a.Number_of_Contacts__c != newCount) {          // skip no-op updates
                toUpdate.add(new Account(Id = a.Id, Number_of_Contacts__c = newCount));
            }
        }
        if (!toUpdate.isEmpty()) update toUpdate;
    }
}
```

Details worth mentioning:
- Deleted Contacts are excluded from the aggregate automatically (`IsDeleted = true` rows aren't returned without `ALL ROWS`).
- Querying the Accounts first and skipping unchanged values avoids firing Account triggers unnecessarily. This costs one extra query. Alternatively, update directly.
- Deleted Accounts in the set: if an Account is deleted together with its Contacts (in a lookup relationship), updating it would fail. The query on Account naturally excludes deleted Accounts, which is another reason to query.
- **Scale caveat:** an aggregate counts toward the 50,000 query-row limit. For Accounts with very large numbers of Contacts, use an async or batch recalculation.
- **Locking:** many Contacts on the same Account updated at the same time can cause `UNABLE_TO_LOCK_ROW` on the parent. Mention this for high-volume integrations.

**Test outline:**

```apex
@IsTest
private class ContactTriggerHandlerTest {
    private static Integer countOf(Id accId) {
        return [SELECT Number_of_Contacts__c FROM Account WHERE Id = :accId].Number_of_Contacts__c.intValue();
    }

    @IsTest
    static void countsAcrossLifecycle() {
        Account a1 = new Account(Name = 'A1'), a2 = new Account(Name = 'A2');
        insert new List<Account>{a1, a2};

        List<Contact> cons = new List<Contact>();
        for (Integer i = 0; i < 210; i++) cons.add(new Contact(LastName = 'C' + i, AccountId = a1.Id));
        insert cons;   // 210 records crosses the 200-record chunk boundary
        Assert.areEqual(210, countOf(a1.Id));

        cons[0].AccountId = a2.Id;  update cons[0];                       // reparent
        Assert.areEqual(209, countOf(a1.Id));
        Assert.areEqual(1,   countOf(a2.Id));

        delete cons[0];
        Assert.areEqual(0, countOf(a2.Id));

        undelete cons[0];
        Assert.areEqual(1, countOf(a2.Id));
    }
}
```

---

### Q56. [Intermediate] Prevent duplicate Contacts by email, in bulk, including duplicates **within the same batch**.

Requirements:
1. Block if another Contact in the database has the same email (case-insensitive).
2. Block if two records **in the same insert/update batch** share an email.
3. On update, run only when the email changed, and don't flag the record against itself.

```apex
trigger ContactDuplicateTrigger on Contact (before insert, before update) {
    ContactDuplicateService.preventDuplicateEmails(
        (List<Contact>) Trigger.new, (Map<Id, Contact>) Trigger.oldMap);
}

public without sharing class ContactDuplicateService {
    // without sharing: duplicates must be checked against ALL contacts, not just visible ones

    public static void preventDuplicateEmails(List<Contact> newList, Map<Id, Contact> oldMap) {
        Map<String, Contact> batchByEmail = new Map<String, Contact>();
        List<Contact> toCheck = new List<Contact>();

        // 1) Filter + within-batch duplicates
        for (Contact c : newList) {
            if (String.isBlank(c.Email)) continue;
            Contact old = oldMap?.get(c.Id);
            if (old != null && c.Email.equalsIgnoreCase(old.Email)) continue; // email unchanged

            String key = c.Email.trim().toLowerCase();
            if (batchByEmail.containsKey(key)) {
                c.Email.addError('Duplicate email in this batch: ' + c.Email);
                continue;
            }
            batchByEmail.put(key, c);
            toCheck.add(c);
        }
        if (batchByEmail.isEmpty()) return;

        // 2) Database duplicates: one query, exclude the records being updated
        Set<Id> selfIds = new Set<Id>();
        for (Contact c : toCheck) if (c.Id != null) selfIds.add(c.Id);

        Set<String> existing = new Set<String>();
        for (Contact ex : [SELECT Email FROM Contact
                           WHERE Email IN :batchByEmail.keySet()
                           AND Id NOT IN :selfIds]) {
            existing.add(ex.Email.toLowerCase());
        }

        // 3) Flag
        for (String key : batchByEmail.keySet()) {
            if (existing.contains(key)) {
                batchByEmail.get(key).Email.addError('A contact with this email already exists.');
            }
        }
    }
}
```

Discussion points:
- SOQL comparisons on `Email` are **case-insensitive**, but Set/Map keys in Apex are case-sensitive, so normalize to lowercase.
- With `allOrNone=false`, only the duplicates fail. The first record with a given email in the batch is kept.
- **Race condition:** two separate transactions inserting the same email at the same moment can both pass the check. A guaranteed constraint needs a **unique** field, for example a text field `Email_Unique__c` marked Unique and filled by the trigger with the lowercase email. The database then enforces it.
- An alternative with no code: **Duplicate Rules + Matching Rules**. Discuss when Apex is still needed: complex rules, cross-object checks, or integrations that set `allowSave`.
- Unchanged-email check on update uses `equalsIgnoreCase` so a case-only change doesn't trigger a check.

**Tie to your experience:** In Education Cloud, student contacts often come from multiple sources (applications, Zoho, Data Cloud sync). Unique-email enforcement plus an upsert on the external Id prevents duplicate students.

---

### Q57. [Intermediate] When an Account's `BillingCity` changes, update `MailingCity` on all its Contacts.

```apex
// AccountTriggerHandler.afterUpdate
public static void syncContactCity(List<Account> newList, Map<Id, Account> oldMap) {
    Map<Id, String> cityByAcc = new Map<Id, String>();
    for (Account a : newList) {
        if (a.BillingCity != oldMap.get(a.Id).BillingCity) {
            cityByAcc.put(a.Id, a.BillingCity);
        }
    }
    if (cityByAcc.isEmpty()) return;

    List<Contact> toUpdate = new List<Contact>();
    for (Contact c : [SELECT Id, AccountId, MailingCity FROM Contact
                      WHERE AccountId IN :cityByAcc.keySet()]) {
        String newCity = cityByAcc.get(c.AccountId);
        if (c.MailingCity != newCity) {
            toUpdate.add(new Contact(Id = c.Id, MailingCity = newCity));
        }
    }
    if (!toUpdate.isEmpty()) {
        Database.SaveResult[] res = Database.update(toUpdate, false);
        // log failures; don't block the Account save because one Contact fails validation
    }
}
```

Points:
- It runs in **after update** because it changes related records.
- It runs only for Accounts whose city **changed**.
- **Volume:** if Accounts can have thousands of Contacts, the 10,000 DML-row limit and CPU time become a risk. Hand off to a Queueable or Batch when the count is large (`[SELECT COUNT() ...]`, or check `toUpdate.size()`).
- Decide whether a failed Contact should block the Account save (`update toUpdate`) or be logged (`Database.update(..., false)`), and say why.
- The no-code alternative is a record-triggered flow with an "Update Records" element. It is fine for small volumes.

---

### Q58. [Basic] Prevent deleting an Account that has open Opportunities.

```apex
trigger AccountTrigger on Account (before delete) {
    AccountTriggerHandler.preventDeleteWithOpenOpps((Map<Id, Account>) Trigger.oldMap);
}

public without sharing class AccountTriggerHandler {
    public static void preventDeleteWithOpenOpps(Map<Id, Account> oldMap) {
        Set<Id> blocked = new Set<Id>();
        for (AggregateResult ar : [SELECT AccountId FROM Opportunity
                                   WHERE AccountId IN :oldMap.keySet() AND IsClosed = false
                                   GROUP BY AccountId]) {
            blocked.add((Id) ar.get('AccountId'));
        }
        for (Id accId : blocked) {
            oldMap.get(accId).addError('Cannot delete an Account with open Opportunities.');
        }
    }
}
```

- It must be **before delete** and use **`Trigger.old`/`oldMap`**, because `Trigger.new` doesn't exist for delete.
- `IsClosed = false` covers all open stages without hard-coding stage names.
- `GROUP BY` returns one row per Account instead of every Opportunity, which uses fewer rows and less heap. A subquery `SELECT Id, (SELECT Id FROM Opportunities WHERE IsClosed = false LIMIT 1) FROM Account WHERE Id IN :ids` also works.
- `without sharing` because the user might not see all Opportunities but the rule must still hold.
- **Merge** also deletes the losing Accounts. Decide whether merges should be blocked (check `MasterRecordId` in after delete, or accept that the Opportunities move to the master).

---

### Q59. [Intermediate] Roll up the total Closed Won Opportunity amount onto Account (`Total_Won_Amount__c`).

Opportunity–Account is a lookup, but Salesforce does support native roll-up summary fields on Account for Opportunities as a special case, and a filtered roll-up summary (SUM of Amount where Won = true) may be enough. Say that first. Interviewers still ask for the Apex version, and you need Apex when the logic goes beyond what roll-up summary filters support.

```apex
public without sharing class OpportunityRollupService {

    public static void handle(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        Set<Id> accIds = new Set<Id>();
        Boolean isDelete = Trigger.isExecuting && Trigger.isDelete;
        List<Opportunity> records = isDelete ? (List<Opportunity>) Trigger.old : newList;

        for (Opportunity o : records) {
            Opportunity old = oldMap?.get(o.Id);
            Boolean relevant = old == null || isDelete
                || o.Amount != old.Amount
                || o.StageName != old.StageName
                || o.AccountId != old.AccountId;
            if (!relevant) continue;
            if (o.AccountId != null) accIds.add(o.AccountId);
            if (old != null && old.AccountId != null) accIds.add(old.AccountId);
        }
        if (accIds.isEmpty()) return;

        Map<Id, Decimal> totals = new Map<Id, Decimal>();
        for (Id id : accIds) totals.put(id, 0);
        for (AggregateResult ar : [SELECT AccountId, SUM(Amount) total
                                   FROM Opportunity
                                   WHERE AccountId IN :accIds AND IsWon = true
                                   GROUP BY AccountId]) {
            totals.put((Id) ar.get('AccountId'), ((Decimal) ar.get('total')) ?? 0);
        }

        List<Account> updates = new List<Account>();
        for (Id accId : totals.keySet()) {
            updates.add(new Account(Id = accId, Total_Won_Amount__c = totals.get(accId)));
        }
        update updates;
    }
}
```

The trigger calls it for `after insert, after update, after delete, after undelete`.

- `IsWon = true` avoids hard-coding 'Closed Won'.
- `SUM(Amount)` can return **null** if every Amount is null, so coalesce it.
- **Multi-currency orgs**: `SUM(Amount)` returns values in the org's corporate currency unless you use `convertCurrency()`. Mention this.
- An alternative design is to recalculate asynchronously when a user saves many Opportunities on the same Account at once.

---

### Q60. [Basic] Auto-create a follow-up Task when an Opportunity becomes Closed Won.

```apex
// OpportunityTriggerHandler.afterInsert / afterUpdate
public static void createFollowUpTasks(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
    List<Task> tasks = new List<Task>();
    for (Opportunity o : newList) {
        Opportunity old = oldMap?.get(o.Id);
        Boolean becameWon = o.IsWon && (old == null || !old.IsWon);   // transition only
        if (becameWon) {
            tasks.add(new Task(
                WhatId       = o.Id,
                OwnerId      = o.OwnerId,
                Subject      = 'Kick-off call: ' + o.Name,
                ActivityDate = Date.today().addDays(3),
                Priority     = 'High',
                Status       = 'Not Started'
            ));
        }
    }
    if (!tasks.isEmpty()) insert tasks;
}
```

- Checking the **transition** (`!old.IsWon`) stops duplicate Tasks when the Opportunity is edited again after it is won. That is natural recursion protection.
- If a workflow or flow re-fires the trigger in the same transaction, `oldMap` may still show the pre-transaction values (Q17). Add a processed-Id guard for safety.
- `WhoId` would be a Contact or Lead. `WhatId` is the Opportunity.
- `OwnerId` set to an inactive user fails, so consider a fallback owner.

---

### Q61. [Intermediate] Only one Contact per Account can be marked `Is_Primary__c`. When a new primary is set, clear the others.

```apex
// ContactTriggerHandler: before insert / before update for in-batch conflicts,
// after insert / after update to clear the other database records
public static void enforceSinglePrimary(List<Contact> newList, Map<Id, Contact> oldMap) {
    Map<Id, Contact> primaryByAcc = new Map<Id, Contact>();
    for (Contact c : newList) {
        Contact old = oldMap?.get(c.Id);
        Boolean becamePrimary = c.Is_Primary__c && (old == null || !old.Is_Primary__c
                                || c.AccountId != old.AccountId);
        if (becamePrimary && c.AccountId != null) {
            if (primaryByAcc.containsKey(c.AccountId)) {
                c.addError('Only one primary contact per account can be set in a single save.');
            } else {
                primaryByAcc.put(c.AccountId, c);
            }
        }
    }
    if (primaryByAcc.isEmpty() || Trigger.isBefore) return;

    // AFTER: clear old primaries (exclude the new ones)
    Set<Id> newPrimaryIds = new Set<Id>();
    for (Contact c : primaryByAcc.values()) newPrimaryIds.add(c.Id);

    List<Contact> toClear = new List<Contact>();
    for (Contact other : [SELECT Id FROM Contact
                          WHERE AccountId IN :primaryByAcc.keySet()
                          AND Is_Primary__c = true AND Id NOT IN :newPrimaryIds]) {
        toClear.add(new Contact(Id = other.Id, Is_Primary__c = false));
    }
    if (!toClear.isEmpty()) update toClear;  // re-enters the trigger, but they become non-primary, so there's no loop
}
```

This shows a split between before (validation) and after (related DML), and recursion that ends by design.

---

### Q62. [Basic] On Contact insert, copy the Account's `Industry` into a Contact field `Account_Industry__c`.

```apex
// before insert, before update (when AccountId changes)
public static void copyIndustry(List<Contact> newList, Map<Id, Contact> oldMap) {
    Set<Id> accIds = new Set<Id>();
    List<Contact> targets = new List<Contact>();
    for (Contact c : newList) {
        Contact old = oldMap?.get(c.Id);
        if (c.AccountId != null && (old == null || c.AccountId != old.AccountId)) {
            accIds.add(c.AccountId);
            targets.add(c);
        }
    }
    if (accIds.isEmpty()) return;
    Map<Id, Account> accs = new Map<Id, Account>([SELECT Id, Industry FROM Account WHERE Id IN :accIds]);
    for (Contact c : targets) {
        c.Account_Industry__c = accs.get(c.AccountId)?.Industry;   // no DML in before
    }
}
```

**Follow-up:** *"Why not a formula field?"* A cross-object formula (`Account.Industry`) is simpler and always current. Use the copy only when you need the value **at the time of creation**, need it for filtering, indexing, or roll-ups, or need it in places formulas can't be used. Also note that if Account.Industry changes later, you would need the Q57 pattern to keep the copy in sync.

---

### Q63. [Basic] Create a default Contact automatically when an Account is created.

```apex
// after insert
public static void createDefaultContact(List<Account> newList) {
    List<Contact> cons = new List<Contact>();
    for (Account a : newList) {
        cons.add(new Contact(
            AccountId = a.Id,          // Id is available in after insert
            LastName  = a.Name + ' - Main Contact',
            Phone     = a.Phone
        ));
    }
    insert cons;
}
```

Why after insert: the Account **Id** is needed for `AccountId`. Ask whether partial failure should roll back the Account. With `insert cons`, a Contact failure fails the Account save. That is usually desired so you don't end up with orphan Accounts.

---

### Q64. [Advanced] Enforce course capacity: prevent enrollments beyond `Capacity__c` on a course offering (Education scenario).

Assume custom objects `Course_Offering__c (Capacity__c)` and `Enrollment__c (Course_Offering__c lookup, Status__c)`. In Education Cloud, use the standard course offering and participant objects in your org. The pattern is the same.

```apex
// before insert, before update (when offering or status changes)
public without sharing class EnrollmentCapacityService {
    public static void enforce(List<Enrollment__c> newList, Map<Id, Enrollment__c> oldMap) {
        Map<Id, List<Enrollment__c>> incomingByOffering = new Map<Id, List<Enrollment__c>>();
        for (Enrollment__c e : newList) {
            Enrollment__c old = oldMap?.get(e.Id);
            Boolean nowActive = e.Status__c == 'Enrolled';
            Boolean wasActiveSameOffering = old != null && old.Status__c == 'Enrolled'
                                            && old.Course_Offering__c == e.Course_Offering__c;
            if (nowActive && !wasActiveSameOffering && e.Course_Offering__c != null) {
                if (!incomingByOffering.containsKey(e.Course_Offering__c)) {
                    incomingByOffering.put(e.Course_Offering__c, new List<Enrollment__c>());
                }
                incomingByOffering.get(e.Course_Offering__c).add(e);
            }
        }
        if (incomingByOffering.isEmpty()) return;

        // Lock offerings so concurrent transactions serialize on capacity
        Map<Id, Course_Offering__c> offerings = new Map<Id, Course_Offering__c>(
            [SELECT Id, Capacity__c FROM Course_Offering__c
             WHERE Id IN :incomingByOffering.keySet() FOR UPDATE]);

        Map<Id, Integer> current = new Map<Id, Integer>();
        for (AggregateResult ar : [SELECT Course_Offering__c off, COUNT(Id) cnt FROM Enrollment__c
                                   WHERE Course_Offering__c IN :offerings.keySet()
                                   AND Status__c = 'Enrolled' GROUP BY Course_Offering__c]) {
            current.put((Id) ar.get('off'), (Integer) ar.get('cnt'));
        }

        for (Id offId : incomingByOffering.keySet()) {
            Decimal cap = offerings.get(offId)?.Capacity__c;
            if (cap == null) continue;
            Integer used = current.get(offId) ?? 0;
            for (Enrollment__c e : incomingByOffering.get(offId)) {
                if (used >= cap) {
                    e.addError('Course offering is full (capacity ' + cap.intValue() + ').');
                } else {
                    used++;            // count accepted records within the batch
                }
            }
        }
    }
}
```

Highlights:
- **Within-batch counting** (`used++`) so 30 enrollments in one load can't overfill a course with 5 seats left.
- `FOR UPDATE` row locks prevent two concurrent transactions from both taking the last seat. Mention the tradeoff: lock contention and `UNABLE_TO_LOCK_ROW` under heavy concurrency.
- It only counts **transitions into** the 'Enrolled' status.

**Tie to your experience:** This maps directly to Education Cloud work on enrollments. Use it as a story if they ask about a complex trigger you have built.

---

### Q65. [Advanced] Share a record with a user via Apex managed sharing from a trigger.

Scenario: when `Advisor__c` (a User lookup) is set on a `Student_Plan__c` record with Private OWD, give the advisor Edit access.

```apex
// after insert, after update
public without sharing class StudentPlanSharing {
    public static void share(List<Student_Plan__c> newList, Map<Id, Student_Plan__c> oldMap) {
        List<Student_Plan__Share> shares = new List<Student_Plan__Share>();
        Set<Id> removeForPlans = new Set<Id>();

        for (Student_Plan__c p : newList) {
            Student_Plan__c old = oldMap?.get(p.Id);
            if (old != null && old.Advisor__c == p.Advisor__c) continue;
            if (old != null && old.Advisor__c != null) removeForPlans.add(p.Id);
            if (p.Advisor__c != null) {
                shares.add(new Student_Plan__Share(
                    ParentId      = p.Id,
                    UserOrGroupId = p.Advisor__c,
                    AccessLevel   = 'Edit',
                    RowCause      = Schema.Student_Plan__Share.RowCause.Advisor_Access__c
                ));
            }
        }
        if (!removeForPlans.isEmpty()) {
            delete [SELECT Id FROM Student_Plan__Share
                    WHERE ParentId IN :removeForPlans
                    AND RowCause = :Schema.Student_Plan__Share.RowCause.Advisor_Access__c];
        }
        if (!shares.isEmpty()) Database.insert(shares, false); // e.g. inactive user or owner already has access
    }
}
```

- An **Apex sharing reason** (custom RowCause) is available only on **custom objects**. Shares with `RowCause = Manual` are removed when the owner changes, while custom-reason shares are kept.
- It must be **after** insert, because `ParentId` needs the record Id.
- `__Share` objects are not setup objects, so there is no mixed DML.

---

### Q66. [Intermediate] Write a bulk test class for a trigger, including positive, negative, and bulk cases.

```apex
@IsTest
private class AccountTriggerHandlerTest {

    @TestSetup
    static void setup() {
        Account withOpen = new Account(Name = 'Has Open Opp');
        Account clean    = new Account(Name = 'No Opps');
        insert new List<Account>{ withOpen, clean };
        insert new Opportunity(Name = 'Open', AccountId = withOpen.Id,
                               StageName = 'Prospecting', CloseDate = Date.today().addDays(30));
    }

    @IsTest
    static void blocksDeleteWhenOpenOpps() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Has Open Opp'];
        Test.startTest();
        Database.DeleteResult dr = Database.delete(a, false);
        Test.stopTest();
        Assert.isFalse(dr.isSuccess(), 'Delete should be blocked');
        Assert.isTrue(dr.getErrors()[0].getMessage().contains('open Opportunities'));
    }

    @IsTest
    static void allowsDeleteWithoutOpenOpps() {
        Account a = [SELECT Id FROM Account WHERE Name = 'No Opps'];
        delete a;
        Assert.areEqual(0, [SELECT COUNT() FROM Account WHERE Id = :a.Id]);
    }

    @IsTest
    static void bulkMixedResults() {
        List<Account> accs = new List<Account>();
        for (Integer i = 0; i < 200; i++) accs.add(new Account(Name = 'Bulk ' + i));
        insert accs;
        List<Opportunity> opps = new List<Opportunity>();
        for (Integer i = 0; i < 100; i++) {
            opps.add(new Opportunity(Name = 'O' + i, AccountId = accs[i].Id,
                     StageName = 'Prospecting', CloseDate = Date.today()));
        }
        insert opps;

        Test.startTest();
        Database.DeleteResult[] results = Database.delete(accs, false);
        Test.stopTest();

        Integer failed = 0;
        for (Database.DeleteResult r : results) if (!r.isSuccess()) failed++;
        Assert.areEqual(100, failed, 'Exactly the 100 accounts with open opps should fail');
    }
}
```

Test-writing points for 3+ years:
- Assert **outcomes**, not just coverage. Use the `Assert` class (Winter '23+) or `System.assertEquals`.
- Include **bulk** (200+), **negative**, and **permission** tests (`System.runAs` with a limited user).
- `@TestSetup` for shared data. `Test.startTest()/stopTest()` gives a fresh set of governor limits and forces async work to complete.
- Use test data factories. Don't use `SeeAllData=true`.

**Tie to your experience:** You maintained 90% coverage. Emphasize that your tests assert behavior in bulk and negative paths, because interviewers probe whether coverage was "real".

---

### Q67. [Intermediate] Track Opportunity stage changes in a custom history object.

```apex
// after insert, after update
public static void logStageChanges(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
    List<Stage_History__c> logs = new List<Stage_History__c>();
    for (Opportunity o : newList) {
        Opportunity old = oldMap?.get(o.Id);
        if (old == null || o.StageName != old.StageName) {
            logs.add(new Stage_History__c(
                Opportunity__c = o.Id,
                From_Stage__c  = old?.StageName,
                To_Stage__c    = o.StageName,
                Changed_By__c  = UserInfo.getUserId(),
                Changed_On__c  = System.now(),
                Amount__c      = o.Amount
            ));
        }
    }
    if (!logs.isEmpty()) insert logs;
}
```

**Follow-up:** *"Why not field history tracking?"* Standard field history covers it (up to 20 fields per object by default, with an 18-24 month retention policy). A custom object is useful when you need reporting on durations between stages, extra context such as Amount at the time, or longer retention without Field Audit Trail.

---

### Q68. [Advanced] Design question: an integration updates 50,000 Contacts nightly and the Contact trigger is causing CPU timeouts. What do you do?

A structured answer:
1. **Diagnose:** debug logs or Apex logs with profiling, Event Monitoring (`ApexExecution`), and finding which handler methods use the CPU time. Look for SOQL or DML in loops, nested loops, and unnecessary processing.
2. **Filter:** make sure every handler method runs only for **changed relevant fields**. Integrations often "touch" records without changing anything.
3. **Bypass for the integration user:** a custom permission or hierarchy setting skips non-essential handlers (like outbound sync back to the source), with recalculation moved to a nightly batch.
4. **Reduce chunk work:** have the integration use a smaller batch size (for example via Bulk API settings) so each transaction does less work.
5. **Async offload:** move heavy related-record updates to a Queueable or Platform Event.
6. **Data skew:** if many Contacts point to the same Account, parent locking and sharing recalculation slow everything down. Spread them across parents or defer sharing calculation for big loads.
7. **Verify:** load-test in a full sandbox with production-like volumes.

**Tie to your experience:** This is your 500K+ record and Data Cloud sync story. Describe the batch scope size you tuned, the bypass you used during sync, and how you logged and retried failures with `Database.Stateful` and partial-success DML.
