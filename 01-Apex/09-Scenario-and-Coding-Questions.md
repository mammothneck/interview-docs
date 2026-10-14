# Apex Scenario & Coding Questions (3+ Years Level)

Hands-on Apex coding questions from 3+ year Salesforce Developer interviews. Each comes with a bulkified solution, an explanation, edge cases and likely follow-ups. A "Tricky Output" section at the end covers "what does this print?" questions.

## Table of Contents

1. [Trigger Scenarios (Q1–Q10)](#section-a--trigger-scenarios)
2. [Asynchronous Apex Scenarios (Q11–Q16)](#section-b--asynchronous-apex-scenarios)
3. [Integration Scenarios (Q17–Q20)](#section-c--integration-scenarios)
4. [SOQL, LWC Controllers & Utilities (Q21–Q27)](#section-d--soql-lwc-controllers--utilities)
5. [Apex Logic / Programming Questions (Q28–Q34)](#section-e--apex-logic--programming-questions)
6. [Testing, Refactoring & Design (Q35–Q38)](#section-f--testing-refactoring--design)
7. [Tricky Output Questions (Q39–Q58)](#section-g--tricky-output-questions)

> **How to answer coding questions in an interview:** (1) Clarify requirements and edge cases out loud, (2) state the trigger events / async type you'll use and why, (3) write bulkified code — no SOQL/DML in loops, (4) mention security (sharing, FLS/CRUD), (5) mention how you'd test it (200+ records, negative cases).

---

## Section A – Trigger Scenarios

All trigger examples follow **one trigger per object + handler class**. In real projects you'd use a trigger framework (e.g. a `TriggerHandler` base class with bypass support); here the handlers are kept minimal for readability.

### Q1. [Intermediate] Maintain a count of Contacts on Account (insert, delete, undelete, reparent)

**Requirement:** `Account.Contact_Count__c` must always equal the number of Contacts on the Account.

```apex
trigger ContactTrigger on Contact (after insert, after update, after delete, after undelete) {
    ContactTriggerHandler.handleCount();
}
```

```apex
public without sharing class ContactTriggerHandler {
    // without sharing: count must include Contacts the running user cannot see

    public static void handleCount() {
        Set<Id> accountIds = new Set<Id>();

        if (Trigger.isInsert || Trigger.isUndelete) {
            for (Contact c : (List<Contact>) Trigger.new) {
                accountIds.add(c.AccountId);
            }
        } else if (Trigger.isDelete) {
            for (Contact c : (List<Contact>) Trigger.old) {
                accountIds.add(c.AccountId);
            }
        } else if (Trigger.isUpdate) {
            Map<Id, Contact> oldMap = (Map<Id, Contact>) Trigger.oldMap;
            for (Contact c : (List<Contact>) Trigger.new) {
                Contact oldC = oldMap.get(c.Id);
                if (c.AccountId != oldC.AccountId) {   // reparent: both old and new parent change
                    accountIds.add(c.AccountId);
                    accountIds.add(oldC.AccountId);
                }
            }
        }
        accountIds.remove(null);                         // private contacts have no Account
        if (accountIds.isEmpty()) return;

        // default every account to 0 so an account that lost its last contact is reset
        Map<Id, Integer> countByAccount = new Map<Id, Integer>();
        for (Id accId : accountIds) countByAccount.put(accId, 0);

        for (AggregateResult ar : [
                SELECT AccountId accId, COUNT(Id) cnt
                FROM Contact
                WHERE AccountId IN :accountIds
                GROUP BY AccountId]) {
            countByAccount.put((Id) ar.get('accId'), (Integer) ar.get('cnt'));
        }

        List<Account> toUpdate = new List<Account>();
        for (Id accId : countByAccount.keySet()) {
            toUpdate.add(new Account(Id = accId, Contact_Count__c = countByAccount.get(accId)));
        }
        update toUpdate;
    }
}
```

**Explanation:**
- **Recount with an aggregate query** instead of doing `+1`/`-1`. Increment logic drifts when records are bulk-loaded, fail partway, or are changed by another process at the same time.
- **After triggers** are used because deleted/undeleted records need to be committed (or visible) before the count is right. In `after delete`, the deleted rows are already excluded from SOQL (they are in the Recycle Bin, `IsDeleted = true`).
- **Reparenting** adds both the old and the new AccountId.

**Edge cases:** Contacts with no Account (`AccountId = null`); merges (merge deletes the losing Contacts and reparents them, which fires the delete and update triggers); a hard delete/emptying the Recycle Bin (no trigger fires, but the count is already right because of the delete trigger); row lock contention when many Contacts under the same Account load at once ("UNABLE_TO_LOCK_ROW").

**Follow-up:** *Why not a roll-up summary field?* Account–Contact is a lookup, not master-detail, so native roll-up summaries aren't available. Alternatives: a record-triggered Flow, or the open-source DLRS tool. *What if the Account has millions of Contacts?* Aggregate rows count toward the 50,000 query-row limit. Move the recount to a Queueable or keep a running delta for those "data-skew" accounts.

**Interview tip:** Say "I recount instead of incrementing because it heals itself" — interviewers like hearing that.

---

### Q2. [Beginner] Prevent deleting an Account that has open Opportunities

```apex
trigger AccountTrigger on Account (before delete) {
    if (Trigger.isBefore && Trigger.isDelete) {
        AccountTriggerHandler.preventDeleteWithOpenOpps((Map<Id, Account>) Trigger.oldMap);
    }
}
```

```apex
public with sharing class AccountTriggerHandler {
    public static void preventDeleteWithOpenOpps(Map<Id, Account> oldMap) {
        Set<Id> blocked = new Set<Id>();
        for (AggregateResult ar : [
                SELECT AccountId accId
                FROM Opportunity
                WHERE AccountId IN :oldMap.keySet() AND IsClosed = false
                GROUP BY AccountId]) {
            blocked.add((Id) ar.get('accId'));
        }
        for (Id accId : blocked) {
            oldMap.get(accId).addError('Cannot delete an Account that has open Opportunities.');
        }
    }
}
```

**Explanation:** In a `before delete`, records live in `Trigger.old`/`Trigger.oldMap`, and `addError()` on those records blocks the delete. `GROUP BY` returns one row per Account, however many open Opps it has, which keeps query rows low. Use `IsClosed = false` instead of hard-coding stage names.

**Edge cases:** A user deleting through the API with `allOrNone=false` — only the blocked records fail. During an Account merge, the losing Accounts are deleted too, so this rule also stops merges when a loser has open Opps (confirm with the business whether that's wanted).

**Follow-up:** *Could this be done without code?* Not with a validation rule (they don't fire on delete). A before-delete record-triggered Flow can do it (with a custom error element in newer releases), but Apex is the most common answer.

---

### Q3. [Intermediate] Roll up the total Closed Won Opportunity amount to Account

```apex
trigger OpportunityTrigger on Opportunity (after insert, after update, after delete, after undelete) {
    OpportunityRollupHandler.run();
}
```

```apex
public without sharing class OpportunityRollupHandler {
    public static void run() {
        Set<Id> accountIds = new Set<Id>();
        List<Opportunity> records = Trigger.isDelete ? Trigger.old : Trigger.new;

        for (Opportunity o : records) {
            if (Trigger.isUpdate) {
                Opportunity old = (Opportunity) Trigger.oldMap.get(o.Id);
                Boolean relevantChange = o.Amount != old.Amount
                        || o.StageName != old.StageName
                        || o.AccountId != old.AccountId;
                if (!relevantChange) continue;
                accountIds.add(old.AccountId);       // reparenting
            }
            accountIds.add(o.AccountId);
        }
        accountIds.remove(null);
        if (accountIds.isEmpty()) return;

        Map<Id, Decimal> totals = new Map<Id, Decimal>();
        for (Id accId : accountIds) totals.put(accId, 0);

        for (AggregateResult ar : [
                SELECT AccountId accId, SUM(Amount) total
                FROM Opportunity
                WHERE AccountId IN :accountIds AND IsWon = true
                GROUP BY AccountId]) {
            Decimal total = (Decimal) ar.get('total');
            totals.put((Id) ar.get('accId'), total == null ? 0 : total);  // SUM of all-null Amounts is null
        }

        List<Account> updates = new List<Account>();
        for (Id accId : totals.keySet()) {
            updates.add(new Account(Id = accId, Total_Won_Amount__c = totals.get(accId)));
        }
        update updates;
    }
}
```

**Explanation:** Process only records where a field that matters changed, so unrelated updates don't trigger needless DML. `IsWon = true` is safer than `StageName = 'Closed Won'` because admins can rename stages or add more "won" stages.

**Edge cases:** `SUM()` returns `null` when every Amount is null; multi-currency orgs (`SUM(Amount)` comes back in the org's corporate currency unless you use `convertCurrency()` — make sure the target field's meaning is clear).

**Follow-up:** Account → Opportunity *does* support native roll-up summary fields (it's a special master-detail-like relationship). So the first answer should be "I'd use a roll-up summary field: `SUM(Amount)` with the filter `Won = true`." Write Apex only if the requirement goes past what roll-up summaries can do (for example, filters across objects or more than the roll-up summary limit allows).

---

### Q4. [Intermediate] Prevent duplicate Contacts by Email (bulk-safe, within the batch and against the database)

```apex
trigger ContactDuplicateTrigger on Contact (before insert, before update) {
    ContactDuplicateHandler.preventDuplicates(Trigger.new, (Map<Id, Contact>) Trigger.oldMap);
}
```

```apex
public without sharing class ContactDuplicateHandler {
    public static void preventDuplicates(List<Contact> newList, Map<Id, Contact> oldMap) {
        Map<String, Contact> byEmail = new Map<String, Contact>();

        for (Contact c : newList) {
            if (String.isBlank(c.Email)) continue;
            // on update, only check if email actually changed
            if (oldMap != null && c.Email == oldMap.get(c.Id).Email) continue;

            String key = c.Email.trim().toLowerCase();       // Map String keys are case-sensitive
            if (byEmail.containsKey(key)) {
                c.Email.addError('Duplicate email within this batch: ' + c.Email);
            } else {
                byEmail.put(key, c);
            }
        }
        if (byEmail.isEmpty()) return;

        // SOQL '=' / IN on text fields is case-insensitive
        for (Contact existing : [SELECT Id, Email FROM Contact WHERE Email IN :byEmail.keySet()]) {
            Contact incoming = byEmail.get(existing.Email.toLowerCase());
            if (incoming != null && incoming.Id != existing.Id) {
                incoming.Email.addError('A Contact with this email already exists: ' + existing.Id);
            }
        }
    }
}
```

**Explanation:** Two checks: (1) duplicates **inside the incoming batch** (a Map keyed by normalized email), and (2) duplicates **already in the database** (a single query). `field.addError()` puts the error on the field in the UI.

**Edge cases:** Leading/trailing spaces and mixed case; updates where the email didn't change (skip them); `without sharing` so you catch duplicates the user can't see (but don't reveal the record data in the message unless that's allowed).

**Follow-up:** *Is this 100% safe?* No. Two parallel transactions can both pass the check. The only true guarantee is a **unique** custom field (e.g. `Email_Key__c`, marked Unique, filled by the trigger with the lower-cased email), so the database rejects the second insert. Also mention the declarative option: **Duplicate Rules + Matching Rules**.

---

### Q5. [Beginner] Sync a field from parent to children when the parent changes

**Requirement:** When `Account.BillingCity` changes, copy it to `MailingCity` of all child Contacts.

```apex
trigger AccountSyncTrigger on Account (after update) {
    AccountSyncHandler.syncCityToContacts(Trigger.new, (Map<Id, Account>) Trigger.oldMap);
}
```

```apex
public with sharing class AccountSyncHandler {
    public static void syncCityToContacts(List<Account> newList, Map<Id, Account> oldMap) {
        Map<Id, Account> changed = new Map<Id, Account>();
        for (Account a : newList) {
            if (a.BillingCity != oldMap.get(a.Id).BillingCity) changed.put(a.Id, a);
        }
        if (changed.isEmpty()) return;

        List<Contact> toUpdate = new List<Contact>();
        for (Contact c : [SELECT Id, AccountId, MailingCity FROM Contact WHERE AccountId IN :changed.keySet()]) {
            String newCity = changed.get(c.AccountId).BillingCity;
            if (c.MailingCity != newCity) {               // avoid no-op DML
                c.MailingCity = newCity;
                toUpdate.add(c);
            }
        }
        update toUpdate;
    }
}
```

**Edge cases / follow-ups:**
- **Large child volumes:** with more than 10,000 child rows you hit the DML rows limit (10,000). Hand off to a Queueable/Batch when `toUpdate.size()` is large.
- **Row locks:** updating many children locks the parent too.
- **Alternative:** a formula field on Contact (`Account.BillingCity`) when the value only needs displaying, not storing — no code and always in sync.

**Tie to your experience:** In Education Cloud, the same pattern applies when an Academic Term's dates change and related Course Offerings / enrollment records need updating — mention that you'd check the volume and go async past a threshold.

---

### Q6. [Beginner] Create a follow-up Task when an Opportunity becomes Closed Won

```apex
trigger OpportunityTaskTrigger on Opportunity (after insert, after update) {
    OpportunityTaskHandler.createWonTasks(Trigger.new, (Map<Id, Opportunity>) Trigger.oldMap);
}
```

```apex
public with sharing class OpportunityTaskHandler {
    public static void createWonTasks(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        List<Task> tasks = new List<Task>();
        for (Opportunity o : newList) {
            Boolean isNowWon  = o.IsWon;
            Boolean wasWon    = oldMap != null && oldMap.get(o.Id).IsWon;
            if (isNowWon && !wasWon) {                     // transition only, not every edit
                tasks.add(new Task(
                    WhatId       = o.Id,
                    OwnerId      = o.OwnerId,
                    Subject      = 'Kick-off call with customer',
                    ActivityDate = Date.today().addDays(3),
                    Priority     = 'High',
                    Status       = 'Not Started'
                ));
            }
        }
        if (!tasks.isEmpty()) insert tasks;
    }
}
```

**Explanation:** The key is checking for the **transition** (was not won → now won). Otherwise every later edit on a won Opportunity would create another Task. Handle `after insert` too (`oldMap == null`), in case an Opp is created already Closed Won.

**Follow-up:** *Why an after trigger?* Because you're creating *other* records that reference `o.Id`. *Could a Flow do this?* Yes — a record-triggered after-save Flow with the "only when a record is updated to meet the condition" option. Interviewers often want you to say you'd pick Flow for something this simple.

---

### Q7. [Intermediate] Recursion-safe field update

**Scenario:** An after-update trigger on Account updates the same Accounts (e.g. sets `Last_Reviewed__c`), which fires the trigger again.

**Fix 1 (best):** Do same-record field changes in a **before** trigger. No DML, so no recursion:

```apex
trigger AccountBefore on Account (before update) {
    for (Account a : Trigger.new) {
        if (a.Rating != ((Account) Trigger.oldMap.get(a.Id)).Rating) {
            a.Last_Reviewed__c = Date.today();
        }
    }
}
```

**Fix 2:** When an after-trigger DML is needed, guard with a **static Set of processed Ids**, not a static Boolean:

```apex
public class AccountRecursionGuard {
    @TestVisible private static Set<Id> processed = new Set<Id>();

    public static List<Account> filterUnprocessed(List<Account> records) {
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
// in the after-update handler
List<Account> toProcess = AccountRecursionGuard.filterUnprocessed(Trigger.new);
```

**Why not a static Boolean?** A DML of 1,000 records runs the trigger in **chunks of 200** inside the same transaction. A `static Boolean firstRun` set to `false` after chunk 1 would make the trigger **skip records 201–1000**. A Set of Ids only skips records that were actually processed.

**Follow-up:** Workflow field updates and some Flow updates re-fire update triggers (once more for workflow). Mention a trigger-framework "bypass" mechanism (e.g. custom metadata/custom permission switch) for data loads.

---

### Q8. [Advanced] Prevent overlapping bookings (date range overlap)

**Requirement:** `Booking__c` has `Resource__c` (lookup), `Start__c` and `End__c` (Datetime), and `Status__c`. Two non-cancelled bookings for the same resource must not overlap.

**Overlap rule:** Two ranges `[s1, e1)` and `[s2, e2)` overlap when `s1 < e2 AND e1 > s2`. Back-to-back bookings (`e1 == s2`) are allowed.

```apex
trigger BookingTrigger on Booking__c (before insert, before update) {
    BookingOverlapHandler.validate(Trigger.new);
}
```

```apex
public without sharing class BookingOverlapHandler {

    public static void validate(List<Booking__c> bookings) {
        Map<Id, List<Booking__c>> incomingByResource = new Map<Id, List<Booking__c>>();
        Datetime minStart, maxEnd;

        for (Booking__c b : bookings) {
            if (b.Status__c == 'Cancelled' || b.Resource__c == null) continue;
            if (b.Start__c == null || b.End__c == null || b.Start__c >= b.End__c) {
                b.addError('Start must be before End.');
                continue;
            }
            if (!incomingByResource.containsKey(b.Resource__c)) {
                incomingByResource.put(b.Resource__c, new List<Booking__c>());
            }
            incomingByResource.get(b.Resource__c).add(b);
            minStart = (minStart == null || b.Start__c < minStart) ? b.Start__c : minStart;
            maxEnd   = (maxEnd   == null || b.End__c   > maxEnd)   ? b.End__c   : maxEnd;
        }
        if (incomingByResource.isEmpty()) return;

        // 1) overlaps within the incoming batch
        for (List<Booking__c> bucket : incomingByResource.values()) {
            for (Integer i = 0; i < bucket.size(); i++) {
                for (Integer j = i + 1; j < bucket.size(); j++) {
                    if (overlaps(bucket[i], bucket[j])) {
                        bucket[j].addError('Overlaps with another booking in this request.');
                    }
                }
            }
        }

        // 2) overlaps with existing records (narrow window query)
        Set<Id> incomingIds = new Set<Id>();
        for (Booking__c b : bookings) if (b.Id != null) incomingIds.add(b.Id);

        for (Booking__c existing : [
                SELECT Id, Resource__c, Start__c, End__c
                FROM Booking__c
                WHERE Resource__c IN :incomingByResource.keySet()
                  AND Status__c != 'Cancelled'
                  AND Start__c < :maxEnd
                  AND End__c > :minStart
                  AND Id NOT IN :incomingIds]) {
            for (Booking__c b : incomingByResource.get(existing.Resource__c)) {
                if (overlaps(b, existing)) {
                    b.addError('Overlaps with existing booking ' + existing.Id);
                }
            }
        }
    }

    private static Boolean overlaps(Booking__c a, Booking__c b) {
        return a.Start__c < b.End__c && a.End__c > b.Start__c;
    }
}
```

**Explanation:** The SOQL filter uses the overall min/max window of the batch, so only candidate records come back. The exact check runs in memory. Excluding `incomingIds` stops an updated record from clashing with its own old version.

**Edge cases:** Back-to-back bookings, cancelled bookings, null dates, time zones (Datetime is stored in UTC — the comparison is correct whatever the user's time zone), and **concurrency**: two users booking the same slot at the same moment. To serialize, lock the parent: `[SELECT Id FROM Resource__c WHERE Id IN :resourceIds FOR UPDATE]`.

**Follow-up:** The nested loop is O(n²) per resource. That's fine for 200 records per chunk. With many per resource, sort by start and compare neighbours (O(n log n)).

**Tie to your experience:** In Education Cloud this maps to stopping a student from enrolling in two Course Offerings with clashing schedules, or double-booking an advisor's appointment slots.

---

### Q9. [Advanced] Assign incoming Cases round-robin to members of a queue

**Requirement:** New web Cases are spread evenly across the active users in the "Support Tier 1" queue.

```apex
trigger CaseTrigger on Case (before insert) {
    CaseRoundRobinService.assign(Trigger.new);
}
```

```apex
public without sharing class CaseRoundRobinService {
    private static final String QUEUE_NAME = 'Support_Tier1';

    public static void assign(List<Case> cases) {
        List<Case> eligible = new List<Case>();
        for (Case c : cases) {
            if (c.Origin == 'Web') eligible.add(c);
        }
        if (eligible.isEmpty()) return;

        Group queue = [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = :QUEUE_NAME LIMIT 1];

        // GroupMember.UserOrGroupId can be a User OR a nested Group/Role -> keep only users
        Set<Id> userIds = new Set<Id>();
        for (GroupMember gm : [SELECT UserOrGroupId FROM GroupMember WHERE GroupId = :queue.Id]) {
            if (gm.UserOrGroupId.getSObjectType() == User.SObjectType) userIds.add(gm.UserOrGroupId);
        }
        List<User> agents = [SELECT Id FROM User WHERE Id IN :userIds AND IsActive = true ORDER BY Id];
        if (agents.isEmpty()) {
            for (Case c : eligible) c.OwnerId = queue.Id;     // fallback: leave it in the queue
            return;
        }

        // FOR UPDATE serialises concurrent transactions so two Cases don't get the same "next" agent
        Round_Robin_State__c state = [
            SELECT Id, Last_Index__c FROM Round_Robin_State__c
            WHERE Name = :QUEUE_NAME LIMIT 1 FOR UPDATE];

        Integer idx = state.Last_Index__c == null ? -1 : state.Last_Index__c.intValue();
        for (Case c : eligible) {
            idx = Math.mod(idx + 1, agents.size());
            c.OwnerId = agents[idx].Id;
        }
        state.Last_Index__c = idx;
        update state;
    }
}
```

**Explanation:** The "pointer" lives in a custom object record (`Round_Robin_State__c`), so it survives across transactions. `FOR UPDATE` locks that row until the transaction ends, so parallel Case inserts take turns. `Math.mod` wraps the index around.

**Edge cases:** A member list that changes size (the index still wraps safely), inactive users, nested groups in the queue, no agents at all. **Assignment rules** run *after* triggers in the order of execution, so if the Case is created with the default assignment rule (Web-to-Case, or `Database.DMLOptions.assignmentRuleHeader.useDefaultRule = true`), the rule may overwrite the `OwnerId` the trigger set.

**Follow-up:** The native answer is **Omni-Channel** routing (with capacity and availability). Say you'd recommend it first, then show code when asked. Weighted round-robin and skipping agents who are on leave are common extensions.

---

### Q10. [Advanced] Apex Managed Sharing on a custom object

**Requirement:** `Project__c` (OWD = Private) has a `Project_Manager__c` lookup to User. The PM must get Edit access, and lose it when the PM changes.

**Setup:** Create an **Apex Sharing Reason** `Project_Manager` on `Project__c` (only available for custom objects).

```apex
trigger ProjectTrigger on Project__c (after insert, after update) {
    ProjectSharingService.syncManagerShares(Trigger.new, (Map<Id, Project__c>) Trigger.oldMap);
}
```

```apex
public without sharing class ProjectSharingService {

    public static void syncManagerShares(List<Project__c> newList, Map<Id, Project__c> oldMap) {
        Set<Id> changedProjectIds = new Set<Id>();
        List<Project__Share> toInsert = new List<Project__Share>();

        for (Project__c p : newList) {
            Id oldPm = oldMap == null ? null : oldMap.get(p.Id).Project_Manager__c;
            if (p.Project_Manager__c == oldPm) continue;
            changedProjectIds.add(p.Id);

            // owner already has full access; inserting a share for the owner fails
            if (p.Project_Manager__c != null && p.Project_Manager__c != p.OwnerId) {
                toInsert.add(new Project__Share(
                    ParentId      = p.Id,
                    UserOrGroupId = p.Project_Manager__c,
                    AccessLevel   = 'Edit',
                    RowCause      = Schema.Project__Share.RowCause.Project_Manager__c
                ));
            }
        }
        if (changedProjectIds.isEmpty()) return;

        // remove old shares created for THIS reason only (never touch Manual / Owner / rule shares)
        delete [SELECT Id FROM Project__Share
                WHERE ParentId IN :changedProjectIds
                  AND RowCause = :Schema.Project__Share.RowCause.Project_Manager__c];

        List<Database.SaveResult> results = Database.insert(toInsert, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                // e.g. inactive user -> log it, don't fail the whole transaction
                System.debug(LoggingLevel.ERROR, 'Share failed for ' + toInsert[i].ParentId + ': '
                    + results[i].getErrors()[0].getMessage());
            }
        }
    }
}
```

**Key points:**
- `AccessLevel` values are `'Read'`, `'Edit'` or `'All'` (`'All'` is reserved for the owner and can't be granted through Apex).
- **Apex sharing reasons survive an ownership change**. Shares with `RowCause = Manual` are deleted when the owner changes. That's the main reason to use a custom reason.
- Sharing records can only be created when OWD is more restrictive than the access you grant (Private or Public Read Only).
- Run the class `without sharing` — the running user may not be able to see every record they need to share.

**Follow-up:** *For standard objects (e.g. Account)?* Use `AccountShare` with `RowCause = 'Manual'` (custom reasons are not supported on standard objects), plus the extra access fields (`OpportunityAccessLevel`, `CaseAccessLevel`). *Recalculation?* Implement a batch class and register it as the object's **Apex Sharing Recalculation** class.

**Tie to your experience:** In Education Cloud, a similar need is giving an advisor or faculty member access to a student's Application / Case records when the relationship is stored in a lookup rather than in the role hierarchy.

---

## Section B – Asynchronous Apex Scenarios

### Q11. [Advanced] Batch job to deactivate users who haven't logged in for 90 days

**Requirements:** Skip integration/API users, skip the running user, handle the users that can't be deactivated, and send a summary.

```apex
public class DeactivateInactiveUsersBatch implements Database.Batchable<SObject>, Database.Stateful {

    private static final Set<String> EXCLUDED_PROFILES = new Set<String>{
        'System Administrator',
        'Salesforce API Only System Integrations'
    };
    @TestVisible private Integer daysInactive = 90;

    private Integer deactivated = 0;
    private List<String> failures = new List<String>();

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Datetime cutoff = Datetime.now().addDays(-daysInactive);
        return Database.getQueryLocator([
            SELECT Id, Username, LastLoginDate
            FROM User
            WHERE IsActive = true
              AND UserType = 'Standard'                       // excludes portal/community users
              AND Profile.Name NOT IN :EXCLUDED_PROFILES
              AND Exclude_From_Auto_Deactivation__c = false   // explicit opt-out flag
              AND Id NOT IN (SELECT AssigneeId FROM PermissionSetAssignment
                             WHERE PermissionSet.Name = 'Integration_User')
              AND (LastLoginDate < :cutoff
                   OR (LastLoginDate = null AND CreatedDate < :cutoff))
        ]);
    }

    public void execute(Database.BatchableContext bc, List<User> scope) {
        for (User u : scope) {
            u.IsActive = false;
        }
        // partial success: some users can't be deactivated (e.g. default workflow user,
        // the only admin, users referenced in certain org settings)
        List<Database.SaveResult> results = Database.update(scope, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                deactivated++;
            } else {
                failures.add(scope[i].Username + ': ' + results[i].getErrors()[0].getMessage());
            }
        }
        // DO NOT insert/update non-setup objects (e.g. Log__c) here -> MIXED_DML_OPERATION
    }

    public void finish(Database.BatchableContext bc) {
        // finish() is a separate transaction: no User DML here, so logging to a custom object is safe
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ 'sf-admins@example.com' });
        mail.setSubject('Inactive user deactivation: ' + deactivated + ' deactivated, ' + failures.size() + ' failed');
        mail.setPlainTextBody(failures.isEmpty() ? 'No failures.' : String.join(failures, '\n'));
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }
}
```

**Explanation & discussion points:**
- **Mixed DML:** `User` is a *setup* object. Doing DML on User and on a non-setup object (Account, `Log__c`…) in the **same transaction** throws `MIXED_DML_OPERATION`. Each `execute()` is its own transaction, so keep only User DML in it and do the logging in `finish()` or through a Queueable/platform event.
- **Integration users:** exclude them by profile, by a permission set, and by an explicit checkbox. Never rely on `LastLoginDate` alone — API-only users using OAuth may have login patterns you don't expect.
- **Never-logged-in users:** `LastLoginDate = null` — add a `CreatedDate` guard so brand-new users aren't deactivated.
- **Alternative:** freeze users (`UserLogin.IsFrozen = true`) instead of deactivating them, when licenses aren't the concern.
- **Testing:** `LastLoginDate` is read-only and can't be set in tests. Design for testability: put the query filter behind a `@TestVisible` flag, or test the `execute()` logic directly with a list of users. Use `System.runAs()` in tests to avoid mixed DML when you create test users and other data.

**Follow-up:** *Why `Database.Stateful`?* So `deactivated` and `failures` keep their values across `execute()` calls. Without it, instance variables reset for every chunk.

---

### Q12. [Beginner] Schedule a batch job to run every night at 2 AM

```apex
public class NightlyCleanupScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new DeactivateInactiveUsersBatch(), 200);
    }
}
```

```apex
// Run once (Anonymous Apex or post-deploy script)
// Cron format: Seconds Minutes Hours Day_of_month Month Day_of_week [Optional_year]
String jobId = System.schedule('Nightly User Cleanup', '0 0 2 * * ?', new NightlyCleanupScheduler());
```

**Test:**
```apex
@IsTest
private class NightlyCleanupSchedulerTest {
    @IsTest
    static void schedulesJob() {
        Test.startTest();
        String jobId = System.schedule('Test Job', '0 0 2 * * ?', new NightlyCleanupScheduler());
        Test.stopTest();

        CronTrigger ct = [SELECT CronExpression, State FROM CronTrigger WHERE Id = :jobId];
        Assert.areEqual('0 0 2 * * ?', ct.CronExpression);
    }
}
```

**Key points:**
- The cron expression runs in the **time zone of the user who scheduled it**.
- `?` means "no specific value" and goes in *either* Day_of_month or Day_of_week.
- Keep the `Schedulable` thin — it only starts the batch. Heavy logic in a Schedulable has synchronous-style limits, and making callouts directly from a scheduled job isn't supported (enqueue a Queueable or batch with `Database.AllowsCallouts` instead).
- A class with active scheduled jobs can't be changed/deployed unless the org enables "Allow deployments of components when corresponding Apex jobs are pending or in progress" (Deployment Settings).
- Limit: **100 scheduled Apex jobs** per org at a time.

**Follow-up:** `System.scheduleBatch(batchInstance, 'name', minutesFromNow, scopeSize)` runs a batch once after a delay without writing a Schedulable class.

---

### Q13. [Advanced] Process 500K+ records in chunks and email a summary (Database.Stateful)

```apex
public class StudentDataSyncBatch implements Database.Batchable<SObject>, Database.Stateful,
                                             Database.RaisesPlatformEvents {
    private Integer processed = 0;
    private Integer failed = 0;
    private Map<String, Integer> errorCounts = new Map<String, Integer>();   // keep stateful data SMALL

    public Database.QueryLocator start(Database.BatchableContext bc) {
        // QueryLocator can return up to 50 million records
        return Database.getQueryLocator([
            SELECT Id, Sync_Status__c, External_Id__c
            FROM Student_Profile__c
            WHERE Sync_Status__c = 'Pending'
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Student_Profile__c> scope) {
        for (Student_Profile__c s : scope) {
            s.Sync_Status__c = 'Synced';
            s.Last_Synced__c = System.now();
        }
        List<Database.SaveResult> results = Database.update(scope, false);
        for (Database.SaveResult sr : results) {
            if (sr.isSuccess()) {
                processed++;
            } else {
                failed++;
                String msg = sr.getErrors()[0].getStatusCode().name();
                errorCounts.put(msg, (errorCounts.containsKey(msg) ? errorCounts.get(msg) : 0) + 1);
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [SELECT Status, NumberOfErrors, JobItemsProcessed, TotalJobItems, CreatedBy.Email
                            FROM AsyncApexJob WHERE Id = :bc.getJobId()];

        String body = 'Status: ' + job.Status
            + '\nBatches: ' + job.JobItemsProcessed + '/' + job.TotalJobItems
            + '\nBatches with unhandled errors: ' + job.NumberOfErrors
            + '\nRecords processed: ' + processed
            + '\nRecords failed: ' + failed
            + '\nErrors by type: ' + JSON.serializePretty(errorCounts);

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ job.CreatedBy.Email });
        mail.setSubject('Student sync finished: ' + processed + ' ok / ' + failed + ' failed');
        mail.setPlainTextBody(body);
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }
}
// Database.executeBatch(new StudentDataSyncBatch(), 200);
```

**Explanation:**
- 500,000 records / 200 per scope = 2,500 `execute()` transactions, each with fresh governor limits.
- `Database.Stateful` keeps counters across chunks. **Store summaries, not records** — stateful state is serialized between chunks and counts toward heap, and large state slows the job down.
- `Database.update(scope, false)` gives partial success, so one bad record doesn't roll back 199 good ones.
- `Database.RaisesPlatformEvents` publishes a **`BatchApexErrorEvent`** on unhandled exceptions. A trigger on that event can log or retry the failed scope.

**Scope size choice:** default 200, max 2,000. Use a smaller scope (e.g. 50) when each record does heavy work or makes callouts (100 callouts per transaction), and a larger one for simple field updates.

**Tie to your experience:** "In my Data Cloud multi-org sync, I processed 500K+ records with Batch Apex. I used Stateful only for counters and error summaries, partial-success DML, and a finish-method email/log so the team could monitor each nightly run." Be ready to explain *why* you chose that scope size.

**Follow-up:** *Will a filter on `Sync_Status__c` that's changed inside execute cause problems?* No. A QueryLocator takes its record set when `start()` runs, so later updates don't change which records are returned. *Selectivity:* for large volumes, make sure the start query is selective (indexed field / custom index), or `start()` can time out.

---

### Q14. [Advanced] Queueable chain with callout + Transaction Finalizer retry

**Requirement:** Send records to an external system in chunks of 100. On an unexpected failure, retry the chunk up to 3 times.

```apex
public class RecordSyncQueueable implements Queueable, Database.AllowsCallouts {
    private static final Integer CHUNK_SIZE = 100;
    private List<Id> recordIds;
    private Integer attempt;

    public RecordSyncQueueable(List<Id> recordIds, Integer attempt) {
        this.recordIds = recordIds;
        this.attempt = attempt;
    }

    public void execute(QueueableContext ctx) {
        // Split the current chunk from the remainder
        List<Id> current = new List<Id>();
        List<Id> remaining = new List<Id>();
        for (Integer i = 0; i < recordIds.size(); i++) {
            if (i < CHUNK_SIZE) current.add(recordIds[i]); else remaining.add(recordIds[i]);
        }

        // Finalizer runs after this job finishes, whether it succeeded or failed
        System.attachFinalizer(new RecordSyncFinalizer(current, attempt));

        // 1) CALLOUT FIRST (callout after uncommitted DML -> CalloutException)
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:External_System/api/records');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(60000);
        req.setBody(JSON.serialize([SELECT Id, Name FROM Account WHERE Id IN :current]));
        HttpResponse res = new Http().send(req);

        if (res.getStatusCode() >= 300) {
            throw new CalloutException('Sync failed: ' + res.getStatusCode() + ' ' + res.getBody());
        }

        // 2) THEN DML
        List<Account> updates = new List<Account>();
        for (Id accId : current) updates.add(new Account(Id = accId, Sync_Status__c = 'Synced'));
        update updates;

        // 3) Chain the next chunk (only ONE child job allowed from a Queueable)
        if (!remaining.isEmpty()) {
            System.enqueueJob(new RecordSyncQueueable(remaining, 0));
        }
    }
}
```

```apex
public class RecordSyncFinalizer implements Finalizer {
    private static final Integer MAX_RETRIES = 3;
    private List<Id> chunkIds;
    private Integer attempt;

    public RecordSyncFinalizer(List<Id> chunkIds, Integer attempt) {
        this.chunkIds = chunkIds;
        this.attempt = attempt;
    }

    public void execute(FinalizerContext ctx) {
        if (ctx.getResult() == ParentJobResult.SUCCESS) return;

        Exception ex = ctx.getException();
        if (attempt < MAX_RETRIES) {
            // retry this chunk only (the remainder was never enqueued because the job failed)
            System.enqueueJob(new RecordSyncQueueable(chunkIds, attempt + 1));
        } else {
            // finalizer runs in its own transaction -> DML here is NOT rolled back with the failed job
            insert new Integration_Log__c(
                Status__c  = 'Failed',
                Message__c = ex == null ? 'Unknown' : ex.getMessage().left(255),
                Job_Id__c  = ctx.getAsyncApexJobId()
            );
        }
    }
}
```

**Important caveat in this design:** when a chunk is retried, the retry job gets *only that chunk*. Any `remaining` Ids are lost, because the chain to the next chunk is enqueued only on success (and an enqueue inside a failed transaction is rolled back). Production-grade fix: pass the **full remaining list** into the finalizer, or keep pending work in a staging object / `Sync_Status__c = 'Pending'` and have each job query the next N pending records. That self-heals and is easier to monitor.

**Key points:**
- `System.attachFinalizer()` — one finalizer per Queueable job. It runs in a **separate transaction** after the job, even if the job hit an uncatchable `LimitException`.
- Catching and handling inside `execute` doesn't trigger the finalizer's failure branch — `ParentJobResult.UNHANDLED_EXCEPTION` happens only when the exception escapes.
- Salesforce limits how many times a failing Queueable can be re-enqueued from its finalizer in a row (documented as 5 consecutive retries), so also keep your own counter like above.
- A Queueable can enqueue only **one** child job. In synchronous context you can enqueue up to 50.
- Newer API versions support `System.enqueueJob(job, delayInMinutes)` (0–10 minutes) and `AsyncOptions` (e.g. max stack depth, duplicate signature). Use the delay for back-off between retries.

**Tie to your experience:** "For the Zoho integration I used a Queueable with `Database.AllowsCallouts`. I did the callout before the DML, and failures went to a log object so they could be retried." If you haven't actually used Finalizers, say you know them as the modern replacement for try/catch-based retry.

---

### Q15. [Advanced] Publish and subscribe to a Platform Event with retry

**Event:** `Order_Sync__e` with fields `Order_Id__c` (Text) and `Payload__c` (Long Text). Publish behavior: **Publish After Commit**, so events aren't sent if the transaction rolls back.

**Publisher:**
```apex
public with sharing class OrderEventPublisher {
    public static void publish(List<Order> orders) {
        List<Order_Sync__e> events = new List<Order_Sync__e>();
        for (Order o : orders) {
            events.add(new Order_Sync__e(Order_Id__c = o.Id, Payload__c = JSON.serialize(o)));
        }
        List<Database.SaveResult> results = EventBus.publish(events);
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

**Subscriber (Apex trigger):**
```apex
trigger OrderSyncSubscriber on Order_Sync__e (after insert) {
    List<Order_Sync__e> events = Trigger.new;
    try {
        OrderSyncService.process(events);          // e.g. upsert into a staging object
    } catch (OrderSyncService.TransientException ex) {
        // Re-delivers the SAME batch of events after a back-off delay
        if (EventBus.TriggerContext.currentContext().retries < 4) {
            throw new EventBus.RetryableException('Transient failure, retrying: ' + ex.getMessage());
        } else {
            // give up: log and let the trigger move on
            Logger.error('Order sync permanently failed', ex);
        }
    }
}
```

**Key points:**
- Platform event triggers support only **`after insert`**, run asynchronously, and by default run as the **Automated Process** user (configurable with `PlatformEventSubscriberConfig`, which also sets the batch size).
- `EventBus.RetryableException` makes Salesforce resend the batch. Salesforce stops after a set number of retries (documented as 9) and puts the trigger subscription into an error state, so cap retries yourself (`retries < 4`), well below that.
- A different strategy for partial batches: `EventBus.TriggerContext.currentContext().setResumeCheckpoint(event.ReplayId)` — process event by event and, if you hit a limit, resume after the last processed event.
- **Publish Immediately** events go out even if the publishing transaction rolls back — useful for **logging errors** that must survive rollback.
- Tests: events are delivered when `Test.stopTest()` runs, or on demand with `Test.getEventBus().deliver()`.

**Follow-up:** *Platform Events vs Change Data Capture?* PE = a custom message you publish. CDC = Salesforce automatically publishes record changes (create/update/delete/undelete). *Can an external system subscribe?* Yes — via the Pub/Sub API (gRPC) or CometD.

---

### Q16. [Advanced] Merge duplicate Contacts by Email

**Requirement:** For each email shared by more than one Contact, keep the oldest record as master and merge the others into it.

```apex
public without sharing class ContactMergeService {

    // Merges duplicates for the given emails. Call from a Batch/Queueable with a small set of emails.
    public static void mergeByEmail(Set<String> emails) {
        Map<String, List<Contact>> byEmail = new Map<String, List<Contact>>();
        for (Contact c : [SELECT Id, Email, CreatedDate FROM Contact
                          WHERE Email IN :emails ORDER BY CreatedDate ASC]) {
            String key = c.Email.toLowerCase();
            if (!byEmail.containsKey(key)) byEmail.put(key, new List<Contact>());
            byEmail.get(key).add(c);
        }

        for (List<Contact> bucket : byEmail.values()) {
            if (bucket.size() < 2) continue;
            Contact master = bucket[0];                       // oldest record wins

            // Database.merge accepts a master + up to 2 duplicates per call (3 records total)
            List<Id> dupIds = new List<Id>();
            for (Integer i = 1; i < bucket.size(); i++) {
                dupIds.add(bucket[i].Id);
                if (dupIds.size() == 2 || i == bucket.size() - 1) {
                    List<Database.MergeResult> results = Database.merge(master, dupIds, false);
                    for (Database.MergeResult mr : results) {
                        if (!mr.isSuccess()) {
                            System.debug(LoggingLevel.ERROR, 'Merge failed: ' + mr.getErrors()[0].getMessage());
                        }
                    }
                    dupIds = new List<Id>();
                }
            }
        }
    }
}
```

**Key points:**
- `Database.merge(masterRecord, duplicateIds, allOrNone)` returns `List<Database.MergeResult>`. One call merges **at most 2 duplicates into 1 master** (3 records total).
- Merge is supported for Account (including Person Accounts), Contact, Lead, Case and Individual. The losing records are **deleted** (to the Recycle Bin) and their related records (Opportunities, Cases, Activities, etc.) are **reparented** to the master.
- Each `merge` call counts as a DML statement (150 limit), so process a limited number of emails per transaction — run it from a **Batch** with a small scope (e.g. emails as an `Iterable<String>`), not in a trigger.
- To keep field values from a loser, copy them onto the master before merging (the master's field values win).
- Triggers fire: `delete` on the losers (with `MasterRecordId` set in `Trigger.old`) and `update` on the master.

**Edge cases:** Contacts on different Accounts (check business rules for which Account wins), Contacts linked to portal/Experience Cloud users (restrictions apply), emails that differ only in case or whitespace.

**Follow-up:** *How do you find the duplicate emails across 500K Contacts?* `SELECT Email, COUNT(Id) FROM Contact GROUP BY Email HAVING COUNT(Id) > 1` hits the query-row limit on large volumes (every aggregated row counts). Instead, run a batch ordered by Email that writes a normalized `Email_Key__c`, then process keys in a second batch. Duplicate Rules / Duplicate Jobs (in some editions) are the declarative alternatives.

---

## Section C – Integration Scenarios

### Q17. [Intermediate] REST callout using a Named Credential and parse the JSON into wrapper classes

**Requirement:** Pull Leads from an external CRM (e.g. Zoho) and upsert them into Salesforce by external Id.

```apex
public with sharing class ZohoLeadService {

    // ---- Wrapper (DTO) classes matching the JSON structure ----
    public class ZohoLeadResponse {
        public List<ZohoLead> data;
        public ZohoInfo info;
    }
    public class ZohoInfo {
        public Boolean more_records;
        public Integer page;
    }
    public class ZohoLead {
        public String id;
        public String First_Name;
        public String Last_Name;
        public String Email;
        public String Company;
    }
    public class ZohoApiException extends Exception {}

    public static ZohoLeadResponse fetchLeads(Integer page) {
        HttpRequest req = new HttpRequest();
        // 'callout:' prefix -> endpoint + authentication come from the Named Credential
        req.setEndpoint('callout:Zoho_CRM/crm/v2/Leads?page=' + page + '&per_page=200');
        req.setMethod('GET');
        req.setHeader('Accept', 'application/json');
        req.setTimeout(30000);                         // ms; default 10s, max 120s

        HttpResponse res;
        try {
            res = new Http().send(req);
        } catch (CalloutException e) {                 // timeout, DNS, SSL errors
            throw new ZohoApiException('Callout failed: ' + e.getMessage(), e);
        }

        if (res.getStatusCode() == 204) {              // no content
            return new ZohoLeadResponse();
        }
        if (res.getStatusCode() != 200) {
            throw new ZohoApiException('Zoho returned ' + res.getStatusCode() + ': ' + res.getBody().left(500));
        }
        // JSON.deserialize ignores unknown properties; deserializeStrict would throw on them
        return (ZohoLeadResponse) JSON.deserialize(res.getBody(), ZohoLeadResponse.class);
    }

    public static void upsertLeads(List<ZohoLead> zLeads) {
        List<Lead> leads = new List<Lead>();
        for (ZohoLead z : zLeads) {
            leads.add(new Lead(
                Zoho_Id__c = z.id,                              // External ID field
                FirstName  = z.First_Name,
                LastName   = String.isBlank(z.Last_Name) ? 'Unknown' : z.Last_Name,
                Email      = z.Email,
                Company    = String.isBlank(z.Company) ? 'Unknown' : z.Company
            ));
        }
        List<Database.UpsertResult> results = Database.upsert(leads, Lead.Zoho_Id__c, false);
        // inspect results for errors and log them
    }
}
```

**Explanation:**
- **Named Credential** (new model: *External Credential* + *Named Credential* + permission-set principal access) stores the URL and the auth (OAuth, API key in a custom header, etc.). No hard-coded secrets and no Remote Site Setting needed.
- **Wrappers** give type safety. Property names must match the JSON keys. If a key is an Apex reserved word (e.g. `"type"`, `"limit"`), either rename it in the JSON string first (`body.replace('"type":', '"type_x":')`) or parse it with `JSON.deserializeUntyped` / `JSONParser`.
- **Upsert by external Id** makes the sync idempotent — running it twice doesn't create duplicates.

**Edge cases:** Pagination (`info.more_records`) → chain Queueables; rate limits (HTTP 429) → back off; response bigger than the heap (6 MB sync / 12 MB async); timeouts; **callouts after DML in the same transaction are not allowed** ("You have uncommitted work pending") — call out first, or split with a Queueable.

**Tie to your experience:** Talk through your Zoho integration — how you authenticated (Named Credential), mapped fields with wrappers, used an external Id for idempotency, and handled errors/logging. Interviewers love concrete numbers (records per run, run frequency).

---

### Q18. [Intermediate] Write a test for the callout using HttpCalloutMock

```apex
@IsTest
private class ZohoLeadServiceTest {

    private class ZohoMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;
        ZohoMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            Assert.isTrue(req.getEndpoint().startsWith('callout:Zoho_CRM'), 'Must use Named Credential');
            Assert.areEqual('GET', req.getMethod());
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    @IsTest
    static void fetchLeads_success_parsesAndUpserts() {
        String json = '{"data":[{"id":"9001","Last_Name":"Rao","Email":"rao@test.com","Company":"Acme"}],'
                    + '"info":{"more_records":false,"page":1}}';
        Test.setMock(HttpCalloutMock.class, new ZohoMock(200, json));

        Test.startTest();
        ZohoLeadService.ZohoLeadResponse resp = ZohoLeadService.fetchLeads(1);
        ZohoLeadService.upsertLeads(resp.data);
        Test.stopTest();

        Lead l = [SELECT LastName, Email FROM Lead WHERE Zoho_Id__c = '9001'];
        Assert.areEqual('Rao', l.LastName);
        Assert.isFalse(resp.info.more_records);
    }

    @IsTest
    static void fetchLeads_serverError_throws() {
        Test.setMock(HttpCalloutMock.class, new ZohoMock(500, '{"message":"boom"}'));
        try {
            ZohoLeadService.fetchLeads(1);
            Assert.fail('Expected ZohoApiException');
        } catch (ZohoLeadService.ZohoApiException e) {
            Assert.isTrue(e.getMessage().contains('500'));
        }
    }
}
```

**Key points:** Tests can't make real callouts — without a mock they fail with "Methods defined as TestMethod do not support Web service callouts". Use `HttpCalloutMock` for HTTP, `WebServiceMock` for SOAP/WSDL2Apex, and `StaticResourceCalloutMock` / `MultiStaticResourceCalloutMock` for responses stored in static resources. Always test the **failure paths** (4xx/5xx, malformed JSON).

**Follow-up:** *Test DML then a callout in the same test?* Wrap the callout in `Test.startTest()/Test.stopTest()`. DML done before `startTest` doesn't count as "uncommitted work" for the callout check in this pattern.

**Tie to your experience:** "I kept 90% coverage on integration classes by testing success, 4xx, 5xx and timeout scenarios with HttpCalloutMock."

---

### Q19. [Advanced] Build a custom REST API with @RestResource (GET + POST) and proper error handling

```apex
@RestResource(urlMapping='/students/*')
global with sharing class StudentRestService {

    global class StudentDTO {
        public String id;
        public String firstName;
        public String lastName;
        public String email;
    }
    global class ErrorDTO {
        public String errorCode;
        public String message;
        ErrorDTO(String errorCode, String message) { this.errorCode = errorCode; this.message = message; }
    }

    // GET /services/apexrest/students/<contactId>
    @HttpGet
    global static void getStudent() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        String idParam = req.requestURI.substringAfterLast('/');
        Id contactId;
        try {
            contactId = Id.valueOf(idParam);                 // throws StringException if invalid
        } catch (StringException e) {
            respond(res, 400, new ErrorDTO('INVALID_ID', 'Invalid Id: ' + idParam));
            return;
        }

        List<Contact> found = [SELECT Id, FirstName, LastName, Email FROM Contact
                               WHERE Id = :contactId WITH USER_MODE LIMIT 1];
        if (found.isEmpty()) {
            respond(res, 404, new ErrorDTO('NOT_FOUND', 'Student not found'));
            return;
        }
        StudentDTO dto = new StudentDTO();
        dto.id = found[0].Id;
        dto.firstName = found[0].FirstName;
        dto.lastName = found[0].LastName;
        dto.email = found[0].Email;
        respond(res, 200, dto);
    }

    // POST /services/apexrest/students   body: {"firstName":"A","lastName":"B","email":"a@b.com"}
    @HttpPost
    global static void createStudent() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        try {
            StudentDTO input = (StudentDTO) JSON.deserialize(req.requestBody.toString(), StudentDTO.class);
            if (input == null || String.isBlank(input.lastName)) {
                respond(res, 400, new ErrorDTO('MISSING_FIELD', 'lastName is required'));
                return;
            }
            Contact c = new Contact(FirstName = input.firstName, LastName = input.lastName, Email = input.email);
            Database.insert(c, AccessLevel.USER_MODE);       // enforces CRUD/FLS + sharing
            input.id = c.Id;
            respond(res, 201, input);
        } catch (JSONException e) {
            respond(res, 400, new ErrorDTO('BAD_JSON', e.getMessage()));
        } catch (DmlException e) {
            respond(res, 422, new ErrorDTO('DML_ERROR', e.getDmlMessage(0)));
        } catch (Exception e) {
            respond(res, 500, new ErrorDTO('SERVER_ERROR', 'Unexpected error'));   // don't leak stack traces
        }
    }

    private static void respond(RestResponse res, Integer status, Object body) {
        res.statusCode = status;
        res.responseBody = Blob.valueOf(JSON.serialize(body));
    }
}
```

**Key points:**
- Class and methods must be **`global`**. Each HTTP verb (`@HttpGet`, `@HttpPost`, `@HttpPut`, `@HttpPatch`, `@HttpDelete`) can be used **once per class**.
- `urlMapping` is case-sensitive and can use a `*` wildcard. The endpoint is `/services/apexrest/<urlMapping>`.
- Returning `void` and writing to `RestContext.response` gives full control over status codes. Declaring parameters (`createStudent(String lastName)`) makes Salesforce deserialize the body for you, but limits your error handling.
- Callers authenticate with OAuth (Connected App / External Client App). The API runs as the authenticated user — which is why `with sharing` + `USER_MODE` matter.

**Testing:** set `RestContext.request = new RestRequest(); RestContext.response = new RestResponse();`, fill in `requestURI`, `httpMethod` and `requestBody`, then call the static method directly.

---

### Q20. [Intermediate] Invocable method for Flow (bulk-safe)

**Requirement:** A Flow passes an Account Id and needs back its count of open Cases plus a "risk" label.

```apex
public with sharing class AccountRiskInvocable {

    public class Request {
        @InvocableVariable(label='Account Id' required=true)
        public Id accountId;
    }
    public class Result {
        @InvocableVariable(label='Open Case Count')
        public Integer openCases;
        @InvocableVariable(label='Risk Level')
        public String riskLevel;
    }

    @InvocableMethod(label='Get Account Risk' description='Returns open case count and risk level' category='Account')
    public static List<Result> getRisk(List<Request> requests) {
        // Flow bulkifies: when many interviews run together, ALL their requests arrive in this one list
        Set<Id> accIds = new Set<Id>();
        for (Request r : requests) accIds.add(r.accountId);

        Map<Id, Integer> counts = new Map<Id, Integer>();
        for (AggregateResult ar : [SELECT AccountId accId, COUNT(Id) cnt FROM Case
                                   WHERE AccountId IN :accIds AND IsClosed = false
                                   WITH USER_MODE GROUP BY AccountId]) {
            counts.put((Id) ar.get('accId'), (Integer) ar.get('cnt'));
        }

        // Output list MUST be the same size and order as the input list
        List<Result> results = new List<Result>();
        for (Request r : requests) {
            Result res = new Result();
            res.openCases = counts.containsKey(r.accountId) ? counts.get(r.accountId) : 0;
            res.riskLevel = res.openCases > 10 ? 'High' : (res.openCases > 3 ? 'Medium' : 'Low');
            results.add(res);
        }
        return results;
    }
}
```

**Key points:** Only **one** `@InvocableMethod` per class. It must be `static` and `public` or `global`, and take at most one parameter, which must be a List. Return a List whose size and order match the input. Use wrapper classes with `@InvocableVariable` for multiple inputs/outputs. Throwing an exception sends the Flow to its fault path.

**Follow-up:** `callout=true` on `@InvocableMethod` declares that the method makes callouts, so Flow can handle the transaction boundary.

---

## Section D – SOQL, LWC Controllers & Utilities

### Q21. [Intermediate] @AuraEnabled controller for an LWC datatable with USER_MODE and pagination

```apex
public with sharing class ContactListController {

    public class PageResult {
        @AuraEnabled public List<Contact> records;
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
    }

    @AuraEnabled(cacheable=true)
    public static PageResult getContacts(String searchKey, Integer pageSize, Integer pageNumber) {
        try {
            Integer size = (pageSize == null || pageSize <= 0) ? 25 : Math.min(pageSize, 200);
            Integer pageNo = (pageNumber == null || pageNumber < 1) ? 1 : pageNumber;
            Integer offsetRows = (pageNo - 1) * size;
            if (offsetRows > 2000) {
                throw new AuraHandledException('Please refine your search (max 2000 rows can be skipped).');
            }
            String key = '%' + (searchKey == null ? '' : searchKey.trim()) + '%';

            PageResult result = new PageResult();
            result.pageSize = size;
            result.pageNumber = pageNo;
            result.totalCount = [SELECT COUNT() FROM Contact WHERE Name LIKE :key WITH USER_MODE];
            result.records = [
                SELECT Id, Name, Email, Phone, Account.Name
                FROM Contact
                WHERE Name LIKE :key
                WITH USER_MODE
                ORDER BY Name ASC, Id ASC
                LIMIT :size OFFSET :offsetRows
            ];
            return result;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            // QueryException for FLS/CRUD violations in USER_MODE ends up here
            throw new AuraHandledException('Unable to load contacts: ' + e.getMessage());
        }
    }
}
```

```javascript
// contactList.js (excerpt)
import { LightningElement, wire } from 'lwc';
import getContacts from '@salesforce/apex/ContactListController.getContacts';

export default class ContactList extends LightningElement {
    searchKey = '';
    pageNumber = 1;
    pageSize = 25;

    @wire(getContacts, { searchKey: '$searchKey', pageSize: '$pageSize', pageNumber: '$pageNumber' })
    wiredContacts;
}
```

**Key points:**
- `WITH USER_MODE` enforces object CRUD, FLS **and** sharing for the query (including fields in WHERE/ORDER BY). It throws a `QueryException` if the user lacks access. `with sharing` on the class enforces record sharing too.
- `cacheable=true` is required for `@wire`. Such methods **can't do DML**. Call `refreshApex()` after changes.
- **OFFSET is capped at 2,000.** For deep pagination use **keyset pagination** (`WHERE Name > :lastName OR (Name = :lastName AND Id > :lastId) ORDER BY Name, Id LIMIT :size`).
- Throw `AuraHandledException` so the LWC gets a clean, readable message in `error.body.message`.
- Order by a unique tiebreaker (`Id`) so pages are deterministic.

**Tie to your experience:** "I enforced FLS/CRUD across 20+ controllers. Older ones used `WITH SECURITY_ENFORCED` / `Security.stripInaccessible`, and new code uses `WITH USER_MODE` / `AccessLevel.USER_MODE`." Be ready to compare them (see Rapid-Fire Security section).

---

### Q22. [Advanced] Dynamic SOQL search with safe binds (avoid SOQL injection)

**Requirement:** Search any allowed object by a user-chosen field and value.

```apex
public with sharing class DynamicSearchService {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Account' => new Set<String>{ 'Name', 'Industry', 'BillingCity' },
        'Contact' => new Set<String>{ 'LastName', 'Email', 'MailingCity' }
    };

    public static List<SObject> search(String objectName, String fieldName, String value, Integer maxRows) {
        // 1) Whitelist identifiers: object and field names can't be bind variables
        if (!ALLOWED.containsKey(objectName) || !ALLOWED.get(objectName).contains(fieldName)) {
            throw new IllegalArgumentException('Search not allowed on ' + objectName + '.' + fieldName);
        }
        // 2) Values go in as binds -> no injection possible
        Map<String, Object> binds = new Map<String, Object>{
            'searchValue' => '%' + value + '%',
            'maxRows'     => Math.min(maxRows == null ? 50 : maxRows, 200)
        };
        String soql = 'SELECT Id, ' + fieldName + ' FROM ' + objectName
                    + ' WHERE ' + fieldName + ' LIKE :searchValue'
                    + ' ORDER BY ' + fieldName + ' LIMIT :maxRows';

        // queryWithBinds: bind variables resolved from the map; USER_MODE enforces CRUD/FLS/sharing
        return Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
    }
}
```

**Explanation:** SOQL injection happens when user input is *concatenated* into the query (`'... WHERE Name = \'' + input + '\''`). Fixes, from best to worst:
1. **Bind variables** — `Database.queryWithBinds` (API 57.0+) or `:variable` with `Database.query` (bind vars must be in scope).
2. **Whitelist** identifiers (fields/objects/sort direction) — validate against a fixed set or the `Schema` describe.
3. `String.escapeSingleQuotes(input)` — the legacy fallback for values.

**Edge cases:** LIKE wildcards in user input (`%`, `_`) — escape them if literal matching is needed; null/empty search values; non-text fields (LIKE works on text only).

---

### Q23. [Beginner] Build a Map of Account Id → List of Contacts

```apex
// Approach 1: parent-child subquery (simplest)
Map<Id, List<Contact>> contactsByAccount = new Map<Id, List<Contact>>();
for (Account a : [SELECT Id, (SELECT Id, Name, Email FROM Contacts) FROM Account WHERE Id IN :accountIds]) {
    contactsByAccount.put(a.Id, a.Contacts);           // empty list (not null) if no contacts
}

// Approach 2: query the children and group them
Map<Id, List<Contact>> byAccount = new Map<Id, List<Contact>>();
for (Contact c : [SELECT Id, Name, AccountId FROM Contact WHERE AccountId IN :accountIds]) {
    if (!byAccount.containsKey(c.AccountId)) {
        byAccount.put(c.AccountId, new List<Contact>());
    }
    byAccount.get(c.AccountId).add(c);
}
```

**Discussion:** Approach 1 includes Accounts with zero Contacts. Approach 2 doesn't (handle a missing key with `containsKey`). For big child sets, iterate the subquery with a nested `for` loop over `a.Contacts` instead of storing it, to avoid the "Aggregate query has too many rows for direct assignment" `QueryException` (thrown when a subquery returns more than ~200 child rows and you access it directly instead of in a for loop).

**Follow-up:** `Map<Id, Account> m = new Map<Id, Account>([SELECT ...]);` builds an Id → record map in one line.

---

### Q24. [Intermediate] Find the second-highest Opportunity amount per Account

```apex
public static Map<Id, Decimal> secondHighestAmountByAccount(Set<Id> accountIds) {
    Map<Id, Decimal> highest = new Map<Id, Decimal>();
    Map<Id, Decimal> second = new Map<Id, Decimal>();

    for (Opportunity o : [SELECT AccountId, Amount FROM Opportunity
                          WHERE AccountId IN :accountIds AND Amount != null
                          ORDER BY AccountId, Amount DESC]) {
        if (!highest.containsKey(o.AccountId)) {
            highest.put(o.AccountId, o.Amount);
        } else if (!second.containsKey(o.AccountId) && o.Amount < highest.get(o.AccountId)) {
            second.put(o.AccountId, o.Amount);                 // first DISTINCT lower value
        }
    }
    return second;                                             // accounts with <2 distinct amounts are absent
}
```

**Explanation:** Ordering by `AccountId, Amount DESC` puts each Account's amounts in descending order. The first value is the highest. The first *strictly lower* value is the second-highest **distinct** amount. Clarify with the interviewer whether duplicates count (`[100, 100, 50]` → 100 or 50?). If duplicates count, take the second row instead.

**Alternative (single account, SOQL only):**
```apex
List<Opportunity> top2 = [SELECT Amount FROM Opportunity WHERE AccountId = :accId
                          ORDER BY Amount DESC NULLS LAST LIMIT 1 OFFSET 1];
```

**Follow-up:** *Without sorting in SOQL?* Track `max1`/`max2` in one pass — O(n).

---

### Q25. [Intermediate] Roll-ups with aggregate SOQL (GROUP BY, HAVING)

**Requirement:** Find Accounts with more than 5 open Opportunities, and the count of Opportunities per stage for each.

```apex
// Accounts with > 5 open opps
Set<Id> busyAccounts = new Set<Id>();
for (AggregateResult ar : [SELECT AccountId accId, COUNT(Id) cnt
                           FROM Opportunity
                           WHERE IsClosed = false AND AccountId != null
                           GROUP BY AccountId
                           HAVING COUNT(Id) > 5]) {
    busyAccounts.add((Id) ar.get('accId'));
}

// Count per stage per account -> Map<AccountId, Map<Stage, Count>>
Map<Id, Map<String, Integer>> stageCounts = new Map<Id, Map<String, Integer>>();
for (AggregateResult ar : [SELECT AccountId accId, StageName stage, COUNT(Id) cnt, SUM(Amount) total
                           FROM Opportunity
                           WHERE AccountId IN :busyAccounts
                           GROUP BY AccountId, StageName]) {
    Id accId = (Id) ar.get('accId');
    if (!stageCounts.containsKey(accId)) stageCounts.put(accId, new Map<String, Integer>());
    stageCounts.get(accId).put((String) ar.get('stage'), (Integer) ar.get('cnt'));
}
```

**Key points:** Without an alias, aggregate columns are named `expr0`, `expr1`… `COUNT(Id)` returns Integer, `SUM`/`AVG` on currency/number returns Decimal. `HAVING` filters on aggregates; `WHERE` filters rows *before* grouping. Every row that's aggregated counts toward the **50,000 query-row** limit, not just the grouped rows returned. Other aggregate functions: `MIN`, `MAX`, `COUNT_DISTINCT`, plus `GROUP BY ROLLUP/CUBE`.

---

### Q26. [Advanced] Parse a CSV file (with quoted fields) and insert records

```apex
public with sharing class CsvImportService {

    // Parses one CSV line, handling quoted fields with commas and escaped quotes ("")
    @TestVisible
    private static List<String> parseLine(String line) {
        List<String> fields = new List<String>();
        String current = '';
        Boolean inQuotes = false;
        Integer i = 0;
        while (i < line.length()) {
            String ch = line.substring(i, i + 1);
            if (inQuotes) {
                if (ch == '"') {
                    if (i + 1 < line.length() && line.substring(i + 1, i + 2) == '"') {
                        current += '"';              // escaped quote
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    current += ch;
                }
            } else if (ch == '"') {
                inQuotes = true;
            } else if (ch == ',') {
                fields.add(current.trim());
                current = '';
            } else {
                current += ch;
            }
            i++;
        }
        fields.add(current.trim());
        return fields;
    }

    public static List<Database.SaveResult> importContacts(Id contentVersionId) {
        ContentVersion cv = [SELECT VersionData FROM ContentVersion WHERE Id = :contentVersionId WITH USER_MODE];
        String csv = cv.VersionData.toString().replace('\r\n', '\n').replace('\r', '\n');
        List<String> lines = csv.split('\n');

        // header -> column index map (column order doesn't matter)
        List<String> header = parseLine(lines[0]);
        Map<String, Integer> col = new Map<String, Integer>();
        for (Integer i = 0; i < header.size(); i++) col.put(header[i].toLowerCase(), i);

        List<Contact> contacts = new List<Contact>();
        for (Integer i = 1; i < lines.size(); i++) {
            if (String.isBlank(lines[i])) continue;
            List<String> f = parseLine(lines[i]);
            contacts.add(new Contact(
                FirstName = f.get(col.get('firstname')),
                LastName  = f.get(col.get('lastname')),
                Email     = f.get(col.get('email'))
            ));
        }
        return Database.insert(contacts, false, AccessLevel.USER_MODE);
    }
}
```

**Limitations to mention:** Quoted fields that contain **newlines** break the simple line split (you'd need a character-level parser across the whole file). Large files hit heap (6 MB sync) and CPU limits (string concatenation in loops is CPU-heavy) — for big files use a Batch with a custom `Iterable`, or Data Loader / Bulk API. Also handle a UTF-8 BOM at the start of the header, and missing columns (`col.get()` returning null → NPE).

---

### Q27. [Intermediate] Custom exception and a reusable logging utility

```apex
// Custom exception: class name MUST end with 'Exception'
public class IntegrationException extends Exception {
    public Integer statusCode;
    public IntegrationException(String message, Integer statusCode) {
        this.setMessage(message);            // built-in constructors (), (String), (Exception), (String, Exception) still exist
        this.statusCode = statusCode;
    }
}
```

```apex
public without sharing class Logger {
    // Log__e is a platform event with "Publish Immediately" behaviour -> survives transaction rollback
    public static void error(String message, Exception ex) {
        Log__e evt = new Log__e(
            Level__c       = 'ERROR',
            Message__c     = message.left(255),
            Stack_Trace__c = ex == null ? null : ex.getStackTraceString().left(32000),
            Exception_Type__c = ex == null ? null : ex.getTypeName(),
            User_Id__c     = UserInfo.getUserId()
        );
        EventBus.publish(evt);
    }
}
```

```apex
trigger LogEventSubscriber on Log__e (after insert) {
    List<Application_Log__c> logs = new List<Application_Log__c>();
    for (Log__e e : Trigger.new) {
        logs.add(new Application_Log__c(Level__c = e.Level__c, Message__c = e.Message__c,
                                         Stack_Trace__c = e.Stack_Trace__c, User__c = e.User_Id__c));
    }
    insert logs;
}
```

```apex
// Usage
try {
    ZohoLeadService.fetchLeads(1);
} catch (ZohoLeadService.ZohoApiException e) {
    Logger.error('Zoho lead pull failed', e);
    throw new IntegrationException('Lead sync failed', 502);
}
```

**Why a platform event?** If you insert a `Log__c` and then the transaction fails (or you rethrow), the log insert is **rolled back too**. A *Publish Immediately* platform event is sent right away, whatever happens to the transaction afterwards.

**Follow-up:** Mention Nebula Logger (popular open-source logging framework) and that useful log fields include a transaction Id (`Request.getCurrent().getRequestId()`), a quiddity (`Request.getCurrent().getQuiddity()`) and the class/method.

---

## Section E – Apex Logic / Programming Questions

These come up in coding rounds (sometimes on a shared screen with no org). Write clean, null-safe code and say the time complexity out loud.

### Q28. [Beginner] Reverse a string (without using `String.reverse()`)

```apex
public static String reverseString(String s) {
    if (s == null) return null;
    List<Integer> chars = s.getChars();                 // character codes
    List<Integer> reversed = new List<Integer>();
    for (Integer i = chars.size() - 1; i >= 0; i--) {
        reversed.add(chars[i]);
    }
    return String.fromCharArray(reversed);
}
// reverseString('Apex') -> 'xepA'   |   built-in: 'Apex'.reverse() -> 'xepA'
```

**Follow-up – reverse the word order:**
```apex
public static String reverseWords(String sentence) {
    List<String> words = sentence.trim().split('\\s+');
    List<String> out = new List<String>();
    for (Integer i = words.size() - 1; i >= 0; i--) out.add(words[i]);
    return String.join(out, ' ');
}
// reverseWords('I love Apex') -> 'Apex love I'
```

**Edge cases:** null, empty string, a single character, surrogate pairs (emoji). Reversing raw char codes can split them, so mention it if asked about Unicode. O(n) time.

---

### Q29. [Beginner] Find duplicates in a list

```apex
public static Set<String> findDuplicates(List<String> items) {
    Set<String> seen = new Set<String>();
    Set<String> dups = new Set<String>();
    for (String item : items) {
        if (!seen.add(item)) {          // Set.add returns false if the element was already present
            dups.add(item);
        }
    }
    return dups;
}
// findDuplicates(new List<String>{'a','b','a','c','b','a'}) -> {a, b}
```

**Follow-ups:** Case-insensitive duplicates → add `item.toLowerCase()` (Set<String> is case-sensitive). Count occurrences → use `Map<String, Integer>`. Duplicate sObjects by a field (e.g. Email) → key the Set by that field. O(n).

---

### Q30. [Beginner] Check whether two strings are anagrams

```apex
public static Boolean isAnagram(String a, String b) {
    if (a == null || b == null) return false;
    List<Integer> x = a.toLowerCase().replaceAll('[^a-z0-9]', '').getChars();
    List<Integer> y = b.toLowerCase().replaceAll('[^a-z0-9]', '').getChars();
    if (x.size() != y.size()) return false;
    x.sort();
    y.sort();
    return x == y;                      // List == compares element by element
}
// isAnagram('Listen', 'Silent') -> true ; isAnagram('Dormitory', 'Dirty room') -> true
```

**Alternative O(n):** count characters in a `Map<Integer, Integer>` (+1 for the first string, −1 for the second) and check that all counts are 0.

**Follow-up – group anagrams:** key a `Map<String, List<String>>` by the sorted characters (`String.fromCharArray(sortedChars)`).

---

### Q31. [Beginner] Fibonacci series

```apex
public static List<Long> fibonacci(Integer n) {
    List<Long> series = new List<Long>();
    if (n == null || n <= 0) return series;
    Long a = 0, b = 1;
    for (Integer i = 0; i < n; i++) {
        series.add(a);
        Long temp = a + b;
        a = b;
        b = temp;
    }
    return series;
}
// fibonacci(8) -> (0, 1, 1, 2, 3, 5, 8, 13)
```

**Discussion:** Iterative = O(n) time. Naive recursion is O(2ⁿ) and, in Apex, deep recursion fails with `System.LimitException: Maximum stack depth reached: 1001`. `Long` overflows after F(92) (wraps silently, no exception), so use `Decimal` for bigger values.

---

### Q32. [Beginner] Check whether a string is a palindrome (ignoring case and punctuation)

```apex
public static Boolean isPalindrome(String s) {
    if (s == null) return false;
    String clean = s.toLowerCase().replaceAll('[^a-z0-9]', '');
    Integer left = 0, right = clean.length() - 1;
    while (left < right) {
        if (clean.charAt(left) != clean.charAt(right)) return false;   // charAt returns Integer code
        left++;
        right--;
    }
    return true;
}
// isPalindrome('A man, a plan, a canal: Panama') -> true
// Shortcut: clean == clean.reverse()
```

Two-pointer approach, O(n) time and O(1) extra space (apart from the cleaned copy). Numbers: convert to a String, or reverse arithmetically with `Math.mod(n, 10)`.

---

### Q33. [Beginner] Count word frequency in a sentence and return the most frequent word

```apex
public static Map<String, Integer> wordFrequency(String text) {
    Map<String, Integer> freq = new Map<String, Integer>();
    if (String.isBlank(text)) return freq;
    for (String w : text.toLowerCase().replaceAll('[^a-z0-9\\s]', '').split('\\s+')) {
        if (String.isBlank(w)) continue;
        freq.put(w, freq.containsKey(w) ? freq.get(w) + 1 : 1);
    }
    return freq;
}

public static String mostFrequent(Map<String, Integer> freq) {
    String best;
    Integer bestCount = 0;
    for (String w : freq.keySet()) {
        if (freq.get(w) > bestCount) { best = w; bestCount = freq.get(w); }
    }
    return best;
}
```

**Salesforce twist:** the same pattern counts Cases per Origin or Opportunities per Stage in memory. If the data comes from SOQL, prefer `GROUP BY` so the database does the counting.

---

### Q34. [Intermediate] Remove duplicates while preserving order, and Two-Sum

```apex
// Preserve original order: Set for lookup, List for order
public static List<Integer> dedupe(List<Integer> nums) {
    Set<Integer> seen = new Set<Integer>();
    List<Integer> result = new List<Integer>();
    for (Integer n : nums) {
        if (seen.add(n)) result.add(n);
    }
    return result;
}
// dedupe((3,1,3,2,1)) -> (3,1,2)

// Two-Sum: return indexes of two numbers that add up to target, O(n)
public static List<Integer> twoSum(List<Integer> nums, Integer target) {
    Map<Integer, Integer> indexByValue = new Map<Integer, Integer>();
    for (Integer i = 0; i < nums.size(); i++) {
        Integer needed = target - nums[i];
        if (indexByValue.containsKey(needed)) {
            return new List<Integer>{ indexByValue.get(needed), i };
        }
        indexByValue.put(nums[i], i);
    }
    return new List<Integer>();
}
// twoSum((2,7,11,15), 9) -> (0,1)
```

**Why not `new List<Integer>(new Set<Integer>(nums))`?** It removes duplicates, but don't promise the original order — don't depend on Set iteration order in an interview answer.

---

## Section F – Testing, Refactoring & Design

### Q35. [Intermediate] Write a bulk test class for the Contact-count trigger (Q1)

```apex
@IsTest
private class ContactTriggerHandlerTest {

    @TestSetup
    static void setup() {
        List<Account> accounts = new List<Account>{
            new Account(Name = 'Acc A'), new Account(Name = 'Acc B')
        };
        insert accounts;
    }

    private static List<Contact> buildContacts(Id accountId, Integer count) {
        List<Contact> cons = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            cons.add(new Contact(LastName = 'Test ' + i, AccountId = accountId));
        }
        return cons;
    }

    @IsTest
    static void insert_bulk_setsCount() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Acc A'];
        Test.startTest();
        insert buildContacts(a.Id, 251);                 // > 200 -> trigger runs in 2 chunks
        Test.stopTest();
        Assert.areEqual(251, [SELECT Contact_Count__c FROM Account WHERE Id = :a.Id].Contact_Count__c);
    }

    @IsTest
    static void reparent_updatesBothAccounts() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Acc A'];
        Account b = [SELECT Id FROM Account WHERE Name = 'Acc B'];
        List<Contact> cons = buildContacts(a.Id, 5);
        insert cons;

        Test.startTest();
        cons[0].AccountId = b.Id;
        update cons[0];
        Test.stopTest();

        Assert.areEqual(4, [SELECT Contact_Count__c FROM Account WHERE Id = :a.Id].Contact_Count__c);
        Assert.areEqual(1, [SELECT Contact_Count__c FROM Account WHERE Id = :b.Id].Contact_Count__c);
    }

    @IsTest
    static void deleteAndUndelete_adjustCount() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Acc A'];
        List<Contact> cons = buildContacts(a.Id, 3);
        insert cons;

        Test.startTest();
        delete cons[0];
        Assert.areEqual(2, [SELECT Contact_Count__c FROM Account WHERE Id = :a.Id].Contact_Count__c);
        undelete cons[0];
        Test.stopTest();

        Assert.areEqual(3, [SELECT Contact_Count__c FROM Account WHERE Id = :a.Id].Contact_Count__c);
    }

    @IsTest
    static void contactWithoutAccount_noError() {
        Test.startTest();
        insert new Contact(LastName = 'Orphan');
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE AccountId = null]);
    }
}
```

**What interviewers look for:** `@TestSetup`, **bulk** (more than 200 records), positive + negative + edge cases, **assertions with clear expected values** (not just coverage), `Test.startTest()/stopTest()` around the action, no `SeeAllData=true`. For different profiles, use `System.runAs()`.

**Tie to your experience:** "I kept around 90% coverage, but more importantly every test asserts behaviour — bulk 200+ cases, negative paths, and `runAs` for FLS-restricted users on my controllers."

---

### Q36. [Intermediate] Refactor this code (classic "find the problems" question)

```apex
// BAD
trigger OppTrigger on Opportunity (after update) {
    for (Opportunity o : Trigger.new) {
        Account a = [SELECT Id, Rating FROM Account WHERE Id = :o.AccountId];   // SOQL in loop
        if (o.Amount > 100000) {                                               // NPE if Amount null
            a.Rating = 'Hot';
            update a;                                                          // DML in loop
        }
    }
}
```

**Problems:** SOQL and DML inside the loop (fails after 100 queries / 150 DML statements — a 200-record update fails); no null checks; runs on every update even if Amount didn't change; logic in the trigger instead of a handler; the same Account may be updated twice in one list (duplicate Id in a DML list → `System.ListException: Duplicate id in list`).

```apex
// GOOD
trigger OppTrigger on Opportunity (after update) {
    OppTriggerHandler.markHotAccounts(Trigger.new, (Map<Id, Opportunity>) Trigger.oldMap);
}

public with sharing class OppTriggerHandler {
    public static void markHotAccounts(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        Map<Id, Account> toUpdate = new Map<Id, Account>();          // Map dedupes Account Ids
        for (Opportunity o : newList) {
            Opportunity old = oldMap.get(o.Id);
            if (o.AccountId != null && o.Amount != null && o.Amount > 100000
                    && o.Amount != old.Amount) {
                toUpdate.put(o.AccountId, new Account(Id = o.AccountId, Rating = 'Hot'));
            }
        }
        if (!toUpdate.isEmpty()) update toUpdate.values();
    }
}
```

No query is needed at all — you can update a record by Id without querying it first.

---

### Q37. [Intermediate] Sort a list of custom objects (wrapper) by a field

```apex
public class OpportunityWrapper implements Comparable {
    public Opportunity opp;
    public OpportunityWrapper(Opportunity opp) { this.opp = opp; }

    // Sort by Amount DESC, nulls last
    public Integer compareTo(Object other) {
        Decimal mine = opp.Amount;
        Decimal theirs = ((OpportunityWrapper) other).opp.Amount;
        if (mine == theirs) return 0;
        if (mine == null) return 1;
        if (theirs == null) return -1;
        return mine > theirs ? -1 : 1;
    }
}

List<OpportunityWrapper> wrappers = new List<OpportunityWrapper>();
for (Opportunity o : opps) wrappers.add(new OpportunityWrapper(o));
wrappers.sort();
```

**Follow-up:** Newer API versions (Winter '24 / API 59.0+) add the `System.Comparator<T>` interface and `List.sort(comparator)`, so you can sort sObjects by different criteria without wrapper classes. Mention it as the modern option if you know it. A plain `List<SObject>.sort()` uses a default sort (by sObject type and Name-ish fields) that's rarely what you want.

---

### Q38. [Intermediate] Handle partial success vs all-or-nothing across multiple objects

```apex
// 1) Partial success: keep good records, report bad ones
List<Database.SaveResult> results = Database.insert(contacts, false);
List<String> errors = new List<String>();
for (Integer i = 0; i < results.size(); i++) {          // results are in the same order as input
    if (!results[i].isSuccess()) {
        for (Database.Error e : results[i].getErrors()) {
            errors.add('Row ' + i + ': ' + e.getStatusCode() + ' - ' + e.getMessage()
                       + ' Fields: ' + e.getFields());
        }
    }
}

// 2) All-or-nothing across objects: Savepoint + rollback
Savepoint sp = Database.setSavepoint();
try {
    insert application;                                  // e.g. Education Cloud application record
    for (Application_Document__c d : docs) d.Application__c = application.Id;
    insert docs;
} catch (DmlException e) {
    Database.rollback(sp);
    // Note: Ids assigned to 'application' in memory are NOT cleared by rollback -> don't reuse that instance for insert
    throw new AuraHandledException('Could not submit application: ' + e.getDmlMessage(0));
}
```

**Key points:** `Database.setSavepoint()` and `rollback()` each count as a DML statement. A rollback doesn't reset governor limits. After a rollback, the sObject still has its Id, so a retry `insert` fails with "cannot specify Id in an insert call" — clone it first (`record.clone(false)`). `DmlException` exposes `getNumDml()`, `getDmlIndex(i)` and `getDmlMessage(i)`.

---

## Section G – Tricky Output Questions

For each snippet: *What does it print / does it compile / what error occurs?* Answers are right below. Cover the answer and try first.

### Q39. [Beginner] Arithmetic on a null Integer

```apex
Integer count;
count = count + 1;
System.debug(count);
```

**Answer:** Runtime `System.NullPointerException: Attempt to de-reference a null object`. Uninitialized variables (including Integer, Decimal and Boolean) are **null** in Apex, not 0/false. The same thing happens with `count++` and with sObject number fields that were never set (`new Account().NumberOfEmployees + 1`).
**Fix:** `Integer count = 0;` or `count = (count == null ? 0 : count) + 1;` (or `(count ?? 0) + 1` with the null-coalescing operator, Spring '24+).

---

### Q40. [Beginner] String comparison with `==` vs `equals()`

```apex
String a = 'Salesforce';
String b = 'SALESFORCE';
System.debug(a == b);
System.debug(a.equals(b));
System.debug(a.equalsIgnoreCase(b));
Set<String> s = new Set<String>{ 'Salesforce' };
System.debug(s.contains('SALESFORCE'));
```

**Answer:**
```
true
false
true
false
```
In Apex, `==` on Strings is **case-insensitive**. `equals()` is case-sensitive. Set and Map lookups on String keys are **case-sensitive**. A common bug: thinking `==` and `Set.contains()` agree.

---

### Q41. [Intermediate] Map keys: String case-sensitivity and 15 vs 18 character Ids

```apex
Map<String, Integer> m = new Map<String, Integer>{ 'Key' => 1 };
System.debug(m.get('key'));
System.debug(m.containsKey('Key'));

Account acc = new Account(Name = 'Test');
insert acc;
String id18 = acc.Id;                        // Id -> String gives 18 chars
String id15 = id18.left(15);

Map<Id, String> byId = new Map<Id, String>{ acc.Id => 'found' };
Map<String, String> byString = new Map<String, String>{ id18 => 'found' };

Id converted = id15;                         // String -> Id conversion
System.debug(byId.get(converted));
System.debug(byString.get(id15));
System.debug(converted == acc.Id);
```

**Answer:**
```
null
true
found
null
true
```
String keys are case-sensitive (`'key' != 'Key'`). Assigning a 15-character string to an `Id` variable turns it into the **18-character** form, so the `Id`-keyed map finds the record and the `Id` comparison is true. A `Map<String, …>` compares raw strings, so the 15-char key isn't found. **Lesson:** key maps by `Id`, not `String`, when working with record Ids.

---

### Q42. [Beginner] Set size and ordering

```apex
Set<String> s = new Set<String>{ 'b', 'a', 'b', 'A' };
System.debug(s.size());
List<Integer> nums = new List<Integer>{ 3, 1, 3 };
Set<Integer> numSet = new Set<Integer>(nums);
System.debug(numSet.size());
```

**Answer:** `3` and then `2`. Duplicates are dropped, and `'a'` and `'A'` are different elements (case-sensitive).
**Ordering follow-up:** "What order will the Set iterate in?" — the correct interview answer is **"Sets are unordered collections — don't rely on iteration order. Use a List (and sort it) if order matters."**

---

### Q43. [Beginner] List index out of bounds

```apex
List<Integer> nums = new List<Integer>();
System.debug(nums.size());
System.debug(nums[0]);
```

**Answer:** Prints `0`, then throws `System.ListException: List index out of bounds: 0`. The same thing happens with `[SELECT ... ][0]` when the query returns no rows. Guard with `if (!list.isEmpty())`.

---

### Q44. [Advanced] Static variables across trigger chunks of 200

```apex
public class AccountTriggerState {
    public static Integer invocations = 0;
    public static Boolean hasRun = false;
}

trigger AccountCounter on Account (before insert) {
    AccountTriggerState.invocations++;
    if (!AccountTriggerState.hasRun) {
        AccountTriggerState.hasRun = true;
        for (Account a : Trigger.new) a.Description = 'Processed';
    }
}

// Anonymous Apex:
List<Account> accs = new List<Account>();
for (Integer i = 0; i < 450; i++) accs.add(new Account(Name = 'A' + i));
insert accs;
System.debug(AccountTriggerState.invocations);
System.debug([SELECT COUNT() FROM Account WHERE Description = 'Processed' AND Id IN :accs]);
```

**Answer:**
```
3
200
```
A DML on 450 records fires the trigger in **chunks of 200** (200 + 200 + 50) inside the **same transaction**, so static variables keep their values across chunks. The `static Boolean` guard lets only the first chunk through, so **only 200 records** are processed. This is the classic recursion-guard bug — use a `Set<Id>` (or a check per record) instead.

---

### Q45. [Intermediate] SOQL in a loop

```apex
for (Integer i = 0; i < 150; i++) {
    List<Account> a = [SELECT Id FROM Account LIMIT 1];
}
System.debug('Done');
```

**Answer:** In a synchronous transaction it throws `System.LimitException: Too many SOQL queries: 101` on the 101st iteration, and `'Done'` never prints. (Async contexts allow 200 queries, so the same loop would *succeed* in a Batch execute or a Queueable — but it's still bad practice.)

---

### Q46. [Intermediate] Integer overflow

```apex
Integer big = 2147483647;
big = big + 1;
System.debug(big);

Long l1 = 2147483647 + 1;
Long l2 = 2147483647L + 1;
System.debug(l1);
System.debug(l2);
```

**Answer:**
```
-2147483648
-2147483648
2147483648
```
Apex Integer is 32-bit and **overflows silently** (no exception). For `l1`, the arithmetic is done in **Integer** (both operands are Integers) *before* it's widened to Long, so it overflows anyway. Making one operand a Long (`L` suffix) does the arithmetic in 64-bit.

---

### Q47. [Intermediate] Integer division, Decimal and Double

```apex
Integer i = 7 / 2;
Decimal d1 = 7 / 2;
Decimal d2 = 7.0 / 2;
Double  x = 7 / 2;
Decimal d3 = 1.10;
System.debug(i);
System.debug(d1);
System.debug(d2);
System.debug(x);
System.debug(d3);
```

**Answer:**
```
3
3
3.5
3.0
1.10
```
`7 / 2` is **Integer division** (truncates) no matter what type you assign the result to. Use a Decimal operand (`7.0`) to get a fractional result. Decimals **keep their scale** (`1.10` prints `1.10`). Use `setScale(2)` to control the number of decimal places (for example when showing currency).

---

### Q48. [Intermediate] Does this compile? Long literals

```apex
Long a = 3000000000;
Long b = 3000000000L;
```

**Answer:** Line 1 **does not compile** ("Illegal integer"). A numeric literal without a suffix is an Integer literal and must fit in 32 bits. Line 2 compiles because the `L` suffix makes it a Long literal.

---

### Q49. [Intermediate] Modifying a list while iterating over it

```apex
List<String> names = new List<String>{ 'A', 'B', 'C' };
for (String n : names) {
    if (n == 'B') names.add('D');
}
System.debug(names);
```

**Answer:** Runtime `System.FinalException: Cannot modify a collection while it is being iterated.` Adding to or removing from a collection inside a **for-each** loop isn't allowed (the same applies to Sets and Map keySets). **Fix:** collect changes in a separate list and `addAll` after the loop, or use an index-based loop (`for (Integer i = 0; i < names.size(); i++)`) — but watch out for infinite loops if you keep adding.

---

### Q50. [Intermediate] Date arithmetic

```apex
Date d1 = Date.newInstance(2024, 1, 31).addMonths(1);
Date d2 = Date.newInstance(2025, 3, 31).addMonths(-1);
Integer days = Date.newInstance(2024, 1, 1).daysBetween(Date.newInstance(2024, 12, 31));
Date d3 = Date.newInstance(2024, 3, 1).addDays(-1);
System.debug(String.valueOf(d1));
System.debug(String.valueOf(d2));
System.debug(days);
System.debug(String.valueOf(d3));
```

**Answer:**
```
2024-02-29
2025-02-28
365
2024-02-29
```
`addMonths` clamps to the **last valid day** of the target month (2024 is a leap year, 2025 is not). `daysBetween` returns the number of days from the first date to the second (Jan 1 → Dec 31 = 365, even in a 366-day year). Bonus: `Date.today()` uses the **running user's time zone**, while `Datetime` values are stored in **UTC** — a common source of "off by one day" bugs in batch jobs that run as another user.

---

### Q51. [Advanced] Pass-by-value of references

```apex
public class RefDemo {
    public static void modify(Account acc, List<Integer> nums, Integer counter) {
        acc.Name = 'Changed';
        acc = new Account(Name = 'Brand New');
        nums.add(4);
        nums = new List<Integer>{ 99 };
        counter = counter + 10;
    }
}

Account a = new Account(Name = 'Original');
List<Integer> n = new List<Integer>{ 1, 2, 3 };
Integer c = 5;
RefDemo.modify(a, n, c);
System.debug(a.Name);
System.debug(n);
System.debug(c);
```

**Answer:**
```
Changed
(1, 2, 3, 4)
5
```
Apex passes **everything by value**. For objects that value is a *copy of the reference*: changes made **through** the reference (`acc.Name`, `nums.add`) are visible to the caller, but **reassigning** the parameter (`acc = new Account()`) only changes the local copy. Primitives like Integer can't be changed from the caller's point of view.

---

### Q52. [Intermediate] Can you catch a LimitException?

```apex
try {
    for (Integer i = 0; i < 200; i++) {
        Account a = [SELECT Id FROM Account LIMIT 1];
    }
} catch (Exception e) {
    System.debug('Caught: ' + e.getMessage());
}
System.debug('After try/catch');
```

**Answer:** **Neither debug line prints.** `System.LimitException` (`Too many SOQL queries: 101`) **cannot be caught** — the transaction ends immediately and all of its DML is rolled back. To avoid hitting it, check usage before it happens: `if (Limits.getQueries() < Limits.getLimitQueries()) { ... }`. A Queueable's **Transaction Finalizer** *does* still run after a LimitException, so you can log or retry from there.

---

### Q53. [Beginner] null in String operations

```apex
String s;
System.debug('Hello ' + s);
System.debug(String.isBlank(s));
System.debug(s == '');
System.debug('   '.isEmpty());
System.debug('   '.isBlank());
System.debug(s.length());
```

**Answer:**
```
Hello null
true
false
false
true
```
…then the last line throws `System.NullPointerException` (calling a method on a null String). Concatenating null gives the literal text `"null"`. **Use the static `String.isBlank(s)`/`String.isNotBlank(s)`** — they're null-safe, unlike instance methods. (Related: `Integer.valueOf('12a')` throws `System.TypeException: Invalid integer: 12a`.)

---

### Q54. [Beginner] A null Boolean in an `if`

```apex
Boolean isActive;
if (isActive) {
    System.debug('Active');
} else {
    System.debug('Inactive');
}
```

**Answer:** Neither branch runs. It throws `System.NullPointerException` because a null Boolean can't be evaluated as a condition. A common bug with checkbox values read from JSON/wrappers, or with `Map<Id, Boolean>.get()` returning null for a missing key. Use the null-safe `if (isActive == true)`, or default the value when you read it (`Boolean isActive = flag ?? false;`).

---

### Q55. [Beginner] Assigning a SOQL result to a single sObject

```apex
Account a = [SELECT Id FROM Account WHERE Name = 'Does Not Exist'];
```

**Answer:** `System.QueryException: List has no rows for assignment to SObject`. If more than one row matches: `System.QueryException: List has more than 1 row for assignment to SObject`. **Fix:** assign to a `List<Account>` and check `isEmpty()`, or add `LIMIT 1` and still handle the zero-row case.

---

### Q56. [Advanced] String.split with a regex special character

```apex
String v = '1.2.3';
System.debug(v.split('.').size());
System.debug(v.split('\\.').size());
```

**Answer:** `0`, then `3`. `split()` takes a **regular expression**, and `.` means "any character". Every character is a separator, so all the resulting tokens are empty and trailing empty strings are removed → an empty list. Escape it: `'\\.'`. The same trap applies to `|`, `+`, `*`, `$` and `?`.

---

### Q57. [Intermediate] Collection and sObject equality

```apex
List<Integer> a = new List<Integer>{ 1, 2 };
List<Integer> b = new List<Integer>{ 1, 2 };
System.debug(a == b);
System.debug(a === b);

Account x = new Account(Name = 'Acme');
Account y = new Account(Name = 'Acme');
System.debug(x == y);
y.Industry = 'Tech';
System.debug(x == y);
```

**Answer:**
```
true
false
true
false
```
`==` on collections and sObjects compares **contents** (elements / field values). `===` checks **reference** equality (same instance). This matters when you put sObjects into a Set or use them as Map keys — changing a field after adding the record changes its hash, and later lookups can fail. Prefer keying by `Id`.

---

### Q58. [Intermediate] Modifying Trigger.new in an after trigger

```apex
trigger AccountAfter on Account (after update) {
    for (Account a : Trigger.new) {
        a.Description = 'Updated in after trigger';
    }
}
```

**Answer:** Compiles, but at runtime every update fails with `System.FinalException: Record is read-only`. In **after** triggers, `Trigger.new` records are read-only (the data is already saved). Change same-record fields in a **before** trigger. If you really must change them after save, query or build `new Account(Id = a.Id, ...)` and run a separate `update` (with a recursion guard). Related: calling `addError()` works in both before and after triggers, but `Trigger.old` is always read-only, and `Trigger.new` doesn't exist in delete triggers.

---

**Final interview tip:** For "what does this print" questions, think out loud: *type of each literal → null-ness → collection semantics → governor limits.* Even when you're unsure, a clear line of reasoning scores points.
