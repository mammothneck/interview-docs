# Apex Coding Interview Bank: Triggers, Batch, Queueable, Future, Schedulable, Events, Tests

> **Audience:** Salesforce Developer with about 2 years of hands-on experience, interviewing for roles that ask for 3+ years.
> **Profile this bank is tuned for:** nightly Batch/Queueable jobs over 500K+ records, Data Cloud multi-org sync, and a Zoho REST integration. Expect interviewers to dig into these, so the async and integration questions reuse those scenarios.
> **Last reviewed:** October 2026. Anything that depends on the release is marked **⚠️ Release-dependent**. Check the current release notes before you quote exact limits.
> **Companion file:** `09-Scenario-and-Coding-Questions.md` covers general scenarios. This file is a topic-by-topic "write the code" bank.

---

## Table of Contents

1. [Difficulty Legend](#difficulty-legend)
2. [Summary Table (all 80 questions)](#summary-table)
3. [Section 1: Triggers (Q1 to Q25)](#section-1--triggers)
4. [Section 2: Batch Apex (Q26 to Q37)](#section-2--batch-apex)
5. [Section 3: Queueable Apex (Q38 to Q47)](#section-3--queueable-apex)
6. [Section 4: @future Methods (Q48 to Q52)](#section-4--future-methods)
7. [Section 5: Schedulable Apex (Q53 to Q57)](#section-5--schedulable-apex)
8. [Section 6: Platform Events & CDC in Apex (Q58 to Q62)](#section-6--platform-events--cdc-in-apex)
9. [Section 7: Test Classes (Q63 to Q70)](#section-7--test-classes)
10. [Section 8: What's the Output / Find the Bug (Q71 to Q80)](#section-8--whats-the-output--find-the-bug)
11. [Last-Minute Checklist](#last-minute-checklist)

---

## Difficulty Legend

| Rating | Meaning in a 3-year interview | What "good" looks like |
|---|---|---|
| 🟢 **Easy** | Screening-round questions. Everyone at 3 years is expected to answer these quickly, with no hesitation. | Correct trigger events, bulkified from the first line, no SOQL or DML in loops, clean code written in about 5 minutes. |
| 🟡 **Medium** | Core technical-round questions. These separate people who only "know Apex" from people who have shipped production Apex. | Maps and Sets used correctly, `Trigger.oldMap` change detection, a handler pattern, edge cases spotted on your own (nulls, reparenting, mixed DML), and test considerations mentioned. |
| 🔴 **Hard** | Senior or "stretch" questions. Getting most of the way there with sound reasoning is usually a pass. | Every event covered (including undelete and reparenting), governor-limit math, async design trade-offs, idempotency and retries, and a testable design. |

**Conventions used in the solutions**
- One trigger per object, with a logic-less trigger that delegates to a `with sharing` or `inherited sharing` handler. Short answers sometimes put the logic inline for readability, and the explanation says so.
- Queries in trigger handlers run in **system mode** by default, because automation usually has to see records the user can't. User-facing code (controllers, invocables) uses `WITH USER_MODE` or `AccessLevel.USER_MODE`. Say this trade-off out loud in the interview.
- Assertions use the `Assert` class (`Assert.areEqual`, `Assert.isTrue`, `Assert.fail`).
- Custom objects and fields (`__c`) are assumed to exist. Say so when you whiteboard.

---

## Summary Table

| # | Title | Topic | Difficulty |
|---|---|---|---|
| 1 | Default field values on insert | Triggers | 🟢 |
| 2 | Field validation with `addError` | Triggers | 🟢 |
| 3 | Prevent deleting Closed Won Opportunities | Triggers | 🟢 |
| 4 | Stamp a date when Status changes (`oldMap`) | Triggers | 🟢 |
| 5 | Create a default Contact when an Account is inserted | Triggers | 🟢 |
| 6 | Copy the parent Account address onto new Contacts | Triggers | 🟡 |
| 7 | Block Account delete when open Opportunities exist | Triggers | 🟡 |
| 8 | Update child Contacts when the Account address changes | Triggers | 🟡 |
| 9 | Propagate an Account owner change to Contacts and open Opps | Triggers | 🟡 |
| 10 | Duplicate prevention inside the same batch | Triggers | 🟡 |
| 11 | Duplicate prevention against the database | Triggers | 🟡 |
| 12 | Opportunity Closed Won creates a follow-up Task | Triggers | 🟡 |
| 13 | Rollup count of Contacts on Account | Triggers | 🟡 |
| 14 | Polymorphic Task trigger (WhatId on Account or Opportunity) | Triggers | 🟡 |
| 15 | Recursion control with a static Set of Ids | Triggers | 🟡 |
| 16 | One trigger per object plus a handler framework | Triggers | 🟡 |
| 17 | Trigger bypass using a Custom Permission | Triggers | 🟡 |
| 18 | Trigger on/off switch using Custom Metadata | Triggers | 🟡 |
| 19 | Full SUM rollup covering all events and reparenting | Triggers | 🔴 |
| 20 | Only one primary Contact per Account | Triggers | 🔴 |
| 21 | Closed Won creates an Order plus Order Products | Triggers | 🔴 |
| 22 | Trigger enqueues a Queueable callout to Zoho | Triggers | 🔴 |
| 23 | Mixed DML workaround (deactivate User from a custom object) | Triggers | 🔴 |
| 24 | Prevent overlapping bookings (date-range clash) | Triggers | 🔴 |
| 25 | Configurable field audit log driven by Custom Metadata | Triggers | 🔴 |
| 26 | Basic batch that updates records | Batch | 🟢 |
| 27 | Batch that also implements Schedulable (nightly run) | Batch | 🟢 |
| 28 | `Database.Stateful` counters plus a summary email in `finish` | Batch | 🟡 |
| 29 | Partial-success DML with `SaveResult` error logging | Batch | 🟡 |
| 30 | Batch over a custom `Iterable` | Batch | 🟡 |
| 31 | Deactivate users who haven't logged in for 90 days | Batch | 🟡 |
| 32 | Archive and then delete old Cases | Batch | 🟡 |
| 33 | Batch chaining in `finish` | Batch | 🟡 |
| 34 | Batch with callouts (`Database.AllowsCallouts`) | Batch | 🔴 |
| 35 | `Database.RaisesPlatformEvents` plus a `BatchApexErrorEvent` trigger | Batch | 🔴 |
| 36 | Processing 500K+ records with a selective, incremental query | Batch | 🔴 |
| 37 | Reusable dynamic batch with bind variables and a concurrency guard | Batch | 🔴 |
| 38 | Basic Queueable | Queueable | 🟢 |
| 39 | Passing sObjects and state into a Queueable | Queueable | 🟢 |
| 40 | Chaining Queueables to process chunks | Queueable | 🟡 |
| 41 | Callout Queueable with a Named Credential | Queueable | 🟡 |
| 42 | Queueable vs `@future`, side by side | Queueable | 🟡 |
| 43 | Enqueue once per transaction (no "Too many queueable jobs") | Queueable | 🟡 |
| 44 | Transaction Finalizer for retry and logging | Queueable | 🔴 |
| 45 | `AsyncOptions`: delay, max stack depth, duplicate signature | Queueable | 🔴 |
| 46 | Paginated Zoho sync with a chained Queueable and a cursor | Queueable | 🔴 |
| 47 | Large-volume processing with Apex Cursors in a Queueable | Queueable | 🔴 |
| 48 | Basic `@future` method and its rules | @future | 🟢 |
| 49 | Callout from a trigger with `@future(callout=true)` | @future | 🟡 |
| 50 | Fixing mixed DML with `@future` | @future | 🟡 |
| 51 | Primitive-only parameters: pass Ids or serialized JSON | @future | 🟡 |
| 52 | Context guard: `@future` from batch/future, with Queueable fallback | @future | 🔴 |
| 53 | Basic Schedulable plus `System.schedule` | Schedulable | 🟢 |
| 54 | Write these cron expressions | Schedulable | 🟢 |
| 55 | Scheduling a batch: wrapper vs `System.scheduleBatch` | Schedulable | 🟡 |
| 56 | Find and abort scheduled jobs | Schedulable | 🟡 |
| 57 | Idempotent self-scheduling job every 15 minutes, with callout delegation | Schedulable | 🔴 |
| 58 | Publish a Platform Event from Apex | Platform Events | 🟢 |
| 59 | Platform Event trigger subscriber with a resume checkpoint | Platform Events | 🟡 |
| 60 | Publish Immediately vs Publish After Commit | Platform Events | 🟡 |
| 61 | Change Data Capture trigger in Apex | CDC | 🟡 |
| 62 | Retry with `EventBus.RetryableException`, plus testing it | Platform Events | 🔴 |
| 63 | Bulk test of a trigger (200 records) | Tests | 🟢 |
| 64 | Test the `addError` path | Tests | 🟢 |
| 65 | Test a Batch class | Tests | 🟡 |
| 66 | Test a Queueable with an `HttpCalloutMock` | Tests | 🟡 |
| 67 | Test a scheduled job | Tests | 🟡 |
| 68 | Test a `@future` callout method | Tests | 🟡 |
| 69 | Test with `System.runAs` and a Custom Permission bypass | Tests | 🟡 |
| 70 | Test a rollup across insert, reparent, delete and undelete | Tests | 🔴 |
| 71 | Find the bug: SOQL in a loop | Output/Bug | 🟢 |
| 72 | Find the bug: modifying `Trigger.new` in an after trigger | Output/Bug | 🟢 |
| 73 | Find the bug: DML in a loop | Output/Bug | 🟢 |
| 74 | Find the bug: `@future` called from a batch | Output/Bug | 🟡 |
| 75 | Find the bug: too many Queueables from a trigger | Output/Bug | 🟡 |
| 76 | Find the bug: a static Boolean recursion flag in a 1,000-record load | Output/Bug | 🟡 |
| 77 | What's the output: batch counter without `Database.Stateful` | Output/Bug | 🟡 |
| 78 | Find the bug: callout after DML | Output/Bug | 🟡 |
| 79 | What's the output: trigger context variables quiz | Output/Bug | 🔴 |
| 80 | Find the bug: chained Queueable fails in a test | Output/Bug | 🔴 |

**Count:** Triggers 25 · Batch 12 · Queueable 10 · @future 5 · Schedulable 5 · Platform Events/CDC 5 · Tests 8 · Output/Bug 10 = **80**

---

## Section 1 — Triggers

### Q1. Default field values on insert  — 🟢 Easy

**Problem:** "When an Account is created without a Rating, set Rating to 'Warm'. If Industry is blank, set it to 'Other'. Do it without any extra DML."

**Solution:**
```apex
trigger AccountTrigger on Account (before insert) {
    AccountTriggerHandler.applyDefaults(Trigger.new);
}
```
```apex
public with sharing class AccountTriggerHandler {
    public static void applyDefaults(List<Account> newAccounts) {
        for (Account acc : newAccounts) {
            if (String.isBlank(acc.Rating)) {
                acc.Rating = 'Warm';
            }
            if (String.isBlank(acc.Industry)) {
                acc.Industry = 'Other';
            }
        }
    }
}
```

**Explanation:** In a **before** trigger, the records in `Trigger.new` are still in memory and haven't been saved yet. Changing them is free: no DML, and no second round through the save order. The interviewer wants to see you pick `before insert` rather than `after insert` plus an update. `String.isBlank` handles both null and empty strings.

**Follow-ups:**
1. *Why not use a field default value instead?* Field defaults only apply when the record is created through the UI or when the field is left out of the API payload. They can't be conditional on other fields. A trigger (or a before-save Flow) covers every entry point and supports logic.
2. *Before-save Flow or trigger?* For simple same-record defaults, a before-save Flow is the recommended low-code option and performs well. Use a trigger when the logic is complex, needs to be unit-tested in Apex, or already lives in a handler framework.

---

### Q2. Field validation with `addError`  — 🟢 Easy

**Problem:** "An Opportunity can't be saved as 'Closed Won' unless Amount is greater than 0. Show the error on the Amount field, not at the top of the page."

**Solution:**
```apex
trigger OpportunityTrigger on Opportunity (before insert, before update) {
    OpportunityValidator.validateClosedWonAmount(Trigger.new);
}
```
```apex
public with sharing class OpportunityValidator {
    public static void validateClosedWonAmount(List<Opportunity> opps) {
        for (Opportunity opp : opps) {
            if (opp.StageName == 'Closed Won' && (opp.Amount == null || opp.Amount <= 0)) {
                // Field-level error: shown next to the Amount field in the UI
                opp.Amount.addError('Amount must be greater than 0 for Closed Won opportunities.');
            }
        }
    }
}
```

**Explanation:** `record.Field.addError()` attaches the error to that field. `record.addError()` attaches it to the whole record. Either one stops that record from saving. When the DML is `allOrNone=true` (the default), the whole batch rolls back. When it's `Database.update(list, false)`, only the failing records are rejected. The check runs in `before` so nothing is committed yet. Using `addError` is the right approach. Throwing an exception is not, because an exception fails every record instead of only the bad ones.

**Follow-ups:**
1. *Validation rule or trigger?* A validation rule is better for simple same-record checks because it's declarative. Use a trigger when the check needs a query, for example "no other open Opp exists".
2. *Does `addError` work in after triggers?* Yes, on `Trigger.new` and `Trigger.old` records, and it rolls the record back. But the work has already run by then, so prefer `before`.
3. *Can you pass HTML in `addError`?* Escaping is on by default. There's an overload `addError(msg, false)` that turns escaping off, but avoid it because of XSS risk.

---

### Q3. Prevent deleting Closed Won Opportunities  — 🟢 Easy

**Problem:** "Users must not be able to delete an Opportunity that's Closed Won, except System Administrators."

**Solution:**
```apex
trigger OpportunityTrigger on Opportunity (before delete) {
    OpportunityDeleteGuard.preventClosedWonDelete(Trigger.old);
}
```
```apex
public with sharing class OpportunityDeleteGuard {
    public static void preventClosedWonDelete(List<Opportunity> oldOpps) {
        // Prefer a Custom Permission over checking the profile name (see Q17)
        if (FeatureManagement.checkPermission('Can_Delete_Won_Opportunities')) {
            return;
        }
        for (Opportunity opp : oldOpps) {
            if (opp.IsWon) {
                opp.addError('Closed Won opportunities cannot be deleted.');
            }
        }
    }
}
```

**Explanation:** On delete there's no `Trigger.new`, so you read `Trigger.old`. Calling `addError` in `before delete` cancels the delete for that record. `IsWon` is more reliable than comparing the stage name, because orgs often rename stages. Checking a **Custom Permission** instead of a hard-coded profile name is what a 3-year developer is expected to do.

**Follow-ups:**
1. *What's in `Trigger.new` in a delete trigger?* It's `null`. Only `Trigger.old` and `Trigger.oldMap` are available.
2. *Could you use a validation rule?* No. Validation rules don't fire on delete.

---

### Q4. Stamp a date when Status changes  — 🟢 Easy

**Problem:** "On Case, whenever Status changes, set `Status_Changed_On__c` to now and record the previous status in `Previous_Status__c`."

**Solution:**
```apex
trigger CaseTrigger on Case (before update) {
    CaseTriggerHandler.stampStatusChange(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class CaseTriggerHandler {
    public static void stampStatusChange(List<Case> newCases, Map<Id, Case> oldMap) {
        for (Case c : newCases) {
            Case oldCase = oldMap.get(c.Id);
            if (c.Status != oldCase.Status) {
                c.Status_Changed_On__c = System.now();
                c.Previous_Status__c   = oldCase.Status;
            }
        }
    }
}
```

**Explanation:** The `Trigger.oldMap.get(record.Id)` comparison is the most important trigger idiom. Without it, logic runs on **every** save, including saves that didn't touch Status, and that leads to wrong data and recursion. It runs in `before update`, so no DML is needed.

**Follow-ups:**
1. *Is `Trigger.oldMap` available in before insert?* No. It's `null`, because the records don't have Ids yet.
2. *What about the insert case?* Add `before insert` and set the stamp when `Status != null`. Guard with `Trigger.isInsert`.

---

### Q5. Create a default Contact when an Account is inserted  — 🟢 Easy

**Problem:** "Whenever an Account is created, create one Contact under it named 'Primary Contact', with LastName = the Account Name."

**Solution:**
```apex
trigger AccountTrigger on Account (after insert) {
    AccountTriggerHandler.createDefaultContacts(Trigger.new);
}
```
```apex
public with sharing class AccountTriggerHandler {
    public static void createDefaultContacts(List<Account> newAccounts) {
        List<Contact> contactsToInsert = new List<Contact>();
        for (Account acc : newAccounts) {
            contactsToInsert.add(new Contact(
                AccountId = acc.Id,
                FirstName = 'Primary',
                LastName  = acc.Name,
                Phone     = acc.Phone
            ));
        }
        if (!contactsToInsert.isEmpty()) {
            insert contactsToInsert;   // one DML for the whole batch
        }
    }
}
```

**Explanation:** It has to be **after insert**, because the child needs `acc.Id`, and the Id only exists after the parent is saved. The list is built in the loop and inserted **once** outside it. Inserting 200 Accounts uses 1 DML statement and 200 DML rows.

**Follow-ups:**
1. *What if Contact insert fails because of a validation rule?* The whole transaction rolls back, Accounts included. If the business wants the Account saved anyway, use `Database.insert(contacts, false)` and log the failures.
2. *How would you only do this for certain record types?* Filter on `acc.RecordTypeId` using `Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Customer').getRecordTypeId()`.

---

### Q6. Copy the parent Account address onto new Contacts  — 🟡 Medium

**Problem:** "When a Contact is inserted with an AccountId, copy the Account's Billing address into the Contact's Mailing address, but only if the Contact's MailingStreet is blank."

**Solution:**
```apex
trigger ContactTrigger on Contact (before insert) {
    ContactTriggerHandler.copyAccountAddress(Trigger.new);
}
```
```apex
public with sharing class ContactTriggerHandler {
    public static void copyAccountAddress(List<Contact> newContacts) {
        Set<Id> accountIds = new Set<Id>();
        for (Contact c : newContacts) {
            if (c.AccountId != null && String.isBlank(c.MailingStreet)) {
                accountIds.add(c.AccountId);
            }
        }
        if (accountIds.isEmpty()) {
            return;
        }

        Map<Id, Account> accounts = new Map<Id, Account>([
            SELECT Id, BillingStreet, BillingCity, BillingState,
                   BillingPostalCode, BillingCountry
            FROM Account
            WHERE Id IN :accountIds
        ]);

        for (Contact c : newContacts) {
            Account acc = accounts.get(c.AccountId);
            if (acc != null && String.isBlank(c.MailingStreet)) {
                c.MailingStreet     = acc.BillingStreet;
                c.MailingCity       = acc.BillingCity;
                c.MailingState      = acc.BillingState;
                c.MailingPostalCode = acc.BillingPostalCode;
                c.MailingCountry    = acc.BillingCountry;
            }
        }
    }
}
```

**Explanation:** This is the classic **collect Ids → one query into a Map → loop and assign** pattern. In `before insert` you can't read `c.Account.BillingCity` (relationship fields aren't populated on `Trigger.new`), so you have to query the parent. The early `return` saves a SOQL query when nothing qualifies.

**Follow-ups:**
1. *Why can't I write `c.Account.BillingCity`?* `Trigger.new` only holds the fields on the record itself. Parent fields are always `null` there.
2. *What about when AccountId changes on update?* Add `before update` and only include Contacts where `c.AccountId != oldMap.get(c.Id).AccountId`.

---

### Q7. Block Account delete when open Opportunities exist  — 🟡 Medium

**Problem:** "Prevent deleting an Account if it has any open Opportunity. Do it in one query, whatever the number of Accounts being deleted."

**Solution:**
```apex
trigger AccountTrigger on Account (before delete) {
    AccountTriggerHandler.blockDeleteWithOpenOpps(Trigger.oldMap);
}
```
```apex
public with sharing class AccountTriggerHandler {
    public static void blockDeleteWithOpenOpps(Map<Id, Account> oldMap) {
        Set<Id> accountsWithOpenOpps = new Set<Id>();
        for (AggregateResult ar : [
            SELECT AccountId
            FROM Opportunity
            WHERE AccountId IN :oldMap.keySet() AND IsClosed = false
            GROUP BY AccountId
        ]) {
            accountsWithOpenOpps.add((Id) ar.get('AccountId'));
        }

        for (Id accId : accountsWithOpenOpps) {
            oldMap.get(accId).addError('Cannot delete an Account that has open Opportunities.');
        }
    }
}
```

**Explanation:** `GROUP BY AccountId` returns **one row per Account**, not one per Opportunity. That keeps the query-rows count low when an Account has thousands of Opps. Another option is a parent-child subquery: `SELECT Id, (SELECT Id FROM Opportunities WHERE IsClosed = false LIMIT 1) FROM Account WHERE Id IN :ids`. `addError` has to be called on the `Trigger.old` instance, so the code uses `oldMap.get(id)`.

**Follow-ups:**
1. *Why does deleting an Account normally delete its Opportunities?* Account to Opportunity behaves like a cascade delete: Opportunities and Contacts are deleted with the Account. That's why this guard matters.
2. *Would `addError` on a freshly queried Account work?* No. It has to be the record instance from the trigger context.

---

### Q8. Update child Contacts when the Account address changes  — 🟡 Medium

**Problem:** "When an Account's BillingCity or BillingState changes, update the MailingCity and MailingState on all its Contacts."

**Solution:**
```apex
trigger AccountTrigger on Account (after update) {
    AccountTriggerHandler.syncContactAddress(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class AccountTriggerHandler {
    public static void syncContactAddress(List<Account> newAccounts, Map<Id, Account> oldMap) {
        Map<Id, Account> changed = new Map<Id, Account>();
        for (Account acc : newAccounts) {
            Account oldAcc = oldMap.get(acc.Id);
            if (acc.BillingCity != oldAcc.BillingCity || acc.BillingState != oldAcc.BillingState) {
                changed.put(acc.Id, acc);
            }
        }
        if (changed.isEmpty()) {
            return;
        }

        List<Contact> toUpdate = new List<Contact>();
        for (Contact c : [
            SELECT Id, AccountId FROM Contact WHERE AccountId IN :changed.keySet()
        ]) {
            Account parent = changed.get(c.AccountId);
            toUpdate.add(new Contact(
                Id = c.Id,
                MailingCity  = parent.BillingCity,
                MailingState = parent.BillingState
            ));
        }
        update toUpdate;
    }
}
```

**Explanation:** It's **after update** because you're changing *other* records. Only Accounts whose relevant fields actually changed are processed. Building `new Contact(Id = ..., Field = ...)` sends only the changed fields in the update, which avoids overwriting other fields with stale values.

**Follow-ups:**
1. *An Account has 15,000 Contacts. What breaks?* The 10,000 DML rows limit. Move the child update to a Queueable or Batch for large hierarchies, or check `Limits.getDmlRows()` and hand off to async when it's close.
2. *Could a Flow do this?* Yes, a record-triggered after-save Flow with Update Records. The same row limits apply.

---

### Q9. Propagate an Account owner change to Contacts and open Opps  — 🟡 Medium

**Problem:** "When an Account's Owner changes, reassign all its Contacts, and only its **open** Opportunities, to the new owner."

**Solution:**
```apex
trigger AccountTrigger on Account (after update) {
    AccountOwnerSync.propagate(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class AccountOwnerSync {
    public static void propagate(List<Account> newAccounts, Map<Id, Account> oldMap) {
        Map<Id, Id> newOwnerByAccount = new Map<Id, Id>();
        for (Account acc : newAccounts) {
            if (acc.OwnerId != oldMap.get(acc.Id).OwnerId) {
                newOwnerByAccount.put(acc.Id, acc.OwnerId);
            }
        }
        if (newOwnerByAccount.isEmpty()) {
            return;
        }

        List<SObject> toUpdate = new List<SObject>();
        for (Contact c : [SELECT Id, AccountId, OwnerId FROM Contact
                          WHERE AccountId IN :newOwnerByAccount.keySet()]) {
            Id newOwner = newOwnerByAccount.get(c.AccountId);
            if (c.OwnerId != newOwner) {
                toUpdate.add(new Contact(Id = c.Id, OwnerId = newOwner));
            }
        }
        for (Opportunity o : [SELECT Id, AccountId, OwnerId FROM Opportunity
                              WHERE AccountId IN :newOwnerByAccount.keySet() AND IsClosed = false]) {
            Id newOwner = newOwnerByAccount.get(o.AccountId);
            if (o.OwnerId != newOwner) {
                toUpdate.add(new Opportunity(Id = o.Id, OwnerId = newOwner));
            }
        }
        // A List<SObject> can hold mixed types. Records are grouped by type
        // (Contacts first, then Opps). One DML statement allows up to 10 type "chunks".
        update toUpdate;
    }
}
```

**Explanation:** The `Map<Id, Id>` from accountId to newOwnerId is the key data structure. A **single DML on a `List<SObject>`** with mixed types saves a DML statement. It works as long as records of the same type are contiguous: the platform splits them into chunks, and a list can't hold more than 10 chunks. Skipping records already owned by the new owner avoids needless DML and trigger runs.

**Follow-ups:**
1. *Doesn't "Change Owner" already move Contacts?* The standard transfer only moves related records that the *previous* owner owned, and some parts (open Opps, for example) depend on options the user ticks in the UI. The trigger enforces one explicit rule for every entry point (UI, API, Data Loader, Apex) and for every Contact, whoever owned it before.
2. *What if the new owner can't see some Contacts (sharing)?* The handler is `with sharing`, so the query only returns Contacts the running user can see. Use `inherited sharing` or `without sharing` if the business rule must apply org-wide, and document why.

---

### Q10. Duplicate prevention inside the same batch  — 🟡 Medium

**Problem:** "A Data Loader file contains 200 Leads. Reject any Lead whose Email appears more than once **within the same file**. Ignore case."

**Solution:**
```apex
trigger LeadTrigger on Lead (before insert) {
    LeadDuplicateGuard.rejectInBatchDuplicates(Trigger.new);
}
```
```apex
public with sharing class LeadDuplicateGuard {
    public static void rejectInBatchDuplicates(List<Lead> newLeads) {
        Map<String, Lead> firstByEmail = new Map<String, Lead>();
        for (Lead l : newLeads) {
            if (String.isBlank(l.Email)) {
                continue;
            }
            String key = l.Email.trim().toLowerCase();
            if (firstByEmail.containsKey(key)) {
                l.Email.addError('Duplicate email in this batch: ' + l.Email);
            } else {
                firstByEmail.put(key, l);
            }
        }
    }
}
```

**Explanation:** A `Map<String, Lead>` (or a `Set<String>`) catches duplicates in a single pass, in O(n). Normalise the key with `trim()` and `toLowerCase()`, because Apex string keys in Maps are **case-sensitive**. The first occurrence is kept and later ones are rejected.

**Follow-ups:**
1. *Why do Map keys need lowercasing when SOQL `=` is case-insensitive?* Apex `Map<String,...>` and `Set<String>` compare case-sensitively. SOQL text comparison does not.
2. *Duplicate Rules vs Apex?* Duplicate Rules are declarative and support fuzzy matching. Use Apex when the logic is custom (for example cross-object matching) or the Duplicate Rule can't express it.

---

### Q11. Duplicate prevention against the database  — 🟡 Medium

**Problem:** "Extend Q10: also reject a Contact if another Contact with the same Email already exists in the org. It must work on update too (when the email changes) and must not flag a record as a duplicate of itself."

**Solution:**
```apex
trigger ContactTrigger on Contact (before insert, before update) {
    ContactDuplicateGuard.check(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class ContactDuplicateGuard {
    public static void check(List<Contact> newContacts, Map<Id, Contact> oldMap) {
        Map<String, Contact> candidates = new Map<String, Contact>();

        for (Contact c : newContacts) {
            if (String.isBlank(c.Email)) {
                continue;
            }
            Boolean emailChanged = (oldMap == null) || (c.Email != oldMap.get(c.Id).Email);
            if (!emailChanged) {
                continue;
            }
            String key = c.Email.trim().toLowerCase();
            if (candidates.containsKey(key)) {
                c.Email.addError('Duplicate email within this save.');
            } else {
                candidates.put(key, c);
            }
        }
        if (candidates.isEmpty()) {
            return;
        }

        // Exclude the records being saved (Id = null on insert, so this list is empty for inserts)
        Set<Id> selfIds = (oldMap == null) ? new Set<Id>() : oldMap.keySet();

        // System mode on purpose: a duplicate the user can't see is still a duplicate.
        for (Contact existing : [
            SELECT Id, Email FROM Contact
            WHERE Email IN :candidates.keySet() AND Id NOT IN :selfIds
        ]) {
            Contact dup = candidates.get(existing.Email.toLowerCase());
            if (dup != null) {
                dup.Email.addError('A Contact with this email already exists: ' + existing.Id);
            }
        }
    }
}
```

**Explanation:** Three things to spot here. (1) Only check records whose Email is new or changed. (2) **Exclude self** using `Id NOT IN :selfIds`. (3) SOQL `IN` is case-insensitive, but you look results up in a lowercased map. The query runs in **system mode** on purpose, because a `with sharing` query could miss duplicates the user can't see. Mention that trade-off. Also mention a race condition: two parallel transactions can both pass the check. The only bullet-proof fix is a **unique external-ID field** (for example `Email_Key__c`, unique, set to the lowercased email).

**Follow-ups:**
1. *Is Email indexed?* Standard Email on Contact/Lead isn't indexed by default. On large orgs, use a custom unique/external-ID field, or ask Support for a custom index, to keep the query selective.
2. *How do you guarantee uniqueness under concurrency?* With a unique field. The platform enforces it at commit time and throws `DUPLICATE_VALUE`.

---

### Q12. Opportunity Closed Won creates a follow-up Task  — 🟡 Medium

**Problem:** "When an Opportunity moves to Closed Won, create a Task for the Opportunity owner, 'Send welcome kit', due in 3 days. Create it **only on the transition**, not every time a Closed Won Opp is edited."

**Solution:**
```apex
trigger OpportunityTrigger on Opportunity (after insert, after update) {
    OpportunityTaskCreator.createWelcomeTasks(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class OpportunityTaskCreator {
    public static void createWelcomeTasks(List<Opportunity> newOpps, Map<Id, Opportunity> oldMap) {
        List<Task> tasks = new List<Task>();
        for (Opportunity opp : newOpps) {
            Boolean wasWon = (oldMap != null) && oldMap.get(opp.Id).IsWon;
            if (opp.IsWon && !wasWon) {
                tasks.add(new Task(
                    WhatId       = opp.Id,
                    OwnerId      = opp.OwnerId,
                    Subject      = 'Send welcome kit',
                    ActivityDate = Date.today().addDays(3),
                    Status       = 'Not Started',
                    Priority     = 'High'
                ));
            }
        }
        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }
}
```

**Explanation:** `opp.IsWon && !wasWon` is **transition detection**. It also handles an Opp *inserted* directly as Closed Won, where `oldMap == null`. Without it, every edit to a won Opp would create another Task. It's `after` because the trigger creates related records that need `opp.Id`. Strictly, `Id` is available in after insert only, but using after for both events keeps things consistent.

**Follow-ups:**
1. *What if a workflow field update re-fires the trigger in the same transaction?* `Trigger.oldMap` in the re-fired update still holds the values from **before the original DML**, so `wasWon` stays `false` and you'd create a second Task. Guard with a static `Set<Id>` of processed Opp Ids (Q15).
2. *Use `Date.today()` or `System.today()`?* Both return the current date in the user's time zone. They're equivalent.

---

### Q13. Rollup count of Contacts on Account  — 🟡 Medium

**Problem:** "Maintain `Number_of_Contacts__c` on Account. It must be correct after a Contact is inserted, deleted, undeleted, or moved to another Account."

**Solution:**
```apex
trigger ContactTrigger on Contact (after insert, after update, after delete, after undelete) {
    ContactRollup.recalculate(Trigger.new, Trigger.oldMap, Trigger.operationType);
}
```
```apex
public with sharing class ContactRollup {
    public static void recalculate(List<Contact> newList, Map<Id, Contact> oldMap,
                                   System.TriggerOperation op) {
        Set<Id> accountIds = new Set<Id>();

        if (op == System.TriggerOperation.AFTER_DELETE) {
            for (Contact c : oldMap.values()) {
                accountIds.add(c.AccountId);
            }
        } else {
            for (Contact c : newList) {
                accountIds.add(c.AccountId);
                // Reparenting: the OLD parent must be recounted too
                if (op == System.TriggerOperation.AFTER_UPDATE) {
                    Id oldAccId = oldMap.get(c.Id).AccountId;
                    if (oldAccId != c.AccountId) {
                        accountIds.add(oldAccId);
                    }
                }
            }
        }
        accountIds.remove(null);
        if (accountIds.isEmpty()) {
            return;
        }

        // Start every Account at 0 so that Accounts which lost their last Contact are reset
        Map<Id, Account> toUpdate = new Map<Id, Account>();
        for (Id accId : accountIds) {
            toUpdate.put(accId, new Account(Id = accId, Number_of_Contacts__c = 0));
        }
        for (AggregateResult ar : [
            SELECT AccountId accId, COUNT(Id) cnt
            FROM Contact
            WHERE AccountId IN :accountIds
            GROUP BY AccountId
        ]) {
            toUpdate.get((Id) ar.get('accId')).Number_of_Contacts__c = (Integer) ar.get('cnt');
        }
        update toUpdate.values();
    }
}
```

**Explanation:** **Recompute with an aggregate query rather than doing +1/-1.** Incremental math drifts when a transaction fails partway, when two users save at the same time, or when data is loaded with triggers off. Seeding every affected Account with 0 handles "last Contact deleted", which the aggregate query never returns. Reparenting means **both** the old and the new parent need recalculating. `accountIds.remove(null)` handles private Contacts that have no Account.

**Follow-ups:**
1. *Why not a Roll-Up Summary field?* Roll-up summaries only work on **master-detail** relationships. Contact to Account is a lookup.
2. *What's the locking risk?* Updating the parent Account locks it. Bulk loads of Contacts under the same Account (data skew, more than 10K children) can hit `UNABLE_TO_LOCK_ROW`. Sort the load by AccountId or do the rollup asynchronously.

---

### Q14. Polymorphic Task trigger (WhatId on Account or Opportunity)  — 🟡 Medium

**Problem:** "When a Task is created, stamp `Last_Activity_On__c = today` on the related record, but only if WhatId points to an Account or an Opportunity."

**Solution:**
```apex
trigger TaskTrigger on Task (after insert) {
    TaskActivityStamper.stamp(Trigger.new);
}
```
```apex
public with sharing class TaskActivityStamper {
    public static void stamp(List<Task> tasks) {
        Map<Id, SObject> toUpdate = new Map<Id, SObject>();
        for (Task t : tasks) {
            if (t.WhatId == null) {
                continue;
            }
            Schema.SObjectType parentType = t.WhatId.getSObjectType();
            if (parentType == Account.SObjectType) {
                toUpdate.put(t.WhatId, new Account(Id = t.WhatId, Last_Activity_On__c = Date.today()));
            } else if (parentType == Opportunity.SObjectType) {
                toUpdate.put(t.WhatId, new Opportunity(Id = t.WhatId, Last_Activity_On__c = Date.today()));
            }
        }
        if (toUpdate.isEmpty()) {
            return;
        }
        List<SObject> records = toUpdate.values();
        records.sort();   // sorts by SObject type first, which keeps the type chunks contiguous
        update records;
    }
}
```

**Explanation:** `Id.getSObjectType()` is the clean way to branch on a polymorphic lookup. It's better than checking the key prefix with `String.valueOf(id).startsWith('001')`. A `Map<Id, SObject>` de-duplicates when several Tasks point at the same parent, and updating the same Id twice in one list throws `Duplicate id in list`. Sorting the mixed list keeps the type chunks together.

**Follow-ups:**
1. *Is `List<SObject>.sort()` guaranteed to group by type?* The default SObject sort compares the sObject type label first and then the Name and standard fields. In practice that groups the types. For full control, build two lists and do two DMLs.
2. *How do you query polymorphic fields?* Use `TYPEOF What WHEN Account THEN Name, Industry WHEN Opportunity THEN StageName END`, or `What.Type`.

---

### Q15. Recursion control with a static Set of Ids  — 🟡 Medium

**Problem:** "Your Account after-update trigger updates Contacts. A Contact trigger then updates the Account, which fires the Account trigger again. Write recursion control that **doesn't** break bulk loads."

**Solution:**
```apex
public inherited sharing class TriggerRecursionGuard {
    // key = context name, value = record Ids already processed in this transaction
    private static Map<String, Set<Id>> processed = new Map<String, Set<Id>>();

    /** Returns only the Ids NOT yet processed for this context, and marks them processed. */
    public static Set<Id> filterUnprocessed(String context, Set<Id> recordIds) {
        if (!processed.containsKey(context)) {
            processed.put(context, new Set<Id>());
        }
        Set<Id> seen = processed.get(context);
        Set<Id> fresh = new Set<Id>();
        for (Id recId : recordIds) {
            if (!seen.contains(recId)) {
                fresh.add(recId);
            }
        }
        seen.addAll(fresh);
        return fresh;
    }

    @TestVisible
    private static void reset() {
        processed.clear();
    }
}
```
```apex
// Usage inside the Account handler (after update)
public with sharing class AccountTriggerHandler {
    public static void afterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        Set<Id> toProcess = TriggerRecursionGuard.filterUnprocessed(
            'Account.syncContacts', new Map<Id, Account>(newList).keySet());
        if (toProcess.isEmpty()) {
            return;
        }
        List<Account> work = new List<Account>();
        for (Account a : newList) {
            if (toProcess.contains(a.Id)) {
                work.add(a);
            }
        }
        AccountTriggerHandler.syncContactAddress(work, oldMap);   // Q8 logic
    }
}
```

**Explanation:** A `static Boolean hasRun` flag is the **wrong** answer. When 1,000 records are saved, the trigger fires in 5 chunks of 200 in the **same transaction**, so the flag set by chunk 1 skips chunks 2 to 5 (see Q76). A static **Set of Ids** remembers *which* records were handled, so new chunks still run. Statics live for one transaction, so nothing leaks between users. The best defence is still change detection with `oldMap`, because a re-entry where nothing changed does nothing.

**Follow-ups:**
1. *Does a static variable persist across batch `execute` calls?* No. Every `execute` is its own transaction, so statics reset.
2. *When is re-entry legitimate?* Workflow field updates and before-save Flows that change a field you care about. Make sure your filter still lets those through if the business needs it.

---

### Q16. One trigger per object plus a handler framework  — 🟡 Medium

**Problem:** "Write a minimal trigger framework: one trigger per object, a base handler that dispatches on the trigger event, and a way to bypass a handler from code."

**Solution:**
```apex
public virtual inherited sharing class TriggerHandler {
    private static Set<String> bypassed = new Set<String>();

    public static void bypass(String handlerName)      { bypassed.add(handlerName); }
    public static void clearBypass(String handlerName) { bypassed.remove(handlerName); }
    public static Boolean isBypassed(String handlerName) { return bypassed.contains(handlerName); }

    public void run() {
        if (!Trigger.isExecuting || isBypassed(getHandlerName())) {
            return;
        }
        switch on Trigger.operationType {
            when BEFORE_INSERT  { beforeInsert(Trigger.new); }
            when BEFORE_UPDATE  { beforeUpdate(Trigger.new, Trigger.oldMap); }
            when BEFORE_DELETE  { beforeDelete(Trigger.old, Trigger.oldMap); }
            when AFTER_INSERT   { afterInsert(Trigger.new, Trigger.newMap); }
            when AFTER_UPDATE   { afterUpdate(Trigger.new, Trigger.oldMap); }
            when AFTER_DELETE   { afterDelete(Trigger.old, Trigger.oldMap); }
            when AFTER_UNDELETE { afterUndelete(Trigger.new); }
        }
    }

    protected virtual String getHandlerName() {
        return String.valueOf(this).substringBefore(':');
    }

    // No-op defaults: subclasses override only what they need
    protected virtual void beforeInsert(List<SObject> newList) {}
    protected virtual void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {}
    protected virtual void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    protected virtual void afterInsert(List<SObject> newList, Map<Id, SObject> newMap) {}
    protected virtual void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {}
    protected virtual void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    protected virtual void afterUndelete(List<SObject> newList) {}
}
```
```apex
public with sharing class AccountTriggerHandler extends TriggerHandler {
    protected override String getHandlerName() { return 'AccountTriggerHandler'; }

    protected override void beforeInsert(List<SObject> newList) {
        applyDefaults((List<Account>) newList);                       // Q1
    }
    protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
        syncContactAddress((List<Account>) newList, (Map<Id, Account>) oldMap);   // Q8
    }

    public static void applyDefaults(List<Account> accs) { /* ... Q1 ... */ }
    public static void syncContactAddress(List<Account> accs, Map<Id, Account> oldMap) { /* ... Q8 ... */ }
}
```
```apex
trigger AccountTrigger on Account (before insert, before update, before delete,
                                   after insert, after update, after delete, after undelete) {
    new AccountTriggerHandler().run();
}
```
```apex
// Bypass from a data-fix script or a service class:
TriggerHandler.bypass('AccountTriggerHandler');
update accountsToFix;
TriggerHandler.clearBypass('AccountTriggerHandler');
```

**Explanation:** The interviewer is looking for: (1) **one trigger per object**, because the execution order of several triggers on the same object isn't guaranteed; (2) **no logic in the trigger body**; (3) `switch on Trigger.operationType` with the `System.TriggerOperation` enum, which is cleaner than nested `isBefore && isInsert` checks; (4) a **bypass** mechanism; (5) `Trigger.isExecuting` so the handler can't be run outside a trigger. Overriding `getHandlerName()` avoids depending on `String.valueOf(this)`, whose format isn't a documented contract.

**Follow-ups:**
1. *Can you cast `Map<Id, SObject>` to `Map<Id, Account>`?* Yes. `Trigger.oldMap` is created with the concrete type at runtime, so the cast succeeds.
2. *Which open-source frameworks do you know?* Kevin O'Hara's `TriggerHandler`, fflib's Domain layer (`fflib_SObjectDomain`), and Trigger Actions Framework (metadata-driven ordering).

---

### Q17. Trigger bypass using a Custom Permission  — 🟡 Medium

**Problem:** "The integration user (Zoho sync) and data-migration users must skip the Account trigger. Business users must never be able to bypass it. No hard-coded usernames or profiles."

**Solution:**
```apex
// Setup: Custom Permission "Bypass_Account_Trigger", assigned through a Permission Set
// to the integration user only.
public virtual inherited sharing class TriggerHandler {
    // ... as in Q16 ...
    public void run() {
        if (!Trigger.isExecuting || isBypassed(getHandlerName()) || isBypassedByPermission()) {
            return;
        }
        // ... dispatch as in Q16 ...
    }

    protected virtual String getBypassPermission() {
        return null; // subclasses return e.g. 'Bypass_Account_Trigger'
    }

    private Boolean isBypassedByPermission() {
        String perm = getBypassPermission();
        return perm != null
            && (FeatureManagement.checkPermission(perm)
                || FeatureManagement.checkPermission('Bypass_All_Triggers'));
    }
    // ... rest of Q16 ...
}
```
```apex
public with sharing class AccountTriggerHandler extends TriggerHandler {
    protected override String getBypassPermission() { return 'Bypass_Account_Trigger'; }
    // ...
}
```

**Explanation:** `FeatureManagement.checkPermission(apiName)` returns `true` when the **running user** has the Custom Permission through a Profile or Permission Set. That's deployable, auditable and testable: you assign the Permission Set in a test inside `System.runAs` (Q69). It's better than `UserInfo.getProfileId()` checks, which break when profiles are renamed or users move. It's also better than a hierarchy Custom Setting for this case, because Custom Settings are data and have to be loaded in every org.

**Follow-ups:**
1. *Should validation rules honour the same bypass?* Yes. Use `$Permission.Bypass_Account_Trigger` in the rule formula so all automation shares one switch.
2. *Is a bypass a security risk?* It only skips automation, not sharing or FLS. Still, keep it to integration or admin Permission Sets and audit who has it.

---

### Q18. Trigger on/off switch using Custom Metadata  — 🟡 Medium

**Problem:** "Ops wants to switch the Invoice trigger off in production during a data migration, per event (for example only `AFTER_UPDATE`), without a deployment and without editing code."

**Solution:**
```apex
// Custom Metadata Type: Trigger_Setting__mdt
//   DeveloperName       = 'Invoice' (one record per object, without the __c suffix)
//   Is_Active__c        (Checkbox)
//   Disabled_Events__c  (Text, e.g. 'AFTER_UPDATE;BEFORE_DELETE')
public inherited sharing class TriggerSettings {
    @TestVisible
    private static Map<String, Trigger_Setting__mdt> overrides = new Map<String, Trigger_Setting__mdt>();

    public static Boolean isEnabled(String settingName, System.TriggerOperation op) {
        Trigger_Setting__mdt setting = overrides.containsKey(settingName)
            ? overrides.get(settingName)
            : Trigger_Setting__mdt.getInstance(settingName);   // no SOQL is counted

        if (setting == null) {
            return true;                                       // no record = enabled (fail open)
        }
        if (!setting.Is_Active__c) {
            return false;
        }
        Set<String> disabled = new Set<String>();
        if (String.isNotBlank(setting.Disabled_Events__c)) {
            for (String ev : setting.Disabled_Events__c.split(';')) {
                disabled.add(ev.trim().toUpperCase());
            }
        }
        return !disabled.contains(op.name());
    }
}
```
```apex
trigger InvoiceTrigger on Invoice__c (before insert, before update, before delete,
                                     after insert, after update, after delete, after undelete) {
    if (TriggerSettings.isEnabled('Invoice', Trigger.operationType)) {
        new InvoiceTriggerHandler().run();
    }
}
```

**Explanation:** Custom Metadata `getInstance()` and `getAll()` are **cached and don't count against SOQL limits**. Records can be edited in Setup (no deployment) and are also deployable, so you can keep the defaults in source control. Using `op.name()` on the enum gives readable config values. CMDT records can't be inserted by DML in tests, so the `@TestVisible overrides` map lets tests switch the trigger off.

**Follow-ups:**
1. *CMDT or a hierarchy Custom Setting?* CMDT is better for org-wide config that's deployed with the code. A hierarchy Custom Setting is better for **per-user or per-profile** switches, for example "disable for the migration user only", because `Setting__c.getInstance()` resolves the user, then the profile, then the org default.
2. *Fail open or fail closed?* Fail open (run the trigger) when there's no config, so a missing record never silently turns off business logic.

---

### Q19. Full SUM rollup covering all events and reparenting  — 🔴 Hard

**Problem:** "Account has `Total_Won_Amount__c`, the sum of Amount for **Closed Won** Opportunities. Keep it correct on insert, update (Amount change, stage change, AccountId change), delete and undelete. It must work for 10,000 Opportunities loaded at once."

**Solution:**
```apex
trigger OpportunityTrigger on Opportunity (after insert, after update, after delete, after undelete) {
    OpportunityRollup.handle(Trigger.new, Trigger.oldMap, Trigger.operationType);
}
```
```apex
public with sharing class OpportunityRollup {

    public static void handle(List<Opportunity> newList, Map<Id, Opportunity> oldMap,
                              System.TriggerOperation op) {
        Set<Id> accountIds = collectAffectedAccounts(newList, oldMap, op);
        if (!accountIds.isEmpty()) {
            recalculate(accountIds);
        }
    }

    @TestVisible
    private static Set<Id> collectAffectedAccounts(List<Opportunity> newList,
                                                   Map<Id, Opportunity> oldMap,
                                                   System.TriggerOperation op) {
        Set<Id> ids = new Set<Id>();
        switch on op {
            when AFTER_INSERT, AFTER_UNDELETE {
                for (Opportunity o : newList) {
                    if (o.IsWon) { ids.add(o.AccountId); }
                }
            }
            when AFTER_DELETE {
                for (Opportunity o : oldMap.values()) {
                    if (o.IsWon) { ids.add(o.AccountId); }
                }
            }
            when AFTER_UPDATE {
                for (Opportunity o : newList) {
                    Opportunity old = oldMap.get(o.Id);
                    Boolean relevantChange =
                           o.AccountId != old.AccountId
                        || o.Amount    != old.Amount
                        || o.IsWon     != old.IsWon;
                    // Only matters if the Opp is won now or was won before
                    if (relevantChange && (o.IsWon || old.IsWon)) {
                        ids.add(o.AccountId);
                        ids.add(old.AccountId);   // reparenting: the old parent loses the amount
                    }
                }
            }
        }
        ids.remove(null);
        return ids;
    }

    private static void recalculate(Set<Id> accountIds) {
        Map<Id, Account> updates = new Map<Id, Account>();
        for (Id accId : accountIds) {
            updates.put(accId, new Account(Id = accId, Total_Won_Amount__c = 0));
        }
        for (AggregateResult ar : [
            SELECT AccountId accId, SUM(Amount) total
            FROM Opportunity
            WHERE AccountId IN :accountIds AND IsWon = true
            GROUP BY AccountId
        ]) {
            Decimal total = (Decimal) ar.get('total');
            updates.get((Id) ar.get('accId')).Total_Won_Amount__c = (total == null) ? 0 : total;
        }

        // Partial success: one locked or invalid Account shouldn't fail the whole Opp load
        List<Database.SaveResult> results = Database.update(updates.values(), false);
        List<Account> ordered = updates.values();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                System.debug(LoggingLevel.ERROR, 'Rollup failed for ' + ordered[i].Id + ': '
                             + results[i].getErrors()[0].getMessage());
                // In production: write to a Log__c / publish a logging Platform Event
            }
        }
    }
}
```

**Explanation:**
- **All 4 events are covered.** Delete reads `oldMap`. Undelete reads `newList`. Update compares the three fields that can change the total.
- **Reparenting** adds both the old and the new AccountId.
- **Filter on "won now or won before"**, so editing the Description of an open Opp doesn't fire a rollup query.
- **Aggregate recompute** is self-healing, and seeding with 0 handles the last won Opp being removed.
- **Scale:** 10,000 Opps run as 50 trigger chunks of 200, and each chunk uses 1 aggregate SOQL and 1 DML, so about 50 SOQL and 50 DML in total. That stays under the 100 SOQL / 150 DML limits only if no other automation is heavy. That's why large loads often move rollups to async (a Queueable keyed by AccountIds, or a nightly batch).
- **Aggregate rows** count toward the 50,000 query-row limit **per input row aggregated**, not per group. An Account with 60K won Opps would break this. For that skew, use a batch or DLRS-style scheduled rollup.

**Follow-ups:**
1. *Why `Database.update(..., false)` here but not elsewhere?* It's a business decision. A rollup is derived data, so failing the user's Opp save because a parent was locked is arguably worse than a stale total that the nightly batch fixes. Say this out loud.
2. *What about `IsWon` on delete?* `Trigger.old` holds full field values, `IsWon` included, so you can filter.
3. *Alternatives?* Convert to master-detail and use a Roll-Up Summary field, use DLRS, or use a record-triggered Flow with a Get Records aggregation (Flow can't GROUP BY, so it scales worse).

---

### Q20. Only one primary Contact per Account  — 🔴 Hard

**Problem:** "Contact has `Is_Primary__c`. Each Account can have **at most one** primary Contact. When a Contact is marked primary (insert, update, or moved to a new Account while primary), automatically uncheck the old primary. If two Contacts in the same save are both marked primary for the same Account, reject the second."

**Solution:**
```apex
trigger ContactTrigger on Contact (before insert, before update, after insert, after update, after undelete) {
    if (Trigger.isBefore) {
        PrimaryContactService.validateBatch(Trigger.new, Trigger.oldMap);
    } else {
        PrimaryContactService.demoteOthers(Trigger.new, Trigger.oldMap);
    }
}
```
```apex
public with sharing class PrimaryContactService {

    /** Before: reject in-batch conflicts. Only the first primary per Account wins. */
    public static void validateBatch(List<Contact> newList, Map<Id, Contact> oldMap) {
        Set<Id> seenAccounts = new Set<Id>();
        for (Contact c : newList) {
            if (becamePrimary(c, oldMap)) {
                if (seenAccounts.contains(c.AccountId)) {
                    c.Is_Primary__c.addError('Only one primary Contact per Account is allowed in a single save.');
                } else {
                    seenAccounts.add(c.AccountId);
                }
            }
        }
    }

    /** After: uncheck any other primary Contact on the same Account. */
    public static void demoteOthers(List<Contact> newList, Map<Id, Contact> oldMap) {
        Map<Id, Id> newPrimaryByAccount = new Map<Id, Id>();
        for (Contact c : newList) {
            if (becamePrimary(c, oldMap)) {
                newPrimaryByAccount.put(c.AccountId, c.Id);
            }
        }
        if (newPrimaryByAccount.isEmpty()) {
            return;
        }

        Set<Id> newPrimaryIds = new Set<Id>(newPrimaryByAccount.values());
        List<Contact> toDemote = new List<Contact>();
        for (Contact other : [
            SELECT Id FROM Contact
            WHERE AccountId IN :newPrimaryByAccount.keySet()
              AND Is_Primary__c = true
              AND Id NOT IN :newPrimaryIds
        ]) {
            toDemote.add(new Contact(Id = other.Id, Is_Primary__c = false));
        }
        if (!toDemote.isEmpty()) {
            // Demoting sets Is_Primary__c = false, so becamePrimary() is false for these
            // records: the re-entry is a no-op, so no recursion guard is needed.
            update toDemote;
        }
    }

    private static Boolean becamePrimary(Contact c, Map<Id, Contact> oldMap) {
        if (!c.Is_Primary__c || c.AccountId == null) {
            return false;
        }
        if (oldMap == null) {
            return true;                                     // insert or undelete
        }
        Contact old = oldMap.get(c.Id);
        return !old.Is_Primary__c || old.AccountId != c.AccountId;   // newly primary, or moved
    }
}
```

**Explanation:** The work is split. **Before** catches conflicts inside the batch, where `addError` is cheap and precise. **After** fixes the database state, because you're changing *other* records. The "moved while primary" case counts as becoming primary on the new Account, which is easy to miss. Undelete also counts as becoming primary. There's no infinite loop because the demote update only sets the flag to `false`, so the trigger re-enters and finds nothing to do. Call that out instead of reaching for a Boolean flag.

**Follow-ups:**
1. *What if the business wants the Account to point at its primary (`Account.Primary_Contact__c`)?* In the same after handler, build `new Account(Id = accId, Primary_Contact__c = contactId)` for each entry in `newPrimaryByAccount` and update. Also handle the primary being deleted (`after delete`: clear the lookup).
2. *Concurrency?* Two users marking different Contacts primary at the same moment can both succeed. Locking the parent first (`SELECT Id FROM Account WHERE Id IN :ids FOR UPDATE`) serialises them.

---

### Q21. Closed Won creates an Order plus Order Products  — 🔴 Hard

**Problem:** "When an Opportunity becomes Closed Won, create an Order (Status 'Draft', EffectiveDate today) for its Account, and one OrderItem per OpportunityLineItem. Don't create a second Order if one already exists for that Opportunity."

**Solution:**
```apex
trigger OpportunityTrigger on Opportunity (after update) {
    OpportunityOrderService.createOrders(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class OpportunityOrderService {

    public static void createOrders(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        Set<Id> wonOppIds = new Set<Id>();
        for (Opportunity o : newList) {
            if (o.IsWon && !oldMap.get(o.Id).IsWon && o.AccountId != null) {
                wonOppIds.add(o.Id);
            }
        }
        if (wonOppIds.isEmpty()) {
            return;
        }

        // Idempotency: skip Opps that already have an Order
        for (Order existing : [SELECT OpportunityId FROM Order WHERE OpportunityId IN :wonOppIds]) {
            wonOppIds.remove(existing.OpportunityId);
        }
        if (wonOppIds.isEmpty()) {
            return;
        }

        // One query: Opps with their line items (child subquery)
        List<Opportunity> opps = [
            SELECT Id, AccountId, Pricebook2Id, OwnerId,
                   (SELECT PricebookEntryId, Quantity, UnitPrice, Description
                    FROM OpportunityLineItems)
            FROM Opportunity
            WHERE Id IN :wonOppIds
        ];

        Map<Id, Order> orderByOppId = new Map<Id, Order>();
        for (Opportunity o : opps) {
            orderByOppId.put(o.Id, new Order(
                AccountId     = o.AccountId,
                OpportunityId = o.Id,
                Pricebook2Id  = o.Pricebook2Id,
                OwnerId       = o.OwnerId,
                Status        = 'Draft',
                EffectiveDate = Date.today()
            ));
        }
        insert orderByOppId.values();   // Ids are now populated on the same instances

        List<OrderItem> items = new List<OrderItem>();
        for (Opportunity o : opps) {
            Order ord = orderByOppId.get(o.Id);
            for (OpportunityLineItem oli : o.OpportunityLineItems) {
                items.add(new OrderItem(
                    OrderId          = ord.Id,
                    PricebookEntryId = oli.PricebookEntryId,
                    Quantity         = oli.Quantity,
                    UnitPrice        = oli.UnitPrice,
                    Description      = oli.Description
                ));
            }
        }
        if (!items.isEmpty()) {
            insert items;
        }
    }
}
```

**Explanation:**
- **Transition detection** plus an **idempotency query** prevents duplicate Orders (for example after workflow re-fires or a re-open and re-win).
- A **parent-child subquery** gets the line items in one SOQL.
- **After `insert`, the Ids are written back onto the same sObject instances in the Map**, so `orderByOppId.get(o.Id).Id` works without another query. This is the key trick.
- Two DMLs in total, however many Opps there are.
- `OrderItem` needs a `PricebookEntryId` from the **same price book** as the Order, which is why `Order.Pricebook2Id` is copied from the Opp.

**Follow-ups:**
1. *What if the OrderItem insert fails?* The whole transaction rolls back, Orders and the Opp stage change included, so the user sees the error. If the Opp must save regardless, move the Order creation to a Queueable and log the failures.
2. *Order activation?* Orders usually need at least one OrderItem before `Status = 'Activated'`. Create as Draft, then activate in a second update if needed.

---

### Q22. Trigger enqueues a Queueable callout to Zoho  — 🔴 Hard

**Problem:** "When an Account is created, or its Name, Phone or BillingCity changes, push it to Zoho CRM over REST. Triggers can't make callouts. Design it so it's bulk-safe, doesn't loop when you write back the Zoho Id, and doesn't hit async limits during a data load."

**Solution:**
```apex
trigger AccountTrigger on Account (after insert, after update) {
    AccountZohoSync.enqueueIfNeeded(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class AccountZohoSync {

    private static final Set<String> SYNC_FIELDS = new Set<String>{ 'Name', 'Phone', 'BillingCity' };

    public static void enqueueIfNeeded(List<Account> newList, Map<Id, Account> oldMap) {
        // Don't re-sync when the write-back comes from the sync job itself
        if (System.isQueueable() && ZohoAccountSyncJob.isRunning) {
            return;
        }
        Set<Id> ids = new Set<Id>();
        for (Account acc : newList) {
            if (oldMap == null || fieldsChanged(acc, oldMap.get(acc.Id))) {
                ids.add(acc.Id);
            }
        }
        if (ids.isEmpty()) {
            return;
        }
        if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            System.enqueueJob(new ZohoAccountSyncJob(ids));   // ONE job per trigger chunk
        } else {
            // Out of async capacity (for example inside a batch execute). Flag the records for the nightly batch.
            List<Account> flags = new List<Account>();
            for (Id accId : ids) {
                flags.add(new Account(Id = accId, Zoho_Sync_Pending__c = true));
            }
            update flags;   // safe: Zoho_Sync_Pending__c isn't a sync field
        }
    }

    private static Boolean fieldsChanged(Account n, Account o) {
        for (String f : SYNC_FIELDS) {
            if (n.get(f) != o.get(f)) {
                return true;
            }
        }
        return false;
    }
}
```
```apex
public with sharing class ZohoAccountSyncJob implements Queueable, Database.AllowsCallouts {
    public static Boolean isRunning = false;
    private static final Integer ZOHO_BATCH_SIZE = 100;   // Zoho accepts up to 100 records per upsert call
    private final Set<Id> accountIds;

    public ZohoAccountSyncJob(Set<Id> accountIds) {
        this.accountIds = accountIds;
    }

    public void execute(QueueableContext ctx) {
        isRunning = true;
        List<Account> accounts = [
            SELECT Id, Name, Phone, BillingCity, Zoho_Id__c
            FROM Account WHERE Id IN :accountIds
        ];

        List<Map<String, Object>> payload = new List<Map<String, Object>>();
        for (Account a : accounts) {
            payload.add(new Map<String, Object>{
                'Account_Name'  => a.Name,
                'Phone'         => a.Phone,
                'Billing_City'  => a.BillingCity,
                'SF_Id'         => a.Id
            });
        }

        // ALL callouts first, then DML (a callout after DML fails, see Q78)
        List<Account> updates = new List<Account>();
        for (Integer i = 0; i < payload.size(); i += ZOHO_BATCH_SIZE) {
            List<Map<String, Object>> chunk = new List<Map<String, Object>>();
            for (Integer j = i; j < Math.min(i + ZOHO_BATCH_SIZE, payload.size()); j++) {
                chunk.add(payload[j]);
            }
            HttpRequest req = new HttpRequest();
            // Named Credential holds the OAuth (Zoho refresh-token flow). The path depends on your Zoho API version.
            req.setEndpoint('callout:Zoho_CRM/crm/v3/Accounts/upsert');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(new Map<String, Object>{
                'data' => chunk,
                'duplicate_check_fields' => new List<String>{ 'SF_Id' }
            }));
            req.setTimeout(120000);

            HttpResponse res = new Http().send(req);
            updates.addAll(parseResponse(res, accounts, i));
        }
        if (!updates.isEmpty()) {
            update updates;   // fires AccountTrigger again, but isRunning blocks the re-sync
        }
    }

    @TestVisible
    private static List<Account> parseResponse(HttpResponse res, List<Account> accounts, Integer offset) {
        List<Account> out = new List<Account>();
        Boolean ok = res.getStatusCode() >= 200 && res.getStatusCode() < 300;
        List<Object> data = new List<Object>();
        if (ok) {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            data = (List<Object>) body.get('data');
        }
        for (Integer k = 0; k < data.size(); k++) {
            Map<String, Object> row = (Map<String, Object>) data[k];
            Account acc = accounts[offset + k];   // Zoho returns results in request order
            Boolean rowOk = 'success'.equals(row.get('status'));
            Map<String, Object> details = (Map<String, Object>) row.get('details');
            out.add(new Account(
                Id = acc.Id,
                Zoho_Id__c = rowOk ? (String) details.get('id') : acc.Zoho_Id__c,
                Zoho_Sync_Pending__c = !rowOk,
                Zoho_Last_Error__c = rowOk ? null : String.valueOf(row.get('message')).left(255)
            ));
        }
        if (!ok) {
            for (Integer k = offset; k < Math.min(offset + ZOHO_BATCH_SIZE, accounts.size()); k++) {
                out.add(new Account(Id = accounts[k].Id, Zoho_Sync_Pending__c = true,
                                    Zoho_Last_Error__c = ('HTTP ' + res.getStatusCode()).left(255)));
            }
        }
        return out;
    }
}
```

**Explanation:**
- **Why a Queueable and not `@future`?** It can take a `Set<Id>` (or sObjects), you get a job Id to monitor, it can chain or retry with a Finalizer (Q44), and it's easier to test.
- **One enqueue per trigger invocation**, never per record. A sync transaction can enqueue 50 jobs. A batch `execute` or Queueable can enqueue only **1**, so the `Limits` check routes overflow to a "pending" flag that a nightly batch picks up (Q34).
- **Loop prevention:** the write-back only touches fields that aren't sync fields, *and* there's an `isRunning` static guard.
- **Callouts before DML** in the job.
- Zoho's bulk upsert accepts up to 100 records per call, which keeps callouts well under the **100 callouts per transaction** limit.
- The Named Credential (`callout:`) keeps secrets and OAuth refresh out of code.

**Follow-ups:**
1. *How do you make it reliable if Zoho is down?* Attach a Finalizer to re-enqueue with a delay (Q44, Q45), plus the `Zoho_Sync_Pending__c` flag and a nightly reconciliation batch.
2. *What about ordering? Two quick edits create two jobs.* The jobs re-query current data, so the last write wins with the latest values. Ordering between Queueables isn't guaranteed, which is another reason to query fresh data instead of serialising a snapshot.

---

### Q23. Mixed DML workaround (deactivate User from a custom object)  — 🔴 Hard

**Problem:** "`Employee__c` has a lookup `User__c`. When HR sets `Employee__c.Status__c = 'Terminated'`, deactivate the linked User. Your first attempt throws `MIXED_DML_OPERATION`. Explain why and fix it."

**Solution:**
```apex
trigger EmployeeTrigger on Employee__c (after update) {
    EmployeeTriggerHandler.deactivateTerminatedUsers(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class EmployeeTriggerHandler {
    public static void deactivateTerminatedUsers(List<Employee__c> newList, Map<Id, Employee__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Employee__c e : newList) {
            if (e.Status__c == 'Terminated'
                && oldMap.get(e.Id).Status__c != 'Terminated'
                && e.User__c != null) {
                userIds.add(e.User__c);
            }
        }
        if (!userIds.isEmpty()) {
            // Setup-object DML must run in a SEPARATE transaction
            System.enqueueJob(new DeactivateUsersJob(userIds));
        }
    }
}
```
```apex
public without sharing class DeactivateUsersJob implements Queueable {
    // without sharing: HR users don't own User records, and this is a controlled system action
    private final Set<Id> userIds;
    public DeactivateUsersJob(Set<Id> userIds) { this.userIds = userIds; }

    public void execute(QueueableContext ctx) {
        List<User> users = new List<User>();
        for (User u : [SELECT Id FROM User WHERE Id IN :userIds AND IsActive = true]) {
            users.add(new User(Id = u.Id, IsActive = false));
        }
        List<Database.SaveResult> results = Database.update(users, false);
        // Don't insert a Log__c (a non-setup object) here: that would be mixed DML again.
        // Publish a logging Platform Event or System.debug instead, or chain a second job.
        for (Database.SaveResult sr : results) {
            if (!sr.isSuccess()) {
                System.debug(LoggingLevel.ERROR, sr.getErrors()[0].getMessage());
            }
        }
    }
}
```

**Explanation:** **Setup objects** (User, Group, GroupMember, PermissionSetAssignment, UserRole, QueueSObject and others) can't be changed by DML in the same transaction as **non-setup** objects. Updating the Employee record has already done non-setup DML, so updating `User.IsActive` (one of the restricted User fields, along with `UserRoleId`, `ProfileId`, `Username` and others) throws `MIXED_DML_OPERATION`. Moving the setup DML to **async** (Queueable or `@future`) gives it a separate transaction. The trap inside the async job: logging failures to a custom object in that same job is mixed DML again. Use Platform Events (which aren't counted as setup or non-setup DML) or debug logs.

**Follow-ups:**
1. *How do you avoid mixed DML in a test that creates a User and an Account?* Wrap one of the DMLs in `System.runAs(new User(Id = UserInfo.getUserId())) { ... }`. `runAs` starts a new "setup context" in tests.
2. *Can a User insert ever happen with other DML?* Yes, if `UserRoleId` is null. Inserting a User without a role is allowed alongside non-setup DML.
3. *Can you deactivate every User?* No. Users who are, for example, the default workflow user or a default lead/case owner can't be deactivated until they're reassigned, which is why partial-success DML is used.

---

### Q24. Prevent overlapping bookings (date-range clash)  — 🔴 Hard

**Problem:** "`Booking__c` has `Resource__c` (lookup), `Start__c` and `End__c` (Datetime). Two bookings for the same resource must not overlap. Check against existing bookings **and** against other records in the same save, on insert and update."

**Solution:**
```apex
trigger BookingTrigger on Booking__c (before insert, before update) {
    BookingOverlapValidator.validate(Trigger.new, Trigger.oldMap);
}
```
```apex
public with sharing class BookingOverlapValidator {

    public static void validate(List<Booking__c> newList, Map<Id, Booking__c> oldMap) {
        Map<Id, List<Booking__c>> incomingByResource = new Map<Id, List<Booking__c>>();
        Datetime minStart;
        Datetime maxEnd;

        for (Booking__c b : newList) {
            if (b.Resource__c == null || b.Start__c == null || b.End__c == null) {
                continue;
            }
            if (b.End__c <= b.Start__c) {
                b.End__c.addError('End must be after Start.');
                continue;
            }
            if (oldMap != null) {
                Booking__c old = oldMap.get(b.Id);
                if (old.Start__c == b.Start__c && old.End__c == b.End__c && old.Resource__c == b.Resource__c) {
                    continue;   // nothing relevant changed
                }
            }
            // 1) In-batch overlap check
            List<Booking__c> sameResource = incomingByResource.get(b.Resource__c);
            if (sameResource == null) {
                sameResource = new List<Booking__c>();
                incomingByResource.put(b.Resource__c, sameResource);
            }
            Boolean clashed = false;
            for (Booking__c other : sameResource) {
                if (overlaps(b, other)) {
                    b.addError('Overlaps another booking in this save.');
                    clashed = true;
                    break;
                }
            }
            if (clashed) {
                continue;
            }
            sameResource.add(b);
            minStart = (minStart == null || b.Start__c < minStart) ? b.Start__c : minStart;
            maxEnd   = (maxEnd == null || b.End__c > maxEnd) ? b.End__c : maxEnd;
        }
        if (incomingByResource.isEmpty()) {
            return;
        }

        // 2) One query for every existing booking that could clash (narrowed by window + resource)
        Set<Id> selfIds = (oldMap == null) ? new Set<Id>() : oldMap.keySet();
        for (Booking__c existing : [
            SELECT Id, Name, Resource__c, Start__c, End__c
            FROM Booking__c
            WHERE Resource__c IN :incomingByResource.keySet()
              AND Start__c < :maxEnd
              AND End__c   > :minStart
              AND Id NOT IN :selfIds
        ]) {
            for (Booking__c b : incomingByResource.get(existing.Resource__c)) {
                if (overlaps(b, existing)) {
                    b.addError('Overlaps existing booking ' + existing.Name);
                }
            }
        }
    }

    // Half-open intervals: [start, end). A booking ending at 10:00 doesn't clash with one starting at 10:00.
    private static Boolean overlaps(Booking__c a, Booking__c b) {
        return a.Start__c < b.End__c && a.End__c > b.Start__c;
    }
}
```

**Explanation:** The overlap test `aStart < bEnd && aEnd > bStart` is the core formula. Interviewers check that you don't write four separate cases. Bulkifying means **one query** narrowed by resource Ids and the min/max window, then an in-memory comparison grouped by resource in a `Map<Id, List<Booking__c>>`. Records being updated are excluded so they don't clash with their own old version. The in-batch check catches two new rows that clash with each other, which a database query can't see.

**Follow-ups:**
1. *Is there a race condition?* Yes, two concurrent saves can both pass. Serialise by locking the parent: `SELECT Id FROM Resource__c WHERE Id IN :ids FOR UPDATE` before the check.
2. *What if the min/max window is huge (one booking in 2020, one in 2030)?* The query could return many rows. Group by resource and query per window in chunks, or build an `OR` of per-resource windows.

---

### Q25. Configurable field audit log driven by Custom Metadata  — 🔴 Hard

**Problem:** "Field History Tracking is capped at 20 fields per object and keeps data for 18 to 24 months. Build a generic audit that logs old and new values into `Field_Audit__c` for any object and field listed in Custom Metadata, without code changes when a new field is added."

**Solution:**
```apex
// CMDT: Audit_Field__mdt  (Object_API_Name__c, Field_API_Name__c, Active__c)
// Object: Field_Audit__c  (Record_Id__c, Object_Name__c, Field_Name__c,
//                          Old_Value__c (Long Text), New_Value__c (Long Text), Changed_By__c (Lookup User))
public inherited sharing class FieldAuditService {

    @TestVisible
    private static List<Audit_Field__mdt> configOverride;

    public static void logChanges(List<SObject> newList, Map<Id, SObject> oldMap) {
        if (newList == null || newList.isEmpty() || oldMap == null) {
            return;
        }
        String objectName = newList[0].getSObjectType().getDescribe().getName();
        List<String> fields = trackedFields(objectName);
        if (fields.isEmpty()) {
            return;
        }

        List<Field_Audit__c> audits = new List<Field_Audit__c>();
        Id userId = UserInfo.getUserId();
        for (SObject rec : newList) {
            SObject old = oldMap.get(rec.Id);
            for (String f : fields) {
                Object newVal = rec.get(f);
                Object oldVal = old.get(f);
                if (newVal != oldVal) {
                    audits.add(new Field_Audit__c(
                        Record_Id__c   = rec.Id,
                        Object_Name__c = objectName,
                        Field_Name__c  = f,
                        Old_Value__c   = truncate(oldVal),
                        New_Value__c   = truncate(newVal),
                        Changed_By__c  = userId
                    ));
                }
            }
        }
        if (!audits.isEmpty()) {
            insert audits;
        }
    }

    private static List<String> trackedFields(String objectName) {
        List<Audit_Field__mdt> config = (configOverride != null)
            ? configOverride
            : Audit_Field__mdt.getAll().values();          // cached, no SOQL
        Map<String, Schema.SObjectField> fieldMap =
            Schema.getGlobalDescribe().get(objectName).getDescribe().fields.getMap();

        List<String> result = new List<String>();
        for (Audit_Field__mdt cfg : config) {
            if (cfg.Active__c
                && objectName.equalsIgnoreCase(cfg.Object_API_Name__c)
                && fieldMap.containsKey(cfg.Field_API_Name__c.toLowerCase())) {   // ignore typos and deleted fields
                result.add(cfg.Field_API_Name__c);
            }
        }
        return result;
    }

    private static String truncate(Object val) {
        return (val == null) ? null : String.valueOf(val).left(131072);
    }
}
```
```apex
// One line in any object's trigger (or its handler's afterUpdate):
trigger OpportunityTrigger on Opportunity (after update) {
    FieldAuditService.logChanges(Trigger.new, Trigger.oldMap);
}
```

**Explanation:** It shows **dynamic Apex**: `SObject.get(fieldName)`, `getSObjectType()` and `fields.getMap()`. The config is validated against the describe, so a typo in CMDT doesn't throw `SObjectException: Invalid field`. CMDT reads are cached and **don't consume SOQL**. The `fields.getMap()` keys are lowercase, which is why `.toLowerCase()` is used before `containsKey`. One insert covers every changed field on every record.

**Follow-ups:**
1. *`Schema.getGlobalDescribe()` is expensive. How would you optimise?* Use `Type.forName(objectName)` or `((SObject) Type.forName(objectName).newInstance()).getSObjectType()`, or better, take the type straight from `newList.getSObjectType()` and cache the describe in a static map.
2. *Large data volumes?* The audit object grows fast. Consider Big Objects, Field Audit Trail (Shield), or publishing a Platform Event to an external log store.

---

## Section 2 — Batch Apex

### Q26. Basic batch that updates records  — 🟢 Easy

**Problem:** "Write a batch that finds every Account with no Rating and sets Rating to 'Cold'. It must handle millions of rows."

**Solution:**
```apex
public with sharing class AccountRatingBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        // QueryLocator: up to 50 million rows, fetched lazily chunk by chunk
        return Database.getQueryLocator([
            SELECT Id, Rating FROM Account WHERE Rating = null
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        for (Account acc : scope) {
            acc.Rating = 'Cold';
        }
        update scope;   // one DML per chunk, with a fresh set of limits per chunk
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('AccountRatingBatch finished, job ' + bc.getJobId());
    }
}
```
```apex
// Run it (Anonymous Apex): the second argument is the scope size (default 200, max 2,000 with a QueryLocator)
Id jobId = Database.executeBatch(new AccountRatingBatch(), 200);
```

**Explanation:** `start` runs once and returns the record set. `execute` runs once per chunk, and **each chunk is its own transaction** with its own governor limits, so 10 million rows never hit the 10,000 DML row limit. If one chunk fails, only that chunk rolls back. Earlier, successful chunks stay committed. `finish` runs once at the end. `execute` can take `List<Account>` instead of `List<SObject>` because the scope is assignable.

**Follow-ups:**
1. *What does `with sharing` mean for a batch?* The batch runs as the user who started it. `with sharing` applies that user's record access to the queries. For org-wide maintenance jobs, `without sharing` (or `inherited sharing` started from a system context) is common. Make the choice on purpose.
2. *Why does the filter `Rating = null` not re-select records already fixed?* The QueryLocator is a server-side cursor created once in `start`. Updated records don't come back, and the job doesn't loop.

---

### Q27. Batch that also implements Schedulable (nightly run)  — 🟢 Easy

**Problem:** "Run the batch from Q26 every night at 2 AM without a separate scheduler class."

**Solution:**
```apex
public with sharing class NightlyAccountRatingJob
        implements Database.Batchable<SObject>, Schedulable {

    public static final String JOB_NAME = 'Nightly Account Rating';
    public static final String CRON_2AM = '0 0 2 * * ?';

    // Schedulable entry point
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new NightlyAccountRatingJob(), 200);
    }

    // Batchable
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Rating FROM Account WHERE Rating = null]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        for (Account acc : scope) {
            acc.Rating = 'Cold';
        }
        update scope;
    }

    public void finish(Database.BatchableContext bc) {}

    // Helper so the schedule is set up the same way in every org
    public static Id scheduleNightly() {
        return System.schedule(JOB_NAME, CRON_2AM, new NightlyAccountRatingJob());
    }
}
```

**Explanation:** The two `execute` methods are overloads (`SchedulableContext` vs `BatchableContext` + scope), so one class can implement both interfaces. The scheduled `execute` does nothing except start the batch, which keeps the scheduled transaction small. Creating a **new** instance (instead of passing `this`) avoids carrying any state from the scheduler into the batch.

**Follow-ups:**
1. *Why can't you deploy a change to this class while it's scheduled?* A scheduled class is locked against changes while jobs are scheduled. Abort the job, deploy, and reschedule it, or turn on the deployment setting "Allow deployments of components when corresponding Apex jobs are pending or in progress" (with care).
2. *What timezone does `0 0 2 * * ?` use?* The timezone of the user who scheduled the job.

---

### Q28. `Database.Stateful` counters plus a summary email in `finish`  — 🟡 Medium

**Problem:** "The nightly batch must email the admin a summary: records processed, records that failed, and the job's error count."

**Solution:**
```apex
public with sharing class ContactCleanupBatch
        implements Database.Batchable<SObject>, Database.Stateful {

    // Keep state SMALL: it's serialized after every chunk
    private Integer processed = 0;
    private Integer failed = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Email FROM Contact WHERE Email != null AND Email_Normalized__c = false
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Contact> scope) {
        for (Contact c : scope) {
            c.Email = c.Email.trim().toLowerCase();
            c.Email_Normalized__c = true;
        }
        List<Database.SaveResult> results = Database.update(scope, false);
        for (Database.SaveResult sr : results) {
            if (sr.isSuccess()) {
                processed++;
            } else {
                failed++;
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [
            SELECT Status, NumberOfErrors, JobItemsProcessed, TotalJobItems, CreatedBy.Email
            FROM AsyncApexJob WHERE Id = :bc.getJobId()
        ];
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ job.CreatedBy.Email });
        mail.setSubject('ContactCleanupBatch: ' + job.Status);
        mail.setPlainTextBody(
            'Records updated: ' + processed + '\n' +
            'Records failed: '  + failed + '\n' +
            'Chunks: ' + job.JobItemsProcessed + '/' + job.TotalJobItems + '\n' +
            'Chunks with unhandled errors: ' + job.NumberOfErrors
        );
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }
}
```

**Explanation:** Without `Database.Stateful`, every `execute` gets a fresh copy of the instance, so the counters would be 0 in `finish` (see Q77). With it, instance variables survive across chunks. Note the two different "error" numbers: `failed` counts **records** rejected by partial-success DML, and `NumberOfErrors` counts **chunks** that threw an unhandled exception.

**Follow-ups:**
1. *Why not store every failed record in a `List<Contact>`?* Stateful state is serialized after every chunk. A big list slows the job and can hit the heap limit. Store counters, or a capped list of Ids, and write details to a log object instead (Q29).
2. *Do static variables survive between chunks with `Stateful`?* No. Only instance variables. Statics reset in every transaction.

---

### Q29. Partial-success DML with `SaveResult` error logging  — 🟡 Medium

**Problem:** "In a 500K-record batch, one bad record must not roll back the other 199 in its chunk. Log each failure with the record Id and message to `Integration_Log__c`."

**Solution:**
```apex
public with sharing class OpportunityStageFixBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, StageName, CloseDate FROM Opportunity
            WHERE IsClosed = false AND CloseDate < LAST_N_DAYS:180
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Opportunity> scope) {
        for (Opportunity o : scope) {
            o.StageName = 'Closed Lost';
        }
        List<Database.SaveResult> results = Database.update(scope, false);   // allOrNone = false

        List<Integration_Log__c> logs = new List<Integration_Log__c>();
        for (Integer i = 0; i < results.size(); i++) {
            Database.SaveResult sr = results[i];
            if (!sr.isSuccess()) {
                List<String> msgs = new List<String>();
                for (Database.Error err : sr.getErrors()) {
                    msgs.add(err.getStatusCode() + ': ' + err.getMessage()
                             + ' ' + String.join(err.getFields(), ','));
                }
                logs.add(new Integration_Log__c(
                    Record_Id__c = scope[i].Id,     // results are in the same order as scope
                    Job_Id__c    = bc.getJobId(),
                    Message__c   = String.join(msgs, ' | ').left(32768)
                ));
            }
        }
        if (!logs.isEmpty()) {
            insert logs;
        }
    }

    public void finish(Database.BatchableContext bc) {}
}
```

**Explanation:** `Database.update(list, false)` saves every valid record and returns a `SaveResult` per record **in the same order as the input list**. That's why `scope[i]` is used to get the Id: for a failed **insert**, `sr.getId()` is null, so the index is the only reliable link. `getFields()` lists the fields involved, which helps when a validation rule fires.

**Follow-ups:**
1. *Does the trigger still run for the failed records?* Yes, triggers run. When some records fail, Salesforce rolls back the chunk and re-runs the save for only the successful records (a limited number of retries), so trigger logic can run more than once for the same records. That's another reason to make triggers idempotent.
2. *What if inserting the log itself fails?* Wrap it, or publish a "Publish Immediately" Platform Event for logging so it survives a rollback (Q60).

---

### Q30. Batch over a custom `Iterable`  — 🟡 Medium

**Problem:** "The records to process don't come from one SOQL query: you need to build a work list from Custom Metadata (one item per external org to sync). Write a batch that iterates over custom objects, not sObjects."

**Solution:**
```apex
public with sharing class OrgSyncBatch implements Database.Batchable<OrgSyncBatch.SyncTarget> {

    public class SyncTarget {
        public String orgKey;
        public String namedCredential;
        public SyncTarget(String orgKey, String namedCredential) {
            this.orgKey = orgKey;
            this.namedCredential = namedCredential;
        }
    }

    // Custom iterator: shows the Iterator contract (hasNext / next)
    public class SyncTargetIterator implements Iterator<SyncTarget> {
        private final List<SyncTarget> items;
        private Integer index = 0;
        public SyncTargetIterator(List<SyncTarget> items) { this.items = items; }
        public Boolean hasNext() { return index < items.size(); }
        public SyncTarget next() {
            if (!hasNext()) {
                throw new NoSuchElementException();
            }
            return items[index++];
        }
    }

    public class SyncTargetIterable implements Iterable<SyncTarget> {
        public Iterator<SyncTarget> iterator() {
            List<SyncTarget> targets = new List<SyncTarget>();
            for (Org_Sync_Config__mdt cfg : Org_Sync_Config__mdt.getAll().values()) {
                if (cfg.Active__c) {
                    targets.add(new SyncTarget(cfg.DeveloperName, cfg.Named_Credential__c));
                }
            }
            return new SyncTargetIterator(targets);
        }
    }

    public Iterable<SyncTarget> start(Database.BatchableContext bc) {
        return new SyncTargetIterable();
    }

    public void execute(Database.BatchableContext bc, List<SyncTarget> scope) {
        for (SyncTarget t : scope) {
            System.debug('Syncing org ' + t.orgKey + ' via callout:' + t.namedCredential);
            // ... per-org work ...
        }
    }

    public void finish(Database.BatchableContext bc) {}
}
```
```apex
Database.executeBatch(new OrgSyncBatch(), 1);   // one org per chunk = one transaction per org
```

**Explanation:** `Database.Batchable<T>` can be typed to any class, and `start` returns an `Iterable<T>`. A plain `List<T>` also works because List implements `Iterable`. The custom `Iterator` shows the contract: `hasNext()` and `next()`. `NoSuchElementException` is a built-in system exception. A scope of 1 gives each org its own transaction and its own limits.

**Follow-ups:**
1. *Limits difference vs a QueryLocator?* With an `Iterable`, the 50 million row cursor doesn't apply. If `start` runs SOQL, the normal 50,000-row query limit applies, because the whole list is built in one transaction.
2. *When would you use an Iterable over a QueryLocator?* When the work items come from somewhere other than one query: callout results, CMDT, a computed date range, or several objects merged.

---

### Q31. Deactivate users who haven't logged in for 90 days  — 🟡 Medium

**Problem:** "Security wants every standard user who hasn't logged in for 90 days deactivated nightly. Never deactivate the running user or integration users. Some deactivations will fail (for example a default case owner), and that must not stop the rest."

**Solution:**
```apex
public without sharing class InactiveUserBatch implements Database.Batchable<SObject>, Database.Stateful {

    private final Datetime cutoff = Datetime.now().addDays(-90);
    private List<String> failures = new List<String>();

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Id runningUserId = UserInfo.getUserId();
        Datetime cutoffLocal = cutoff;
        return Database.getQueryLocator([
            SELECT Id, Username, LastLoginDate
            FROM User
            WHERE IsActive = true
              AND UserType = 'Standard'
              AND Id != :runningUserId
              AND Exclude_From_Auto_Deactivation__c = false
              AND (LastLoginDate < :cutoffLocal
                   OR (LastLoginDate = null AND CreatedDate < :cutoffLocal))
        ]);
    }

    public void execute(Database.BatchableContext bc, List<User> scope) {
        for (User u : scope) {
            u.IsActive = false;
        }
        List<Database.SaveResult> results = Database.update(scope, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess() && failures.size() < 200) {   // cap the stateful list
                failures.add(scope[i].Username + ': ' + results[i].getErrors()[0].getMessage());
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        if (!failures.isEmpty()) {
            System.debug(LoggingLevel.WARN, 'Could not deactivate:\n' + String.join(failures, '\n'));
        }
    }
}
```

**Explanation:** `without sharing` is deliberate: this is an admin maintenance job that has to see every user. Users who **never** logged in have a null `LastLoginDate`, so they're handled with a `CreatedDate` check. Without it, they'd be skipped forever, or brand-new users would be deactivated. The exclusion flag (a custom checkbox on User) protects integration users such as the Zoho sync user. Partial success matters because Salesforce blocks deactivating some users (for example one set as a default workflow user or the only owner of something), and those failures are only logged.

**Follow-ups:**
1. *Is updating User in a batch a mixed DML risk?* Only if the same transaction also does DML on non-setup objects. Here each chunk only updates Users, so it's fine. If you also logged to a custom object in `execute`, you'd hit `MIXED_DML_OPERATION`. Log in `finish` or via a Platform Event.
2. *Freeze instead of deactivate?* Freezing (`UserLogin.IsFrozen = true`) blocks login but keeps the license assigned and avoids ownership errors. It's a softer first step.

---

### Q32. Archive and then delete old Cases  — 🟡 Medium

**Problem:** "Storage is running out. Every night, copy Cases closed more than 2 years ago into `Case_Archive__c`, then delete the originals. A Case must never be deleted unless its archive copy was saved, and a re-run must not create duplicate archives."

**Solution:**
```apex
// Case_Archive__c: Original_Case_Id__c (Text(18), External Id, Unique), Case_Number__c, Subject__c,
//                  Description__c (Long Text), Account__c (Lookup), Closed_Date__c
public without sharing class CaseArchiveBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Datetime cutoff = Datetime.now().addYears(-2);
        return Database.getQueryLocator([
            SELECT Id, CaseNumber, Subject, Description, AccountId, ClosedDate
            FROM Case
            WHERE IsClosed = true AND ClosedDate < :cutoff
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Case> scope) {
        List<Case_Archive__c> archives = new List<Case_Archive__c>();
        for (Case c : scope) {
            archives.add(new Case_Archive__c(
                Original_Case_Id__c = c.Id,
                Case_Number__c      = c.CaseNumber,
                Subject__c          = c.Subject,
                Description__c      = c.Description,
                Account__c          = c.AccountId,
                Closed_Date__c      = c.ClosedDate
            ));
        }
        // Upsert on the external Id: a re-run updates the same archive row instead of duplicating it
        List<Database.UpsertResult> results =
            Database.upsert(archives, Case_Archive__c.Original_Case_Id__c, false);

        List<Case> toDelete = new List<Case>();
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                toDelete.add(scope[i]);       // only delete what was safely archived
            }
        }
        if (!toDelete.isEmpty()) {
            Database.delete(toDelete, false);
            Database.emptyRecycleBin(toDelete);   // optional: frees storage now rather than after 15 days
        }
    }

    public void finish(Database.BatchableContext bc) {}
}
```

**Explanation:** Ordering is the safety net: archive first, check each `UpsertResult`, and delete only the matching originals. If the job fails between the upsert and the delete, the next run upserts the same archive rows (no duplicates, thanks to the unique External Id) and then deletes. The archive lookup to Account must be a **lookup**, not master-detail, so deleting the Account later doesn't wipe the archive in unexpected ways.

**Follow-ups:**
1. *What about EmailMessages, attachments and CaseComments?* They're deleted with the Case (cascade). Archive them first (for example as Files linked to the archive record) if they matter, or use a Big Object or an external archive.
2. *`emptyRecycleBin` risks?* It's permanent, so there's no undelete. Only use it once the business signs off. It can take up to 10,000 records per call.

---

### Q33. Batch chaining in `finish`  — 🟡 Medium

**Problem:** "Nightly, first clean up Accounts (Q26), and only after that finishes, run the Contact cleanup (Q28). The second job must not start if the first had failures."

**Solution:**
```apex
public with sharing class AccountStageOneBatch implements Database.Batchable<SObject> {

    private final Boolean chainNext;

    public AccountStageOneBatch(Boolean chainNext) {
        this.chainNext = chainNext;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Rating FROM Account WHERE Rating = null]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        for (Account a : scope) {
            a.Rating = 'Cold';
        }
        update scope;
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [SELECT NumberOfErrors FROM AsyncApexJob WHERE Id = :bc.getJobId()];
        if (!chainNext) {
            return;
        }
        if (job.NumberOfErrors == 0) {
            Database.executeBatch(new ContactCleanupBatch(), 200);   // stage 2
        } else {
            System.debug(LoggingLevel.ERROR, 'Stage 1 had ' + job.NumberOfErrors + ' failed chunks; stage 2 skipped.');
        }
    }
}
```

**Explanation:** `finish` is the only place a batch can start another batch. (`execute` can't, and `start` shouldn't.) Checking `NumberOfErrors` on `AsyncApexJob` turns the chain into a simple pipeline with a gate. The `chainNext` flag lets you run stage 1 alone, which is handy in tests and for manual reruns.

**Follow-ups:**
1. *What if 5 batches are already running?* The new job goes into the **Apex Flex Queue** with status `Holding` (up to 100 jobs) and starts when a slot frees up. Above 100, `executeBatch` throws.
2. *Batch chaining vs one Queueable orchestrator?* For several stages with branching, a small Queueable "orchestrator" or a status record per stage is easier to monitor and restart than a long chain of `finish` calls.

---

### Q34. Batch with callouts (`Database.AllowsCallouts`)  — 🔴 Hard

**Problem:** "Nightly, push every Lead flagged `Zoho_Sync_Pending__c = true` to Zoho CRM. Zoho accepts up to 100 records per call. Record the Zoho Id or the failure on each Lead."

**Solution:**
```apex
public with sharing class ZohoLeadPushBatch
        implements Database.Batchable<SObject>, Database.AllowsCallouts {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, FirstName, LastName, Company, Email, Zoho_Id__c
            FROM Lead
            WHERE Zoho_Sync_Pending__c = true AND IsConverted = false
        ]);
    }

    // Run with scope 100: ONE callout per chunk, far below the 100-callouts-per-transaction limit
    public void execute(Database.BatchableContext bc, List<Lead> scope) {
        List<Map<String, Object>> data = new List<Map<String, Object>>();
        for (Lead l : scope) {
            data.add(new Map<String, Object>{
                'First_Name' => l.FirstName,
                'Last_Name'  => l.LastName,
                'Company'    => l.Company,
                'Email'      => l.Email,
                'SF_Id'      => l.Id
            });
        }

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/Leads/upsert');   // path depends on your Zoho API version
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(60000);
        req.setBody(JSON.serialize(new Map<String, Object>{
            'data' => data,
            'duplicate_check_fields' => new List<String>{ 'SF_Id' }
        }));

        // 1) Callout FIRST ...
        HttpResponse res;
        String transportError;
        try {
            res = new Http().send(req);
        } catch (CalloutException e) {
            transportError = e.getMessage();
        }

        // 2) ... then DML
        for (Integer i = 0; i < scope.size(); i++) {
            scope[i].Zoho_Last_Error__c = null;
        }
        if (transportError != null || res.getStatusCode() >= 300) {
            String msg = (transportError != null) ? transportError
                       : res.getStatusCode() + ' ' + res.getBody().left(500);
            for (Lead l : scope) {
                l.Zoho_Last_Error__c = msg;     // leave the pending flag set so the next run retries
            }
        } else {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            List<Object> results = (List<Object>) body.get('data');   // one result per record, request order
            for (Integer i = 0; i < scope.size() && i < results.size(); i++) {
                Map<String, Object> r = (Map<String, Object>) results[i];
                if ('success'.equalsIgnoreCase(String.valueOf(r.get('status')))) {
                    Map<String, Object> details = (Map<String, Object>) r.get('details');
                    scope[i].Zoho_Id__c = String.valueOf(details.get('id'));
                    scope[i].Zoho_Sync_Pending__c = false;
                } else {
                    scope[i].Zoho_Last_Error__c = String.valueOf(r.get('message')).left(255);
                }
            }
        }
        Database.update(scope, false);
    }

    public void finish(Database.BatchableContext bc) {}
}
```
```apex
Database.executeBatch(new ZohoLeadPushBatch(), 100);
```

**Explanation:** Without `Database.AllowsCallouts`, the callout in `execute` throws a `CalloutException`. The limit math matters: each `execute` is one transaction with **100 callouts** and **120 seconds** total callout time, so scope 100 with one bulk call per chunk is safe. Doing all callouts before any DML avoids the "uncommitted work pending" error (Q78). Failed records keep `Zoho_Sync_Pending__c = true`, so the next night retries them automatically, and the job is idempotent because Zoho upserts on `SF_Id`.

**Follow-ups:**
1. *Zoho returns 429 (rate limit). What do you do?* Stop calling for the rest of the chunk, leave records pending, and lower the batch's throughput (smaller scope, fewer jobs). For near-real-time pushes, a Queueable with `AsyncOptions` delay (Q45) gives you backoff.
2. *How do you test this?* `Test.setMock(HttpCalloutMock.class, ...)` with a mock that returns one result per record, scope ≤ records inserted, inside `startTest/stopTest` (Q65, Q66).
3. *Why `String.valueOf(r.get('message'))` and not a cast?* `String.valueOf(null)` returns `'null'` rather than throwing. Defensive parsing matters with third-party JSON.

---

### Q35. `Database.RaisesPlatformEvents` plus a `BatchApexErrorEvent` trigger  — 🔴 Hard

**Problem:** "When a chunk of the nightly batch throws an unhandled exception (including limit exceptions), record which records were in that chunk so support can reprocess them."

**Solution:**
```apex
public with sharing class OpportunityScoringBatch
        implements Database.Batchable<SObject>, Database.RaisesPlatformEvents {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Amount, Probability FROM Opportunity WHERE IsClosed = false]);
    }

    public void execute(Database.BatchableContext bc, List<Opportunity> scope) {
        for (Opportunity o : scope) {
            o.Score__c = (o.Amount == null ? 0 : o.Amount) * (o.Probability == null ? 0 : o.Probability) / 100;
        }
        update scope;   // an unhandled exception here publishes a BatchApexErrorEvent
    }

    public void finish(Database.BatchableContext bc) {}
}
```
```apex
trigger BatchApexErrorTrigger on BatchApexErrorEvent (after insert) {
    List<Batch_Error_Log__c> logs = new List<Batch_Error_Log__c>();
    for (BatchApexErrorEvent evt : Trigger.new) {
        logs.add(new Batch_Error_Log__c(
            Async_Apex_Job_Id__c = evt.AsyncApexJobId,
            Phase__c             = evt.Phase,            // START, EXECUTE or FINISH
            Exception_Type__c    = evt.ExceptionType,
            Message__c           = evt.Message,
            Stack_Trace__c       = evt.StackTrace,
            Record_Ids__c        = evt.JobScope,         // comma-separated Ids of the failed chunk
            Scope_Truncated__c   = evt.DoesExceedJobScopeMaxLength
        ));
    }
    insert logs;
}
```

**Explanation:** Marking the batch with `Database.RaisesPlatformEvents` makes the platform publish a `BatchApexErrorEvent` whenever a phase fails with an unhandled exception, **including uncatchable `LimitException`s** that a try/catch can never log. The event trigger runs in a separate transaction as the Automated Process user, so the log insert isn't rolled back with the failed chunk. `JobScope` gives the Ids so a "retry" batch can query exactly those records.

**Follow-ups:**
1. *Why not just try/catch in `execute`?* A try/catch can't catch `LimitException`, and catching everything hides failures from `NumberOfErrors`. Use the event for unexpected failures, and `SaveResult` handling (Q29) for expected record-level errors.
2. *How do you test it?* Force an exception in `execute`, then call `Test.getEventBus().deliver()` after `Test.stopTest()` to deliver the event, and assert the log record. Catch the batch's exception around `stopTest()` if it bubbles up.
3. *What if `JobScope` is too long?* `DoesExceedJobScopeMaxLength` is true and the Id list is truncated. Use a smaller scope for jobs that need reprocessing.

---

### Q36. Processing 500K+ records with a selective, incremental query  — 🔴 Hard

**Problem:** "Nightly, copy every Account changed since the last successful run into a staging object that feeds Data Cloud and two other orgs. Volumes are 500K+ Accounts, of which maybe 20K change per day. Don't reprocess everything every night, don't miss changes that happen while the job is running, and don't advance the checkpoint if the run fails."

**Solution:**
```apex
// Hierarchy Custom Setting (org default): Sync_Checkpoint__c.Last_Successful_Run__c (Datetime)
// Staging object: Account_Sync_Staging__c with Source_Account_Id__c (External Id, Unique)
public without sharing class AccountIncrementalSyncBatch
        implements Database.Batchable<SObject>, Database.Stateful {

    private Datetime windowStart;
    private Datetime windowEnd;
    private Integer failedRows = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Sync_Checkpoint__c cp = Sync_Checkpoint__c.getOrgDefaults();
        windowStart = (cp.Last_Successful_Run__c != null)
            ? cp.Last_Successful_Run__c
            : Datetime.now().addDays(-1);                  // first run: last 24h only
        windowEnd = Datetime.now();                         // fixed upper bound for THIS run

        Datetime fromTs = windowStart;
        Datetime toTs = windowEnd;
        return Database.getQueryLocator([
            SELECT Id, Name, Phone, BillingCity, BillingCountry, Industry, OwnerId, SystemModstamp
            FROM Account
            WHERE SystemModstamp > :fromTs AND SystemModstamp <= :toTs   // indexed field, bounded range
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        List<Account_Sync_Staging__c> rows = new List<Account_Sync_Staging__c>();
        for (Account a : scope) {
            rows.add(new Account_Sync_Staging__c(
                Source_Account_Id__c = a.Id,
                Name__c              = a.Name,
                Phone__c             = a.Phone,
                Billing_City__c      = a.BillingCity,
                Billing_Country__c   = a.BillingCountry,
                Industry__c          = a.Industry,
                Source_Modstamp__c   = a.SystemModstamp
            ));
        }
        for (Database.UpsertResult r :
                Database.upsert(rows, Account_Sync_Staging__c.Source_Account_Id__c, false)) {
            if (!r.isSuccess()) {
                failedRows++;
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [SELECT NumberOfErrors FROM AsyncApexJob WHERE Id = :bc.getJobId()];
        if (job.NumberOfErrors == 0 && failedRows == 0) {
            Sync_Checkpoint__c cp = Sync_Checkpoint__c.getOrgDefaults();
            cp.Last_Successful_Run__c = windowEnd;          // advance ONLY on a clean run
            upsert cp;
        }
        // else: keep the old checkpoint, so the next run re-covers the same window (upsert = no duplicates)
    }
}
```

**Explanation:** Four ideas interviewers look for:
1. **Bounded window**: `windowEnd` is captured in `start`, so a record edited at 02:10 during a run that started at 02:00 is picked up **next** run, never lost.
2. **Selective filter**: `SystemModstamp` is indexed by default, and a one-day range over 500K rows returns about 4%, well under the selectivity threshold, so the QueryLocator starts fast instead of scanning the table.
3. **Idempotent writes**: upsert on a unique External Id means a re-run of the same window is safe.
4. **Checkpoint only on success**: a failed chunk keeps the old checkpoint, so the window is retried.

The batch writes to a **separate** staging object on purpose. If it updated the Accounts themselves, their `SystemModstamp` would move past `windowEnd` and every processed record would be picked up again the next night.

**Follow-ups:**
1. *`SystemModstamp` vs `LastModifiedDate`?* `SystemModstamp` also changes on system updates (for example a rollup recalculation), and it's the indexed one. `LastModifiedDate` only changes on user or API edits. Use `SystemModstamp` for "anything changed" syncs.
2. *What batch size for 20K changes?* The default 200 gives 100 chunks. If each row triggered heavy logic you'd go smaller. For a plain upsert, 200 to 2,000 is fine. Measure CPU in a full sandbox.
3. *How would deletes reach the other orgs?* Deleted rows aren't in this query. Use `ALL ROWS` with `IsDeleted = true` in a separate pass, or Change Data Capture (Q61), which publishes DELETE events.

---

### Q37. Reusable dynamic batch with bind variables and a concurrency guard  — 🔴 Hard

**Problem:** "Admins keep asking for one-off 'set field X to value Y where Z' jobs. Build a single reusable batch: object, field, value and a WHERE clause with bind variables are passed in. It must be safe against SOQL injection, and two runs of the same job must not overlap."

**Solution:**
```apex
public without sharing class GenericFieldUpdateBatch implements Database.Batchable<SObject> {

    public class GenericBatchException extends Exception {}

    private final String soql;
    private final Map<String, Object> binds;
    private final String fieldName;
    private final Object newValue;

    // whereClause must use :bindNames only, never concatenated user input
    public GenericFieldUpdateBatch(String objectName, String fieldName, Object newValue,
                                   String whereClause, Map<String, Object> binds) {
        Schema.SObjectType sot = Schema.getGlobalDescribe().get(objectName);
        if (sot == null) {
            throw new GenericBatchException('Unknown object: ' + objectName);
        }
        Schema.SObjectField fld = sot.getDescribe().fields.getMap().get(fieldName.toLowerCase());
        if (fld == null || !fld.getDescribe().isUpdateable()) {
            throw new GenericBatchException('Unknown or read-only field: ' + fieldName);
        }
        // Names come from the describe result, not from the caller's string
        String safeObject = sot.getDescribe().getName();
        String safeField  = fld.getDescribe().getName();
        this.soql = 'SELECT Id, ' + safeField + ' FROM ' + safeObject
                  + (String.isBlank(whereClause) ? '' : ' WHERE ' + whereClause);
        this.binds = (binds == null) ? new Map<String, Object>() : binds;
        this.fieldName = safeField;
        this.newValue = newValue;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocatorWithBinds(soql, binds, AccessLevel.SYSTEM_MODE);
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        for (SObject rec : scope) {
            rec.put(fieldName, newValue);
        }
        Database.update(scope, false);
    }

    public void finish(Database.BatchableContext bc) {}

    // Concurrency guard: refuse to start if this class already has a job queued or running
    public static Id runExclusive(GenericFieldUpdateBatch job, Integer scopeSize) {
        Integer active = [
            SELECT COUNT() FROM AsyncApexJob
            WHERE JobType = 'BatchApex'
              AND ApexClass.Name = 'GenericFieldUpdateBatch'
              AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
        ];
        if (active > 0) {
            throw new GenericBatchException('GenericFieldUpdateBatch is already running.');
        }
        return Database.executeBatch(job, scopeSize);
    }
}
```
```apex
// Usage: close stale Cases for one region
GenericFieldUpdateBatch.runExclusive(
    new GenericFieldUpdateBatch('Case', 'Status', 'Closed',
        'Region__c = :region AND LastModifiedDate < :cutoff',
        new Map<String, Object>{ 'region' => 'EMEA', 'cutoff' => Datetime.now().addDays(-365) }),
    200);
```

**Explanation:** Injection is blocked in two ways: object and field names are **whitelisted through `Schema` describe** (the SOQL uses the describe's canonical name, not the input), and values travel as **bind variables** through `Database.getQueryLocatorWithBinds`, so they're never parsed as SOQL. `AccessLevel.SYSTEM_MODE` is explicit because this is an admin tool. Pass `AccessLevel.USER_MODE` if it's ever exposed to normal users. The guard queries `AsyncApexJob` for the same class in any active status, including `Holding` in the flex queue.

**Follow-ups:**
1. *Is the guard race-free?* No. Two callers can both count 0 at the same moment. For a strict lock, update a single "lock" record `FOR UPDATE`, or use `AsyncOptions.DuplicateSignature` with a Queueable starter (Q45).
2. *Why store the field as a `String` rather than a `Schema.SObjectField` member?* Batch state is serialized between transactions. Primitives always serialize cleanly, and some describe types can't be serialized, so keep the state primitive.
3. *Can the WHERE clause itself be injected?* Yes, if it's built from user input. In this design it comes from code or trusted admin config only. Never let end users type it.

---

## Section 3 — Queueable Apex

### Q38. Basic Queueable  — 🟢 Easy

**Problem:** "After an Opportunity is Closed Won, create an onboarding Task for the Account owner, but do it asynchronously so the user's save stays fast. Return the job Id so it can be monitored."

**Solution:**
```apex
public with sharing class OnboardingTaskJob implements Queueable {

    private final Set<Id> opportunityIds;

    public OnboardingTaskJob(Set<Id> opportunityIds) {
        this.opportunityIds = opportunityIds;
    }

    public void execute(QueueableContext ctx) {
        List<Task> tasks = new List<Task>();
        for (Opportunity o : [
            SELECT Id, Name, Account.OwnerId
            FROM Opportunity
            WHERE Id IN :opportunityIds AND AccountId != null
        ]) {
            tasks.add(new Task(
                WhatId       = o.Id,
                OwnerId      = o.Account.OwnerId,
                Subject      = 'Start onboarding: ' + o.Name,
                ActivityDate = Date.today().addDays(3)
            ));
        }
        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }
}
```
```apex
Id jobId = System.enqueueJob(new OnboardingTaskJob(closedWonIds));
// Monitor: SELECT Status, NumberOfErrors, ExtendedStatus FROM AsyncApexJob WHERE Id = :jobId
```

**Explanation:** A Queueable is a class implementing `Queueable` with one method, `execute(QueueableContext)`. `System.enqueueJob` returns an `AsyncApexJob` Id straight away, which `@future` can't do. The job runs later in its own transaction with **async limits** (200 SOQL, 12 MB heap, 60 s CPU). It takes Ids and re-queries, so it works with fresh data.

**Follow-ups:**
1. *How many can you enqueue?* 50 per synchronous transaction, and only **1** from inside an async transaction (Queueable, Batch `execute`, `@future`).
2. *Is the order of Queueables guaranteed?* No. Two jobs enqueued in sequence may run in either order. If order matters, chain them (Q40).

---

### Q39. Passing sObjects and state into a Queueable  — 🟢 Easy

**Problem:** "A Queueable must receive a list of Accounts plus a 'reason' configuration object (not just Ids). Show how, and explain the risk."

**Solution:**
```apex
public with sharing class AccountReviewJob implements Queueable {

    public class ReviewConfig {
        public String reason;
        public Integer dueInDays;
        public ReviewConfig(String reason, Integer dueInDays) {
            this.reason = reason;
            this.dueInDays = dueInDays;
        }
    }

    private final List<Account> accounts;     // sObjects: allowed in Queueable, NOT in @future
    private final ReviewConfig config;        // custom class: also allowed

    public AccountReviewJob(List<Account> accounts, ReviewConfig config) {
        this.accounts = accounts;
        this.config = config;
    }

    public void execute(QueueableContext ctx) {
        // The list is a SNAPSHOT from enqueue time; re-query the fields that may have changed
        Set<Id> accountIds = new Map<Id, Account>(accounts).keySet();
        Map<Id, Account> fresh = new Map<Id, Account>([
            SELECT Id, OwnerId, Rating FROM Account WHERE Id IN :accountIds
        ]);
        List<Task> tasks = new List<Task>();
        for (Account a : fresh.values()) {
            if (a.Rating == 'Hot') {
                continue;   // someone already reviewed it since enqueue
            }
            tasks.add(new Task(
                WhatId = a.Id, OwnerId = a.OwnerId,
                Subject = 'Review: ' + config.reason,
                ActivityDate = Date.today().addDays(config.dueInDays)
            ));
        }
        insert tasks;
    }
}
```
```apex
System.enqueueJob(new AccountReviewJob(accs, new AccountReviewJob.ReviewConfig('Low engagement', 5)));
```

**Explanation:** A Queueable's member variables are **serialized** at enqueue time and deserialized when the job runs, so sObjects, lists, maps and custom classes all work. That's the big difference from `@future`, which only takes primitives. The risk is **stale data**: the records are a copy from enqueue time. The job re-queries the fields it depends on and skips records that changed.

**Follow-ups:**
1. *Is there a size limit on the state?* The serialized job counts toward heap in the enqueuing transaction, and very large state slows the job. Pass Ids and small config, and re-query.
2. *Can you pass an `HttpRequest` or a `Savepoint`?* Avoid it. Some system types aren't serializable. Keep the state to sObjects, primitives and your own classes.

---

### Q40. Chaining Queueables to process chunks  — 🟡 Medium

**Problem:** "You have 30,000 Contact Ids to update with heavy per-record logic. One Queueable can't do it within limits. Process them 2,000 at a time by chaining."

**Solution:**
```apex
public with sharing class ContactChunkJob implements Queueable {

    private static final Integer CHUNK_SIZE = 2000;

    // Chaining isn't allowed in Apex tests (see Q80), so tests switch it off
    @TestVisible
    private static Boolean chainingEnabled = !Test.isRunningTest();

    private final List<Id> remaining;

    public ContactChunkJob(List<Id> contactIds) {
        this.remaining = contactIds;
    }

    public void execute(QueueableContext ctx) {
        List<Id> current = new List<Id>();
        List<Id> rest = new List<Id>();
        for (Integer i = 0; i < remaining.size(); i++) {
            if (i < CHUNK_SIZE) {
                current.add(remaining[i]);
            } else {
                rest.add(remaining[i]);
            }
        }

        List<Contact> contacts = [SELECT Id, Email, Email_Domain__c FROM Contact WHERE Id IN :current];
        for (Contact c : contacts) {
            c.Email_Domain__c = (c.Email == null) ? null : c.Email.substringAfter('@').toLowerCase();
        }
        Database.update(contacts, false);

        if (!rest.isEmpty() && chainingEnabled) {
            System.enqueueJob(new ContactChunkJob(rest));   // max ONE child job from a Queueable
        }
    }
}
```

**Explanation:** Each link in the chain is a new transaction with fresh limits, so 30,000 records become 15 jobs of 2,000. A Queueable can enqueue **one** child, and chain depth is unlimited in production (Developer and Trial orgs stop at 5). The full Id list is carried along, which is fine for 30K Ids (about 0.5 MB). For hundreds of thousands, use Batch Apex or an Apex Cursor (Q47) instead of holding every Id in state.

**Follow-ups:**
1. *How do you stop a runaway chain?* Use `AsyncOptions.MaximumQueueableStackDepth` (Q45), or a custom-setting kill switch checked at the start of `execute`.
2. *Batch or chained Queueable?* Batch for "every record matching a query", with built-in chunking and monitoring. Chained Queueable for smaller, dynamic work lists, ordered steps, or callout-paced work.

---

### Q41. Callout Queueable with a Named Credential  — 🟡 Medium

**Problem:** "When a Contact's email changes, look the person up in Zoho CRM by email and store the Zoho Contact Id. Use a Named Credential, handle non-200 responses, and don't do DML before the callout."

**Solution:**
```apex
public with sharing class ZohoContactLookupJob implements Queueable, Database.AllowsCallouts {

    public class ZohoException extends Exception {}

    private final Set<Id> contactIds;

    public ZohoContactLookupJob(Set<Id> contactIds) {
        this.contactIds = contactIds;
    }

    public void execute(QueueableContext ctx) {
        List<Contact> contacts = [
            SELECT Id, Email FROM Contact WHERE Id IN :contactIds AND Email != null LIMIT 90
        ];   // stay under 100 callouts per transaction (one callout per Contact here)

        Map<Id, String> zohoIdByContact = new Map<Id, String>();
        Map<Id, String> errorByContact = new Map<Id, String>();

        // 1) All callouts first
        for (Contact c : contacts) {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:Zoho_CRM/crm/v3/Contacts/search?email='
                            + EncodingUtil.urlEncode(c.Email, 'UTF-8'));
            req.setMethod('GET');
            req.setTimeout(20000);
            try {
                HttpResponse res = new Http().send(req);
                if (res.getStatusCode() == 200) {
                    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    List<Object> data = (List<Object>) body.get('data');
                    if (data != null && !data.isEmpty()) {
                        zohoIdByContact.put(c.Id, String.valueOf(((Map<String, Object>) data[0]).get('id')));
                    }
                } else if (res.getStatusCode() == 204) {
                    // Zoho returns 204 No Content when nothing matches: not an error
                } else {
                    errorByContact.put(c.Id, res.getStatusCode() + ' ' + res.getBody().left(200));
                }
            } catch (CalloutException e) {
                errorByContact.put(c.Id, e.getMessage().left(255));
            }
        }

        // 2) Then DML
        List<Contact> updates = new List<Contact>();
        for (Id cId : zohoIdByContact.keySet()) {
            updates.add(new Contact(Id = cId, Zoho_Id__c = zohoIdByContact.get(cId), Zoho_Last_Error__c = null));
        }
        for (Id cId : errorByContact.keySet()) {
            updates.add(new Contact(Id = cId, Zoho_Last_Error__c = errorByContact.get(cId)));
        }
        Database.update(updates, false);
    }
}
```

**Explanation:** `Database.AllowsCallouts` is required for callouts from a Queueable. `callout:Zoho_CRM` points at a Named Credential whose External Credential handles Zoho's OAuth refresh-token flow, so there's no token code and no Remote Site Setting. All callouts run before any DML. The `LIMIT 90` keeps the job under the 100-callout limit. Contacts left over are handled by a chained job or the nightly batch. The email is URL-encoded, because a `+` in an address would otherwise break the query string.

**Follow-ups:**
1. *Where does the OAuth token live?* In the External Credential's principal (per-org or per-user). Users or the integration user need a Permission Set granting access to that principal.
2. *How would you make 1,000 lookups faster?* Use a bulk or search endpoint that accepts several criteria if the API has one. Otherwise, split into chained jobs of about 90.

---

### Q42. Queueable vs `@future`, side by side  — 🟡 Medium

**Problem:** "Implement 'recalculate Account health asynchronously' both as `@future` and as a Queueable, and explain when you'd pick each."

**Solution:**
```apex
public with sharing class AccountHealthFuture {
    @future
    public static void recalc(Set<Id> accountIds) {        // primitives / collections of primitives only
        AccountHealthService.recalc(accountIds);
    }
}
```
```apex
public with sharing class AccountHealthJob implements Queueable {
    private final Set<Id> accountIds;
    public AccountHealthJob(Set<Id> accountIds) { this.accountIds = accountIds; }
    public void execute(QueueableContext ctx) {
        AccountHealthService.recalc(accountIds);
    }
}
```
```apex
public with sharing class AccountHealthService {
    public static void recalc(Set<Id> accountIds) {
        List<Account> accs = [
            SELECT Id, (SELECT Id FROM Cases WHERE IsClosed = false)
            FROM Account WHERE Id IN :accountIds
        ];
        for (Account a : accs) {
            Integer openCases = a.Cases.size();
            a.Health__c = openCases == 0 ? 'Green' : (openCases < 5 ? 'Amber' : 'Red');
        }
        update accs;
    }
}
```
```apex
AccountHealthFuture.recalc(ids);                          // returns nothing
Id jobId = System.enqueueJob(new AccountHealthJob(ids));  // returns a monitorable job Id
```

| | `@future` | Queueable |
|---|---|---|
| Parameters | Primitives and collections of primitives | Any serializable state (sObjects, custom classes) |
| Job Id / monitoring | No | Yes, `enqueueJob` returns the `AsyncApexJob` Id |
| Chaining | No (can't call a future from a future) | Yes, one child per job |
| Finalizers, delay, dedup | No | Yes (`System.attachFinalizer`, `AsyncOptions`) |
| Callouts | `@future(callout=true)` | `Database.AllowsCallouts` |
| Called from Batch | No | Yes, one per `execute` |
| Per-transaction limit | 50 | 50 sync, 1 from async |

**Explanation:** Putting the logic in a service and keeping both wrappers thin is the important design point: the async mechanism becomes a detail. In 2026 the default answer is Queueable. `@future` is still fine for very small fire-and-forget work, especially the mixed DML fix (Q50).

**Follow-ups:**
1. *Any case where `@future` is better?* It's the shortest code for a quick setup-object DML or one callout. Otherwise, no.
2. *Which limits apply inside both?* The same async limits: 200 SOQL, 12 MB heap, 60 s CPU.

---

### Q43. Enqueue once per transaction (no "Too many queueable jobs")  — 🟡 Medium

**Problem:** "An Account trigger enqueues a sync Queueable. During a 10,000-record data load (50 trigger chunks), and when the Accounts are updated from a batch, you get `Too many queueable jobs added to the queue`. Fix it."

**Solution:**
```apex
trigger AccountTrigger on Account (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        AccountSyncEnqueuer.flagForSync(Trigger.new, Trigger.oldMap);
    } else {
        AccountSyncEnqueuer.enqueueOnce();
    }
}
```
```apex
public with sharing class AccountSyncEnqueuer {

    private static Boolean enqueuedThisTransaction = false;

    // BEFORE trigger: mark records, no DML needed
    public static void flagForSync(List<Account> newList, Map<Id, Account> oldMap) {
        for (Account a : newList) {
            Account old = (oldMap == null) ? null : oldMap.get(a.Id);
            if (old == null || a.Name != old.Name || a.Phone != old.Phone) {
                a.Sync_Status__c = 'Pending';
            }
        }
    }

    // AFTER trigger: at most ONE job per transaction, whatever the number of chunks
    public static void enqueueOnce() {
        if (enqueuedThisTransaction) {
            return;
        }
        if (Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs()) {
            return;   // no capacity (e.g. called from a Queueable that already enqueued); the scheduled sweep picks it up
        }
        System.enqueueJob(new AccountSyncJob());
        enqueuedThisTransaction = true;
    }
}
```
```apex
public with sharing class AccountSyncJob implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext ctx) {
        // Query by STATUS, not by Ids captured at enqueue time: picks up every chunk's records
        List<Account> pending = [
            SELECT Id, Name, Phone FROM Account WHERE Sync_Status__c = 'Pending' LIMIT 200
        ];
        // ... callouts, then set Sync_Status__c = 'Synced' / 'Failed' ...
        // If more remain, enqueue one follow-up job (one child is allowed)
    }
}
```

**Explanation:** The bug came from enqueueing one job **per trigger chunk** (and from async contexts, where only one enqueue is allowed). Static variables live for the whole transaction, so `enqueuedThisTransaction` makes the 2nd to 50th chunks skip enqueueing. Because the job runs **after** the transaction commits, it queries `Sync_Status__c = 'Pending'` and sees the records from **all** chunks. A scheduled job that sweeps `Pending` records is the backstop when no capacity is left.

**Follow-ups:**
1. *Why flag in the before trigger?* Setting a field on `Trigger.new` in `before` costs no DML, and the flag is committed with the record itself, so it's atomic with the change.
2. *What about `AsyncOptions.DuplicateSignature`?* It prevents duplicate jobs **across transactions** (for example two users saving at once). The static flag only covers one transaction. They complement each other (Q45).

---

### Q44. Transaction Finalizer for retry and logging  — 🔴 Hard

**Problem:** "The Zoho push Queueable sometimes dies: Zoho returns 503, or the job hits a CPU limit you can't catch. Always log the outcome, and retry up to 3 times with an increasing delay."

**Solution:**
```apex
public with sharing class ZohoPushJob implements Queueable, Database.AllowsCallouts {

    public class ZohoTransientException extends Exception {}

    public final Set<Id> accountIds;
    public final Integer attempt;

    public ZohoPushJob(Set<Id> accountIds, Integer attempt) {
        this.accountIds = accountIds;
        this.attempt = attempt;
    }

    public void execute(QueueableContext ctx) {
        // Attach FIRST, so even a LimitException later in this method still runs the finalizer
        System.attachFinalizer(new ZohoPushFinalizer(this));

        List<Account> accs = [SELECT Id, Name, Phone FROM Account WHERE Id IN :accountIds];
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/Accounts/upsert');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(new Map<String, Object>{ 'data' => toZoho(accs) }));
        HttpResponse res = new Http().send(req);

        if (res.getStatusCode() == 429 || res.getStatusCode() >= 500) {
            throw new ZohoTransientException('Zoho ' + res.getStatusCode());   // let the finalizer retry
        }
        for (Account a : accs) {
            a.Sync_Status__c = 'Synced';
        }
        update accs;
    }

    private static List<Map<String, Object>> toZoho(List<Account> accs) {
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (Account a : accs) {
            rows.add(new Map<String, Object>{ 'Account_Name' => a.Name, 'Phone' => a.Phone, 'SF_Id' => a.Id });
        }
        return rows;
    }
}
```
```apex
public with sharing class ZohoPushFinalizer implements Finalizer {

    private static final Integer MAX_ATTEMPTS = 3;
    private final ZohoPushJob job;

    public ZohoPushFinalizer(ZohoPushJob job) {
        this.job = job;
    }

    public void execute(FinalizerContext ctx) {
        Integration_Log__c log = new Integration_Log__c(
            Job_Id__c  = ctx.getAsyncApexJobId(),
            Attempt__c = job.attempt,
            Status__c  = String.valueOf(ctx.getResult())       // SUCCESS or UNHANDLED_EXCEPTION
        );

        if (ctx.getResult() == ParentJobResult.UNHANDLED_EXCEPTION) {
            log.Message__c = ctx.getException().getTypeName() + ': ' + ctx.getException().getMessage();
            if (job.attempt < MAX_ATTEMPTS) {
                Integer delayMinutes = Math.pow(2, job.attempt).intValue();    // 2, 4, 8 minutes (max 10)
                System.enqueueJob(new ZohoPushJob(job.accountIds, job.attempt + 1), delayMinutes);
            } else {
                List<Account> failed = new List<Account>();
                for (Id accId : job.accountIds) {
                    failed.add(new Account(Id = accId, Sync_Status__c = 'Failed'));
                }
                update failed;
            }
        }
        insert log;
    }
}
```
```apex
System.enqueueJob(new ZohoPushJob(accountIds, 1));
```

**Explanation:** `System.attachFinalizer` registers a `Finalizer` that runs in its **own transaction** after the Queueable ends, whether it succeeded or failed, including **uncatchable limit exceptions**. Any DML the failed job did is rolled back, but the finalizer's log insert is committed. `ctx.getResult()` returns a `ParentJobResult` (`SUCCESS` or `UNHANDLED_EXCEPTION`), and `ctx.getException()` gives the error. The finalizer re-enqueues the job with `System.enqueueJob(job, delayInMinutes)` for exponential backoff (delay 0 to 10 minutes). The finalizer holds the job's state through its constructor, because it's serialized along with the job.

**Follow-ups:**
1. *Retry limits?* A finalizer can enqueue **one** async job. The platform allows a failing Queueable to be re-enqueued by its finalizer up to 5 consecutive times. Keep your own `attempt` counter well below that.
2. *Can you attach more than one finalizer?* No, one per Queueable execution. Calling `attachFinalizer` twice throws.
3. *Why throw on 503 instead of handling it inline?* Throwing hands control to one retry path (the finalizer) for both "expected" transient errors and unexpected crashes, so there's only one place to reason about retries.

---

### Q45. `AsyncOptions`: delay, max stack depth, duplicate signature  — 🔴 Hard

> **⚠️ Release-dependent:** `AsyncOptions`, `AsyncInfo` and `QueueableDuplicateSignature` became generally available around the Winter '24 / Spring '24 releases. They need a class API version that supports them. Confirm the exact property names in the current Apex Reference before an interview.

**Problem:** "Three requirements for the Zoho sync job: (a) wait 5 minutes before running, so bursts of edits are batched together; (b) a self-chaining job must never go deeper than 20 links; (c) never queue two sync jobs for the same Account at the same time, even across different users' transactions."

**Solution:**
```apex
public with sharing class AccountSyncScheduler {

    public static Id enqueueSync(Id accountId) {
        AsyncOptions opts = new AsyncOptions();
        opts.MinimumQueueableDelayInMinutes = 5;                  // (a) 0 to 10 minutes
        opts.MaximumQueueableStackDepth = 20;                     // (b) cap the chain
        opts.DuplicateSignature = QueueableDuplicateSignature.Builder()   // (c) dedupe across transactions
            .addString('AccountSync')
            .addId(accountId)
            .build();
        try {
            return System.enqueueJob(new AccountSyncChainJob(accountId), opts);
        } catch (DuplicateMessageException e) {
            // A job with the same signature is already queued or running: nothing to do
            return null;
        }
    }
}
```
```apex
public with sharing class AccountSyncChainJob implements Queueable, Database.AllowsCallouts {

    private final Id accountId;

    public AccountSyncChainJob(Id accountId) {
        this.accountId = accountId;
    }

    public void execute(QueueableContext ctx) {
        // ... sync one page of related data for this Account ...
        Boolean morePages = false;   // set from the callout response

        if (morePages) {
            if (AsyncInfo.hasMaxStackDepth()
                && AsyncInfo.getCurrentQueueableStackDepth() >= AsyncInfo.getMaximumQueueableStackDepth()) {
                System.debug(LoggingLevel.WARN, 'Max chain depth reached for ' + accountId);
                return;
            }
            System.enqueueJob(new AccountSyncChainJob(accountId));   // the child inherits the depth cap
        }
    }
}
```

**Explanation:**
- **Delay:** `MinimumQueueableDelayInMinutes` (or the shortcut `System.enqueueJob(job, delayInMinutes)`) holds the job for 0 to 10 minutes. It's useful for debounce and backoff.
- **Max stack depth:** `MaximumQueueableStackDepth` sets a limit for the whole chain. Enqueueing beyond it throws, and `AsyncInfo` lets the job check its depth first and stop cleanly.
- **Duplicate signature:** `QueueableDuplicateSignature` builds a key from Ids, strings and integers. If a job with the same signature is already queued or running, `enqueueJob` throws `DuplicateMessageException`. This dedupes across transactions, which a static flag (Q43) can't do.

**Follow-ups:**
1. *Is the duplicate check permanent?* No. It only applies while the earlier job is queued or running. After it finishes, the same signature can be enqueued again.
2. *What did people do before `AsyncOptions`?* Query `AsyncApexJob` for queued jobs of the class (race-prone), or keep a lock record. Both are weaker than the platform-enforced signature.

---

### Q46. Paginated Zoho sync with a chained Queueable and a cursor  — 🔴 Hard

**Problem:** "Every hour, pull Contacts modified in Zoho since the last sync. Zoho returns at most 200 records per page and tells you whether more pages exist. Upsert them into Salesforce on `Zoho_Id__c`, one page per transaction, and save the checkpoint only when the last page has been processed."

**Solution:**
```apex
// Hierarchy Custom Setting: Zoho_Sync_State__c.Last_Contact_Pull__c (Datetime)
public with sharing class ZohoContactPullJob implements Queueable, Database.AllowsCallouts {

    public class ZohoPullException extends Exception {}

    @TestVisible private static Boolean chainingEnabled = !Test.isRunningTest();

    private final Datetime modifiedSince;   // fixed for the whole run
    private final Datetime runStartedAt;
    private final Integer page;
    private final String pageToken;         // newer Zoho API versions use page_token beyond 2,000 records

    public ZohoContactPullJob(Datetime modifiedSince, Datetime runStartedAt, Integer page, String pageToken) {
        this.modifiedSince = modifiedSince;
        this.runStartedAt = runStartedAt;
        this.page = page;
        this.pageToken = pageToken;
    }

    public static Id start() {
        Zoho_Sync_State__c st = Zoho_Sync_State__c.getOrgDefaults();
        Datetime since = (st.Last_Contact_Pull__c != null) ? st.Last_Contact_Pull__c : Datetime.now().addDays(-1);
        return System.enqueueJob(new ZohoContactPullJob(since, Datetime.now(), 1, null));
    }

    public void execute(QueueableContext ctx) {
        // 1) Callout for ONE page
        String query = 'fields=First_Name,Last_Name,Email,Phone&per_page=200'
                     + (pageToken != null ? '&page_token=' + EncodingUtil.urlEncode(pageToken, 'UTF-8')
                                          : '&page=' + page);
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/Contacts?' + query);
        req.setMethod('GET');
        req.setHeader('If-Modified-Since', modifiedSince.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'+00:00\''));
        HttpResponse res = new Http().send(req);

        if (res.getStatusCode() == 204) {          // nothing modified
            saveCheckpoint();
            return;
        }
        if (res.getStatusCode() != 200) {
            throw new ZohoPullException('Zoho ' + res.getStatusCode() + ': ' + res.getBody().left(300));
            // checkpoint NOT advanced, so the next hourly run re-pulls the same window
        }

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        List<Object> data = (List<Object>) body.get('data');
        Map<String, Object> info = (Map<String, Object>) body.get('info');

        // 2) DML after the callout
        List<Contact> contacts = new List<Contact>();
        for (Object o : data) {
            Map<String, Object> z = (Map<String, Object>) o;
            contacts.add(new Contact(
                Zoho_Id__c = String.valueOf(z.get('id')),
                FirstName  = (String) z.get('First_Name'),
                LastName   = String.isBlank((String) z.get('Last_Name')) ? 'Unknown' : (String) z.get('Last_Name'),
                Email      = (String) z.get('Email'),
                Phone      = (String) z.get('Phone')
            ));
        }
        Database.upsert(contacts, Contact.Zoho_Id__c, false);

        // 3) Next page, or finish
        Boolean more = (info != null) && info.get('more_records') == true;
        String nextToken = (info == null) ? null : (String) info.get('next_page_token');
        if (more && chainingEnabled) {
            System.enqueueJob(new ZohoContactPullJob(modifiedSince, runStartedAt, page + 1, nextToken));
        } else if (!more) {
            saveCheckpoint();
        }
    }

    private void saveCheckpoint() {
        Zoho_Sync_State__c st = Zoho_Sync_State__c.getOrgDefaults();
        st.Last_Contact_Pull__c = runStartedAt;    // start of the run, so edits made during the run are re-pulled
        upsert st;
    }
}
```

**Explanation:** The "cursor" is the job's own state: `page` / `pageToken` plus a fixed `modifiedSince` window, carried from one chained job to the next. Each page is one transaction (one callout, one upsert), which keeps each link far from the limits. The checkpoint is written **only after the last page**, and it's set to the run's **start** time, so nothing modified mid-run is lost. Upsert on `Zoho_Id__c` makes a re-pull of the same page harmless. The field names, `info.more_records` and `page_token` behaviour follow Zoho CRM's REST API. **Check them against the Zoho API version you use**, because older versions cap page-based access at 2,000 records.

**Follow-ups:**
1. *A Contact without an Account: is that a problem?* Private Contacts are allowed, but they're only visible to the owner and admins. Map Zoho's `Account_Name.id` to `Account.Zoho_Id__c` with a relationship upsert: `c.Account = new Account(Zoho_Id__c = zohoAccountId)`.
2. *What if two hourly runs overlap?* Start the run with a `DuplicateSignature` (Q45), or have `start()` check for an active chain before enqueueing.

---

### Q47. Large-volume processing with Apex Cursors in a Queueable  — 🔴 Hard

> **⚠️ Release-dependent:** Apex Cursors (`Database.Cursor`, `Database.getCursor`) were introduced as a beta and later became generally available (around the Summer '25 release). Limits on rows per cursor, fetch calls per transaction and cursors per day are published in the Apex Developer Guide and may change. Check them before quoting numbers.

**Problem:** "Recalculate a score on 2 million Contacts. You want Queueable features (Finalizers, flexible chaining, no flex-queue slot) but Batch-like traversal of a huge query. Use an Apex Cursor."

**Solution:**
```apex
public with sharing class ContactScoreCursorJob implements Queueable {

    private static final Integer PAGE_SIZE = 2000;

    @TestVisible private static Boolean chainingEnabled = !Test.isRunningTest();

    private final Database.Cursor cursor;   // serializable: travels with the chained job
    private final Integer position;

    public ContactScoreCursorJob() {
        this(Database.getCursor(
            'SELECT Id, Email, HasOptedOutOfEmail, LastActivityDate FROM Contact WHERE Email != null'
        ), 0);
    }

    private ContactScoreCursorJob(Database.Cursor cursor, Integer position) {
        this.cursor = cursor;
        this.position = position;
    }

    public void execute(QueueableContext ctx) {
        List<Contact> page = (List<Contact>) cursor.fetch(position, PAGE_SIZE);
        for (Contact c : page) {
            Integer score = 50;
            if (c.HasOptedOutOfEmail) { score -= 30; }
            if (c.LastActivityDate != null && c.LastActivityDate > Date.today().addDays(-30)) { score += 40; }
            c.Engagement_Score__c = score;
        }
        Database.update(page, false);

        Integer next = position + page.size();
        if (next < cursor.getNumRecords() && chainingEnabled) {
            System.enqueueJob(new ContactScoreCursorJob(cursor, next));
        }
    }
}
```
```apex
System.enqueueJob(new ContactScoreCursorJob());
```

**Explanation:** `Database.getCursor(soql)` runs the query once on the server and returns a `Database.Cursor`. `fetch(position, count)` reads any slice, and `getNumRecords()` returns the total. The cursor is serializable, so it's passed into the next chained Queueable along with the position, so each link is a fresh transaction that reads the next 2,000 rows. Compared with Batch: there's no flex-queue slot or 5-job concurrency, you get Finalizers and `AsyncOptions`, and you can move forward or backward through the result set. Compared with passing Id lists (Q40): the state is tiny however big the result set is.

**Follow-ups:**
1. *What happens if the job fails mid-way?* Attach a Finalizer that re-enqueues from the same `position`. Writes should be idempotent (here they are: the score is recomputed, not incremented). Fetch errors surface as cursor exceptions, and the transient kind is meant to be retried.
2. *Batch or Cursor?* Batch is still the simplest, best-understood choice for "process every row nightly", with built-in monitoring and `BatchApexErrorEvent`. Cursors suit Queueable-based pipelines, and UI paging where you need random access. Mention both, and say which your org's release supports.

---

## Section 4 — @future Methods

### Q48. Basic `@future` method and its rules  — 🟢 Easy

**Problem:** "Write a `@future` method that marks Accounts as 'Review Needed', and list the rules a future method must follow."

**Solution:**
```apex
public with sharing class AccountFutureService {

    @future
    public static void markForReview(Set<Id> accountIds) {
        List<Account> accs = [SELECT Id, Review_Needed__c FROM Account WHERE Id IN :accountIds];
        for (Account a : accs) {
            a.Review_Needed__c = true;
        }
        update accs;
    }
}
```
```apex
AccountFutureService.markForReview(new Map<Id, Account>(accounts).keySet());
```

**Explanation:** The rules interviewers expect, in one breath:
1. The method must be `static` and return `void`.
2. Parameters must be primitives, arrays of primitives, or collections of primitives. **No sObjects**, because the record could change before the method runs.
3. You can't call a future method from another future method or from Batch Apex (Q74).
4. Limit: 50 future calls per transaction. There's no job Id returned and no guaranteed order.
5. Callouts need `@future(callout=true)`.
6. It runs with async limits (200 SOQL, 12 MB heap, 60 s CPU).

**Follow-ups:**
1. *Can a future method be called from a Queueable or a Schedulable?* Yes, both work. The restriction is only for future → future and batch → future.
2. *How do you test it?* Call it between `Test.startTest()` and `Test.stopTest()`. `stopTest()` runs it synchronously, so you can assert straight after.

---

### Q49. Callout from a trigger with `@future(callout=true)`  — 🟡 Medium

**Problem:** "When a Lead is created, send it to Zoho. Triggers can't call out synchronously. Use `@future`, keep it bulk-safe, and don't break when Leads are inserted by a batch."

**Solution:**
```apex
trigger LeadTrigger on Lead (after insert) {
    LeadZohoService.sendNewLeads(Trigger.newMap.keySet());
}
```
```apex
public with sharing class LeadZohoService {

    public static void sendNewLeads(Set<Id> leadIds) {
        if (System.isFuture() || System.isBatch()) {
            // Can't call @future here. Flag the records for the nightly batch (Q34) instead.
            List<Lead> flags = new List<Lead>();
            for (Id leadId : leadIds) {
                flags.add(new Lead(Id = leadId, Zoho_Sync_Pending__c = true));
            }
            update flags;
            return;
        }
        pushToZoho(leadIds);   // ONE future call per trigger chunk, not one per record
    }

    @future(callout=true)
    private static void pushToZoho(Set<Id> leadIds) {
        List<Lead> leads = [SELECT Id, FirstName, LastName, Company, Email FROM Lead WHERE Id IN :leadIds];
        List<Map<String, Object>> data = new List<Map<String, Object>>();
        for (Lead l : leads) {
            data.add(new Map<String, Object>{
                'First_Name' => l.FirstName, 'Last_Name' => l.LastName,
                'Company' => l.Company, 'Email' => l.Email, 'SF_Id' => l.Id
            });
        }
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/Leads');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(new Map<String, Object>{ 'data' => data }));
        HttpResponse res = new Http().send(req);

        if (res.getStatusCode() >= 300) {
            List<Lead> retry = new List<Lead>();
            for (Lead l : leads) {
                retry.add(new Lead(Id = l.Id, Zoho_Sync_Pending__c = true));
            }
            update retry;   // DML AFTER the callout is fine
        }
    }
}
```

**Explanation:** The trigger passes `Set<Id>` (primitives) and the future method re-queries. One future call per 200-record chunk keeps a 10,000-record load at 50 calls, which is right at the limit, so for bigger or regular loads the Queueable "enqueue once" pattern (Q43) is safer. The context check avoids `System.AsyncException` when Leads are inserted from batch or future code. Failures set a flag so the nightly batch retries them.

**Follow-ups:**
1. *Why is `pushToZoho` private?* So only the guarded entry point can call it. Tests reach it through `sendNewLeads`.
2. *Zoho accepts 100 records per call, and the chunk has 200 Leads?* Split the payload into two calls inside the future method. That's 2 of the 100 allowed callouts.

---

### Q50. Fixing mixed DML with `@future`  — 🟡 Medium

**Problem:** "When an `Employee__c` record is created with a linked User, add that User to the 'Support Team' public group. The insert fails with `MIXED_DML_OPERATION`. Fix it."

**Solution:**
```apex
trigger EmployeeTrigger on Employee__c (after insert) {
    Set<Id> userIds = new Set<Id>();
    for (Employee__c e : Trigger.new) {
        if (e.User__c != null) {
            userIds.add(e.User__c);
        }
    }
    if (!userIds.isEmpty()) {
        GroupMembershipService.addToSupportGroup(userIds);
    }
}
```
```apex
public without sharing class GroupMembershipService {

    @future
    public static void addToSupportGroup(Set<Id> userIds) {
        Group g = [SELECT Id FROM Group WHERE DeveloperName = 'Support_Team' AND Type = 'Regular' LIMIT 1];

        Set<Id> existing = new Set<Id>();
        for (GroupMember gm : [SELECT UserOrGroupId FROM GroupMember
                               WHERE GroupId = :g.Id AND UserOrGroupId IN :userIds]) {
            existing.add(gm.UserOrGroupId);
        }
        List<GroupMember> toAdd = new List<GroupMember>();
        for (Id uId : userIds) {
            if (!existing.contains(uId)) {
                toAdd.add(new GroupMember(GroupId = g.Id, UserOrGroupId = uId));
            }
        }
        insert toAdd;   // setup-object DML, now in its OWN transaction
    }
}
```

**Explanation:** Salesforce won't let one transaction do DML on **setup** objects (User, Group, GroupMember, PermissionSetAssignment, UserRole...) and **non-setup** objects (Employee__c) together, because sharing recalculation has to be consistent. Moving the setup DML into `@future` puts it in a separate transaction. Only Ids are passed, and the method checks for existing memberships, so a retry is harmless.

**Follow-ups:**
1. *How do you avoid mixed DML in a test?* Wrap the setup DML (for example inserting a User) in `System.runAs(new User(Id = UserInfo.getUserId())) { ... }`.
2. *Queueable instead?* Also fine, and you'd get a job Id. The point is "a separate transaction".

---

### Q51. Primitive-only parameters: pass Ids or serialized JSON  — 🟡 Medium

**Problem:** "A colleague's code `@future static void process(List<Account> accs)` won't compile. Fix it two ways, and say which is better."

**Solution:**
```apex
public with sharing class AccountAsyncProcessor {

    // Option 1 (preferred): pass Ids and re-query fresh data
    @future
    public static void processByIds(Set<Id> accountIds) {
        List<Account> accs = [SELECT Id, Name, AnnualRevenue FROM Account WHERE Id IN :accountIds];
        applyTier(accs);
        update accs;
    }

    // Option 2: pass a JSON snapshot (when you need the IN-MEMORY values, e.g. not yet saved, or old values)
    @future
    public static void processSnapshot(String accountsJson) {
        List<Account> snapshot = (List<Account>) JSON.deserialize(accountsJson, List<Account>.class);
        applyTier(snapshot);
        update snapshot;
    }

    private static void applyTier(List<Account> accs) {
        for (Account a : accs) {
            a.Tier__c = (a.AnnualRevenue != null && a.AnnualRevenue > 10000000) ? 'Enterprise' : 'SMB';
        }
    }
}
```
```apex
AccountAsyncProcessor.processByIds(new Map<Id, Account>(accs).keySet());
AccountAsyncProcessor.processSnapshot(JSON.serialize(accs));
```

**Explanation:** Future methods only take primitives because the job runs later and an sObject parameter would be stale. Passing **Ids** and re-querying is the standard fix. Serializing to **JSON** is the workaround when you deliberately need the values as they were at call time (for example `Trigger.old` values for an audit). The risk is overwriting newer changes when you DML the snapshot, so only write back the fields you own.

**Follow-ups:**
1. *Is there a size limit on the JSON string?* It counts toward heap in both transactions. Large snapshots are a sign you should use a Queueable with Ids.
2. *Can you pass a `Map<Id, String>`?* Yes, it's a collection of primitives.

---

### Q52. Context guard: `@future` from batch/future, with Queueable fallback  — 🔴 Hard

**Problem:** "A shared service method `recalcAsync(ids)` is called from triggers, controllers, batches and other async jobs. It currently uses `@future` and fails with 'Future method cannot be called from a future or batch method'. Make it work from any context."

**Solution:**
```apex
public with sharing class RecalcService {

    public static void recalcAsync(Set<Id> accountIds) {
        if (accountIds == null || accountIds.isEmpty()) {
            return;
        }
        Boolean futureAllowed = !System.isFuture() && !System.isBatch()
                                && Limits.getFutureCalls() < Limits.getLimitFutureCalls();
        Boolean queueableAllowed = Limits.getQueueableJobs() < Limits.getLimitQueueableJobs();

        if (queueableAllowed) {
            System.enqueueJob(new RecalcJob(accountIds));     // preferred everywhere
        } else if (futureAllowed) {
            recalcFuture(accountIds);
        } else {
            recalcNow(accountIds);                            // last resort: run in the current transaction
        }
    }

    @future
    private static void recalcFuture(Set<Id> accountIds) {
        recalcNow(accountIds);
    }

    public static void recalcNow(Set<Id> accountIds) {
        List<Account> accs = [SELECT Id, (SELECT Amount FROM Opportunities WHERE IsWon = true)
                              FROM Account WHERE Id IN :accountIds];
        for (Account a : accs) {
            Decimal total = 0;
            for (Opportunity o : a.Opportunities) {
                total += (o.Amount == null ? 0 : o.Amount);
            }
            a.Total_Won_Amount__c = total;
        }
        update accs;
    }

    public class RecalcJob implements Queueable {
        private final Set<Id> accountIds;
        public RecalcJob(Set<Id> accountIds) { this.accountIds = accountIds; }
        public void execute(QueueableContext ctx) { recalcNow(accountIds); }
    }
}
```

**Explanation:** `System.isFuture()`, `System.isBatch()`, `System.isQueueable()` and `System.isScheduled()` tell you the current context, and `Limits.getQueueableJobs()` / `getFutureCalls()` tell you the remaining capacity. A Queueable can be enqueued from batch `execute` and from future methods (one job), so it's tried first. The synchronous fallback keeps the data correct when no async capacity is left. That's acceptable here because the recalc is cheap. For expensive work, flag the records for a scheduled sweep instead.

**Follow-ups:**
1. *Why not just `if (!System.isBatch()) futureCall();`?* It misses the future-from-future case and the 50-call limit, and silently drops the work in batch context.
2. *Is a public method that runs synchronously "as a fallback" a risk?* It can push a busy transaction over limits. Log when the fallback runs, so you know the async design needs attention.

---

## Section 5 — Schedulable Apex

### Q53. Basic Schedulable plus `System.schedule`  — 🟢 Easy

**Problem:** "Every weekday at 7 AM, close Tasks more than 60 days overdue. Write the scheduler and the code that schedules it."

**Solution:**
```apex
public with sharing class OverdueTaskCloser implements Schedulable {

    public void execute(SchedulableContext sc) {
        List<Task> overdue = [
            SELECT Id, Status FROM Task
            WHERE IsClosed = false AND ActivityDate < :Date.today().addDays(-60)
            LIMIT 9000
        ];   // stays under 10,000 DML rows; use a Batch if volumes can be higher
        for (Task t : overdue) {
            t.Status = 'Completed';
        }
        Database.update(overdue, false);
    }
}
```
```apex
// Anonymous Apex (or a post-deploy script)
String cron = '0 0 7 ? * MON-FRI';
Id cronTriggerId = System.schedule('Overdue Task Closer - Weekdays 7AM', cron, new OverdueTaskCloser());
```

**Explanation:** A Schedulable has one method, `execute(SchedulableContext)`. `System.schedule(name, cron, instance)` returns the `CronTrigger` Id. Job names must be unique. The scheduled `execute` is a normal transaction with **synchronous** limits (100 SOQL, 10,000 DML rows), which is why the query is capped. Heavy work belongs in a batch started from the scheduler (Q55).

**Follow-ups:**
1. *Who does the job run as?* The user who scheduled it. If that user is deactivated, the job fails. Schedule production jobs as an integration or admin user.
2. *How many scheduled jobs can an org have?* 100 scheduled Apex jobs at a time.

---

### Q54. Write these cron expressions  — 🟢 Easy

**Problem:** "Apex cron format is `Seconds Minutes Hours Day_of_month Month Day_of_week [Year]`. Write expressions for the schedules below."

**Solution:**
```apex
String dailyAt2am          = '0 0 2 * * ?';        // every day 02:00
String weekdays6_30pm      = '0 30 18 ? * MON-FRI'; // Mon to Fri 18:30
String firstOfMonth        = '0 0 0 1 * ?';        // 1st of every month, midnight
String lastDayOfMonth11pm  = '0 0 23 L * ?';       // last day of the month, 23:00
String everyMonday9am      = '0 0 9 ? * MON';      // every Monday 09:00
String firstMondayOfMonth  = '0 0 8 ? * 2#1';      // 1st Monday (1 = Sunday, 2 = Monday), 08:00
String everyHour           = '0 0 * * * ?';        // every hour on the hour
String nearestWeekdayTo15  = '0 0 6 15W * ?';      // weekday closest to the 15th, 06:00
String oneOffJan15_2027    = '0 0 1 15 1 ? 2027';  // once: 15 Jan 2027, 01:00
```

**Explanation:** Exactly one of Day_of_month and Day_of_week must be `?` ("no specific value"). Special characters: `*` all values, `-` range, `,` list, `/` increments, `L` last, `W` nearest weekday, `#` nth weekday of the month. Times are in the **scheduling user's timezone**. The big gotcha: **seconds and minutes must be single integers** in Apex cron, so `0 0/15 * * * ?` fails (`Seconds and minutes must be specified as integers`). For every 15 minutes, schedule four jobs (minutes 0, 15, 30, 45) or reschedule the job from itself (Q57).

**Follow-ups:**
1. *Does the job run exactly on time?* No. It's queued at that time and runs when resources are available, usually within minutes.
2. *Daily at 2 AM in a specific timezone, whoever schedules it?* Have the integration user (with the right timezone) schedule it, or calculate the cron from a `Datetime` in code.

---

### Q55. Scheduling a batch: wrapper vs `System.scheduleBatch`  — 🟡 Medium

**Problem:** "Show two ways to run `AccountRatingBatch` (Q26) on a schedule, and say when you'd use each."

**Solution:**
```apex
// Option 1: Schedulable wrapper, for RECURRING runs (cron)
public with sharing class AccountRatingBatchScheduler implements Schedulable {
    private final Integer scopeSize;
    public AccountRatingBatchScheduler(Integer scopeSize) { this.scopeSize = scopeSize; }
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new AccountRatingBatch(), scopeSize);
    }
}
```
```apex
// Recurring: every night at 01:30
System.schedule('Account Rating Nightly', '0 30 1 * * ?', new AccountRatingBatchScheduler(200));

// Option 2: ONE-OFF run N minutes from now, no wrapper class needed
Id cronId = System.scheduleBatch(new AccountRatingBatch(), 'Account Rating - one-off', 30, 200);
```

**Explanation:** `System.scheduleBatch(batch, jobName, minutesFromNow, scopeSize)` runs a batch **once**, after a delay, and returns a `CronTrigger` Id. It's good for "run this after the data load finishes" or "retry in 30 minutes". For a recurring schedule you still need a `Schedulable` that calls `Database.executeBatch`. Keep the wrapper tiny: a scheduled class can't be changed while it's scheduled, so the less logic it holds, the less often you have to unschedule it to deploy.

**Follow-ups:**
1. *Does `scheduleBatch` count toward the 100 scheduled jobs?* Yes, until it fires.
2. *Could the batch class implement `Schedulable` itself (Q27)?* Yes, but then every change to the batch logic locks against deployment while it's scheduled. A separate wrapper avoids that.

---

### Q56. Find and abort scheduled jobs  — 🟡 Medium

**Problem:** "Before a deployment, abort every scheduled Apex job whose name starts with 'Zoho', and print when each one would next have run. Then show how to abort a running batch."

**Solution:**
```apex
public with sharing class JobAdmin {

    public static Integer abortScheduled(String namePrefix) {
        String pattern = namePrefix + '%';
        List<CronTrigger> jobs = [
            SELECT Id, CronJobDetail.Name, NextFireTime, State, CronExpression
            FROM CronTrigger
            WHERE CronJobDetail.Name LIKE :pattern
              AND CronJobDetail.JobType = '7'          // 7 = Scheduled Apex
        ];
        for (CronTrigger ct : jobs) {
            System.debug(ct.CronJobDetail.Name + ' | ' + ct.CronExpression + ' | next: ' + ct.NextFireTime);
            System.abortJob(ct.Id);
        }
        return jobs.size();
    }

    public static void abortRunningBatches(String className) {
        for (AsyncApexJob j : [
            SELECT Id FROM AsyncApexJob
            WHERE JobType = 'BatchApex' AND ApexClass.Name = :className
              AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
        ]) {
            System.abortJob(j.Id);
        }
    }
}
```
```apex
JobAdmin.abortScheduled('Zoho');
```

**Explanation:** Scheduled jobs live in `CronTrigger` (schedule, state, next fire time), with the name and type in `CronJobDetail`. `JobType = '7'` filters to Scheduled Apex. `System.abortJob(id)` accepts **either** a `CronTrigger` Id (removes the schedule) or an `AsyncApexJob` Id (stops a batch or queued job). An aborted batch stops before its next chunk. Chunks already committed stay committed.

**Follow-ups:**
1. *How do you reschedule after the deployment?* Keep a post-deploy script (or an Invocable/admin button) that calls each job's `schedule()` helper, so names and cron strings come from code, not memory.
2. *Can you see who scheduled a job?* Yes: query `CronTrigger.CreatedBy.Name`. That's also the user the job runs as.

---

### Q57. Idempotent self-scheduling job every 15 minutes, with callout delegation  — 🔴 Hard

**Problem:** "Poll Zoho every 15 minutes. Apex cron can't express 'every 15 minutes', scheduled `execute` can't make callouts, and calling the setup method twice must never create two schedules."

**Solution:**
```apex
public with sharing class ZohoPollScheduler implements Schedulable {

    public static final String JOB_PREFIX = 'Zoho Poll';
    public static final Integer INTERVAL_MINUTES = 15;

    public void execute(SchedulableContext sc) {
        // 1) Schedule the next run FIRST, so a failure below can't break the chain
        scheduleNext(sc.getTriggerId());

        // 2) Delegate the callout work: scheduled execute can't call out, a Queueable can
        try {
            ZohoContactPullJob.start();                   // Q46 (callout Queueable)
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Zoho poll enqueue failed: ' + e.getMessage());
        }

        // 3) Remove this one-off trigger so finished runs don't pile up
        System.abortJob(sc.getTriggerId());
    }

    public static Id scheduleNext() {
        return scheduleNext(null);
    }

    // Idempotent: safe to call any number of times; leaves exactly ONE future run
    private static Id scheduleNext(Id currentTriggerId) {
        String pattern = JOB_PREFIX + '%';
        for (CronTrigger ct : [
            SELECT Id FROM CronTrigger
            WHERE CronJobDetail.Name LIKE :pattern
              AND State IN ('WAITING', 'ACQUIRED')
              AND Id != :currentTriggerId                 // never abort the run that's executing now
        ]) {
            System.abortJob(ct.Id);
        }
        Datetime nextRun = Datetime.now().addMinutes(INTERVAL_MINUTES);
        String cron = String.join(new List<String>{
            String.valueOf(nextRun.second()), String.valueOf(nextRun.minute()), String.valueOf(nextRun.hour()),
            String.valueOf(nextRun.day()), String.valueOf(nextRun.month()), '?', String.valueOf(nextRun.year())
        }, ' ');
        // Unique name per run (names must be unique)
        return System.schedule(JOB_PREFIX + ' ' + nextRun.format('yyyy-MM-dd HH:mm'), cron, new ZohoPollScheduler());
    }
}
```
```apex
ZohoPollScheduler.scheduleNext();   // run once after deploy; calling it again doesn't duplicate
```

**Explanation:** Three problems, three answers:
1. **Every 15 minutes:** each run schedules a one-off cron (with a year) for 15 minutes later. `Datetime.hour()`/`minute()` return the running user's local time, which matches how cron is interpreted.
2. **No callouts in scheduled `execute`:** it enqueues a Queueable with `Database.AllowsCallouts` and does no HTTP work itself.
3. **Idempotent:** `scheduleNext()` first aborts any waiting "Zoho Poll" trigger (except the one currently running), so double-clicking the setup button or re-running a script leaves exactly one schedule. The running trigger aborts itself at the end, so finished jobs don't pile up toward the 100-job limit.

**Follow-ups:**
1. *Simpler alternative?* Four fixed cron jobs at minutes 0, 15, 30 and 45 (`0 15 * * * ?` etc.). They don't depend on a chain that can break if one run fails, but they use 4 of the 100 slots. Many teams prefer this for robustness.
2. *Why schedule the next run before delegating, and why the try/catch?* So one bad run (for example a duplicate-job exception) can't stop the polling chain. The next run is already booked before anything risky happens.
3. *Overlapping polls?* If one pull is still paging when the next starts, use `AsyncOptions.DuplicateSignature` in `start()` (Q45).

---

## Section 6 — Platform Events & CDC in Apex

### Q58. Publish a Platform Event from Apex  — 🟢 Easy

**Problem:** "When an Order is activated, publish an `Order_Activated__e` event (fields `Order_Id__c`, `Account_Id__c`, `Amount__c`) for downstream systems. Publish in bulk and check the result."

**Solution:**
```apex
public with sharing class OrderEventPublisher {

    public static void publishActivated(List<Order> orders) {
        List<Order_Activated__e> events = new List<Order_Activated__e>();
        for (Order o : orders) {
            events.add(new Order_Activated__e(
                Order_Id__c   = o.Id,
                Account_Id__c = o.AccountId,
                Amount__c     = o.TotalAmount
            ));
        }
        if (events.isEmpty()) {
            return;
        }
        List<Database.SaveResult> results = EventBus.publish(events);   // ONE call = one DML statement
        for (Database.SaveResult sr : results) {
            if (!sr.isSuccess()) {
                for (Database.Error err : sr.getErrors()) {
                    System.debug(LoggingLevel.ERROR, 'Publish failed: ' + err.getStatusCode() + ' ' + err.getMessage());
                }
            }
        }
    }
}
```

**Explanation:** Platform Event records are created with `new`, like sObjects, and published with `EventBus.publish` (single or list). Publishing a list in one call is the bulk pattern: **each call counts as one DML statement**. A successful `SaveResult` means the event was **queued** for publishing. With "Publish After Commit" behaviour, it's only actually sent if the transaction commits.

**Follow-ups:**
1. *Can you query or update a Platform Event?* No. Events aren't stored as records you can query with SOQL. They're kept in the event bus for a retention window (72 hours for high-volume events) and can be replayed by `ReplayId`.
2. *Who can subscribe?* Apex triggers, Flows (platform event–triggered), LWC via `lightning/empApi`, and external clients via the Pub/Sub API or CometD.

---

### Q59. Platform Event trigger subscriber with a resume checkpoint  — 🟡 Medium

**Problem:** "A `Sync_Request__e` trigger can receive up to 2,000 events in one batch, and each event does several DML rows. Process them safely within limits, and make sure unprocessed events aren't lost if you stop early."

**Solution:**
```apex
trigger SyncRequestTrigger on Sync_Request__e (after insert) {
    SyncRequestSubscriber.handle(Trigger.new);
}
```
```apex
public with sharing class SyncRequestSubscriber {

    private static final Integer MAX_EVENTS_PER_RUN = 500;

    public static void handle(List<Sync_Request__e> events) {
        List<Sync_Staging__c> rows = new List<Sync_Staging__c>();
        String lastReplayId;
        Integer count = 0;

        for (Sync_Request__e evt : events) {
            if (count == MAX_EVENTS_PER_RUN) {
                break;                                     // stop early; the rest are redelivered
            }
            rows.add(new Sync_Staging__c(
                Source_Record_Id__c = evt.Record_Id__c,
                Source_Org__c       = evt.Source_Org__c,
                Payload__c          = evt.Payload__c
            ));
            lastReplayId = evt.ReplayId;
            count++;
        }

        Database.upsert(rows, Sync_Staging__c.Source_Record_Id__c, false);

        if (lastReplayId != null) {
            // Tell the bus: everything up to and including this event is done.
            // A new trigger invocation starts with the event AFTER this one.
            EventBus.TriggerContext.currentContext().setResumeCheckpoint(lastReplayId);
        }
    }
}
```

**Explanation:** A Platform Event trigger runs **after insert** only, as the Automated Process user by default, and can get up to 2,000 events per batch. `setResumeCheckpoint(replayId)` marks how far the trigger got. If it stops early (here after 500 events, to stay under limits), the remaining events are redelivered in a **new** invocation with fresh limits instead of being lost. Upsert on `Source_Record_Id__c` makes redelivery harmless.

**Follow-ups:**
1. *How else can you control the batch size and the running user?* With a `PlatformEventSubscriberConfig` (Metadata/Tooling API), which sets the trigger's batch size (1 to 2,000) and the user it runs as. That user then owns the created records and their permissions apply.
2. *What happens on an unhandled exception?* The batch fails and those events are **not** retried, unless you throw `EventBus.RetryableException` (Q62). That's why checkpoints and retryable errors matter.

---

### Q60. Publish Immediately vs Publish After Commit  — 🟡 Medium

**Problem:** "An order integration publishes `Order_Shipped__e` for the warehouse and also publishes `Error_Log__e` when something fails. In one test run, the warehouse received a 'shipped' event for an order that was rolled back, and in another the error log was missing. Explain and fix."

**Solution:**
```apex
// Setup (event definition → Publish Behavior):
//   Order_Shipped__e : Publish After Commit   (business event: only if the data really saved)
//   Error_Log__e     : Publish Immediately    (log event: must survive the rollback)
public with sharing class ShipmentService {

    public class ShipmentException extends Exception {}

    public static void ship(List<Order> orders) {
        Savepoint sp = Database.setSavepoint();
        try {
            for (Order o : orders) {
                o.Status = 'Shipped';
            }
            update orders;

            List<Order_Shipped__e> shipped = new List<Order_Shipped__e>();
            for (Order o : orders) {
                shipped.add(new Order_Shipped__e(Order_Id__c = o.Id));
            }
            EventBus.publish(shipped);           // After Commit: dropped if we roll back below

            WarehouseValidator.validate(orders); // may throw
        } catch (Exception e) {
            Database.rollback(sp);               // discards the update AND the after-commit events
            EventBus.publish(new Error_Log__e(   // Publish Immediately: sent despite the failure
                Source__c  = 'ShipmentService.ship',
                Message__c = e.getMessage().left(255)
            ));
            throw new ShipmentException('Shipping failed: ' + e.getMessage());
        }
    }
}
```

**Explanation:** Publish behaviour is set **per event definition**, not per publish call:
- **Publish After Commit** sends the event only if the transaction commits. It honours `Database.rollback(savepoint)`: events published after the savepoint are discarded. Use it for business events.
- **Publish Immediately** sends the event straight away, whatever happens to the transaction. Use it for logging and monitoring, so the log survives an unhandled exception.

The bug in the problem came from the two settings being swapped: the "shipped" event was immediate (so it went out before the rollback) and the error log was after-commit (so the rollback swallowed it).

**Follow-ups:**
1. *Risk of Publish Immediately for business events?* The subscriber can receive the event **before** the data is committed, query for the record and not find it, or act on data that later rolls back.
2. *Does a Publish Immediately event survive an uncatchable `LimitException`?* Yes, if it was published before the limit was hit. That's why it's the standard pattern for error logging frameworks.

---

### Q61. Change Data Capture trigger in Apex  — 🟡 Medium

**Problem:** "For multi-org sync, react to every Account change in Apex: on create and update, write a staging row with only the changed fields. On delete, stage a delete. Skip changes made by the sync integration user, so the sync doesn't loop."

**Solution:**
```apex
// Setup: Change Data Capture → select Account
trigger AccountChangeTrigger on AccountChangeEvent (after insert) {
    AccountChangeHandler.handle(Trigger.new);
}
```
```apex
public with sharing class AccountChangeHandler {

    // Hierarchy Custom Setting holding the integration user's 18-char Id (no SOQL needed)
    @TestVisible
    private static String syncUserId = Integration_Settings__c.getOrgDefaults().Sync_User_Id__c;

    public static void handle(List<AccountChangeEvent> events) {
        List<Account_Change_Staging__c> rows = new List<Account_Change_Staging__c>();

        for (AccountChangeEvent evt : events) {
            EventBus.ChangeEventHeader header = evt.ChangeEventHeader;

            if (header.commitUser == syncUserId) {
                continue;                                          // loop prevention
            }
            String changeType = header.changeType;                 // CREATE, UPDATE, DELETE, UNDELETE, GAP_*, GAP_OVERFLOW

            for (String recordId : header.recordIds) {             // one event can cover several records
                Account_Change_Staging__c row = new Account_Change_Staging__c(
                    Record_Id__c   = recordId,
                    Change_Type__c = changeType,
                    Commit_Time__c = Datetime.newInstance(header.commitTimestamp)
                );
                if (changeType == 'CREATE' || changeType == 'UPDATE') {
                    Map<String, Object> changed = new Map<String, Object>();
                    for (String f : header.changedFields) {
                        try {
                            changed.put(f, evt.get(f));            // only changed fields are populated
                        } catch (SObjectException ex) {
                            changed.put(f, '(not readable as a single field)');   // e.g. compound sub-field paths
                        }
                    }
                    row.Changed_Fields_JSON__c = JSON.serialize(changed).left(131072);
                }
                rows.add(row);
            }
        }
        if (!rows.isEmpty()) {
            insert rows;
        }
    }
}
```

**Explanation:** CDC publishes `<Object>ChangeEvent` messages automatically when records change. The `ChangeEventHeader` holds `changeType`, `recordIds` (a list, because one event can describe the same change to several records), `changedFields`, `commitUser` and `commitTimestamp` (epoch milliseconds, hence `Datetime.newInstance(Long)`). On UPDATE events, only the changed fields have values. Others are null, so `changedFields` is the source of truth, not null checks. Checking `commitUser` against the integration user is the standard way to stop A→B→A sync loops.

**Follow-ups:**
1. *What are GAP and OVERFLOW events?* GAP events (`GAP_CREATE`, `GAP_UPDATE`...) mean Salesforce couldn't generate the full change details (for example after an internal error, or for some changes made directly at the database level), so you only get the header with Ids and must re-query the records. `GAP_OVERFLOW` events are sent when one transaction changes more than 100,000 records. Treat that as a signal to resync the object.
2. *How do you test a CDC trigger?* `Test.enableChangeDataCapture();` then do DML, then `Test.getEventBus().deliver();` and assert the staging rows.
3. *The target org needs the External Id on every update, but CDC only sends changed fields. What do you do?* Use **event enrichment**: add the field to a custom channel's `PlatformEventChannelMember` enriched fields, so it's always included even when unchanged.

---

### Q62. Retry with `EventBus.RetryableException`, plus testing it  — 🔴 Hard

**Problem:** "The `Zoho_Sync__e` subscriber updates Accounts and sometimes fails with `UNABLE_TO_LOCK_ROW` during the nightly batch. Retry those failures automatically, give up after 4 retries and log them, and prove it works in a test."

**Solution:**
```apex
trigger ZohoSyncEventTrigger on Zoho_Sync__e (after insert) {
    ZohoSyncEventHandler.handle(Trigger.new);
}
```
```apex
public with sharing class ZohoSyncEventHandler {

    @TestVisible private static Boolean simulateLockError = false;
    private static final Integer MAX_RETRIES = 4;

    public static void handle(List<Zoho_Sync__e> events) {
        List<Account> updates = new List<Account>();
        for (Zoho_Sync__e e : events) {
            updates.add(new Account(Id = e.Account_Id__c, Zoho_Id__c = e.Zoho_Id__c, Sync_Status__c = 'Synced'));
        }
        try {
            if (simulateLockError) {
                throw new DmlException('UNABLE_TO_LOCK_ROW: simulated');
            }
            update updates;
        } catch (DmlException ex) {
            Integer retries = EventBus.TriggerContext.currentContext().retries;
            if (ex.getMessage().contains('UNABLE_TO_LOCK_ROW') && retries < MAX_RETRIES) {
                // Rolls back this run and redelivers the SAME batch later, with growing back-off
                throw new EventBus.RetryableException('Lock contention, retry ' + (retries + 1));
            }
            insert new Integration_Log__c(
                Message__c = 'Gave up after ' + retries + ' retries: ' + ex.getMessage().left(200)
            );
        }
    }
}
```
```apex
@IsTest
private class ZohoSyncEventHandlerTest {

    @IsTest
    static void retriesThenSucceeds() {
        Account acc = new Account(Name = 'Acme');
        insert acc;

        ZohoSyncEventHandler.simulateLockError = true;
        Test.startTest();
        EventBus.publish(new Zoho_Sync__e(Account_Id__c = acc.Id, Zoho_Id__c = 'Z-1'));
        Test.getEventBus().deliver();                       // attempt 1: throws RetryableException

        Assert.isNull([SELECT Zoho_Id__c FROM Account WHERE Id = :acc.Id].Zoho_Id__c,
                      'First attempt should have been rolled back');

        ZohoSyncEventHandler.simulateLockError = false;
        Test.getEventBus().deliver();                       // retry: succeeds
        Test.stopTest();

        Account after = [SELECT Zoho_Id__c, Sync_Status__c FROM Account WHERE Id = :acc.Id];
        Assert.areEqual('Z-1', after.Zoho_Id__c);
        Assert.areEqual('Synced', after.Sync_Status__c);
    }
}
```

**Explanation:** Throwing `EventBus.RetryableException` tells the platform to roll back the trigger's work and **redeliver the same batch** later. `EventBus.TriggerContext.currentContext().retries` says how many times it has already been retried. The platform allows up to 9 retries before it moves the trigger to an error state, so cap it lower yourself and log. In tests, `Test.getEventBus().deliver()` delivers published events, and calling it again delivers the retried batch, which is how you test the retry path without waiting.

**Follow-ups:**
1. *What happens if you exceed the platform's retry limit?* The trigger's subscription is suspended (error state) and has to be resumed in Setup (Platform Events → subscriptions). Events published while it's suspended can be processed when it's resumed, within the retention window.
2. *Retryable or checkpoint?* Checkpoint (Q59) is for "I processed part of the batch". Retryable is for "this run failed because of a temporary problem; try the whole batch again".
3. *Can `DmlException` be constructed like that?* Yes, `DmlException` can be instantiated with a message for tests, but a real lock can't be produced in a unit test, so the `@TestVisible` switch is the practical approach.

---

## Section 7 — Test Classes

### Q63. Bulk test of a trigger (200 records)  — 🟢 Easy

**Problem:** "Write a test for the Account defaults trigger (Q1) that proves it's bulk-safe and doesn't overwrite values the user entered."

**Solution:**
```apex
@IsTest
private class AccountTriggerHandlerTest {

    @IsTest
    static void appliesDefaultsInBulk() {
        List<Account> accs = new List<Account>();
        for (Integer i = 0; i < 200; i++) {
            accs.add(new Account(Name = 'Bulk ' + i));
        }

        Test.startTest();
        insert accs;                                    // one trigger chunk of 200
        Test.stopTest();

        for (Account a : [SELECT Rating, Industry FROM Account WHERE Id IN :accs]) {
            Assert.areEqual('Warm', a.Rating, 'Rating should default to Warm');
            Assert.areEqual('Other', a.Industry, 'Industry should default to Other');
        }
    }

    @IsTest
    static void keepsUserValues() {
        Account a = new Account(Name = 'Set by user', Rating = 'Hot', Industry = 'Banking');

        Test.startTest();
        insert a;
        Test.stopTest();

        Account saved = [SELECT Rating, Industry FROM Account WHERE Id = :a.Id];
        Assert.areEqual('Hot', saved.Rating);
        Assert.areEqual('Banking', saved.Industry);
    }
}
```

**Explanation:** 200 records is exactly one trigger chunk, which is the standard bulk test: if there's SOQL or DML in a loop, it fails here with a limit exception. The second test covers the negative path (existing values aren't touched). Query **after** the DML to assert what was saved, rather than the in-memory list. `Test.startTest()` gives the DML its own fresh limits.

**Follow-ups:**
1. *Why not assert `Limits.getQueries()` to prove bulk safety?* After `stopTest()`, the counters are back in the test's own context, so they don't show what the trigger used. The real proof is that 200 records insert without a `LimitException`.
2. *Why not 201 records?* 201 crosses into a second chunk, which is useful when you specifically test recursion or static-flag behaviour across chunks (Q76).

---

### Q64. Test the `addError` path  — 🟢 Easy

**Problem:** "Test the Closed Won amount validation (Q2): one test for a single bad record with all-or-none DML, and one for partial success with a mix of good and bad records."

**Solution:**
```apex
@IsTest
private class OpportunityValidatorTest {

    @IsTest
    static void blocksClosedWonWithoutAmount() {
        Opportunity opp = new Opportunity(Name = 'Bad', StageName = 'Closed Won',
                                          CloseDate = Date.today(), Amount = 0);
        Test.startTest();
        try {
            insert opp;
            Assert.fail('Expected a DmlException');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('Amount must be greater than 0'), e.getMessage());
            Assert.areEqual(Opportunity.Amount, e.getDmlFields(0)[0], 'Error should be on the Amount field');
        }
        Test.stopTest();
    }

    @IsTest
    static void partialSuccessRejectsOnlyBadRecords() {
        List<Opportunity> opps = new List<Opportunity>{
            new Opportunity(Name = 'Good', StageName = 'Closed Won', CloseDate = Date.today(), Amount = 100),
            new Opportunity(Name = 'Bad',  StageName = 'Closed Won', CloseDate = Date.today(), Amount = null)
        };
        Test.startTest();
        List<Database.SaveResult> results = Database.insert(opps, false);
        Test.stopTest();

        Assert.isTrue(results[0].isSuccess());
        Assert.isFalse(results[1].isSuccess());
        Assert.isTrue(results[1].getErrors()[0].getMessage().contains('Amount must be greater than 0'));
        Assert.areEqual(1, [SELECT COUNT() FROM Opportunity]);
    }
}
```

**Explanation:** The `try { ...; Assert.fail(); } catch` shape guarantees the test fails if no exception is thrown. Without `Assert.fail`, a broken validation would pass silently. `DmlException.getDmlFields(0)` checks that the error is attached to the **field**, which is the actual requirement. The partial-success test proves the validation rejects only the bad record.

**Follow-ups:**
1. *Why check the message with `contains` rather than `areEqual`?* The full DML message has a prefix such as `FIELD_CUSTOM_VALIDATION_EXCEPTION, ...`. `contains` on your own text is stable.
2. *Where does the error message text come from in a real project?* Put it in a Custom Label and assert against `System.Label.X`, so translations don't break tests.

---

### Q65. Test a Batch class  — 🟡 Medium

**Problem:** "Write a test for `AccountRatingBatch` (Q26). Explain the 'one execute per test' rule."

**Solution:**
```apex
@IsTest
private class AccountRatingBatchTest {

    @TestSetup
    static void setup() {
        List<Account> accs = new List<Account>();
        for (Integer i = 0; i < 150; i++) {
            accs.add(new Account(Name = 'No rating ' + i));   // Rating left null
        }
        accs.add(new Account(Name = 'Already hot', Rating = 'Hot'));
        insert accs;
        // If an Account trigger defaults Rating (Q1), clear it so the batch has work to do
        for (Account a : accs) {
            if (a.Name.startsWith('No rating')) {
                a.Rating = null;
            }
        }
        update accs;
    }

    @IsTest
    static void setsColdOnUnratedAccounts() {
        Test.startTest();
        Id jobId = Database.executeBatch(new AccountRatingBatch(), 200);   // 150 records <= 200: one execute
        Test.stopTest();                                                    // batch runs synchronously here

        Assert.areEqual(150, [SELECT COUNT() FROM Account WHERE Rating = 'Cold']);
        Assert.areEqual('Hot', [SELECT Rating FROM Account WHERE Name = 'Already hot'].Rating);

        AsyncApexJob job = [SELECT Status, NumberOfErrors FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', job.Status);
        Assert.areEqual(0, job.NumberOfErrors);
    }
}
```

**Explanation:** `Test.stopTest()` runs the whole batch (`start`, `execute`, `finish`) synchronously. A test can only run **one** `execute`, so the number of records must be **no more than the scope size**. 150 records with scope 200 is safe. The test also checks the record that should not change, and the job status in `AsyncApexJob`.

**Follow-ups:**
1. *How do you test the `execute` logic with many chunks?* Call `execute` directly: `new AccountRatingBatch().execute(null, records)`. That works because the context parameter isn't used. Or keep the logic in a service class and test that.
2. *How do you test a `finish` that chains another batch (Q33)?* Assert stage 1's results. The chained job is enqueued but doesn't run in the test. You can assert it was queued by querying `AsyncApexJob` for the second class.

---

### Q66. Test a Queueable with an `HttpCalloutMock`  — 🟡 Medium

**Problem:** "Test `ZohoContactLookupJob` (Q41): one Contact found in Zoho (200), one not found (204), and one server error (500)."

**Solution:**
```apex
@IsTest
private class ZohoContactLookupJobTest {

    private class ZohoSearchMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            String endpoint = req.getEndpoint();
            Assert.isTrue(endpoint.startsWith('callout:Zoho_CRM/'), 'Must use the Named Credential');
            if (endpoint.contains(EncodingUtil.urlEncode('found@acme.com', 'UTF-8'))) {
                res.setStatusCode(200);
                res.setBody('{"data":[{"id":"Z-100","Email":"found@acme.com"}]}');
            } else if (endpoint.contains(EncodingUtil.urlEncode('missing@acme.com', 'UTF-8'))) {
                res.setStatusCode(204);
            } else {
                res.setStatusCode(500);
                res.setBody('{"code":"INTERNAL_ERROR"}');
            }
            return res;
        }
    }

    @IsTest
    static void handlesFoundMissingAndError() {
        Contact found   = new Contact(LastName = 'Found',   Email = 'found@acme.com');
        Contact missing = new Contact(LastName = 'Missing', Email = 'missing@acme.com');
        Contact broken  = new Contact(LastName = 'Broken',  Email = 'error@acme.com');
        insert new List<Contact>{ found, missing, broken };

        Test.setMock(HttpCalloutMock.class, new ZohoSearchMock());
        Test.startTest();
        System.enqueueJob(new ZohoContactLookupJob(new Set<Id>{ found.Id, missing.Id, broken.Id }));
        Test.stopTest();                                   // the Queueable runs here, callouts hit the mock

        Map<Id, Contact> after = new Map<Id, Contact>(
            [SELECT Id, Zoho_Id__c, Zoho_Last_Error__c FROM Contact]);
        Assert.areEqual('Z-100', after.get(found.Id).Zoho_Id__c);
        Assert.isNull(after.get(missing.Id).Zoho_Id__c);
        Assert.isNull(after.get(missing.Id).Zoho_Last_Error__c, '204 is not an error');
        Assert.isTrue(after.get(broken.Id).Zoho_Last_Error__c.startsWith('500'));
    }
}
```

**Explanation:** `Test.setMock(HttpCalloutMock.class, mock)` makes every `Http.send` in the test return the mock's response. Real callouts aren't allowed in tests. One mock class that branches on the request covers several scenarios in one job run. The mock also asserts the request (Named Credential prefix). `Test.stopTest()` runs the enqueued Queueable synchronously so you can assert straight after.

**Follow-ups:**
1. *The test inserts Contacts and then a callout happens. Why no "uncommitted work pending" error?* The callouts run inside the Queueable, which executes as its own transaction at `stopTest()`. A **synchronous** callout right after DML in the same test block would still fail.
2. *Static resource mocks?* `StaticResourceCalloutMock` or `MultiStaticResourceCalloutMock` (one resource per endpoint) keep large JSON bodies out of the test code.

---

### Q67. Test a scheduled job  — 🟡 Medium

**Problem:** "Test `OverdueTaskCloser` (Q53): prove it schedules with the right cron, and prove its logic closes only tasks more than 60 days overdue."

**Solution:**
```apex
@IsTest
private class OverdueTaskCloserTest {

    @IsTest
    static void schedulesAndRuns() {
        Task old = new Task(Subject = 'Old', Status = 'Not Started', ActivityDate = Date.today().addDays(-90));
        Task recent = new Task(Subject = 'Recent', Status = 'Not Started', ActivityDate = Date.today().addDays(-5));
        insert new List<Task>{ old, recent };

        String cron = '0 0 7 ? * MON-FRI';
        Test.startTest();
        Id cronId = System.schedule('Test Overdue Closer', cron, new OverdueTaskCloser());

        CronTrigger ct = [SELECT CronExpression, TimesTriggered, NextFireTime FROM CronTrigger WHERE Id = :cronId];
        Assert.areEqual(cron, ct.CronExpression);
        Assert.areEqual(0, ct.TimesTriggered);
        Assert.isNotNull(ct.NextFireTime);
        Test.stopTest();                                   // the scheduled execute() runs here

        Assert.areEqual('Completed', [SELECT Status FROM Task WHERE Id = :old.Id].Status);
        Assert.areEqual('Not Started', [SELECT Status FROM Task WHERE Id = :recent.Id].Status);
    }

    @IsTest
    static void executeDirectly() {
        insert new Task(Subject = 'Old', Status = 'Not Started', ActivityDate = Date.today().addDays(-61));
        Test.startTest();
        new OverdueTaskCloser().execute(null);             // unit-test the logic without the scheduler
        Test.stopTest();
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE IsClosed = false]);
    }
}
```

**Explanation:** Before `stopTest()`, the job exists in `CronTrigger` but hasn't run (`TimesTriggered = 0`), which lets you assert the schedule. At `stopTest()`, the scheduled `execute` runs synchronously. Calling `execute(null)` directly is a clean unit test of the logic, and it's the only way to cover a scheduler that starts a batch, because work enqueued **by** the scheduled job doesn't run in the test.

**Follow-ups:**
1. *Do you need to abort the job at the end of the test?* No. Test data, including scheduled jobs, is rolled back.
2. *Can tests clash with real scheduled jobs of the same name?* Job names must be unique. If a test schedules a name that already exists in the org, it can fail. Use test-specific names.

---

### Q68. Test a `@future` callout method  — 🟡 Medium

**Problem:** "Test `LeadZohoService` (Q49): a successful push leaves Leads unflagged, and a Zoho 500 flags them for retry."

**Solution:**
```apex
@IsTest
private class LeadZohoServiceTest {

    private class StatusMock implements HttpCalloutMock {
        private final Integer status;
        StatusMock(Integer status) { this.status = status; }
        public HttpResponse respond(HttpRequest req) {
            Assert.areEqual('POST', req.getMethod());
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
            Assert.areEqual(5, ((List<Object>) body.get('data')).size(), 'All Leads in one call');
            HttpResponse res = new HttpResponse();
            res.setStatusCode(status);
            res.setBody('{"data":[]}');
            return res;
        }
    }

    private static List<Lead> makeLeads() {
        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < 5; i++) {
            leads.add(new Lead(LastName = 'L' + i, Company = 'Acme', Email = 'l' + i + '@acme.com'));
        }
        return leads;
    }

    @IsTest
    static void successLeavesLeadsUnflagged() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(201));
        Test.startTest();
        insert makeLeads();                                // trigger calls the @future method
        Test.stopTest();                                   // future runs here
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Zoho_Sync_Pending__c = true]);
    }

    @IsTest
    static void serverErrorFlagsForRetry() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(500));
        Test.startTest();
        insert makeLeads();
        Test.stopTest();
        Assert.areEqual(5, [SELECT COUNT() FROM Lead WHERE Zoho_Sync_Pending__c = true]);
    }
}
```

**Explanation:** The DML that fires the trigger goes **inside** `startTest/stopTest`, so the future method it calls is forced to run at `stopTest()`. The mock asserts the request too (method, one bulk call with all 5 Leads), which is what proves the code is bulkified. Separate mocks per test keep each scenario obvious.

**Follow-ups:**
1. *Why doesn't the insert + callout combination fail with "uncommitted work pending"?* The callout runs in the future method's **own** transaction, after the insert.
2. *How do you cover the `System.isBatch()` branch?* Insert Leads from a small test batch or Queueable, or extract the decision into a method that takes the context as a parameter, so it can be unit-tested.

---

### Q69. Test with `System.runAs` and a Custom Permission bypass  — 🟡 Medium

**Problem:** "Prove that the Account trigger bypass (Q17) works for a user with the `Bypass_Account_Trigger` custom permission, and doesn't apply to a normal user. Assume the handler applies the Q1 defaults in `beforeInsert`."

**Solution:**
```apex
@IsTest
private class AccountTriggerBypassTest {

    private static User makeUser(String alias, Boolean withBypass) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User'];
        User u = new User(
            Alias = alias, Email = alias + '@example.com', LastName = alias,
            Username = alias + '.' + Datetime.now().getTime() + '@example.com.test',
            ProfileId = p.Id, TimeZoneSidKey = 'Europe/London', LocaleSidKey = 'en_GB',
            EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US'
        );
        insert u;

        if (withBypass) {
            PermissionSet ps = new PermissionSet(Name = 'Test_Bypass_PS', Label = 'Test Bypass PS');
            insert ps;
            CustomPermission cp = [SELECT Id FROM CustomPermission WHERE DeveloperName = 'Bypass_Account_Trigger'];
            insert new SetupEntityAccess(ParentId = ps.Id, SetupEntityId = cp.Id);
            insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        }
        return u;
    }

    @IsTest
    static void bypassUserSkipsTrigger() {
        User integrationUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {   // avoids mixed DML with the Account insert below
            integrationUser = makeUser('intg', true);
        }
        System.runAs(integrationUser) {
            Assert.isTrue(FeatureManagement.checkPermission('Bypass_Account_Trigger'));
            Account a = new Account(Name = 'Loaded by integration');
            insert a;
            Assert.isNull([SELECT Rating FROM Account WHERE Id = :a.Id].Rating, 'Defaults should be skipped');
        }
    }

    @IsTest
    static void normalUserRunsTrigger() {
        User normalUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            normalUser = makeUser('norm', false);
        }
        System.runAs(normalUser) {
            Assert.isFalse(FeatureManagement.checkPermission('Bypass_Account_Trigger'));
            Account a = new Account(Name = 'Created by user');
            insert a;
            Assert.areEqual('Warm', [SELECT Rating FROM Account WHERE Id = :a.Id].Rating);
        }
    }
}
```

**Explanation:** `System.runAs(user)` switches the running user, so `FeatureManagement.checkPermission` and record sharing are evaluated for that user. The custom permission is granted in the test itself: a test Permission Set, a `SetupEntityAccess` row linking it to the `CustomPermission`, then a `PermissionSetAssignment`. That way the test doesn't depend on org data or on which real Permission Sets exist. The setup DML runs inside `runAs` of the current user to avoid `MIXED_DML_OPERATION` with the Account inserts.

**Follow-ups:**
1. *Why not just assign the real "Integration" Permission Set?* You can (query it by Name and assign it). That also proves the deployed Permission Set really contains the permission. Granting it in the test is more isolated. Many teams do both.
2. *Does `runAs` enforce FLS?* No. It enforces record sharing and evaluates permissions for checks like this one, but system-mode code still ignores FLS. Use `WITH USER_MODE` in the code under test if you need FLS failures.

---

### Q70. Test a rollup across insert, reparent, delete and undelete  — 🔴 Hard

**Problem:** "Write one test that proves `OpportunityRollup` (Q19) keeps `Account.Total_Won_Amount__c` correct through every event, and a bulk test with 200 Opportunities."

**Solution:**
```apex
@IsTest
private class OpportunityRollupTest {

    private static Decimal total(Id accountId) {
        return [SELECT Total_Won_Amount__c FROM Account WHERE Id = :accountId].Total_Won_Amount__c;
    }

    private static Opportunity won(Id accountId, Decimal amount) {
        return new Opportunity(Name = 'Won ' + amount, AccountId = accountId, Amount = amount,
                               StageName = 'Closed Won', CloseDate = Date.today());
    }

    @IsTest
    static void lifecycle() {
        Account a = new Account(Name = 'A');
        Account b = new Account(Name = 'B');
        insert new List<Account>{ a, b };

        Opportunity o100 = won(a.Id, 100);
        Opportunity o200 = won(a.Id, 200);
        Opportunity o300 = won(a.Id, 300);
        Opportunity open = new Opportunity(Name = 'Open', AccountId = a.Id, Amount = 999,
                                           StageName = 'Prospecting', CloseDate = Date.today());

        Test.startTest();
        insert new List<Opportunity>{ o100, o200, o300, open };
        Assert.areEqual(600, total(a.Id), 'insert: open Opps excluded');

        o300.AccountId = b.Id;
        update o300;
        Assert.areEqual(300, total(a.Id), 'reparent: removed from old parent');
        Assert.areEqual(300, total(b.Id), 'reparent: added to new parent');

        o200.Amount = 250;
        update o200;
        Assert.areEqual(350, total(a.Id), 'amount change');

        open.StageName = 'Closed Won';
        update open;
        Assert.areEqual(1349, total(a.Id), 'stage change to won');

        delete o100;
        Assert.areEqual(1249, total(a.Id), 'delete');

        undelete o100;
        Assert.areEqual(1349, total(a.Id), 'undelete');
        Test.stopTest();
    }

    @IsTest
    static void bulk200() {
        Account a = new Account(Name = 'Bulk');
        insert a;
        List<Opportunity> opps = new List<Opportunity>();
        for (Integer i = 0; i < 200; i++) {
            opps.add(won(a.Id, 10));
        }
        Test.startTest();
        insert opps;
        Test.stopTest();
        Assert.areEqual(2000, total(a.Id));
    }
}
```

**Explanation:** The lifecycle test walks through every path in the rollup in a fixed order and asserts the **running total** after each step: insert (only won Opportunities count), reparent (old **and** new parent change), amount change, stage change, delete and undelete. Each assertion message names the scenario, so a failure points straight at the broken branch. The bulk test catches SOQL or DML inside loops. Using exact numbers (1349, 1249) rather than "greater than" makes the test meaningful.

**Follow-ups:**
1. *What about deleting the Account?* Opportunities are deleted with it (cascade) and there's no parent left to update. Make sure the rollup handles a null or deleted `AccountId` without throwing.
2. *Should one test method assert this many things?* For a lifecycle it's acceptable and readable. Split into separate methods if setup grows, using `@TestSetup` for the shared Accounts.

---

## Section 8 — What's the Output / Find the Bug

### Q71. Find the bug: SOQL in a loop  — 🟢 Easy

**Problem:** "This trigger works when one Contact is saved, but a 150-record import fails. Why, and what's the fix?"
```apex
trigger ContactTrigger on Contact (before insert) {
    for (Contact c : Trigger.new) {
        if (c.AccountId != null) {
            Account a = [SELECT BillingCity FROM Account WHERE Id = :c.AccountId];   // BUG
            c.MailingCity = a.BillingCity;
        }
    }
}
```

**Solution:**
```apex
trigger ContactTrigger on Contact (before insert) {
    Set<Id> accountIds = new Set<Id>();
    for (Contact c : Trigger.new) {
        if (c.AccountId != null) {
            accountIds.add(c.AccountId);
        }
    }
    Map<Id, Account> accounts = new Map<Id, Account>(
        [SELECT Id, BillingCity FROM Account WHERE Id IN :accountIds]);   // ONE query
    for (Contact c : Trigger.new) {
        Account a = accounts.get(c.AccountId);
        if (a != null) {
            c.MailingCity = a.BillingCity;
        }
    }
}
```

**Explanation:** One query per Contact means 150 Contacts need 150 queries, and the synchronous limit is 100: `System.LimitException: Too many SOQL queries: 101`. The fix is the standard bulk pattern: collect Ids → one query into a `Map` → loop again and look up. `accounts.get(null)` safely returns null for Contacts without an Account.

**Follow-ups:**
1. *The import was 150 records but the trigger runs in chunks of 200. Does chunking help?* No. All chunks share one transaction's limits, and 150 is a single chunk anyway.
2. *Is the query-per-record version ever OK?* No, not in a trigger. Even if today's UI only saves one record, integrations and data loads will send 200.

---

### Q72. Find the bug: modifying `Trigger.new` in an after trigger  — 🟢 Easy

**Problem:** "What happens when this runs, and how do you fix it?"
```apex
trigger OpportunityTrigger on Opportunity (after insert) {
    for (Opportunity o : Trigger.new) {
        o.Next_Step_Date__c = Date.today().addDays(7);   // BUG
    }
}
```

**Solution:**
```apex
// Fix 1 (preferred): it's a same-record field, so set it BEFORE the save
trigger OpportunityTrigger on Opportunity (before insert) {
    for (Opportunity o : Trigger.new) {
        o.Next_Step_Date__c = Date.today().addDays(7);
    }
}
```
```apex
// Fix 2: if it truly must run after insert (for example it depends on the record Id), use a separate DML
trigger OpportunityAfterTrigger on Opportunity (after insert) {
    List<Opportunity> updates = new List<Opportunity>();
    for (Opportunity o : Trigger.new) {
        updates.add(new Opportunity(Id = o.Id, Next_Step_Date__c = Date.today().addDays(7)));
    }
    update updates;   // fires the update triggers: make sure they have a recursion guard (Q15)
}
```

**Explanation:** In an **after** trigger, the records in `Trigger.new` are read-only, so the assignment throws `System.FinalException: Record is read-only`. Same-record field updates belong in **before** triggers, where they're free (no DML). If you really need after-trigger timing, update fresh sObject instances with only the Id and the fields to change.

**Follow-ups:**
1. *Can you call `addError` on `Trigger.new` in an after trigger?* Yes. `addError` is allowed. Field assignment is not.
2. *Why `new Opportunity(Id = o.Id, ...)` instead of cloning `o`?* It only sends the changed field, so it doesn't overwrite fields changed by other automation, and it avoids read-only system fields.

---

### Q73. Find the bug: DML in a loop  — 🟢 Easy

**Problem:** "This creates a Task for each new Case. Load 200 Cases and it fails. Why?"
```apex
trigger CaseTrigger on Case (after insert) {
    for (Case c : Trigger.new) {
        Task t = new Task(WhatId = c.Id, Subject = 'Triage ' + c.CaseNumber, OwnerId = c.OwnerId);
        insert t;   // BUG
    }
}
```

**Solution:**
```apex
trigger CaseTrigger on Case (after insert) {
    List<Task> tasks = new List<Task>();
    for (Case c : Trigger.new) {
        if (c.OwnerId.getSObjectType() == User.SObjectType) {     // a queue can't own a Task
            tasks.add(new Task(WhatId = c.Id, Subject = 'Triage ' + c.CaseNumber, OwnerId = c.OwnerId));
        }
    }
    if (!tasks.isEmpty()) {
        insert tasks;   // ONE DML statement for the whole chunk
    }
}
```

**Explanation:** Each `insert` inside the loop is one DML statement, and the limit is 150 per transaction, so the 151st Case fails with `System.LimitException: Too many DML statements: 151`. Build a list and insert it once. The fix also handles a second, hidden bug: Cases are often owned by a **queue**, and a Task's `OwnerId` must be a User, so queue-owned Cases are filtered out (or given a default owner).

**Follow-ups:**
1. *Does one `insert` of 10,000 rows count as one statement?* Yes, one statement, but it uses all 10,000 of the DML row limit.
2. *Why can't you see the bug with a single-record test?* One record = one statement. That's why bulk tests with 200 records (Q63) exist.

---

### Q74. Find the bug: `@future` called from a batch  — 🟡 Medium

**Problem:** "The nightly batch fails on every chunk. What's the error and the fix?"
```apex
public class AccountEnrichBatch implements Database.Batchable<SObject> {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id FROM Account WHERE Enriched__c = false]);
    }
    public void execute(Database.BatchableContext bc, List<Account> scope) {
        EnrichmentService.enrichAsync(new Map<Id, Account>(scope).keySet());   // BUG: enrichAsync is @future
    }
    public void finish(Database.BatchableContext bc) {}
}
```

**Solution:**
```apex
public with sharing class AccountEnrichBatch
        implements Database.Batchable<SObject>, Database.AllowsCallouts {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id FROM Account WHERE Enriched__c = false]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        // The batch is already async: call the synchronous logic directly
        EnrichmentService.enrichNow(new Map<Id, Account>(scope).keySet());
    }

    public void finish(Database.BatchableContext bc) {}
}
```
```apex
public with sharing class EnrichmentService {
    @future(callout=true)
    public static void enrichAsync(Set<Id> accountIds) {
        enrichNow(accountIds);                 // thin async wrapper for trigger/UI callers
    }

    public static void enrichNow(Set<Id> accountIds) {
        List<Account> accs = [SELECT Id, Website FROM Account WHERE Id IN :accountIds];
        // ... callouts first, then field updates ...
        for (Account a : accs) {
            a.Enriched__c = true;
        }
        update accs;
    }
}
```

**Explanation:** Batch Apex can't call `@future` methods: `System.AsyncException: Future method cannot be called from a future or batch method`. Every chunk throws, so `NumberOfErrors` equals the number of chunks. The fix is to separate the logic (`enrichNow`) from the async wrapper. The batch is already asynchronous, so it calls the logic directly (adding `Database.AllowsCallouts` because the logic calls out). If you really need to hand off work from `execute`, enqueue **one** Queueable.

**Follow-ups:**
1. *How would you have found this before production?* A batch test (Q65) fails with the same exception at `stopTest()`.
2. *Can `finish` call a future method?* No, the whole batch context is restricted. Use a Queueable or `executeBatch` in `finish`.

---

### Q75. Find the bug: too many Queueables from a trigger  — 🟡 Medium

**Problem:** "This works in the UI but fails during a data load and whenever Accounts are updated from a batch. Explain both failures."
```apex
trigger AccountTrigger on Account (after update) {
    for (Account a : Trigger.new) {
        System.enqueueJob(new AccountSyncJob(a.Id));   // BUG: one job per record
    }
}
```

**Solution:**
```apex
trigger AccountTrigger on Account (after update) {
    Set<Id> ids = new Set<Id>();
    for (Account a : Trigger.new) {
        if (a.Name != Trigger.oldMap.get(a.Id).Name) {   // only records that need syncing
            ids.add(a.Id);
        }
    }
    if (ids.isEmpty()) {
        return;
    }
    if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
        System.enqueueJob(new AccountBulkSyncJob(ids));   // ONE job for the whole chunk
    } else {
        // No capacity left (e.g. inside a batch execute that already enqueued): leave it for the sweep job
        System.debug(LoggingLevel.WARN, 'Sync deferred for ' + ids.size() + ' Accounts');
    }
}
```
```apex
public with sharing class AccountBulkSyncJob implements Queueable, Database.AllowsCallouts {
    private final Set<Id> accountIds;
    public AccountBulkSyncJob(Set<Id> accountIds) { this.accountIds = accountIds; }
    public void execute(QueueableContext ctx) {
        // ... query accountIds and push them in bulk ...
    }
}
```

**Explanation:** Two failures, one bug:
1. **Data load:** a synchronous transaction can enqueue at most 50 Queueables, so the 51st record throws `System.LimitException: Too many queueable jobs added to the queue: 51`.
2. **From a batch:** inside an async context, only **1** Queueable can be enqueued, so the second record fails.

The fix is one job per trigger chunk, carrying a `Set<Id>`, plus a limits check. For a load with many chunks, combine it with the enqueue-once pattern (Q43).

**Follow-ups:**
1. *Is a `try/catch` around `enqueueJob` a fix?* No. `LimitException` can't be caught. Check `Limits` **before** enqueueing.
2. *What should the "sweep job" be?* A scheduled batch or Queueable that picks up records with a pending flag. Every async integration needs that backstop.

---

### Q76. Find the bug: a static Boolean recursion flag in a 1,000-record load  — 🟡 Medium

**Problem:** "This recursion guard was added to stop an Account trigger from running twice. Afterwards, a script that updates 1,000 Accounts in one `update` call only processed the first 200. Why?"
```apex
public class AccountTriggerGuard {
    public static Boolean hasRun = false;
}
```
```apex
trigger AccountTrigger on Account (after update) {
    if (AccountTriggerGuard.hasRun) {
        return;                                        // BUG
    }
    AccountTriggerGuard.hasRun = true;
    AccountContactSync.syncPhones(Trigger.new, Trigger.oldMap);
}
```

**Solution:**
```apex
public class AccountTriggerGuard {
    // Track WHICH records were processed, not just "something ran"
    private static Set<Id> processed = new Set<Id>();

    public static List<Account> notYetProcessed(List<Account> records) {
        List<Account> result = new List<Account>();
        for (Account a : records) {
            if (!processed.contains(a.Id)) {
                processed.add(a.Id);
                result.add(a);
            }
        }
        return result;
    }
}
```
```apex
trigger AccountTrigger on Account (after update) {
    List<Account> toProcess = AccountTriggerGuard.notYetProcessed(Trigger.new);
    if (!toProcess.isEmpty()) {
        AccountContactSync.syncPhones(toProcess, Trigger.oldMap);
    }
}
```

**Explanation:** A DML on 1,000 records fires the trigger **5 times (chunks of 200) in the same transaction**, and static variables survive across those chunks. The Boolean is `true` after chunk 1, so chunks 2 to 5 (800 records) are silently skipped. No error, just missing data, which makes this a nasty production bug. A `Set<Id>` of processed records stops genuine re-entry for the **same** records while still letting new chunks through.

**Follow-ups:**
1. *Is a static `Set<Id>` always correct?* It blocks legitimate second updates to the same record in one transaction (for example a workflow field update that changes the phone again). If that matters, compare old and new values (`Trigger.oldMap`) instead of relying only on a guard.
2. *Why did UI testing never show it?* The UI saves one record per transaction. Only bulk transactions with more than 200 records show the problem, so add a 201+ record test.

---

### Q77. What's the output: batch counter without `Database.Stateful`  — 🟡 Medium

**Problem:** "There are 450 Accounts. What does the debug log show after `Database.executeBatch(new CounterBatch(), 200)`? What changes with `Database.Stateful`?"
```apex
public class CounterBatch implements Database.Batchable<SObject> {
    public Integer count = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id FROM Account]);
    }
    public void execute(Database.BatchableContext bc, List<Account> scope) {
        count += scope.size();
        System.debug('execute: ' + count);
    }
    public void finish(Database.BatchableContext bc) {
        System.debug('finish: ' + count);
    }
}
```

**Solution:**
```text
Without Database.Stateful          With Database.Stateful
execute: 200                       execute: 200
execute: 200                       execute: 400
execute: 50                        execute: 450
finish: 0                          finish: 450
```
```apex
// The fix, when you need a running total:
public class CounterBatch implements Database.Batchable<SObject>, Database.Stateful {
    public Integer count = 0;
    // ... same start / execute / finish ...
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id FROM Account]);
    }
    public void execute(Database.BatchableContext bc, List<Account> scope) {
        count += scope.size();
    }
    public void finish(Database.BatchableContext bc) {
        System.debug('finish: ' + count);
    }
}
```

**Explanation:** Each `execute` and `finish` runs in its own transaction with its own copy of the batch object. Without `Database.Stateful`, every transaction starts from the object's **original** state (`count = 0`), so each chunk only sees its own size and `finish` prints 0. With `Stateful`, the instance is serialized after each chunk and passed on, so the count accumulates.

**Follow-ups:**
1. *Would a `static` counter work instead?* No. Statics reset in every transaction, with or without `Stateful`.
2. *Cheaper way to get the totals without `Stateful`?* Query `AsyncApexJob` in `finish` (`JobItemsProcessed`, `TotalJobItems`, `NumberOfErrors`) for chunk counts, or count records with an aggregate query.

---

### Q78. Find the bug: callout after DML  — 🟡 Medium

**Problem:** "This Queueable logs the request and then calls Zoho. It always fails. What's the error?"
```apex
public class ZohoPingJob implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext ctx) {
        insert new Integration_Log__c(Message__c = 'Calling Zoho');   // DML first
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/org');
        req.setMethod('GET');
        HttpResponse res = new Http().send(req);                       // BUG: callout after DML
        insert new Integration_Log__c(Message__c = 'Status ' + res.getStatusCode());
    }
}
```

**Solution:**
```apex
public with sharing class ZohoPingJob implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext ctx) {
        Datetime startedAt = Datetime.now();
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v3/org');
        req.setMethod('GET');

        String outcome;
        try {
            HttpResponse res = new Http().send(req);                   // 1) callout first
            outcome = 'Status ' + res.getStatusCode();
        } catch (CalloutException e) {
            outcome = 'Callout failed: ' + e.getMessage();
        }

        insert new Integration_Log__c(                                 // 2) all DML after
            Message__c = 'Started ' + startedAt + ' | ' + outcome
        );
    }
}
```

**Explanation:** Once a transaction has uncommitted DML, any callout throws `System.CalloutException: You have uncommitted work pending. Please commit or rollback before calling out`. Salesforce can't hold a database transaction open while waiting on an external system. Fix the order: do all callouts first, collect the results in memory, then do the DML. If you must write before calling out, split the work into two transactions (for example the DML job enqueues the callout job).

**Follow-ups:**
1. *Does `Database.setSavepoint()` + `rollback` before the callout help?* No, not reliably. Design for "callouts first".
2. *What about publishing a Platform Event before the callout?* How that interacts with callouts depends on the event's publish behaviour and has changed across releases, so test it in your org. The safe rule needs no exceptions: callouts first, then DML and event publishing.

---

### Q79. What's the output: trigger context variables quiz  — 🔴 Hard

**Problem:** "Given this trigger, what's logged when you (a) insert 2 Accounts, (b) delete them, and (c) undelete them?"
```apex
trigger AccountContextQuiz on Account (before insert, after insert, before delete, after delete, after undelete) {
    System.debug(
        Trigger.operationType
        + ' | new=' + (Trigger.new == null ? 'null' : String.valueOf(Trigger.new.size()))
        + ' | old=' + (Trigger.old == null ? 'null' : String.valueOf(Trigger.old.size()))
        + ' | newMap=' + (Trigger.newMap == null ? 'null' : String.valueOf(Trigger.newMap.size()))
        + ' | oldMap=' + (Trigger.oldMap == null ? 'null' : String.valueOf(Trigger.oldMap.size()))
        + ' | firstNewId=' + (Trigger.new == null ? 'n/a' : String.valueOf(Trigger.new[0].Id))
        + ' | size=' + Trigger.size
    );
}
```

**Solution:**
```text
(a) insert
BEFORE_INSERT  | new=2    | old=null | newMap=null | oldMap=null | firstNewId=null    | size=2
AFTER_INSERT   | new=2    | old=null | newMap=2    | oldMap=null | firstNewId=001...  | size=2
(b) delete
BEFORE_DELETE  | new=null | old=2    | newMap=null | oldMap=2    | firstNewId=n/a     | size=2
AFTER_DELETE   | new=null | old=2    | newMap=null | oldMap=2    | firstNewId=n/a     | size=2
(c) undelete
AFTER_UNDELETE | new=2    | old=null | newMap=2    | oldMap=null | firstNewId=001...  | size=2
```

**Explanation:** The rules behind the table:
- `Trigger.new` exists for insert, update and undelete. It's null for delete.
- `Trigger.old` / `Trigger.oldMap` exist for update and delete only.
- `Trigger.newMap` needs Ids, so it's **null in before insert** and available in after insert, before/after update and after undelete.
- In **before insert**, records have no Id yet. In after insert they do.
- `Trigger.operationType` returns a `System.TriggerOperation` enum value (`BEFORE_INSERT`...), which is handy for `switch on`.
- There is no `before undelete` event.

**Follow-ups:**
1. *Which context variables are available in before update and after update?* All four: `new`, `old`, `newMap`, `oldMap`.
2. *Where can you modify field values directly?* Only on `Trigger.new` in **before insert** and **before update**. `Trigger.old` is always read-only.
3. *What's `Trigger.isExecuting` for?* It's true when the current code was invoked by a trigger. Handlers use it to refuse to run outside a trigger context.

---

### Q80. Find the bug: chained Queueable fails in a test  — 🔴 Hard

**Problem:** "This chain works in production, but its test fails with `System.AsyncException: Maximum stack depth has been reached.` Why, and how do you fix it without weakening the production code?"
```apex
public class PageJob implements Queueable {
    private final Integer page;
    public PageJob(Integer page) { this.page = page; }
    public void execute(QueueableContext ctx) {
        PageProcessor.process(page);
        if (PageProcessor.hasMore(page)) {
            System.enqueueJob(new PageJob(page + 1));   // fails inside a test
        }
    }
}
```
```apex
@IsTest
static void runsChain() {
    Test.startTest();
    System.enqueueJob(new PageJob(1));
    Test.stopTest();
}
```

**Solution:**
```apex
public with sharing class PageJob implements Queueable {

    @TestVisible
    private static Boolean chainingEnabled = !Test.isRunningTest();

    private final Integer page;

    public PageJob(Integer page) {
        this.page = page;
    }

    public void execute(QueueableContext ctx) {
        PageProcessor.process(page);
        Integer next = nextPage();
        if (next != null && chainingEnabled) {
            System.enqueueJob(new PageJob(next));
        }
    }

    // The chain DECISION, separated so it can be unit-tested synchronously
    @TestVisible
    private Integer nextPage() {
        return PageProcessor.hasMore(page) ? page + 1 : null;
    }
}
```
```apex
@IsTest
private class PageJobTest {

    @IsTest
    static void runsOneLinkWithoutChaining() {
        // arrange data so that page 1 has a next page ...
        Test.startTest();
        System.enqueueJob(new PageJob(1));   // chaining is off in tests, so no AsyncException
        Test.stopTest();
        // ... assert page 1's processing results in the database ...
    }

    @IsTest
    static void decidesToChainWhenMorePagesExist() {
        // arrange data so that page 1 has a next page ...
        Assert.areEqual(2, new PageJob(1).nextPage());
    }

    @IsTest
    static void lastPageDoesNotChain() {
        // arrange data so that page 5 is the last page ...
        Assert.isNull(new PageJob(5).nextPage());
    }
}
```

**Explanation:** Apex tests don't allow a Queueable to enqueue another Queueable: `Test.stopTest()` runs only the first job, and chaining from it throws `Maximum stack depth has been reached`. The fix isn't to delete the chain. It's to make the **decision** testable and the **enqueue** switchable: chaining is on by default in production and off in tests, `nextPage()` is unit-tested synchronously for both "more pages" and "last page", and each link's processing is tested by enqueueing it with a specific page.

**Follow-ups:**
1. *Isn't `Test.isRunningTest()` in production code a smell?* A little. It's the documented workaround for this platform limitation. Keeping it in one `@TestVisible` flag (rather than scattered `if` checks) keeps it contained, and tests can flip it.
2. *How do you test that the chain stops at the right depth?* Test the decision method directly (for example `PageProcessor.hasMore`) with data for the last page, and use `AsyncOptions.MaximumQueueableStackDepth` (Q45) as the production safety net.

---

## Last-Minute Checklist

**Triggers**
- One trigger per object, logic in a handler, `before` for same-record changes, `after` for related records and Ids.
- Bulk from the first line: Sets of Ids → one query into a Map → one DML on a List.
- Change detection with `Trigger.oldMap`. Recursion guarded with a `Set<Id>`, not a static Boolean (Q76).
- Bypass through a Custom Permission (`FeatureManagement.checkPermission`) or Custom Metadata, never hard-coded profiles.

**Batch**
- QueryLocator up to 50M rows, scope 200 default / 2,000 max. Each `execute` is a separate transaction.
- `Database.Stateful` only for small counters. `Database.AllowsCallouts` for callouts (100 per chunk).
- Partial success with `Database.update(list, false)` and log the `SaveResult`s. `Database.RaisesPlatformEvents` + `BatchApexErrorEvent` for crashes.
- 5 running jobs, 100 more in the flex queue. Chain in `finish`. Incremental runs: bounded window on `SystemModstamp`, checkpoint only on success.

**Queueable / @future**
- Queueable by default: any state, job Id, one child per job, Finalizers for retry and logging.
- 50 enqueues from sync, 1 from async. Enqueue once per transaction and query by status (Q43).
- ⚠️ `AsyncOptions` (delay, max depth, duplicate signature) and Apex Cursors are release-dependent. Confirm before quoting.
- `@future`: static void, primitives only, no future from future or batch, good for mixed DML.

**Schedulable**
- `System.schedule(name, cron, instance)`. Cron = `Sec Min Hour DayOfMonth Month DayOfWeek [Year]`, one of the day fields is `?`.
- No sub-hourly cron (seconds and minutes must be integers). No direct callouts. Delegate to a Queueable.
- 100 scheduled jobs per org. Scheduled classes are locked for deployment while scheduled.

**Platform Events / CDC**
- `EventBus.publish(list)` = one DML statement. After Commit for business events, Immediately for logs.
- PE triggers are after insert only, up to 2,000 events per batch. `setResumeCheckpoint` and `EventBus.RetryableException` (max 9 retries).
- CDC: read `ChangeEventHeader` (`changeType`, `recordIds`, `changedFields`, `commitUser`). Skip the integration user to avoid sync loops.

**Tests**
- `Assert` class, 200-record bulk tests, the `Assert.fail()` pattern for expected exceptions.
- `Test.startTest/stopTest` runs async work synchronously. Only one batch `execute` per test. No Queueable chaining in tests.
- `HttpCalloutMock` for callouts, `System.runAs` + test Permission Sets for permissions, `Test.getEventBus().deliver()` for events.

**Always say out loud**
- Which limits apply (sync vs async), which sharing mode the class uses and why, and how the code behaves with 200 records, a failure and a retry.
