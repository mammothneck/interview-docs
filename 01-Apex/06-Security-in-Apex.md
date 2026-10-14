# Security in Apex: Interview Q&A

Deep-dive Q&A on record sharing, CRUD/FLS enforcement, user mode, Apex managed sharing, injection/XSS/CSRF, secrets and integrations, Lightning/guest security and security tooling, written for a 3+ year Salesforce Developer interview.

> **Accuracy note:** Security features change across releases (e.g. `WITH USER_MODE`, the External Credentials model, Lightning Web Security, Code Analyzer versions). Behaviour described here matches recent releases. When something is version-dependent it's called out, and you should confirm details in the Apex Developer Guide / Secure Coding Guide.

## Table of Contents

1. [Sharing Model in Code](#1-sharing-model-in-code) (Q1–Q11)
2. [CRUD & FLS Enforcement](#2-crud--fls-enforcement) (Q12–Q29)
3. [Apex Managed Sharing](#3-apex-managed-sharing) (Q30–Q36)
4. [Injection & Web Vulnerabilities](#4-injection--web-vulnerabilities) (Q37–Q44)
5. [Secrets, Integrations & Shield](#5-secrets-integrations--shield) (Q45–Q51)
6. [Lightning, @AuraEnabled & Guest/External Users](#6-lightning-auraenabled--guestexternal-users) (Q52–Q56)
7. [Security Review, Tooling & Scenarios](#7-security-review-tooling--scenarios) (Q57–Q63)

---

## 1. Sharing Model in Code

### Q1. [Basic] What is "system mode" vs "user mode" in Apex?

- **System mode:** code ignores the running user's **object permissions (CRUD)** and **field-level security (FLS)**, and may or may not ignore **record-level sharing** depending on the sharing keyword. Most Apex runs in system mode by default: triggers, classes, and `@AuraEnabled` methods for CRUD/FLS purposes.
- **User mode:** the user's CRUD, FLS **and** sharing are all enforced. You opt in to user mode explicitly with `WITH USER_MODE`, `AccessLevel.USER_MODE`, or `insert as user`.

Three separate layers to keep in mind:

| Layer | Controlled by |
|---|---|
| Object access (CRUD) | Profile/permission sets. Not enforced by default in Apex. |
| Field access (FLS) | Profile/permission sets. Not enforced by default in Apex. |
| Record access (sharing) | OWD, role hierarchy, sharing rules, manual/Apex sharing. Enforced only with `with sharing` (or `inherited sharing` when inheriting with sharing) or user mode. |

**Interview tip:** A classic trap is "`with sharing` makes my class secure." It only covers **records**, not CRUD/FLS.

---

### Q2. [Basic] Explain `with sharing`, `without sharing`, and `inherited sharing`.

```apex
public with sharing class StudentController { }       // enforce record sharing for current user
public without sharing class EnrollmentSystemOps { }   // ignore sharing (system context)
public inherited sharing class EnrollmentSelector { }  // take the caller's sharing mode
```

- **`with sharing`:** SOQL returns, and DML can modify, only records the running user can access. DML on an inaccessible record fails with `INSUFFICIENT_ACCESS_OR_READONLY` / `INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY`.
- **`without sharing`:** sharing is ignored. Use it deliberately and narrowly (Q9).
- **`inherited sharing`:** runs in the sharing mode of the **calling class**. If it's the **entry point** (e.g. called directly by Lightning, Visualforce, REST, or as a Queueable entry), it runs **as `with sharing`**. This is the main difference from omitting the keyword.

---

### Q3. [Intermediate] What happens if a class has no sharing keyword?

- If called **from another class**, it runs in the **caller's sharing mode** (effectively inherits).
- If it's the **entry point** of the transaction, it runs **without sharing** (system default). Example: an Apex REST class, a trigger handler called from a trigger, or a batch class with no keyword.
- **Exception:** `@AuraEnabled` controllers. Due to a release update ("Use with sharing for @AuraEnabled Apex Controllers with Implicit Sharing", enforced several years ago), Aura/LWC controllers without an explicit keyword run **with sharing**.

Static code analysis (PMD `ApexSharingViolations`) flags classes with DML/SOQL and no keyword. Best practice is to **always declare a keyword** explicitly; `inherited sharing` is the safe default for reusable service/selector classes.

**Follow-up:** *"Why prefer `inherited sharing` over omitting the keyword?"* It makes intent explicit, passes security review/PMD, and is **secure by default as an entry point** (with sharing), whereas omitted = without sharing as an entry point.

---

### Q4. [Intermediate] Which contexts run in system mode, and how do triggers behave?

- **Triggers** always run in system mode **without sharing** (you can't put a sharing keyword on a trigger). The handler class's keyword determines sharing for the code inside it.
- **Batch, Queueable, Future, Schedulable** run as the **user who submitted/scheduled** them. The class's sharing keyword decides record visibility, and CRUD/FLS are not enforced unless you enforce them.
- **Platform event triggers** run as the **Automated Process** user by default. You can configure a different running user with `PlatformEventSubscriberConfig`.
- **Apex REST / SOAP web services** run as the authenticated API user. Sharing follows the class keyword (no keyword = without sharing).
- **Flows calling invocable Apex**: the Apex class's keyword controls sharing. The flow's own run mode ("System context with/without sharing" or "User context") applies to flow elements, not the Apex class.
- **Email services** (`Messaging.InboundEmailHandler`) run as the context user configured on the email service.

---

### Q5. [Intermediate] How does Anonymous Apex handle security?

Anonymous Apex (Developer Console, `sf apex run`, `executeAnonymous` API):
- Runs as the **current user** and **respects sharing** (it behaves as `with sharing`).
- It **can fail to compile** if the code references objects/fields the user has no permission for.
- But at runtime, DML/SOQL statements don't automatically enforce FLS for all access paths the way user mode does. Treat it as "user's permissions for compile + sharing enforced," and don't rely on it as a security test harness.
- Requires the "Author Apex" permission (or the API-only "Apex REST Services"-type permissions for other cases). Running anonymous Apex is effectively an admin-level capability.

**Interview tip:** The key fact interviewers want: **anonymous Apex enforces sharing (runs as the user), unlike classes which run in system mode by default.**

---

### Q6. [Advanced] How does sharing behave across a call chain? Do inner classes inherit?

- The sharing mode applies **where the method is defined**, not where it's called, **except** for classes declared `inherited sharing` or without a keyword (those take the caller's mode).
- Example: a `with sharing` controller calls a `without sharing` helper → the helper's queries ignore sharing. A `without sharing` class calls a `with sharing` class → that class enforces sharing.
- **Inner classes do NOT inherit** the outer class's sharing setting. Declare the keyword on inner classes too.
- **Subclasses:** a class that extends a parent inherits the parent's sharing setting unless the subclass declares its own.

```apex
public with sharing class OuterController {
    public class Helper {           // NOT automatically "with sharing"
        public List<Account> load() { return [SELECT Id FROM Account]; }
    }
    public with sharing class SafeHelper { } // be explicit
}
```

---

### Q7. [Intermediate] What sharing applies to `@AuraEnabled` (Lightning) controllers and what else must you enforce?

- Explicit `with sharing` is recommended. Without a keyword, `@AuraEnabled` controllers default to with sharing (release update).
- Users need **Apex Class Access** (profile/permission set) to call `@AuraEnabled` methods. This has been enforced for guest and authenticated users through release updates.
- **CRUD/FLS are not enforced automatically.** Use `WITH USER_MODE`, `stripInaccessible`, or `AccessLevel.USER_MODE`.
- Every `@AuraEnabled` method is effectively a **public API endpoint**. Anyone with class access can call it with arbitrary parameters (via the Aura endpoint), not just through your UI. Validate inputs and authorize every call.

---

### Q8. [Basic] Does `with sharing` enforce FLS or CRUD?

**No.** `with sharing` only filters **records** based on the sharing model. A `with sharing` class can still query `Contact.SSN__c` for a user who lacks FLS on it and return it to the UI. Use `WITH USER_MODE` / `stripInaccessible` / describe checks for CRUD/FLS.

---

### Q9. [Intermediate] When is `without sharing` legitimate, and how do you use it safely?

Legitimate cases:
- **Integrations / system processes** (e.g. a Data Cloud sync updating records the running user doesn't own).
- **Aggregations** across records the user can't see, where only a **safe aggregate** is returned (e.g. "number of seats taken in a course offering").
- **Guest/community flows** needing a narrowly scoped lookup (e.g. verifying a token), where you return minimal data.
- **Rollups or status propagation** that must update parent records regardless of who triggered the change.

Safe usage pattern: isolate the elevated logic into a **small, dedicated class** with a narrow API, document why, and keep everything else `with sharing`/`inherited sharing`.

```apex
public with sharing class CourseOfferingController {
    @AuraEnabled(cacheable=true)
    public static Integer getSeatsRemaining(Id offeringId) {
        // user may not see all enrollments; return only a number
        return SeatCounter.remaining(offeringId);
    }
}

public without sharing class SeatCounter {
    // Elevated: counts all enrollments; returns no record data
    public static Integer remaining(Id offeringId) {
        Course_Offering__c o = [SELECT Capacity__c FROM Course_Offering__c WHERE Id = :offeringId];
        Integer taken = [SELECT COUNT() FROM Course_Connection__c WHERE Course_Offering__c = :offeringId];
        return Integer.valueOf(o.Capacity__c) - taken;
    }
}
```

**Interview tip:** Mention that you'd document this in code comments and in the security review false-positive/justification doc.

---

### Q10. [Intermediate] Which user does async Apex run as, and what does that mean for security?

- **Batch/Queueable/Future:** run as the user who **enqueued** the job.
- **Scheduled Apex:** runs as the user who **scheduled** it. If that user is deactivated, the job fails, so use a dedicated **integration user**.
- **Platform event triggers:** Automated Process user by default (records created show "Automated Process" as CreatedBy). Configure a specific user with `PlatformEventSubscriberConfig` if you need ownership or permissions consistent with an integration user.

**Tie to your experience:** "Our Data Cloud sync batches were scheduled by a dedicated integration user with a permission set granting exactly the objects/fields needed (least privilege). The batch classes were `without sharing` because they had to see all records, and that was documented."

---

### Q11. [Intermediate] What does `System.runAs` enforce in tests?

- `System.runAs(user)` **enforces record sharing** for the specified user in test code.
- It **doesn't enforce user permissions or FLS**. Object/field permissions aren't checked just because you're in `runAs`. To test CRUD/FLS behaviour, your code must use user mode/`stripInaccessible` and the test user must have a restricted profile/permission set.
- Only available in **test methods**.
- Also used to avoid **MIXED_DML_OPERATION** in tests.
- Does **not** start a new governor-limit context. That's `Test.startTest()`.

```apex
@IsTest
static void advisorCannotSeeOtherStudents() {
    User advisor = TestUsers.withPermSet('Advisor_Access');
    System.runAs(advisor) {
        List<Contact> visible = StudentController.getMyStudents();
        Assert.areEqual(0, visible.size(), 'Advisor should only see shared students');
    }
}
```

---

## 2. CRUD & FLS Enforcement

### Q12. [Basic] Why doesn't Apex enforce CRUD/FLS by default, and when must you enforce it?

Apex was designed to run trusted business logic: triggers must be able to update a field the user can't edit, for example to maintain a system field. So system mode is the default.

You **must** enforce CRUD/FLS when code acts **on behalf of a user** and **exposes or modifies data based on user input**:
- `@AuraEnabled` methods (LWC/Aura), Visualforce controllers, Apex REST endpoints used by user-facing apps, Experience Cloud pages.
- AppExchange security review **requires** CRUD/FLS enforcement in these contexts.

You generally **don't** enforce it in system processes where the behaviour is intended (e.g. a trigger stamping a system field). Document these cases.

Visualforce note: `<apex:inputField>` / `<apex:outputField>` bound to sObject fields automatically respect FLS. Bindings to primitive properties (`{!myString}`) don't.

---

### Q13. [Intermediate] How do you check object-level permissions with `Schema.DescribeSObjectResult`?

```apex
Schema.DescribeSObjectResult d = Program_Enrollment__c.SObjectType.getDescribe();
// or: Schema.SObjectType.Program_Enrollment__c

if (!d.isAccessible())  throw new SecurityException('No read access to Program Enrollment');
if (!d.isCreateable())  { /* cannot insert */ }
if (!d.isUpdateable())  { /* cannot update */ }
if (!d.isDeletable())   { /* cannot delete */ }
// Also: isQueryable(), isUndeletable(), isMergeable(), isSearchable()
```

These check the **running user's** object permissions, regardless of the sharing keyword. (Apex has no built-in `SecurityException` type; define your own custom exception class.)

---

### Q14. [Intermediate] How do you check field-level security with `DescribeFieldResult`?

```apex
Schema.DescribeFieldResult emailF = Contact.Email.getDescribe();
// or: Schema.SObjectType.Contact.fields.Email

Boolean canRead   = emailF.isAccessible();
Boolean canCreate = emailF.isCreateable();
Boolean canUpdate = emailF.isUpdateable();
```

Dynamic field names:

```apex
Map<String, Schema.SObjectField> fieldMap = Contact.SObjectType.getDescribe().fields.getMap();
for (String fieldName : requestedFields) {
    Schema.SObjectField f = fieldMap.get(fieldName);
    if (f == null || !f.getDescribe().isAccessible()) {
        throw new AuraHandledException('Field not accessible: ' + fieldName);
    }
}
```

Notes:
- Formula and roll-up fields are never createable/updateable. System fields like `CreatedDate` aren't updateable.
- `isAccessible()` on a field doesn't imply object access. Check both, or use the newer mechanisms that check both.
- Manual describe checks are **verbose and error-prone** (easy to miss a field), which is why `WITH USER_MODE` and `stripInaccessible` are preferred today.

---

### Q15. [Intermediate] What does `Security.stripInaccessible` do?

`Security.stripInaccessible(AccessType, List<SObject> records[, Boolean enforceRootObjectCRUD])` returns an **`SObjectAccessDecision`** whose records have **fields the user can't access removed**. It works for query results (read) and for records you're about to insert/update (create/update/upsert).

`AccessType` values: `READABLE`, `CREATABLE`, `UPDATABLE`, `UPSERTABLE`.

```apex
List<Contact> contacts = [SELECT Id, Name, Email, SSN__c FROM Contact WHERE AccountId = :accId];

SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, contacts);
List<Contact> safe = (List<Contact>) decision.getRecords();

// Which fields were removed, per object type
Map<String, Set<String>> removed = decision.getRemovedFields(); // e.g. {'Contact' => {'SSN__c'}}
```

Key behaviours:
- **Doesn't throw** for inaccessible fields; it silently strips them. That suits "show what the user can see" UIs.
- If `enforceRootObjectCRUD` is `true` (the default) and the user lacks CRUD on the root object, it **throws** `System.NoAccessException`.
- Works on **relationship fields** and **subquery** results (parent and child objects are checked).
- Does **not** enforce **sharing**. Combine it with `with sharing`.
- `getModifiedIndexes()` returns the indexes of records that had fields removed.

---

### Q16. [Intermediate] How do you use `stripInaccessible` for writes?

```apex
@AuraEnabled
public static void updateStudents(List<Contact> students) {
    SObjectAccessDecision d = Security.stripInaccessible(AccessType.UPDATABLE, students);
    if (!d.getRemovedFields().isEmpty()) {
        // decide policy: reject or proceed with stripped fields
        throw new AuraHandledException('You do not have permission to update: '
            + String.join(new List<String>(d.getRemovedFields().get('Contact')), ', '));
    }
    update d.getRecords();
}
```

For **insert**, use `AccessType.CREATABLE`. For **upsert**, `UPSERTABLE` checks both.

**Pitfall:** after stripping, referencing a removed field on the returned records throws `SObjectException` (the field isn't "set"). Check with `record.isSet('Field__c')` or use `getRemovedFields()`. Also **always use `decision.getRecords()`**, not the original list. Using the original list is the most common security-review failure with this API.

---

### Q17. [Intermediate] What is `WITH SECURITY_ENFORCED` and what are its limitations?

```apex
List<Contact> cons = [SELECT Id, Name, Email FROM Contact WHERE AccountId = :accId WITH SECURITY_ENFORCED];
```

- Enforces **object and field read** permissions on fields in the **SELECT** clause (including subqueries and relationship fields) and objects in **FROM**.
- If **any** field/object is inaccessible, it **throws `System.QueryException`** on the **first** inaccessible field found ("Insufficient permissions: secure query included inaccessible field").
- **Doesn't check fields in WHERE, ORDER BY**, and some other clauses.
- Limited support for polymorphic fields (e.g. `Owner`, `What`).
- **Doesn't enforce sharing** (that's the class keyword).
- Considered **legacy**. Salesforce recommends **`WITH USER_MODE`** instead.

---

### Q18. [Intermediate] What is `WITH USER_MODE` and how does it compare to `WITH SECURITY_ENFORCED`?

`WITH USER_MODE` (GA in Summer '23, API v58+... check your API version) runs the query **in user mode**: it enforces **sharing, CRUD and FLS** for the running user.

```apex
List<Contact> cons = [
    SELECT Id, Name, Email
    FROM Contact
    WHERE AccountId = :accId AND Email != null
    WITH USER_MODE
];
```

| | `WITH SECURITY_ENFORCED` | `WITH USER_MODE` |
|---|---|---|
| Enforces FLS on SELECT | Yes | Yes |
| Enforces FLS on WHERE/ORDER BY etc. | **No** | **Yes** |
| Enforces sharing | No (class keyword decides) | **Yes**, regardless of class keyword |
| Error reporting | First inaccessible field only | **All** inaccessible fields via `QueryException.getInaccessibleFields()` |
| Polymorphic fields | Limited | Supported |
| Status | Legacy | Recommended |

```apex
try {
    List<Contact> cons = [SELECT Id, SSN__c FROM Contact WITH USER_MODE];
} catch (QueryException e) {
    Map<String, Set<String>> inaccessible = e.getInaccessibleFields();
    // e.g. {'Contact' => {'SSN__c'}}
}
```

**Interview tip:** Say: "On new code I default to `WITH USER_MODE` for user-facing queries and `stripInaccessible` when I want graceful degradation instead of an exception."

---

### Q19. [Intermediate] How do you run dynamic SOQL in user mode? What is `Database.queryWithBinds`?

```apex
// Dynamic SOQL in user mode
List<SObject> rows = Database.query('SELECT Id, Name FROM Account WHERE Industry = :industry', AccessLevel.USER_MODE);

// queryWithBinds: binds supplied via a Map; no reliance on local variable scope
Map<String, Object> binds = new Map<String, Object>{
    'industry' => 'Education',
    'minDate'  => Date.today().addYears(-1)
};
List<Account> accs = Database.queryWithBinds(
    'SELECT Id, Name FROM Account WHERE Industry = :industry AND CreatedDate >= :minDate',
    binds,
    AccessLevel.USER_MODE
);

// Related: Database.countQuery(q, AccessLevel), Database.countQueryWithBinds(q, binds, AccessLevel),
// Database.getQueryLocator(q, AccessLevel), Database.getQueryLocatorWithBinds(q, binds, AccessLevel)
```

Benefits of `queryWithBinds`:
- Binds are **values, not string concatenation**, so they're SOQL-injection safe for values.
- Query strings can be built in one method and executed in another (bind variables don't need to be in local scope).
- Bind keys are **case-insensitive** and must be valid identifiers.

Note that **field names, object names and ORDER BY** can't be bound. Those still need whitelisting (Q38).

---

### Q20. [Intermediate] How do you perform DML in user mode?

Two syntaxes (GA alongside user-mode queries):

```apex
// 1) DML keywords with "as user" / "as system"
insert as user newContacts;
update as user changedContacts;
upsert as user records External_Key__c;
delete as user oldRecords;
// "as system" is the explicit default
update as system auditRecords;

// 2) Database methods with AccessLevel
Database.SaveResult[] results = Database.insert(newContacts, false, AccessLevel.USER_MODE);
Database.update(changedContacts, AccessLevel.USER_MODE);
Database.upsert(records, Contact.External_Key__c, false, AccessLevel.USER_MODE);
Database.delete(oldRecords, AccessLevel.USER_MODE);
```

User-mode DML enforces **CRUD, FLS and sharing** for the running user. If a field isn't updateable, the operation fails. With `allOrNone = false` you get per-record errors, and `DmlException.getFieldNames()` / `SaveResult.getErrors()` give the details.

**Tie to your experience:** "When I hardened 20+ controllers, I standardized on `WITH USER_MODE` reads and `Database.xxx(records, false, AccessLevel.USER_MODE)` writes, with errors mapped to user-friendly `AuraHandledException` messages."

---

### Q21. [Intermediate] What is `AccessLevel.SYSTEM_MODE` and why would you write it explicitly?

`AccessLevel.SYSTEM_MODE` (and `as system`) is the default. Writing it explicitly:
- **Documents intent** ("this DML intentionally bypasses FLS, e.g. updating a system-maintained field").
- Helps code reviewers and static analysis understand that it's deliberate.

```apex
// Stamp an integration status the user can't edit
Database.update(syncFlags, AccessLevel.SYSTEM_MODE);
```

Note: system-mode **sharing** behaviour for SOQL/DML still follows the class's sharing keyword. User mode always enforces sharing.

---

### Q22. [Advanced] Can you run user mode with extra permissions (permission set) in Apex?

Salesforce added the ability to construct an `AccessLevel` that runs in user mode **plus a specified permission set** (`AccessLevel.USER_MODE.withPermissionSetId(permSetId)`). This lets you elevate specific permissions without going fully into system mode. This feature has been rolled out in stages (developer preview/beta/GA depending on release), so **verify its status in your org's release notes** before relying on it.

**Interview tip:** Mention it only as "I'm aware of it". It's a good signal of staying current, but don't claim production use unless you have it.

---

### Q23. [Intermediate] How should errors from user-mode operations be handled in a Lightning controller?

```apex
@AuraEnabled
public static List<Contact> getStudents(Id accountId) {
    try {
        return [SELECT Id, Name, Email FROM Contact WHERE AccountId = :accountId WITH USER_MODE];
    } catch (QueryException e) {
        Logger.error('StudentController.getStudents', e, accountId);
        throw new AuraHandledException('You do not have access to some student information.');
    }
}
```

- Don't leak internal details (field API names, stack traces) to the client. Log them server-side.
- `AuraHandledException` messages are shown to the client. Generic `Exception` messages get masked in some contexts. Use `AuraHandledException` with a **safe** message.
- For partial-success writes, return a DTO with per-record errors.

---

### Q24. [Advanced] Pattern: how do you enforce FLS/CRUD consistently across 20+ controllers?

Options, from simplest to most structured:

**1. Selector layer (recommended):** all SOQL lives in selector classes that **always** query `WITH USER_MODE` (or call `stripInaccessible`), so controllers never write raw SOQL.

```apex
public inherited sharing class ContactSelector {
    public static List<Contact> byAccountIds(Set<Id> accountIds) {
        return [
            SELECT Id, Name, Email, Phone, AccountId
            FROM Contact
            WHERE AccountId IN :accountIds
            WITH USER_MODE
        ];
    }
}
```

**2. Central DML gateway:** a `SecureDml` utility that all controllers call.

```apex
public inherited sharing class SecureDml {
    public static List<Database.SaveResult> insertRecords(List<SObject> records) {
        return Database.insert(records, false, AccessLevel.USER_MODE);
    }
    public static List<Database.SaveResult> updateRecords(List<SObject> records) {
        return Database.update(records, false, AccessLevel.USER_MODE);
    }
    public static List<SObject> stripForRead(List<SObject> records) {
        return Security.stripInaccessible(AccessType.READABLE, records).getRecords();
    }
}
```

**3. Unit of Work / fflib (Apex Enterprise Patterns):** `fflib_SObjectSelector` and `fflib_SObjectUnitOfWork` can enforce CRUD/FLS centrally (configurable security), so every query/DML goes through one path.

**4. Static analysis gate:** run **Salesforce Code Analyzer** in CI with `ApexCRUDViolation`, `ApexSharingViolations`, `ApexSOQLInjection`, failing the build on new violations.

**5. Tests:** each controller has a test that runs as a **restricted user** and asserts that inaccessible fields aren't returned (or an exception is thrown).

**6. Coding standard:** PR checklist including "No raw SOQL/DML in controllers; sharing keyword declared; DTOs returned."

**Tie to your experience:** "I enforced FLS/CRUD in 20+ controllers. We first did describe checks, then refactored to a selector + SecureDml utility with `WITH USER_MODE` / `AccessLevel.USER_MODE`, plus Code Analyzer in our pipeline. That removed duplicated describe code and closed gaps on WHERE-clause fields."

---

### Q25. [Intermediate] How do you test CRUD/FLS enforcement?

```apex
@IsTest
private class StudentControllerSecurityTest {
    @IsTest
    static void minimalUserCannotReadSsn() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1];
        User u = new User(
            Alias = 'minu', Email = 'minu@test.example', EmailEncodingKey = 'UTF-8',
            LastName = 'Min', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p.Id, TimeZoneSidKey = 'America/New_York',
            UserName = 'minu' + DateTime.now().getTime() + '@test.example'
        );
        insert u;
        // Assign a permission set with Contact read but NOT SSN__c
        insert new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Student_Read_Basic'].Id
        );

        System.runAs(u) {
            Boolean threw = false;
            try {
                StudentController.getStudentWithSsn(null);
            } catch (AuraHandledException e) {
                threw = true;
            }
            Assert.isTrue(threw, 'Expected access failure for SSN__c');
        }
    }
}
```

Notes: the "Minimum Access - Salesforce" profile name exists in most orgs, but avoid hard dependencies where possible (query by `UserType`/custom permission set). Permission sets used in tests must exist in metadata. Testing via `runAs` combined with **user-mode code** is what makes FLS assertions meaningful.

---

### Q26. [Intermediate] How do you check custom permissions in Apex?

```apex
if (!FeatureManagement.checkPermission('Can_Approve_Scholarships')) {
    throw new AuraHandledException('Not authorized to approve scholarships.');
}
```

- Custom permissions are granted via permission sets/profiles and are ideal for **business-level authorization** that isn't about object/field access (e.g. "can approve", "can trigger resync").
- `FeatureManagement.checkPermission` takes the custom permission's API name and returns `Boolean` for the running user.
- In LWC you can import `@salesforce/customPermission/Can_Approve_Scholarships` to hide UI. **Always re-check server-side**, because UI checks aren't security.

---

### Q27. [Advanced] How do you check record-level access for a specific record?

Use `UserRecordAccess`:

```apex
UserRecordAccess ura = [
    SELECT RecordId, HasReadAccess, HasEditAccess, HasDeleteAccess, MaxAccessLevel
    FROM UserRecordAccess
    WHERE UserId = :UserInfo.getUserId() AND RecordId = :recordId
];
if (!ura.HasEditAccess) {
    throw new AuraHandledException('You cannot edit this record.');
}
```

There are limits on how many record IDs you can check in one query (up to 200 `RecordId`s with `IN`). Alternatively, run a `with sharing`/`WITH USER_MODE` query and see whether the record comes back.

Useful when a `without sharing` process needs to **verify** the user's access before acting on their behalf (e.g. a guest/community flow).

---

### Q28. [Intermediate] Does `stripInaccessible` or user mode work with relationship (child/parent) fields?

Yes:
- `stripInaccessible` evaluates **parent relationship fields** (`Account.Owner.Email`) and **child subquery records** and removes what's inaccessible. `getRemovedFields()` reports per object type.
- `WITH USER_MODE` enforces access on relationship fields and subqueries and reports all failures.

```apex
List<Account> accs = [SELECT Id, Name, (SELECT Id, Email, SSN__c FROM Contacts) FROM Account];
SObjectAccessDecision d = Security.stripInaccessible(AccessType.READABLE, accs);
List<Account> safe = (List<Account>) d.getRecords(); // child SSN__c stripped if inaccessible
```

---

### Q29. [Intermediate] What's the difference between enforcing security in Apex vs relying on Lightning Data Service?

- **LDS** (`lightning-record-form`, `getRecord`, `updateRecord`, `lightning-record-edit-form`) **automatically enforces CRUD, FLS and sharing**, plus caching and consistency.
- Apex is needed for complex queries, aggregations, and multi-object transactions, so you must enforce security yourself.
- **Prefer LDS** for single-record UI. Use Apex when necessary, in user mode.

**Interview tip:** "The most secure Apex is the Apex you don't write." Using LDS where possible reduces attack surface.

---

## 3. Apex Managed Sharing

### Q30. [Intermediate] What is Apex managed sharing and what are Share objects?

**Apex managed sharing** means programmatically granting record access by inserting rows into an object's **Share** table:
- Standard objects: `AccountShare`, `OpportunityShare`, `CaseShare`, `LeadShare`, `ContactShare` (only when the Contact OWD isn't "Controlled by Parent"), etc.
- Custom objects: `MyObject__Share` (exists only if the custom object's OWD is **not** Public Read/Write and it's **not** the detail in a master-detail relationship, since detail records inherit the parent's sharing).

Custom share object fields:
| Field | Meaning |
|---|---|
| `ParentId` | Record being shared |
| `UserOrGroupId` | User or Group (public group, role group, queue, etc.) receiving access |
| `AccessLevel` | `'Read'` or `'Edit'` (`'All'` is reserved for the owner and can't be granted via Apex) |
| `RowCause` | Why the share exists: `'Manual'` or a custom **Apex Sharing Reason** |

`AccountShare` uses `AccountAccessLevel`, `OpportunityAccessLevel`, `CaseAccessLevel` (and `ContactAccessLevel` depending on settings) instead of a single `AccessLevel`.

---

### Q31. [Intermediate] Show code to share a custom object record using an Apex sharing reason.

Create an **Apex Sharing Reason** on the custom object (Setup → Object → Apex Sharing Reasons), e.g. `Advisor__c`.

```apex
public without sharing class EnrollmentSharingService {
    // without sharing: sharing writes typically need to see all records and share rows

    public static void shareWithAdvisors(List<Program_Enrollment__c> enrollments) {
        List<Program_Enrollment__Share> shares = new List<Program_Enrollment__Share>();
        for (Program_Enrollment__c pe : enrollments) {
            if (pe.Advisor__c == null) continue;
            shares.add(new Program_Enrollment__Share(
                ParentId      = pe.Id,
                UserOrGroupId = pe.Advisor__c,
                AccessLevel   = 'Edit',
                RowCause      = Schema.Program_Enrollment__Share.RowCause.Advisor__c
            ));
        }

        Database.SaveResult[] results = Database.insert(shares, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                Database.Error err = results[i].getErrors()[0];
                // A common benign failure: the access level is not more permissive than
                // the OWD, or the user already owns the record. Docs sample checks
                // err.getMessage().contains('AccessLevel'). Log anything else.
                if (!err.getMessage().contains('AccessLevel')) {
                    Logger.warn('Share failed for ' + shares[i].ParentId + ': ' + err.getMessage());
                }
            }
        }
    }
}
```

When the advisor changes, **delete** the old share rows for that RowCause and insert new ones:

```apex
delete [
    SELECT Id FROM Program_Enrollment__Share
    WHERE ParentId IN :changedIds
    AND RowCause = :Schema.Program_Enrollment__Share.RowCause.Advisor__c
];
```

**Tie to your experience:** "In Education Cloud we shared Program Enrollment records with assigned advisors using an Apex sharing reason, maintained by a trigger handler on advisor changes."

---

### Q32. [Intermediate] What's the difference between `RowCause = 'Manual'` and a custom Apex sharing reason?

| | `Manual` (`Schema.X__Share.RowCause.Manual`) | Apex Sharing Reason |
|---|---|---|
| Available on | Standard and custom objects | **Custom objects only** |
| Removed when record **owner changes** | **Yes**, manual shares are deleted on owner transfer | **No**, they persist |
| Can a user remove it via UI | Yes (Sharing button, if permitted) | No; only Apex (or users with "Modify All Data") |
| Recalculation support | No | Yes (Apex sharing recalculation class) |

So for **standard objects** like Account, Apex can only create `Manual` row-cause shares, and they're lost on owner change. Your code must re-create them (e.g. in an owner-change trigger) or you should prefer sharing rules / account teams / territory management.

---

### Q33. [Advanced] What is Apex sharing recalculation and how do you implement it?

On a custom object (Setup → Object → **Apex Sharing Recalculation**), you register a class implementing **`Database.Batchable`** that rebuilds Apex-managed shares. Salesforce runs it when:
- An admin clicks **Recalculate** for that object.
- The object's **OWD changes** (Apex-managed shares might be affected).
- Salesforce needs to rebuild sharing (e.g. some locking/sharing maintenance situations).

```apex
public class EnrollmentSharingRecalc implements Database.Batchable<SObject> {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Advisor__c FROM Program_Enrollment__c]);
    }

    public void execute(Database.BatchableContext bc, List<Program_Enrollment__c> scope) {
        Set<Id> ids = new Map<Id, Program_Enrollment__c>(scope).keySet();
        // Remove existing Apex shares for this reason
        delete [
            SELECT Id FROM Program_Enrollment__Share
            WHERE ParentId IN :ids
            AND RowCause = :Schema.Program_Enrollment__Share.RowCause.Advisor__c
        ];
        // Re-create
        EnrollmentSharingService.shareWithAdvisors(scope);
    }

    public void finish(Database.BatchableContext bc) {
        // notify admins of completion / failures
    }
}
```

Recalculation removes and recreates shares for the reason, so the class must be **idempotent**.

---

### Q34. [Advanced] What pitfalls exist with Apex managed sharing?

- **OWD Public Read/Write:** no Share object exists for custom objects with that OWD, so the code won't compile against `X__Share`.
- **Detail side of master-detail:** no Share object; access comes from the master.
- **Granting ≤ OWD access** fails or is pointless (e.g. Read when OWD is Public Read Only).
- **Sharing to the record owner** fails (they already have All).
- **Inactive users** can't receive shares.
- **Volume:** a share row per user per record explodes quickly (100K records × 50 advisors). Prefer sharing to **public groups** and managing group membership (setup DML → mixed DML considerations).
- **Implicit sharing:** child records (e.g. Contacts/Opportunities) give implicit read access to the parent Account. Be aware when designing.
- **Row locks:** heavy share inserts can cause group membership/sharing locks; batch them.
- **Testing:** in tests, verify share rows exist with the expected `RowCause` and `AccessLevel`, then `runAs` the target user to verify visibility.

---

### Q35. [Advanced] Scenario (Education Cloud): advisors should see the Program Enrollments and Contacts of only their assigned students. How would you design it?

1. **OWD:** Program Enrollment = Private; Contact = Private (or Controlled by Parent, depending on the Account model; in Education Cloud, learners are often Person Accounts or Contacts under a household/administrative account; know your data model).
2. **Declarative first:** criteria-based sharing rules can't express "assigned advisor = this user" per record. **Account/Opportunity teams** or **Education Cloud's built-in advising/case-team features** may cover it. Check standard functionality first.
3. **Apex managed sharing** on `Program_Enrollment__c` (custom/standard Education Cloud object; if it's a **standard** object you can only use `Manual` row cause) with an `Advisor` sharing reason, maintained by a trigger on advisor assignment changes.
4. **Contacts:** since `ContactShare` only supports Manual rows, consider sharing the **Account** (household) instead, or use a sharing set (Experience Cloud) for external advisors.
5. **Group-based:** create an "Advisor Pod" public group per team and share with the group to reduce share-row volume.
6. **Recalc batch** registered for the custom object.
7. Code runs `without sharing` in a narrow service class; controllers stay `with sharing`.

---

### Q36. [Intermediate] When would you share with a group instead of individual users?

- Many users need the same access → **one share row per record** to the group instead of N rows.
- Team membership changes → update **group membership** (`GroupMember` DML) instead of rewriting share rows.
- Better performance for large data volumes and sharing recalcs.

Caveat: `GroupMember` is a **setup object**, so mixing its DML with regular records requires async (MIXED_DML_OPERATION). Group membership changes also trigger sharing recalculation, which can be slow in big orgs.

---

## 4. Injection & Web Vulnerabilities

### Q37. [Basic] What is SOQL injection and how do you prevent it?

SOQL injection happens when user input is concatenated into a dynamic SOQL string, letting an attacker alter the query's logic (e.g. bypassing filters to see more records).

```apex
// VULNERABLE
String q = 'SELECT Id, Name FROM Contact WHERE Name LIKE \'%' + searchTerm + '%\'';
// input: x%' OR Name != '  → returns everything
List<Contact> r = Database.query(q);
```

**Prevention, in order of preference:**
1. **Static SOQL with bind variables**: `[SELECT Id FROM Contact WHERE Name LIKE :pattern]`. Binds are never parsed as SOQL.
2. **Dynamic SOQL with binds**: `Database.query` with `:var` in local scope, or **`Database.queryWithBinds`**.
3. **Whitelisting** for identifiers (field names, object names, sort direction). See Q38.
4. **`String.escapeSingleQuotes(input)`** as a fallback for string literals only. It doesn't protect non-quoted contexts (numbers, field names).
5. **Type casting**: convert numeric input with `Integer.valueOf`, IDs with `Id.valueOf` (throws if invalid).

```apex
// SAFE
String pattern = '%' + searchTerm + '%';
List<Contact> r = Database.queryWithBinds(
    'SELECT Id, Name FROM Contact WHERE Name LIKE :pattern WITH USER_MODE',
    new Map<String, Object>{ 'pattern' => pattern },
    AccessLevel.USER_MODE
);
```

---

### Q38. [Intermediate] How do you safely handle dynamic field names and ORDER BY from the client?

Identifiers can't be bound, so you must **whitelist** them:

```apex
private static final Set<String> SORTABLE = new Set<String>{ 'name', 'createddate', 'status__c' };

public static List<SObject> search(String sortField, String sortDir) {
    String field = String.isBlank(sortField) ? 'name' : sortField.toLowerCase();
    if (!SORTABLE.contains(field)) {
        throw new AuraHandledException('Invalid sort field');
    }
    String dir = (sortDir == 'DESC') ? 'DESC' : 'ASC';

    // Optionally also verify via describe that the field exists + is accessible
    Schema.SObjectField f = Program_Enrollment__c.SObjectType.getDescribe().fields.getMap().get(field);
    if (f == null || !f.getDescribe().isAccessible()) {
        throw new AuraHandledException('Invalid sort field');
    }

    return Database.query(
        'SELECT Id, Name, Status__c FROM Program_Enrollment__c ORDER BY ' + field + ' ' + dir + ' LIMIT 200',
        AccessLevel.USER_MODE
    );
}
```

Validate object names with `Schema.getGlobalDescribe().containsKey(...)` (cached) plus an allow-list.

---

### Q39. [Intermediate] Is SOSL vulnerable to injection too?

Yes. Dynamic SOSL via `Search.query(String)` concatenates the search term into `FIND '...'`. Prevent it with:
- Static SOSL with binds: `[FIND :term IN ALL FIELDS RETURNING Contact(Id, Name)]`.
- `String.escapeSingleQuotes` and escaping SOSL reserved characters (`? & | ! { } [ ] ( ) ^ ~ * : \ " ' + -`) if you must build dynamic strings.
- `Search.query(query, AccessLevel.USER_MODE)` to enforce user permissions (user-mode support for SOSL exists in recent versions; verify).

---

### Q40. [Intermediate] How do you prevent XSS in Visualforce?

Visualforce auto-HTML-encodes merge fields in most contexts (`{!value}` in HTML body/text), **but not**:
- In `<apex:outputText escape="false">`. Avoid it, or encode yourself.
- Inside **JavaScript** contexts (`<script>var x = '{!userInput}';</script>`). Use `JSENCODE`.
- Inside **HTML attributes**/URLs. Use `HTMLENCODE`/`URLENCODE`.
- JS inside HTML attributes (`onclick="doX('{!val}')"`). Use `JSINHTMLENCODE`.

```html
<script>
    var name = '{!JSENCODE(contactName)}';
</script>
<a href="/apex/Detail?id={!URLENCODE(recordId)}">Open</a>
<apex:outputText value="{!HTMLENCODE(bio)}" escape="false"/>
```

Apex-side: don't build HTML strings with user data. If you must, use `String.escapeHtml4()`.

PMD rules: `ApexXSSFromURLParam`, `ApexXSSFromEscapeFalse`.

---

### Q41. [Intermediate] How is XSS handled in LWC and Aura, and what are Locker Service and Lightning Web Security?

**LWC:**
- Template expressions (`{value}`) are **automatically escaped**. LWC doesn't support raw-HTML binding in templates.
- Risky areas: setting `innerHTML` (or using `lwc:dom="manual"` and inserting HTML), loading third-party libraries that manipulate the DOM, and building URLs from user input (`javascript:` URLs).
- Use `lightning-formatted-rich-text` to display rich text (it sanitizes), or sanitize with a vetted library.

**Aura:** `{!v.value}` escapes. `aura:unescapedHtml` is dangerous.

**Locker Service** (legacy, Aura and older LWC): namespace isolation, secure wrappers around `window`/`document`, strict mode, blocks access to other namespaces' DOM.

**Lightning Web Security (LWS):** the newer architecture replacing Locker for LWC (GA in Winter '23) and expanded to Aura in later releases. It uses JavaScript sandboxing per namespace with fewer compatibility restrictions (e.g. third-party libraries work better) while keeping isolation. It's enabled in **Session Settings** ("Use Lightning Web Security for Lightning web components and Aura components"), and is the default in newer orgs.

**CSP:** Lightning enforces Content Security Policy. External resources need **Trusted URLs** (formerly CSP Trusted Sites).

---

### Q42. [Intermediate] What is CSRF and how does it apply to Salesforce?

**Cross-Site Request Forgery:** an attacker's site makes the victim's browser send an authenticated request that performs an action.

Salesforce protections:
- Visualforce **postbacks** (`<apex:form>`) include an anti-CSRF token automatically.
- Lightning/Aura requests include a token validated by the framework.

Developer-introduced CSRF risks:
- **DML in a Visualforce page's `action` attribute** (runs on GET page load) or in the **constructor**: an attacker can trick a user into loading `/apex/DeleteThing?id=...`. PMD flags this as `ApexCSRF`.
- GET-based Apex REST endpoints that change data.

Fix: perform state changes only on **POST** actions (button/command link), require user confirmation, or check a custom token. Don't do DML in constructors/getters/page `action` methods. There's also a per-page "Require CSRF protection on GET requests" setting for VF pages.

---

### Q43. [Intermediate] What is an open redirect and how do you prevent it in Apex?

An open redirect happens when the app redirects to a URL taken from user input (`retURL`, `startURL`), enabling phishing ("login on salesforce, get redirected to evil.com").

```apex
// VULNERABLE
public PageReference save() {
    return new PageReference(ApexPages.currentPage().getParameters().get('retURL'));
}

// SAFER: allow only relative internal paths
public PageReference save() {
    String ret = ApexPages.currentPage().getParameters().get('retURL');
    if (String.isBlank(ret) || !ret.startsWith('/') || ret.startsWith('//') || ret.contains('\\')) {
        ret = '/home/home.jsp';
    }
    return new PageReference(ret);
}
```

Better: redirect only to known record IDs (`new PageReference('/' + recordId)`) after validating the ID. PMD rule: `ApexOpenRedirect`.

---

### Q44. [Intermediate] What other web/integration vulnerabilities do security reviewers look for?

- **Insecure endpoints:** `http://` callouts (PMD `ApexInsecureEndpoint`); hardcoded endpoints instead of Named Credentials (`ApexSuggestUsingNamedCred`).
- **Hardcoded credentials/keys** in code, metadata, or static resources.
- **Weak crypto:** hardcoded IVs/keys (`ApexBadCrypto`), MD5/SHA1 for security purposes.
- **Sensitive data in debug logs:** `System.debug(password)`, PII in logs.
- **Clickjacking:** VF pages should keep clickjack protection enabled in Session Settings.
- **Insecure storage:** secrets in non-protected custom settings or plain fields.
- **Unvalidated `@RestResource` input** and missing auth checks.
- **Dangerous methods:** `ApexDangerousMethods` (e.g. `FeatureManagement.setPackageBooleanValue`, disabling triggers via settings, `Crypto` misuse).
- **Remote site settings** too broad, or disabled "protocol security".

---

## 5. Secrets, Integrations & Shield

### Q45. [Intermediate] What are Named Credentials and External Credentials (new model)?

**Since Winter '23**, Salesforce splits callout configuration into:
- **Named Credential:** the **endpoint** URL plus callout options (generate auth header, allow formulas in headers/body, allowed namespaces). Referenced in Apex as `callout:Named_Credential_Name`.
- **External Credential:** **how to authenticate**: protocol (OAuth 2.0 such as Client Credentials/JWT/Browser flow, AWS Signature V4, Basic via custom headers, Custom, No Auth), plus one or more **Principals**:
  - **Named Principal:** one shared identity for all users (typical for integrations).
  - **Per-User Principal:** each user authenticates with their own credentials.
- **Permission set mapping:** users (or the integration user) get access to a principal through **permission sets** (External Credential Principal Access). Without it, callouts fail.
- **Custom headers/parameters** on the external credential, referenced with formulas like `{!$Credential.Zoho_Ext_Cred.ApiKey}`.

The **legacy Named Credential** (auth embedded in the named credential) is still supported but deprecated in favour of the new model. Check release notes for retirement timelines.

Benefits: no secrets in code; admins rotate secrets without deployment; Salesforce handles OAuth token refresh; access control via permission sets; no Remote Site Setting needed for named credential endpoints.

---

### Q46. [Intermediate] Show an Apex callout using a Named Credential and a custom header.

```apex
public with sharing class ZohoClient {
    public static HttpResponse pushLeads(List<Lead> leads) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v2/Leads/upsert'); // base URL in Named Credential
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        // Authorization handled by External Credential (OAuth) automatically
        req.setBody(JSON.serialize(new Map<String, Object>{ 'data' => ZohoMapper.toZoho(leads) }));
        req.setTimeout(60000);
        return new Http().send(req);
    }
}
```

With a custom header defined on the External Credential (e.g. `X-Api-Key: {!$Credential.Zoho_Ext_Cred.ApiKey}`), Apex never sees the secret.

Testing: use `Test.setMock(HttpCalloutMock.class, new ZohoMock())`. Named credentials don't need to be reachable in tests.

**Tie to your experience:** "For the Zoho integration we used an External Credential with OAuth 2.0 and a Named Principal mapped to the integration user's permission set, so tokens refresh automatically and no secrets live in Apex or custom settings. All callouts were unit tested with `HttpCalloutMock`."

---

### Q47. [Intermediate] Where should secrets be stored if Named Credentials aren't an option?

- **Protected Custom Metadata Types** or **Protected Custom Settings** in a **managed package**: protected values aren't visible to subscriber org admins or code outside the package namespace. **In an unmanaged/unpackaged org, "protected" offers no real protection.** Anyone with access can read them.
- **Encrypt** values with a key that isn't stored in the same place (still challenging; key management is the hard part).
- **Never** hardcode secrets in Apex, store them in static resources, put them in normal fields, or write them to debug logs.
- For non-package orgs, the guidance is: **use Named/External Credentials**. They're the supported secure store for callout credentials.

**Interview tip:** Saying "protected custom metadata is only protected in a managed package" shows real understanding.

---

### Q48. [Intermediate] How do you use the `Crypto` class? Show encryption, hashing, and HMAC.

```apex
// AES-256 encryption with managed IV (IV is generated and prepended)
Blob key = Crypto.generateAesKey(256);
Blob cipher = Crypto.encryptWithManagedIV('AES256', key, Blob.valueOf('sensitive data'));
String plain = Crypto.decryptWithManagedIV('AES256', key, cipher).toString();

// Hashing (integrity, not for passwords without salt/work factor)
Blob digest = Crypto.generateDigest('SHA-256', Blob.valueOf('payload'));
String hex = EncodingUtil.convertToHex(digest);

// HMAC: e.g., verifying a webhook signature
Blob mac = Crypto.generateMac('hmacSHA256', Blob.valueOf(requestBody), Blob.valueOf(sharedSecret));
String expectedSig = EncodingUtil.base64Encode(mac);

// Digital signatures (RSA) with a key or certificate
// Crypto.sign('RSA-SHA256', data, privateKeyBlob); Crypto.signWithCertificate('RSA-SHA256', data, 'certName');
// Crypto.verify(...) to verify signatures

// Random values
Integer r = Crypto.getRandomInteger();
```

Best practices:
- **Never hardcode keys/IVs** (`ApexBadCrypto`). Use managed IV methods.
- Store keys in protected settings (managed package) or derive them from Named Credentials / certificates in **Certificate and Key Management**.
- Use SHA-256+ and HMAC-SHA256. Avoid MD5/SHA1 for security purposes.
- For JWT signing, use certificates in Setup with `Crypto.signWithCertificate` or the `Auth.JWT`/`Auth.JWS` classes.

---

### Q49. [Advanced] How do you secure an inbound integration (Apex REST) into Salesforce?

- **Authentication:** OAuth 2.0 via a **Connected App** or the newer **External Client App** (client credentials flow, JWT bearer flow). Avoid username-password flow.
- **Integration user:** use the dedicated **Salesforce Integration** user license / "API Only" profile with **least-privilege permission sets**.
- **Authorization inside the endpoint:** class sharing keyword, user-mode queries, input validation, idempotency keys.
- **IP restrictions / session policies** on the connected app; OAuth scopes limited to `api` (not `full`).
- **Don't trust payloads:** validate types, lengths, and IDs (`Id.valueOf` + object-type check: `id.getSObjectType() == Contact.SObjectType`).
- **Rate/volume safeguards:** bulk-safe processing, limits on payload size.
- **Logging/monitoring:** Event Monitoring (`ApexRestApi`, `API` events), Login History for the integration user.

```apex
@RestResource(urlMapping='/zoho/webhook/*')
global with sharing class ZohoWebhook {
    @HttpPost
    global static void receive() {
        RestRequest req = RestContext.request;
        String body = req.requestBody.toString();
        String sig  = req.headers.get('X-Signature');
        if (!WebhookVerifier.isValid(body, sig)) {
            RestContext.response.statusCode = 401;
            return;
        }
        // enqueue processing; respond fast
        System.enqueueJob(new ZohoWebhookProcessor(body));
        RestContext.response.statusCode = 202;
    }
}
```

---

### Q50. [Intermediate] What is Salesforce Shield and what does each part do?

Shield is a paid add-on bundle (components can also be purchased separately):

1. **Shield Platform Encryption:** encrypts data **at rest** for standard/custom fields, files, attachments, and some search indexes, using tenant secrets you control (with key rotation, BYOK, and Cache-Only Key options).
   - **Probabilistic encryption** (default): strongest, but encrypted fields **can't be filtered/sorted/grouped** in SOQL.
   - **Deterministic encryption:** allows **filtering** with exact matches (case-sensitive or case-insensitive variants), slightly weaker.
   - Apex sees **decrypted** values if the user has access, so encryption isn't an access control. Some functions/limitations apply (e.g. no `LIKE` on encrypted fields, formula limitations).
2. **Event Monitoring:** detailed logs of user and system activity (logins, API calls, report exports, Apex executions, page views), plus **Transaction Security Policies** (real-time blocking/notifications, e.g. block large report exports).
3. **Field Audit Trail:** extends field history retention (up to **10 years**), tracking up to **60 fields per object** (vs 20 fields / 18 months for standard field history; 24 months via API).

Related, but often separate add-ons: **Data Detect** (sensitive data discovery) and **Security Center**.

---

### Q51. [Intermediate] Classic encrypted text fields vs Shield Platform Encryption: what's the difference?

| | Classic Encrypted Text Field | Shield Platform Encryption |
|---|---|---|
| Cost | Included | Paid add-on |
| Scope | Special field type (Text (Encrypted), max 175 chars) | Encrypts existing standard/custom fields, files, etc. |
| Masking | Masked unless user has "View Encrypted Data" | No masking; access via FLS/sharing |
| Search/filter | Can't filter/sort | Deterministic scheme allows filtering |
| Key mgmt | Salesforce-managed | Tenant secrets, rotation, BYOK |

In Apex, classic encrypted fields return the **real value** to code in system mode. Be careful not to expose them through `@AuraEnabled` methods to users who should see masked values.

---

## 6. Lightning, @AuraEnabled & Guest/External Users

### Q52. [Intermediate] What security considerations apply to `@AuraEnabled` methods?

1. **Treat every method as a public API.** It can be invoked directly with any parameters by any user with access to the class.
2. **Declare `with sharing`** (or `inherited sharing`) explicitly.
3. **Enforce CRUD/FLS:** `WITH USER_MODE`, `AccessLevel.USER_MODE`, `stripInaccessible`.
4. **Validate input:** IDs belong to the expected object, strings are length-limited, sort fields are whitelisted.
5. **Authorize actions:** custom permissions for sensitive operations, `UserRecordAccess` checks when needed.
6. **Return minimal data:** DTOs with only needed fields; no `SELECT` of sensitive fields "just in case".
7. **Don't leak errors:** catch exceptions, log details, throw `AuraHandledException` with safe messages.
8. **Class access:** grant via permission sets only to users who need it.
9. **Don't trust client-side checks** (hidden buttons, `@salesforce/customPermission` imports).

```apex
public with sharing class EnrollmentController {
    public class EnrollmentDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String programName;
        @AuraEnabled public String status;
    }

    @AuraEnabled(cacheable=true)
    public static List<EnrollmentDTO> getMyEnrollments(Id contactId) {
        if (contactId == null || contactId.getSObjectType() != Contact.SObjectType) {
            throw new AuraHandledException('Invalid request.');
        }
        List<EnrollmentDTO> out = new List<EnrollmentDTO>();
        for (Program_Enrollment__c pe : [
            SELECT Id, Program__r.Name, Status__c
            FROM Program_Enrollment__c
            WHERE Contact__c = :contactId
            WITH USER_MODE
        ]) {
            EnrollmentDTO d = new EnrollmentDTO();
            d.id = pe.Id; d.programName = pe.Program__r.Name; d.status = pe.Status__c;
            out.add(d);
        }
        return out;
    }
}
```

---

### Q53. [Intermediate] What does `@AuraEnabled(cacheable=true)` imply for security and behaviour?

- Enables **client-side caching** (Lightning Data Service cache) and is **required** for `@wire`.
- **No DML allowed** in cacheable methods (or in anything they call). Doing DML throws an exception.
- Cached data may be **stale** and is stored in the browser client cache for the user. Don't use it for highly sensitive, frequently changing data unless that's acceptable. Use `refreshApex` / `notifyRecordUpdateAvailable` to refresh.
- Caching is per user/session, so data isn't shared between users at the client level. Server-side **Platform Cache**, on the other hand, can be shared (see the security caveat in the governor-limits doc, Q38).
- Security enforcement inside the method is unchanged. You still need sharing and FLS.

---

### Q54. [Intermediate] How can returning full sObjects or verbose exceptions leak data?

- Returning `List<Contact>` from a query that includes `SSN__c` sends it to the browser, where it's visible in network traces even if the UI doesn't display it.
- `JSON.serialize(record)` in debug or response payloads exposes all queried fields.
- Error messages like `Exception: SSN__c is null for Contact 003...` leak schema and IDs.
- **Fix:** select only needed fields, `stripInaccessible`, DTOs, sanitized error messages, no sensitive data in debug logs.

---

### Q55. [Advanced] What are the key security rules for guest users (Experience Cloud / Sites)?

Guest user = unauthenticated visitors, one guest user per site. Since the **Secure Guest User Record Access** changes (enforced around Winter '21):
- Guest user OWD for external access is **Private** for all objects. Guests **can't** be given access via manual sharing or role hierarchy.
- Access to records is granted only via **guest user sharing rules** (criteria-based), and they give **read-only** access.
- **Records created by guest users** are assigned to a **default owner** (an internal user) automatically, and the guest can't update them afterwards (no ownership).
- Guest profiles have restrictions on object permissions (e.g. no View All/Modify All; limited Edit/Delete on many objects).
- `@AuraEnabled` Apex access requires the class on the guest profile, and **every** method then becomes accessible to the internet.

Apex guidance:
- **`with sharing`** for guest-accessible classes. If `without sharing` is required (e.g. look up a registration by token), return only minimal data and validate strictly (unguessable tokens, rate limiting).
- Never accept a raw record ID from the client and return the record without verifying entitlement (an **Insecure Direct Object Reference**).
- Avoid guest-accessible DML that updates arbitrary records.
- Use the **Guest User Access Report** and the **Salesforce Health Check** / Security Center to audit.

**Tie to your experience:** "For Education Cloud prospective-student application forms on a public site, the guest could only create Application records. Lookups used a one-time token and a narrowly scoped `without sharing` helper that returned only status fields."

---

### Q56. [Intermediate] How does sharing work for authenticated external users (customer/partner portals)?

- **External OWD** (separate from internal OWD) can be more restrictive.
- **Sharing Sets** (customer community licenses): grant access to records related to the user's Account/Contact (e.g. all Program Enrollments where `Contact__c` = user's contact) without role-based sharing.
- **Share groups:** share records owned by high-volume portal users with internal users.
- **Partner licenses** have roles, so role-based sharing applies.
- In Apex, `with sharing` + user mode respect these. Test as an external user with `System.runAs(portalUser)`.

---

## 7. Security Review, Tooling & Scenarios

### Q57. [Intermediate] What does the AppExchange security review check, and what are common failure reasons?

Salesforce's product security team reviews managed packages (and associated external endpoints/web apps) before listing. They look for:
- **CRUD/FLS enforcement** in user-facing Apex (the #1 failure category).
- **Sharing violations:** classes without sharing keywords, or unjustified `without sharing`.
- **SOQL/SOSL injection.**
- **XSS** in VF/Aura/LWC, `escape="false"`, `innerHTML`.
- **CSRF** (DML on page load).
- **Insecure storage of secrets** (not using protected custom metadata/settings or Named Credentials).
- **Insecure communications** (HTTP, weak TLS on external endpoints).
- **Sensitive info in debug logs.**
- **Third-party JS library** vulnerabilities (outdated jQuery, etc.).
- **External web app** vulnerabilities (they scan your APIs/endpoints too).

Submission needs: scan reports (Code Analyzer with relevant engines, and DAST scans such as OWASP ZAP/Burp for external endpoints), a **false-positive documentation** file justifying flagged items, and test credentials/environments.

**Interview tip:** Even if you haven't submitted a package, you can say: "I've worked to security-review standards: every controller enforces CRUD/FLS, sharing is explicit, and we run Code Analyzer in CI."

---

### Q58. [Intermediate] What is Salesforce Code Analyzer?

**Salesforce Code Analyzer** is the official static-analysis tool (a Salesforce CLI plugin). It bundles multiple engines:
- **PMD** (Apex, Visualforce rules), including security rules.
- **ESLint** (JavaScript/LWC/Aura).
- **RetireJS** (vulnerable JS libraries).
- **Regex** engine (e.g. trailing whitespace, custom patterns).
- **CPD** (copy-paste detection).
- **Salesforce Graph Engine (SFGE)**: data-flow/path-based analysis, e.g. checking that CRUD/FLS is enforced along all paths from an entry point (`ApexFlsViolationRule`).
- **Flow Scanner** (Flow analysis), in newer versions.

Versions: **v4** used `sf scanner run`; **v5** (GA in 2025) uses `sf code-analyzer run` with a unified config file (`code-analyzer.yml`) and rule selectors. Check which version your team uses.

```bash
# v5 style
sf code-analyzer run --rule-selector Security --target force-app --output-file results.html

# v4 style (older)
sf scanner run --target force-app --category Security --format html --outfile results.html
```

Integrate into **CI (GitHub Actions / Azure DevOps)** to block merges on new high-severity violations. VS Code also has a Code Analyzer extension for in-editor feedback.

---

### Q59. [Intermediate] Which PMD Apex security rules should you know?

| Rule | Detects |
|---|---|
| `ApexCRUDViolation` | SOQL/DML without CRUD/FLS checks |
| `ApexSharingViolations` | Classes with DML/SOQL and no sharing keyword |
| `ApexSOQLInjection` | Dynamic SOQL built with untrusted input |
| `ApexXSSFromURLParam` | URL params used without escaping |
| `ApexXSSFromEscapeFalse` | `escape="false"` style risks in Apex-generated output |
| `ApexOpenRedirect` | Redirects to user-controlled URLs |
| `ApexInsecureEndpoint` | `http://` endpoints |
| `ApexSuggestUsingNamedCred` | Hardcoded auth headers instead of Named Credentials |
| `ApexBadCrypto` | Hardcoded IV/keys in Crypto calls |
| `ApexDangerousMethods` | Risky calls such as `FeatureManagement.setPackageBooleanValue`, debug of sensitive data |
| `ApexCSRF` (error-prone category) | DML in constructors/init methods |

Plus best-practice/performance rules often enforced alongside them: `OperationWithLimitsInLoop` (SOQL/DML in loops), `AvoidHardcodingId`, `ApexUnitTestClassShouldHaveAsserts`.

Note: `ApexCRUDViolation` recognizes `WITH USER_MODE`, `WITH SECURITY_ENFORCED`, `stripInaccessible` and describe checks. Older PMD versions may produce false positives with newer syntax (`as user`). Keep PMD/Code Analyzer up to date and document false positives.

---

### Q60. [Intermediate] Give a secure-code-review checklist for Apex you'd use on a PR.

1. Sharing keyword declared on every class (including inner classes); `without sharing` justified.
2. User-facing SOQL uses `WITH USER_MODE` or `stripInaccessible`; DML uses `AccessLevel.USER_MODE` / `as user`, or is justified system mode.
3. No dynamic SOQL with concatenated input; binds/`queryWithBinds`; whitelisted identifiers.
4. `@AuraEnabled` methods validate inputs and return DTOs, not full records with sensitive fields.
5. No secrets/endpoints hardcoded; Named Credentials used.
6. No sensitive data in `System.debug`.
7. No DML in constructors/getters/page actions (CSRF).
8. Visualforce: no `escape="false"` without encoding; JS contexts use `JSENCODE`.
9. LWC: no `innerHTML` with untrusted data; third-party libs up to date.
10. Tests include a restricted-user scenario.
11. Code Analyzer passes with no new high-severity violations.

---

### Q61. [Advanced] Scenario: an auditor finds an LWC that shows student SSNs to users without FLS on the field. Diagnose and fix.

**Diagnosis:** the `@AuraEnabled` controller queries `SSN__c` in system mode (FLS not enforced) and returns full sObjects. The LWC displays whatever the controller returns. `with sharing` was present, but that only controls records.

**Fix:**
1. Change the query to `WITH USER_MODE` (throws if no FLS), or `stripInaccessible(AccessType.READABLE, ...)` (silently removes it) depending on the UX.
2. Return a DTO. Include SSN only if accessible, and consider masking (last 4 digits) for those who can see it.
3. Audit **all** controllers for the same pattern with Code Analyzer (`ApexCRUDViolation`) and a selector-layer refactor.
4. Add tests running as a user without the field permission.
5. Consider **Shield Platform Encryption** for the field at rest plus **Event Monitoring** to check whether data was accessed (if licensed). Raise an incident per company policy.

**Tie to your experience:** this mirrors your 20+ controller FLS work. Describe the inventory → pattern → refactor → CI enforcement approach.

---

### Q62. [Advanced] Scenario: your Data Cloud sync batch runs `without sharing` and as system mode. A reviewer asks you to justify it. What do you say?

- The batch is a **system integration process**, not acting on behalf of an interactive user. It must read and update all records in scope regardless of sharing so the orgs stay consistent.
- It runs as a **dedicated integration user** with a **least-privilege permission set** (only the objects/fields it syncs).
- It doesn't expose data to any UI; outputs go only to the target org via Named Credentials.
- Elevated logic is **contained** in the batch and its service classes; user-facing controllers remain `with sharing` + user mode.
- **Audit trail:** sync logs, Field History on key fields, and job monitoring.
- Document the justification in code comments and the security-review false-positive document.

---

### Q63. [Advanced] Scenario: design secure handling of a Zoho webhook that updates Salesforce Leads.

1. **Endpoint:** Apex REST class exposed through an **Experience Cloud site / Salesforce Site** (public, so guest user) or, better, require **OAuth** from Zoho if it supports it. With a public site, the guest user context applies, so the class must be minimal.
2. **Authenticity:** verify the **HMAC signature** (`Crypto.generateMac('hmacSHA256', ...)`) using a shared secret stored in a **protected** location (Named Credential/External Credential custom parameter is not readable from Apex, so for verification secrets use protected custom metadata in a managed package, or an encrypted field with tightly restricted access; acknowledge the trade-off). Check a **timestamp** to prevent replays.
3. **Minimal guest permissions:** the webhook only **publishes a platform event** or enqueues work. The guest user has create access only on the event, no Lead access.
4. **Processing:** a platform-event trigger running as a configured integration user (`PlatformEventSubscriberConfig`) performs Lead upserts by **External ID** with validation and idempotency.
5. **Input validation:** JSON schema checks, field length limits, allow-listed fields, no dynamic SOQL with payload values.
6. **Responses:** quick `202 Accepted` with no internal details. Errors are logged, not echoed.
7. **Monitoring:** log rejected signatures; alert on spikes.

```apex
public class WebhookVerifier {
    public static Boolean isValid(String body, String signatureB64) {
        if (String.isBlank(signatureB64)) return false;
        Blob secret = Blob.valueOf(Webhook_Config__mdt.getInstance('Zoho').Secret__c); // protected CMDT in a managed package
        String expected = EncodingUtil.base64Encode(
            Crypto.generateMac('hmacSHA256', Blob.valueOf(body), secret)
        );
        return constantTimeEquals(expected, signatureB64);
    }

    // Avoid early-exit string comparison (timing side channel)
    private static Boolean constantTimeEquals(String a, String b) {
        if (a.length() != b.length()) return false;
        Integer result = 0;
        for (Integer i = 0; i < a.length(); i++) {
            result |= a.charAt(i) ^ b.charAt(i);
        }
        return result == 0;
    }
}
```

**Interview tip:** Mentioning replay protection, idempotency, and least-privilege guest access separates a 3+ year answer from a 1-year answer.

---

*Reminder: confirm version-dependent features (`WITH USER_MODE` API version, `AccessLevel.withPermissionSetId`, External Credential options, LWS for Aura, Code Analyzer v5) against current release notes before quoting specifics.*
