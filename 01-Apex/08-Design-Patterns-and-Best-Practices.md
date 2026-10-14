# Apex Design Patterns & Best Practices: Interview Q&A (3+ Years Level)

Interview questions on how to structure Apex for scale and maintainability, covering enterprise patterns, GoF patterns, SOLID, logging, integration patterns and code review, with full code examples.

## Table of Contents

1. [Architecture and Separation of Concerns](#1-architecture-and-separation-of-concerns) (Q1–Q4)
2. [Apex Enterprise Patterns: Service, Selector, Domain, Unit of Work](#2-apex-enterprise-patterns-service-selector-domain-unit-of-work) (Q5–Q13)
3. [Classic Design Patterns in Apex](#3-classic-design-patterns-in-apex) (Q14–Q25)
4. [Dependency Injection](#4-dependency-injection) (Q26–Q29)
5. [Error Handling and Logging Framework](#5-error-handling-and-logging-framework) (Q30–Q34)
6. [SOLID in Apex](#6-solid-in-apex) (Q35–Q40)
7. [Clean Code, Naming and Configuration](#7-clean-code-naming-and-configuration) (Q41–Q46)
8. [Integration Patterns](#8-integration-patterns) (Q47–Q53)
9. [Code Review Checklist and Anti-Patterns](#9-code-review-checklist-and-anti-patterns) (Q54–Q60)

---

## 1. Architecture and Separation of Concerns

### Q1. [Intermediate] Why do design patterns matter in Apex, compared with other languages?

Apex has constraints that make structure more important than in most languages:

- **Governor limits.** Code must be bulkified, with SOQL and DML outside loops. Patterns like Selector and Unit of Work centralize queries and DML, so bulkification is enforced by design.
- **Multiple entry points.** Triggers, LWC/Aura controllers, REST resources, batch jobs, flows (invocables), platform event subscribers and schedulers. Business logic must be reusable across all of them, so it can't live inside a trigger or controller.
- **Shared multi-tenant transaction.** Triggers, flows and validation rules all run in one transaction, so predictable ordering and recursion control matter.
- **Mandatory testing.** Testable design (dependency injection, mocks) reduces brittle DML-heavy tests.
- **Security.** Centralizing queries in selectors makes consistent `WITH USER_MODE` enforcement possible.

**Interview tip:** Frame patterns as tools for **governor-limit safety, reuse across entry points, testability and security**, not just "clean code".

---

### Q2. [Intermediate] What is separation of concerns, and what layers do you use in a Salesforce codebase?

Separation of concerns means each class has one kind of responsibility. A typical layering, based on Martin Fowler's enterprise patterns as popularized for Salesforce by Andrew Fawcett's *Salesforce Lightning Platform Enterprise Architecture*:

| Layer | Responsibility | Examples |
|---|---|---|
| **Entry points / controllers** | Receive input, call a service, translate errors | Trigger, `@AuraEnabled` controller, `@RestResource`, Batch, Invocable |
| **Service** | Business processes and use cases; transaction boundaries | `EnrollmentService.enroll()` |
| **Domain** | Object-specific behavior and validation on a set of records | `Students.onBeforeInsert()`, `ProgramEnrollments.validateCapacity()` |
| **Selector** | All SOQL for an object; field lists; security mode | `StudentsSelector.selectById()` |
| **Unit of Work** | Collects DML and commits it in the right order, in one transaction | `fflib_SObjectUnitOfWork` |
| **Integration / Gateway** | External callouts | `ZohoCrmClient` |

```
LWC → StudentPortalController ─┐
Trigger → StudentTriggerHandler ├─→ EnrollmentService ─→ Domain (ProgramEnrollments)
Batch → EnrollmentSyncBatch    ─┘          │             Selector (EnrollmentsSelector)
                                            └─→ Unit of Work ─→ DB
```

**Tie to your experience:** "In our Education Cloud implementation, the same enrollment logic was triggered from an LWC portal, an `IndividualApplication` trigger, and a nightly sync batch. Putting it in one service meant one place to fix bugs and one set of tests."

---

### Q3. [Intermediate] What is fflib, and should every project use it?

**fflib** means the open-source libraries `fflib-apex-common` and `fflib-apex-mocks`, from the Apex Enterprise Patterns open-source project. They provide:

- `fflib_SObjectDomain` / `fflib_SObjects`: Domain base classes with trigger handling.
- `fflib_SObjectSelector` / `fflib_QueryFactory`: Selector base and fluent query builder, with field set and security support.
- `fflib_SObjectUnitOfWork`: Unit of Work.
- `fflib_Application`: factories for Service, Selector, Domain and UnitOfWork, which enable DI and mocking.
- `fflib_ApexMocks`: a Mockito-style mocking framework (built on the Stub API).

Should every project use it? Not necessarily:

| Use fflib when | Avoid or go lighter when |
|---|---|
| Large, long-lived codebase with several teams | Small org, few classes |
| ISV / managed package | Team unfamiliar with it and no time to learn |
| Heavy unit testing with mocks | Mostly declarative org with a few triggers |

Many teams adopt **lightweight versions** of the same ideas, with their own simple selectors, services and UoW. Interviewers care that you understand the **concepts**.

---

### Q4. [Intermediate] What should and shouldn't be in a trigger?

A trigger should contain **no logic**, only delegation. One trigger per object, covering all events:

```apex
trigger ContactTrigger on Contact (
    before insert, before update, before delete,
    after insert, after update, after delete, after undelete) {
    new ContactTriggerHandler().run();
}
```

Why:

- With multiple triggers on one object, **execution order isn't guaranteed**.
- Logic in triggers can't be reused or unit tested easily.
- A handler allows bypass, recursion control and consistent ordering.

The trigger handler framework is covered in Q25.

---

## 2. Apex Enterprise Patterns: Service, Selector, Domain, Unit of Work

### Q5. [Intermediate] What is the Service layer? Show a well-designed service.

The Service layer contains **business processes** in a way that's **agnostic of the caller**. Characteristics:

- **Bulkified signatures**: accept collections (`Set<Id>`, `List<SObject>`), never a single record.
- **Stateless** static methods, or instance methods behind an interface for DI.
- **Owns the transaction**: calls domain logic, uses selectors, commits a Unit of Work, and handles savepoints when needed.
- **Throws meaningful custom exceptions**. It doesn't catch and swallow errors, and it isn't UI-aware. No `AuraHandledException` here.
- **Security**: declared `with sharing` and uses user-mode data access, unless it's an intentional system process.

```apex
public with sharing class EnrollmentService {

    public class EnrollmentException extends Exception {}

    // Bulk API: enroll many learners into one course offering
    public static List<CourseOfferingParticipant> enroll(Id courseOfferingId, Set<Id> learnerIds) {
        if (courseOfferingId == null || learnerIds == null || learnerIds.isEmpty()) {
            throw new EnrollmentException('Course offering and at least one learner are required');
        }

        CourseOffering offering = CourseOfferingsSelector.newInstance()
            .selectByIdWithCapacity(new Set<Id>{ courseOfferingId })[0];

        Integer seatsLeft = CourseOfferings.seatsRemaining(offering);
        if (learnerIds.size() > seatsLeft) {
            throw new EnrollmentException('Only ' + seatsLeft + ' seats remain');
        }

        Set<Id> alreadyEnrolled = ParticipantsSelector.newInstance()
            .selectLearnerIdsByOffering(courseOfferingId);

        List<CourseOfferingParticipant> toInsert = new List<CourseOfferingParticipant>();
        for (Id learnerId : learnerIds) {
            if (alreadyEnrolled.contains(learnerId)) { continue; } // idempotent
            toInsert.add(new CourseOfferingParticipant(
                CourseOfferingId = courseOfferingId,
                ParticipantContactId = learnerId,
                ParticipantStatus = 'Enrolled'));   // verify field and picklist names in your org
        }

        UnitOfWork uow = new UnitOfWork(new List<SObjectType>{ CourseOfferingParticipant.SObjectType });
        uow.registerNew(toInsert);
        uow.commitWork();
        return toInsert;
    }
}
```

The controller stays thin:

```apex
public with sharing class EnrollmentController {
    @AuraEnabled
    public static Integer enrollLearners(Id offeringId, List<Id> learnerIds) {
        try {
            return EnrollmentService.enroll(offeringId, new Set<Id>(learnerIds)).size();
        } catch (EnrollmentService.EnrollmentException e) {
            throw newAuraError(e.getMessage());
        } catch (Exception e) {
            Logger.error('EnrollmentController.enrollLearners', e);
            throw newAuraError('Something went wrong. Reference logged.');
        }
    }

    private static AuraHandledException newAuraError(String msg) {
        AuraHandledException ex = new AuraHandledException(msg);
        ex.setMessage(msg);
        return ex;
    }
}
```

---

### Q6. [Intermediate] What is the Selector pattern? Implement one without fflib.

A Selector is the **single place for SOQL** on an object. Benefits:

- **Consistent field lists**, so you avoid `SObject row was retrieved via SOQL without querying the requested field`.
- **Consistent security**: user mode applied in one place.
- **Reuse** of queries instead of near-duplicates scattered around.
- **Mockability**, by returning an interface or using `newInstance()` with a test override.

```apex
public interface IStudentsSelector {
    List<Contact> selectById(Set<Id> ids);
    List<Contact> selectActiveByAccountIds(Set<Id> accountIds);
    Database.QueryLocator queryLocatorPendingSync();
}

public inherited sharing class StudentsSelector implements IStudentsSelector {

    @TestVisible
    private static IStudentsSelector mockInstance;

    public static IStudentsSelector newInstance() {
        return mockInstance != null ? mockInstance : new StudentsSelector();
    }

    private static final String BASE_FIELDS =
        'Id, FirstName, LastName, Email, AccountId, Status__c, Sync_Status__c, External_Student_Id__c';

    public List<Contact> selectById(Set<Id> ids) {
        return Database.queryWithBinds(
            'SELECT ' + BASE_FIELDS + ' FROM Contact WHERE Id IN :ids',
            new Map<String, Object>{ 'ids' => ids },
            AccessLevel.USER_MODE);
    }

    public List<Contact> selectActiveByAccountIds(Set<Id> accountIds) {
        return [
            SELECT Id, FirstName, LastName, Email, AccountId, Status__c
            FROM Contact
            WHERE AccountId IN :accountIds AND Status__c = 'Active'
            WITH USER_MODE
            ORDER BY LastName
        ];
    }

    // System-mode locator for a background sync job (documented, intentional)
    public Database.QueryLocator queryLocatorPendingSync() {
        return Database.getQueryLocator([
            SELECT Id, Email, External_Student_Id__c, Sync_Status__c
            FROM Contact WHERE Sync_Status__c = 'Pending'
        ]);
    }
}
```

`Database.queryWithBinds` (with a bind map) is available from Winter '23 and avoids string concatenation of user input, which prevents SOQL injection.

**Follow-up:** "Why `inherited sharing` on a selector?" The selector respects the caller's sharing context. Paired with explicit `USER_MODE` where needed, a system-mode batch and a user-facing controller can both reuse it safely.

---

### Q7. [Advanced] What is the Domain layer? How does it differ from a trigger handler?

The Domain layer wraps a **list of records of one SObject type** and contains logic intrinsic to that object: defaulting, validation, derived calculations, and behavior on change. A trigger handler is just a **dispatcher** for trigger events. In fflib, the domain class **is** the trigger handler (`fflib_SObjectDomain` has `onBeforeInsert`, `onValidate` and so on). Domain logic is also callable **outside triggers**, for example from a service that performs a calculation before saving.

```apex
public with sharing class ProgramEnrollments {
    private List<ProgramEnrollment> records;

    public ProgramEnrollments(List<ProgramEnrollment> records) { this.records = records; }

    // Defaulting
    public void applyDefaults() {
        for (ProgramEnrollment pe : records) {
            if (pe.Status == null) { pe.Status = 'Pending'; }
        }
    }

    // Validation: adds errors instead of throwing, so valid records still save
    public void validate() {
        for (ProgramEnrollment pe : records) {
            if (pe.LearnerContactId == null) {
                pe.addError('A learner is required for a program enrollment.');
            }
        }
    }

    // Behavior on change
    public List<ProgramEnrollment> getNewlyActivated(Map<Id, ProgramEnrollment> oldMap) {
        List<ProgramEnrollment> result = new List<ProgramEnrollment>();
        for (ProgramEnrollment pe : records) {
            ProgramEnrollment old = oldMap?.get(pe.Id);
            if (pe.Status == 'Active' && (old == null || old.Status != 'Active')) {
                result.add(pe);
            }
        }
        return result;
    }
}
```

fflib-style domain (for reference):

```apex
public with sharing class Students extends fflib_SObjectDomain {
    public Students(List<Contact> records) { super(records); }

    public override void onApplyDefaults() {
        for (Contact c : (List<Contact>) Records) {
            if (c.Status__c == null) { c.Status__c = 'Prospect'; }
        }
    }

    public override void onValidate() {
        for (Contact c : (List<Contact>) Records) {
            if (String.isBlank(c.Email)) { c.Email.addError('Email is required for students'); }
        }
    }

    public class Constructor implements fflib_SObjectDomain.IConstructable {
        public fflib_SObjectDomain construct(List<SObject> records) { return new Students(records); }
    }
}

// Trigger
trigger ContactTrigger on Contact (before insert, before update, after insert, after update) {
    fflib_SObjectDomain.triggerHandler(Students.class);
}
```

Newer versions of fflib-apex-common also offer `fflib_SObjects`/`fflib_Domain` for domain logic that isn't tied to triggers. The exact base classes vary by library version.

---

### Q8. [Intermediate] What problem does the Unit of Work pattern solve?

Without a Unit of Work, services do DML **as they go**, which leads to:

- Many DML statements: a risk to the limit of 150, and more trigger executions.
- **Wrong ordering** of parents and children, plus manual Id wiring (insert parent, then set child FK, then insert child).
- **Partial commits** when a later step fails, unless you use savepoints carefully.
- DML scattered everywhere, which makes it hard to test or mock.

A Unit of Work **registers** new, dirty and deleted records during the business logic, then **commits once**:

- One DML per SObject type per operation
- Inserts in **dependency order**, resolving parent Ids into child lookup fields
- Wrapped in a **savepoint**, rolled back entirely if any step fails

---

### Q9. [Advanced] Implement a simplified Unit of Work yourself.

```apex
public inherited sharing class UnitOfWork {

    public class UnitOfWorkException extends Exception {}

    private List<SObjectType> orderedTypes;
    private Map<SObjectType, List<SObject>> newRecords = new Map<SObjectType, List<SObject>>();
    private Map<SObjectType, Map<Id, SObject>> dirtyRecords = new Map<SObjectType, Map<Id, SObject>>();
    private Map<SObjectType, Map<Id, SObject>> deletedRecords = new Map<SObjectType, Map<Id, SObject>>();
    private List<Relationship> relationships = new List<Relationship>();
    private AccessLevel accessLevel;

    // Parent types must come before child types
    public UnitOfWork(List<SObjectType> orderedTypes) {
        this(orderedTypes, AccessLevel.USER_MODE);
    }

    public UnitOfWork(List<SObjectType> orderedTypes, AccessLevel accessLevel) {
        this.orderedTypes = orderedTypes;
        this.accessLevel = accessLevel;
        for (SObjectType t : orderedTypes) {
            newRecords.put(t, new List<SObject>());
            dirtyRecords.put(t, new Map<Id, SObject>());
            deletedRecords.put(t, new Map<Id, SObject>());
        }
    }

    // ---------- Registration ----------
    public void registerNew(SObject record) {
        if (record.Id != null) { throw new UnitOfWorkException('New records must not have an Id'); }
        typeList(newRecords, record).add(record);
    }

    public void registerNew(List<SObject> records) {
        for (SObject r : records) { registerNew(r); }
    }

    public void registerNew(SObject record, SObjectField relatedToParentField, SObject parent) {
        registerNew(record);
        registerRelationship(record, relatedToParentField, parent);
    }

    public void registerRelationship(SObject record, SObjectField field, SObject parent) {
        relationships.add(new Relationship(record, field, parent));
    }

    public void registerDirty(SObject record) {
        if (record.Id == null) { throw new UnitOfWorkException('Dirty records must have an Id'); }
        typeMap(dirtyRecords, record).put(record.Id, record); // de-duplicates by Id
    }

    public void registerDeleted(SObject record) {
        if (record.Id == null) { throw new UnitOfWorkException('Deleted records must have an Id'); }
        typeMap(deletedRecords, record).put(record.Id, record);
    }

    // ---------- Commit ----------
    public void commitWork() {
        Savepoint sp = Database.setSavepoint();
        try {
            // Inserts in parent -> child order, resolving relationships after each type
            for (SObjectType t : orderedTypes) {
                resolveRelationshipsFor(t);
                if (!newRecords.get(t).isEmpty()) {
                    Database.insert(newRecords.get(t), true, accessLevel);
                }
            }
            for (SObjectType t : orderedTypes) {
                if (!dirtyRecords.get(t).isEmpty()) {
                    Database.update(dirtyRecords.get(t).values(), true, accessLevel);
                }
            }
            // Deletes in reverse order: children before parents
            for (Integer i = orderedTypes.size() - 1; i >= 0; i--) {
                SObjectType t = orderedTypes[i];
                if (!deletedRecords.get(t).isEmpty()) {
                    Database.delete(deletedRecords.get(t).values(), true, accessLevel);
                }
            }
        } catch (Exception e) {
            Database.rollback(sp);
            throw e;
        }
    }

    // ---------- Internals ----------
    private void resolveRelationshipsFor(SObjectType childType) {
        for (Relationship r : relationships) {
            if (r.record.getSObjectType() == childType) {
                r.record.put(r.field, r.parent.Id); // parent was inserted earlier in the loop
            }
        }
    }

    private List<SObject> typeList(Map<SObjectType, List<SObject>> m, SObject r) {
        SObjectType t = r.getSObjectType();
        if (!m.containsKey(t)) { throw new UnitOfWorkException('Type not registered: ' + t); }
        return m.get(t);
    }

    private Map<Id, SObject> typeMap(Map<SObjectType, Map<Id, SObject>> m, SObject r) {
        SObjectType t = r.getSObjectType();
        if (!m.containsKey(t)) { throw new UnitOfWorkException('Type not registered: ' + t); }
        return m.get(t);
    }

    private class Relationship {
        SObject record; SObjectField field; SObject parent;
        Relationship(SObject record, SObjectField field, SObject parent) {
            this.record = record; this.field = field; this.parent = parent;
        }
    }
}
```

Usage:

```apex
UnitOfWork uow = new UnitOfWork(new List<SObjectType>{
    Account.SObjectType, Contact.SObjectType, ProgramEnrollment.SObjectType });

Account household = new Account(Name = 'Rao Household');
uow.registerNew(household);

Contact learner = new Contact(LastName = 'Rao');
uow.registerNew(learner, Contact.AccountId, household);

uow.commitWork(); // 2 DML statements, parent Id wired automatically, all-or-nothing
```

Production-grade UoWs add more: DML via an injectable `IDML` interface (so tests can mock it), email and event registration, and handling of self-referencing relationships.

---

### Q10. [Intermediate] How do you use `fflib_SObjectUnitOfWork`?

```apex
fflib_ISObjectUnitOfWork uow = new fflib_SObjectUnitOfWork(
    new List<SObjectType>{ Account.SObjectType, Contact.SObjectType, Task.SObjectType });

Account school = new Account(Name = 'Riverside High');
uow.registerNew(school);

for (Integer i = 0; i < 3; i++) {
    Contact c = new Contact(LastName = 'Learner ' + i);
    uow.registerNew(c, Contact.AccountId, school);       // relationship resolved at commit

    Task t = new Task(Subject = 'Orientation call');
    uow.registerNew(t);
    uow.registerRelationship(t, Task.WhoId, c);
}

Contact existing = [SELECT Id FROM Contact WHERE Email = 'x@example.test' LIMIT 1];
existing.Status__c = 'Alumni';
uow.registerDirty(existing);

uow.commitWork();   // savepoint; inserts in type order; rollback on any failure
```

Points worth mentioning:

- The type order in the constructor determines insert order.
- `registerDirty` with the same record twice merges the changes.
- Newer versions support `registerUpsert`, `registerEmail`, and registering platform events to publish before the transaction, after success, or after failure (`registerPublishAfterSuccessTransaction` and similar). Check the version you have installed.
- Combined with `fflib_Application.UnitOfWorkFactory`, tests can swap in a mock UoW and **verify** registrations without DML.

---

### Q11. [Advanced] What is the `fflib_Application` class, and how does it enable dependency injection?

You define a single `Application` class with factories that map interfaces to implementations:

```apex
public class Application {

    public static final fflib_Application.UnitOfWorkFactory UnitOfWork =
        new fflib_Application.UnitOfWorkFactory(new List<SObjectType>{
            Account.SObjectType, Contact.SObjectType, ProgramEnrollment.SObjectType });

    public static final fflib_Application.ServiceFactory Service =
        new fflib_Application.ServiceFactory(new Map<Type, Type>{
            IEnrollmentService.class => EnrollmentServiceImpl.class });

    public static final fflib_Application.SelectorFactory Selector =
        new fflib_Application.SelectorFactory(new Map<SObjectType, Type>{
            Contact.SObjectType => StudentsSelector.class,
            ProgramEnrollment.SObjectType => EnrollmentsSelector.class });

    public static final fflib_Application.DomainFactory Domain =
        new fflib_Application.DomainFactory(Application.Selector, new Map<SObjectType, Type>{
            Contact.SObjectType => Students.Constructor.class });
}

// Service facade
public with sharing class EnrollmentService {
    public static void enroll(Set<Id> learnerIds, Id programId) {
        service().enroll(learnerIds, programId);
    }
    private static IEnrollmentService service() {
        return (IEnrollmentService) Application.Service.newInstance(IEnrollmentService.class);
    }
}

// In tests
Application.Service.setMock(IEnrollmentService.class, mockService);
Application.Selector.setMock(mockSelector);
Application.UnitOfWork.setMock(mockUow);
```

Each layer asks the factory for its collaborators, and tests replace them with ApexMocks. This is **service locator** style DI.

---

### Q12. [Intermediate] Where should validation live: validation rules, before-trigger domain logic, or a service?

| Rule type | Best place |
|---|---|
| Simple, single-record, field-level ("Email required when Status = Active") | **Validation rule.** Declarative, admin-maintainable, applies to all entry points. |
| Needs queries or cross-record data ("no more than N active enrollments per learner") | **Domain `onValidate`** in a before trigger (bulkified) |
| Process-specific ("can't enroll during the add/drop freeze from this portal action") | **Service** method precondition |

Validation inside the domain uses `record.addError()` so that partial success with `Database.insert(records, false)` works. Services throw exceptions for whole-request failures.

---

### Q13. [Advanced] How do you decide whether to use full enterprise patterns or something lighter?

Talk about **trade-offs**:

- **Cost:** more classes, indirection, and onboarding time.
- **Benefit:** consistency, testability and parallel team development.
- A pragmatic middle ground: **trigger handler + service + selector** for every object, with a UoW only where multi-object writes happen, and interfaces only where you need mocking (integrations, complex selectors).

**Tie to your experience:** "For the Data Cloud multi-org sync, we had a clear separation: selectors for the `QueryLocator`, a service per sync direction, an integration client for the API, and a logging layer. We didn't adopt full fflib, but the same boundaries made it possible to process 500K+ records safely and test each piece with mocks."

---

## 3. Classic Design Patterns in Apex

### Q14. [Intermediate] Implement a Singleton in Apex. What's the scope of a "singleton" in Apex?

A Singleton guarantees **one instance per transaction**. In Apex, static variables live only for the duration of **one transaction**. They're not shared across users, requests or async jobs (each async job is its own transaction).

Use cases: caching describe results, config loaded from CMDT, a logger buffer, record type maps.

```apex
public with sharing class AppConfig {

    private static AppConfig instance;      // per-transaction static

    public final Map<String, Id> recordTypeIdsByDevName;
    public final Integration_Settings__c settings;

    // Private constructor prevents "new AppConfig()" elsewhere
    private AppConfig() {
        recordTypeIdsByDevName = new Map<String, Id>();
        for (Schema.RecordTypeInfo rti :
                Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().values()) {
            recordTypeIdsByDevName.put(rti.getDeveloperName(), rti.getRecordTypeId());
        }
        settings = Integration_Settings__c.getOrgDefaults();
    }

    // Lazy initialization
    public static AppConfig getInstance() {
        if (instance == null) {
            instance = new AppConfig();
        }
        return instance;
    }
}

// Usage: describe calls run once per transaction
Id studentRtId = AppConfig.getInstance().recordTypeIdsByDevName.get('Student');
```

Alternative syntax with a lazy static property:

```apex
public class RecordTypes {
    public static Map<String, Id> contactByDevName {
        get {
            if (contactByDevName == null) {
                contactByDevName = new Map<String, Id>();
                for (Schema.RecordTypeInfo rti :
                        Contact.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().values()) {
                    contactByDevName.put(rti.getDeveloperName(), rti.getRecordTypeId());
                }
            }
            return contactByDevName;
        }
        private set;
    }
}
```

**Follow-up:** "How do you cache across transactions?" Use **Platform Cache** (Org or Session cache partitions), with a `Cache.CacheBuilder` implementation for read-through caching. Custom settings and CMDT accessors are already cached by the platform.

---

### Q15. [Advanced] What are the pitfalls of Singletons and static state in Apex?

- **Batch Apex:** statics reset between `execute` calls, because each chunk is its own transaction. Use `Database.Stateful` to keep instance member state.
- **Trigger recursion with static flags:** a static Boolean that blocks re-entry also blocks the **second 200-record chunk** in the same transaction. Track processed Ids instead.
- **Tests:** statics persist within one test method across the setup and act phases, which can hide bugs. They reset between test methods.
- **Thread safety** isn't a concern, because Apex transactions are single-threaded.
- **Hidden dependencies:** global access makes code harder to test. Provide a `@TestVisible` reset or setter.

---

### Q16. [Intermediate] Explain the Factory pattern with an Apex example.

A Factory **encapsulates object creation**. Callers ask for "a payment gateway for this country" rather than calling `new StripeGateway()`.

```apex
public interface INotificationSender {
    void send(List<Notification> notifications);
}

public class EmailSender implements INotificationSender {
    public void send(List<Notification> notifications) { /* Messaging.sendEmail bulk */ }
}
public class SmsSender implements INotificationSender {
    public void send(List<Notification> notifications) { /* callout to SMS gateway */ }
}
public class PushSender implements INotificationSender {
    public void send(List<Notification> notifications) { /* Messaging.CustomNotification */ }
}

public class NotificationSenderFactory {
    public class UnsupportedChannelException extends Exception {}

    public static INotificationSender create(String channel) {
        switch on channel {
            when 'EMAIL' { return new EmailSender(); }
            when 'SMS'   { return new SmsSender(); }
            when 'PUSH'  { return new PushSender(); }
            when else    { throw new UnsupportedChannelException('Unsupported channel: ' + channel); }
        }
    }
}

// Caller
NotificationSenderFactory.create(learner.Preferred_Channel__c).send(notifications);
```

The **open/closed** improvement is to replace the `switch` with a CMDT-driven `Type.forName` lookup (Q17). Then adding a channel needs no change to the factory.

---

### Q17. [Advanced] Implement the Strategy pattern where custom metadata chooses the implementation via `Type.forName`.

**Strategy** defines a family of interchangeable algorithms behind one interface. With CMDT plus `Type.forName`, admins or deployments can switch algorithms **without code changes**.

Scenario: GPA or grade calculation differs per institution or program (US 4.0 scale, Indian 10-point CGPA, percentage).

Custom metadata `Grading_Strategy__mdt` has these fields:

- `DeveloperName` (for example `CBSE_CGPA`)
- `Apex_Class__c` (Text): `CgpaGradingStrategy`
- `Active__c` (Checkbox)

```apex
// ---------- Strategy interface ----------
public interface IGradingStrategy {
    Decimal calculate(List<Course_Grade__c> grades);
    String getScaleLabel();
}

// ---------- Concrete strategies ----------
public class FourPointGradingStrategy implements IGradingStrategy {
    public Decimal calculate(List<Course_Grade__c> grades) {
        Decimal points = 0, credits = 0;
        for (Course_Grade__c g : grades) {
            points += g.Grade_Points__c * g.Credits__c;
            credits += g.Credits__c;
        }
        return credits == 0 ? 0 : (points / credits).setScale(2);
    }
    public String getScaleLabel() { return 'GPA (4.0)'; }
}

public class CgpaGradingStrategy implements IGradingStrategy {
    public Decimal calculate(List<Course_Grade__c> grades) {
        Decimal total = 0, credits = 0;
        for (Course_Grade__c g : grades) {
            total += g.Grade_Points_10__c * g.Credits__c;
            credits += g.Credits__c;
        }
        return credits == 0 ? 0 : (total / credits).setScale(2);
    }
    public String getScaleLabel() { return 'CGPA (10)'; }
}

// ---------- Resolver (Factory + Strategy) ----------
public with sharing class GradingStrategyResolver {

    public class StrategyNotFoundException extends Exception {}

    private static Map<String, IGradingStrategy> cache = new Map<String, IGradingStrategy>();

    public static IGradingStrategy resolve(String strategyDevName) {
        if (cache.containsKey(strategyDevName)) { return cache.get(strategyDevName); }

        Grading_Strategy__mdt config = Grading_Strategy__mdt.getInstance(strategyDevName); // no SOQL
        if (config == null || !config.Active__c) {
            throw new StrategyNotFoundException('No active grading strategy: ' + strategyDevName);
        }

        Type t = Type.forName(config.Apex_Class__c);
        if (t == null) {
            throw new StrategyNotFoundException('Apex class not found: ' + config.Apex_Class__c);
        }

        Object instance = t.newInstance(); // needs a public no-arg constructor
        if (!(instance instanceof IGradingStrategy)) {
            throw new StrategyNotFoundException(config.Apex_Class__c + ' does not implement IGradingStrategy');
        }

        cache.put(strategyDevName, (IGradingStrategy) instance);
        return (IGradingStrategy) instance;
    }
}

// ---------- Context (uses the strategy) ----------
public with sharing class TranscriptService {
    public static Decimal calculateFor(Id learnerId, String gradingScheme) {
        List<Course_Grade__c> grades = [
            SELECT Credits__c, Grade_Points__c, Grade_Points_10__c
            FROM Course_Grade__c WHERE Learner__c = :learnerId WITH USER_MODE];
        return GradingStrategyResolver.resolve(gradingScheme).calculate(grades);
    }
}
```

Key points:

- `Type.forName(String fullyQualifiedName)` returns `null` if the class doesn't exist. `Type.forName(namespace, name)` is used for namespaced classes.
- `newInstance()` requires an accessible no-arg constructor. Pass configuration in after construction, for example with an `init(Map<String,Object>)` method.
- Validate with `instanceof` to give a clear error, rather than a cryptic `TypeException`.
- `getInstance()`/`getAll()` on custom metadata types don't consume SOQL queries (Spring '21+).
- Testing: inject a strategy directly, or test the resolver with a test-only implementing class.

**Interview tip:** This is the most-asked "design pattern in Apex" question. Mention **open/closed**: new institution, new class, new CMDT record, and no change to existing code.

---

### Q18. [Advanced] Implement the Decorator pattern in Apex.

A **Decorator** adds behavior to an object **by wrapping it** with the same interface, without modifying it. A natural use is to add logging, retry or caching around an integration client.

```apex
public interface IZohoClient {
    HttpResponse send(HttpRequest req);
}

// Core implementation
public class ZohoHttpClient implements IZohoClient {
    public HttpResponse send(HttpRequest req) {
        return new Http().send(req);
    }
}

// Decorator 1: logging
public class LoggingZohoClient implements IZohoClient {
    private IZohoClient inner;
    public LoggingZohoClient(IZohoClient inner) { this.inner = inner; }

    public HttpResponse send(HttpRequest req) {
        Long start = System.currentTimeMillis();
        HttpResponse res = inner.send(req);
        Logger.info('Zoho ' + req.getMethod() + ' ' + req.getEndpoint() +
                    ' -> ' + res.getStatusCode() + ' in ' + (System.currentTimeMillis() - start) + 'ms');
        return res;
    }
}

// Decorator 2: retry on 5xx or 429 (synchronous retry, bounded)
public class RetryingZohoClient implements IZohoClient {
    private IZohoClient inner;
    private Integer maxAttempts;
    public RetryingZohoClient(IZohoClient inner, Integer maxAttempts) {
        this.inner = inner; this.maxAttempts = maxAttempts;
    }

    public HttpResponse send(HttpRequest req) {
        HttpResponse res;
        for (Integer attempt = 1; attempt <= maxAttempts; attempt++) {
            res = inner.send(req);
            Integer code = res.getStatusCode();
            if (code < 500 && code != 429) { return res; }
        }
        return res;
    }
}

// Compose: retry(logging(core))
IZohoClient client = new RetryingZohoClient(new LoggingZohoClient(new ZohoHttpClient()), 3);
```

Each callout counts toward the 100-callout limit and the cumulative 120-second timeout per transaction. Synchronous retries can't sleep, so for real backoff, re-enqueue asynchronously (Q50).

---

### Q19. [Intermediate] What is the Facade pattern? Give an integration facade example.

A **Facade** provides a **simple interface over a complex subsystem**. Callers say `ZohoIntegration.syncLearners(ids)` and don't need to know about authentication, mapping, pagination, callouts, logging or the sync status updates.

```apex
public with sharing class ZohoIntegrationFacade {

    // Single, simple entry point for triggers, batches, and LWCs
    public static SyncResult syncLearners(Set<Id> contactIds) {
        List<Contact> learners = StudentsSelector.newInstance().selectById(contactIds);  // Selector
        List<ZohoContactDto> payload = ZohoMapper.toZoho(learners);                     // Mapping
        ZohoApiResponse response = ZohoApiClient.upsertContacts(payload);               // Callout
        SyncResult result = ZohoResponseHandler.apply(learners, response);              // Status update
        IntegrationLogger.log('ZohoSync', result);                                       // Logging
        return result;
    }

    public class SyncResult {
        public Integer succeeded = 0;
        public Integer failed = 0;
        public List<String> errors = new List<String>();
    }
}
```

**Tie to your experience:** "Our Zoho integration had a facade like this. The trigger-fired queueable, the nightly batch and the 'Sync now' button in LWC all called the same facade method, so mapping and error handling were consistent."

---

### Q20. [Intermediate] Implement the Builder pattern in Apex (for example, an HTTP request or a complex record).

A **Builder** constructs complex objects step by step with a fluent API. It's great for HTTP requests, dynamic queries and test data.

```apex
public class HttpRequestBuilder {
    private HttpRequest req = new HttpRequest();
    private Map<String, String> queryParams = new Map<String, String>();
    private String baseEndpoint;

    public HttpRequestBuilder namedCredential(String ncName, String path) {
        baseEndpoint = 'callout:' + ncName + path;
        return this;
    }
    public HttpRequestBuilder method(String m) { req.setMethod(m); return this; }
    public HttpRequestBuilder header(String k, String v) { req.setHeader(k, v); return this; }
    public HttpRequestBuilder param(String k, String v) { queryParams.put(k, v); return this; }
    public HttpRequestBuilder jsonBody(Object body) {
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body, true)); // suppress nulls
        return this;
    }
    public HttpRequestBuilder timeoutMs(Integer ms) { req.setTimeout(ms); return this; }

    public HttpRequest build() {
        String endpoint = baseEndpoint;
        if (!queryParams.isEmpty()) {
            List<String> parts = new List<String>();
            for (String k : queryParams.keySet()) {
                parts.add(EncodingUtil.urlEncode(k, 'UTF-8') + '=' +
                          EncodingUtil.urlEncode(queryParams.get(k), 'UTF-8'));
            }
            endpoint += '?' + String.join(parts, '&');
        }
        req.setEndpoint(endpoint);
        return req;
    }
}

HttpRequest req = new HttpRequestBuilder()
    .namedCredential('Zoho_CRM', '/crm/v2/Contacts/search')
    .method('GET')
    .param('email', 'learner@example.test')
    .header('Accept', 'application/json')
    .timeoutMs(20000)
    .build();
```

---

### Q21. [Intermediate] Explain the Template Method pattern with an Apex example.

**Template Method** defines the **skeleton of an algorithm** in a base class and lets subclasses override specific steps. In Apex, use `abstract`/`virtual` classes.

Example: all sync batches share the same flow (query, transform, send, record results, log) but differ in object and mapping.

```apex
public abstract class BaseSyncBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {

    protected Integer successCount = 0;
    protected Integer failureCount = 0;

    // ----- Template steps for subclasses -----
    protected abstract String getQuery();
    protected abstract List<Object> transform(List<SObject> scope);
    protected abstract List<Boolean> send(List<Object> payload);   // one result per record
    protected virtual String getProcessName() { return String.valueOf(this).substringBefore(':'); }

    // ----- Template method: fixed algorithm -----
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(getQuery());
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        List<Boolean> results = send(transform(scope));
        for (Integer i = 0; i < scope.size(); i++) {
            Boolean ok = results[i];
            scope[i].put('Sync_Status__c', ok ? 'Synced' : 'Failed');
            if (ok) { successCount++; } else { failureCount++; }
        }
        Database.update(scope, false);
    }

    public void finish(Database.BatchableContext bc) {
        IntegrationLogger.logSummary(getProcessName(), successCount, failureCount, bc.getJobId());
    }
}

public class LearnerSyncBatch extends BaseSyncBatch {
    protected override String getQuery() {
        return 'SELECT Id, Email, LastName, Sync_Status__c FROM Contact WHERE Sync_Status__c = \'Pending\'';
    }
    protected override List<Object> transform(List<SObject> scope) {
        return LearnerMapper.toTargetOrg((List<Contact>) scope);
    }
    protected override List<Boolean> send(List<Object> payload) {
        return TargetOrgClient.upsertLearners(payload);
    }
}
```

**Tie to your experience:** "Our Data Cloud multi-org sync had several objects syncing the same way. A base batch with template steps meant each new object was about 40 lines, and fixes to the shared logging or status logic applied everywhere."

---

### Q22. [Advanced] Implement the Observer pattern using Platform Events.

**Observer** means publishers notify subscribers without knowing who they are. In Salesforce, **Platform Events** are the native observer mechanism. Publishers fire events, and any number of subscribers (Apex triggers, flows, external CometD or Pub/Sub API clients) react independently.

```apex
// Event: Learner_Status_Changed__e
// Fields: Learner_Id__c (Text 18), Old_Status__c, New_Status__c
// Publish Behavior: Publish After Commit (only fire if the transaction succeeds)

// ---------- Publisher (domain/service) ----------
public with sharing class LearnerStatusPublisher {
    public static void publishChanges(List<Contact> newList, Map<Id, Contact> oldMap) {
        List<Learner_Status_Changed__e> events = new List<Learner_Status_Changed__e>();
        for (Contact c : newList) {
            Contact old = oldMap.get(c.Id);
            if (c.Status__c != old.Status__c) {
                events.add(new Learner_Status_Changed__e(
                    Learner_Id__c = c.Id,
                    Old_Status__c = old.Status__c,
                    New_Status__c = c.Status__c));
            }
        }
        if (events.isEmpty()) { return; }
        List<Database.SaveResult> results = EventBus.publish(events);
        for (Database.SaveResult sr : results) {
            if (!sr.isSuccess()) { Logger.error('Publish failed: ' + sr.getErrors()[0].getMessage()); }
        }
    }
}

// ---------- Subscriber 1: create advisor task ----------
trigger LearnerStatusChangedTrigger on Learner_Status_Changed__e (after insert) {
    LearnerStatusSubscribers.handle(Trigger.new);
}

public with sharing class LearnerStatusSubscribers {
    public static void handle(List<Learner_Status_Changed__e> events) {
        List<Task> tasks = new List<Task>();
        for (Learner_Status_Changed__e e : events) {
            if (e.New_Status__c == 'At Risk') {
                tasks.add(new Task(WhoId = e.Learner_Id__c, Subject = 'Reach out: learner at risk'));
            }
        }
        insert tasks;
        // Checkpoint for resumption if processing fails partway
        if (!events.isEmpty()) {
            EventBus.TriggerContext.currentContext().setResumeCheckpoint(events[events.size() - 1].ReplayId);
        }
    }
}
// Subscriber 2: a record-triggered/platform-event flow sending email
// Subscriber 3: external system via Pub/Sub API
```

Benefits: loose coupling, async processing in a separate transaction (with its own limits), and multiple independent subscribers. Considerations:

- Delivery is **at least once**, so make subscribers idempotent.
- Event triggers run as the **Automated Process** user by default. You can configure a running user with `PlatformEventSubscriberConfig`.
- Batch size defaults to up to 2,000 events per trigger execution, configurable via `PlatformEventSubscriberConfig`.
- Use `EventBus.RetryableException` to retry the batch (a limited number of times).

---

### Q23. [Intermediate] What is the Command pattern, and how does the `Callable` interface relate?

**Command** encapsulates a request as an object. The `System.Callable` interface provides a generic, loosely coupled entry point: `Object call(String action, Map<String, Object> args)`. It's useful for **cross-package** calls, where a base package invokes an extension without a compile-time dependency, and for dynamic dispatch from config.

```apex
public class EnrollmentCommands implements Callable {
    public Object call(String action, Map<String, Object> args) {
        switch on action {
            when 'enroll' {
                return EnrollmentService.enroll((Id) args.get('offeringId'),
                                                (Set<Id>) args.get('learnerIds'));
            }
            when 'withdraw' {
                EnrollmentService.withdraw((Set<Id>) args.get('participantIds'));
                return null;
            }
            when else {
                throw new IllegalArgumentException('Unknown action: ' + action);
            }
        }
    }
}

// Caller with no compile-time dependency on EnrollmentCommands
Callable cmd = (Callable) Type.forName('EnrollmentCommands').newInstance();
cmd.call('enroll', new Map<String, Object>{ 'offeringId' => offeringId, 'learnerIds' => ids });
```

---

### Q24. [Intermediate] What is the Adapter pattern? Give an example.

An **Adapter** converts one interface into the one a client expects. In integrations, it maps external DTOs to internal models, so your services never see vendor-specific shapes.

```apex
public interface ICrmContactSource {
    List<ExternalContact> fetchUpdatedSince(Datetime since);
}

public class ExternalContact {
    public String externalId; public String email; public String lastName;
}

public class ZohoContactAdapter implements ICrmContactSource {
    public List<ExternalContact> fetchUpdatedSince(Datetime since) {
        List<ExternalContact> result = new List<ExternalContact>();
        for (ZohoContactDto z : ZohoApiClient.getContactsModifiedSince(since)) {
            ExternalContact c = new ExternalContact();
            c.externalId = z.id;
            c.email = z.Email;
            c.lastName = z.Last_Name;
            result.add(c);
        }
        return result;
    }
}
// A HubSpotContactAdapter can be swapped in without touching the sync service.
```

---

### Q25. [Advanced] Design a trigger handler framework. Which features should it have?

Features: one trigger per object, dispatch by context, **bypass** (programmatic and via custom metadata or custom permission), **recursion control by record Id**, **ordering** of multiple handlers, and the ability to disable handlers in production without deployment.

```apex
public virtual class TriggerHandler {

    private static Set<String> bypassedHandlers = new Set<String>();
    private static Map<String, Set<Id>> processedIds = new Map<String, Set<Id>>();

    @TestVisible private TriggerOperation context;
    @TestVisible private Boolean isTriggerExecuting;

    public TriggerHandler() {
        this.context = Trigger.operationType;
        this.isTriggerExecuting = Trigger.isExecuting;
    }

    public void run() {
        if (!isTriggerExecuting || isBypassed()) { return; }

        switch on context {
            when BEFORE_INSERT  { beforeInsert(Trigger.new); }
            when BEFORE_UPDATE  { beforeUpdate(Trigger.new, Trigger.oldMap); }
            when BEFORE_DELETE  { beforeDelete(Trigger.old, Trigger.oldMap); }
            when AFTER_INSERT   { afterInsert(Trigger.new, Trigger.newMap); }
            when AFTER_UPDATE   { afterUpdate(Trigger.new, Trigger.newMap, Trigger.oldMap); }
            when AFTER_DELETE   { afterDelete(Trigger.old, Trigger.oldMap); }
            when AFTER_UNDELETE { afterUndelete(Trigger.new, Trigger.newMap); }
        }
    }

    // ----- Overridable hooks -----
    protected virtual void beforeInsert(List<SObject> newList) {}
    protected virtual void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {}
    protected virtual void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    protected virtual void afterInsert(List<SObject> newList, Map<Id, SObject> newMap) {}
    protected virtual void afterUpdate(List<SObject> newList, Map<Id, SObject> newMap, Map<Id, SObject> oldMap) {}
    protected virtual void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    protected virtual void afterUndelete(List<SObject> newList, Map<Id, SObject> newMap) {}

    // ----- Bypass -----
    public static void bypass(String handlerName) { bypassedHandlers.add(handlerName); }
    public static void clearBypass(String handlerName) { bypassedHandlers.remove(handlerName); }

    private Boolean isBypassed() {
        String name = getHandlerName();
        if (bypassedHandlers.contains(name)) { return true; }
        // Config-driven kill switch (no SOQL)
        Trigger_Setting__mdt setting = Trigger_Setting__mdt.getInstance(name);
        if (setting != null && !setting.Is_Active__c) { return true; }
        // Custom permission for data loads / integration users
        return FeatureManagement.checkPermission('Bypass_Triggers');
    }

    // ----- Recursion control by record Id, per context (safe for 200+ chunks) -----
    protected List<SObject> filterUnprocessed(List<SObject> records) {
        String key = getHandlerName() + ':' + context;
        if (!processedIds.containsKey(key)) { processedIds.put(key, new Set<Id>()); }
        Set<Id> seen = processedIds.get(key);
        List<SObject> result = new List<SObject>();
        for (SObject r : records) {
            if (r.Id == null || seen.add(r.Id)) { result.add(r); }
        }
        return result;
    }

    private String getHandlerName() {
        return String.valueOf(this).substringBefore(':');
    }
}

public with sharing class ContactTriggerHandler extends TriggerHandler {
    protected override void beforeInsert(List<SObject> newList) {
        new Students((List<Contact>) newList).applyDefaults();
    }
    protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> newMap, Map<Id, SObject> oldMap) {
        List<Contact> changed = (List<Contact>) filterUnprocessed(newList);
        LearnerStatusPublisher.publishChanges(changed, (Map<Id, Contact>) oldMap);
    }
}
```

Popular open-source options: Kevin O'Hara's `sfdc-trigger-framework`, fflib domain triggers, and metadata-driven frameworks such as **Trigger Actions Framework** (Mitch Spano), which lets you order actions (Apex and Flow) via custom metadata.

---

## 4. Dependency Injection

### Q26. [Intermediate] What is dependency injection, and why does Apex need it?

**Dependency injection (DI)** means a class receives its collaborators instead of creating them. In Apex, DI enables:

- **Mocking** in tests: selectors, HTTP clients and services can be replaced without DML or callouts.
- **Configuration-driven behavior**: CMDT chooses the implementation (Q17).
- **Package extensibility**: subscribers plug in implementations.

Techniques in Apex:

1. **Constructor injection** (with a default constructor for production)
2. **`@TestVisible` static field or setter injection**
3. **Factory / service locator** (`fflib_Application`)
4. **`Type.forName` + custom metadata**
5. **Stub API** (`Test.createStub`) to generate the mocks

---

### Q27. [Intermediate] Show constructor injection and `@TestVisible` setter injection.

```apex
public with sharing class LearnerSyncService {

    // Setter / static field injection
    @TestVisible
    private static IZohoClient client = new RetryingZohoClient(new ZohoHttpClient(), 2);

    // Constructor injection
    private final IStudentsSelector selector;

    public LearnerSyncService() {
        this(StudentsSelector.newInstance());
    }

    @TestVisible
    private LearnerSyncService(IStudentsSelector selector) {
        this.selector = selector;
    }

    public void sync(Set<Id> ids) {
        List<Contact> learners = selector.selectById(ids);
        HttpRequest req = new HttpRequestBuilder()
            .namedCredential('Zoho_CRM', '/crm/v2/Contacts/upsert')
            .method('POST').jsonBody(ZohoMapper.toZoho(learners)).build();
        client.send(req);
    }
}

// In a test
LearnerSyncService.client = new FakeZohoClient(201);
new LearnerSyncService(new FakeStudentsSelector(fakeLearners)).sync(ids);
```

---

### Q28. [Advanced] Build a lightweight DI container using custom metadata and `Type.forName`.

```apex
// Custom metadata: Service_Binding__mdt
//   DeveloperName       e.g. "IPaymentGateway"
//   Implementation__c   e.g. "RazorpayGateway"

public with sharing class Injector {

    public class InjectionException extends Exception {}

    @TestVisible
    private static Map<String, Object> mocks = new Map<String, Object>();
    private static Map<String, Object> singletons = new Map<String, Object>();

    public static Object getInstance(Type interfaceType) {
        String key = interfaceType.getName();
        if (mocks.containsKey(key)) { return mocks.get(key); }
        if (singletons.containsKey(key)) { return singletons.get(key); }

        // CMDT DeveloperName can't contain dots: normalize the interface name
        Service_Binding__mdt binding = Service_Binding__mdt.getInstance(key.replace('.', '_'));
        if (binding == null) { throw new InjectionException('No binding for ' + key); }

        Type implType = Type.forName(binding.Implementation__c);
        if (implType == null) {
            throw new InjectionException('Class not found: ' + binding.Implementation__c);
        }
        Object impl = implType.newInstance();
        singletons.put(key, impl);
        return impl;
    }

    @TestVisible
    private static void setMock(Type interfaceType, Object mock) {
        mocks.put(interfaceType.getName(), mock);
    }
}

// Usage
IPaymentGateway gateway = (IPaymentGateway) Injector.getInstance(IPaymentGateway.class);
```

Trade-offs: the bindings live in metadata, so a typo fails at runtime, not compile time. Add a test that resolves **every** binding to catch misconfiguration in CI.

---

### Q29. [Intermediate] What are `Type.forName` and `newInstance` limitations?

- `Type.forName` returns `null` for unknown classes. It doesn't throw.
- `newInstance()` calls the **no-argument constructor**, which must be visible. A `private` constructor throws an exception at runtime.
- Cast failures throw `System.TypeException`. Check with `instanceof` first.
- Namespaced classes: use `Type.forName('ns', 'ClassName')` or `'ns.ClassName'`.
- Inner classes: `Type.forName('Outer.Inner')`.
- The class must be `public` or `global` to be instantiated from another namespace (`global` for cross-namespace).
- There's no reflection to read arbitrary fields or methods. Apex reflection is limited to `Type` and `Callable`, so pass configuration through an interface method.

---

## 5. Error Handling and Logging Framework

### Q30. [Intermediate] How should exceptions be designed and handled across layers?

| Layer | Practice |
|---|---|
| Selector / Integration | Throw specific custom exceptions (`ZohoAuthException`, `ZohoRateLimitException`) with context |
| Service | Validate input, throw business exceptions, let unexpected exceptions propagate (rollback). Don't swallow. |
| Domain (trigger) | `addError()` on records for user-facing validation |
| Entry point | **Catch, log, translate**: `AuraHandledException` for LWC, HTTP status codes for REST, `BatchApexErrorEvent` or a log for batch |

```apex
public virtual class AppException extends Exception {
    public String errorCode;
    public AppException withCode(String code) { this.errorCode = code; return this; }
}
public class ZohoRateLimitException extends AppException {}
public class EnrollmentCapacityException extends AppException {}

// throw new ZohoRateLimitException('Rate limit exceeded').withCode('ZOHO_429');
```

Anti-patterns:

- `catch (Exception e) {}` (swallowing)
- `catch (Exception e) { System.debug(e); }` (debug logs aren't monitoring)
- Catching too broadly, deep in the stack
- Rethrowing without the cause: use `new AppException('msg', e)` to keep `e.getCause()`

---

### Q31. [Advanced] Design an error logging framework that survives transaction rollback.

The problem: if you `insert new Log__c(...)` and then the transaction fails or rolls back (unhandled exception, `Database.rollback`), **the log is rolled back too**, so you lose the evidence exactly when you need it.

The solution: publish a **platform event configured as "Publish Immediately"**. It's sent to the event bus when `EventBus.publish` is called, **independent of the transaction's commit**. A subscriber trigger (separate transaction) inserts `Log__c` records.

Components:

1. `Log__c` custom object: `Level__c`, `Source__c`, `Message__c` (Long Text), `Stack_Trace__c`, `Exception_Type__c`, `Record_Id__c`, `User__c`, `Transaction_Id__c`, `Context__c` (Trigger/Batch/LWC), `Payload__c`.
2. `Log_Event__e` platform event with the same fields, **Publish Behavior = Publish Immediately**.
3. `Logger` class: buffers entries, flushes with one `EventBus.publish`.
4. A subscriber trigger on `Log_Event__e` inserts `Log__c`.
5. `Log_Setting__mdt` / hierarchy custom setting for the log level per user, for example DEBUG for one user.

```apex
public without sharing class Logger {

    public enum Level { ERROR, WARN, INFO, DEBUG }

    private static List<Log_Event__e> buffer = new List<Log_Event__e>();
    private static final String TRANSACTION_ID = Request.getCurrent().getRequestId();

    // ---------- Public API ----------
    public static void error(String source, Exception e) {
        add(Level.ERROR, source, e.getMessage(), e.getStackTraceString(), e.getTypeName(), null);
    }
    public static void error(String message) { add(Level.ERROR, null, message, null, null, null); }
    public static void warn(String source, String message) { add(Level.WARN, source, message, null, null, null); }
    public static void info(String message) { add(Level.INFO, null, message, null, null, null); }
    public static void info(String source, String message, Id recordId) {
        add(Level.INFO, source, message, null, null, recordId);
    }

    // Publish all buffered entries in one call
    public static void flush() {
        if (buffer.isEmpty()) { return; }
        List<Database.SaveResult> results = EventBus.publish(buffer);
        for (Database.SaveResult sr : results) {
            if (!sr.isSuccess()) { System.debug(LoggingLevel.ERROR, 'Log publish failed: ' + sr.getErrors()); }
        }
        buffer.clear();
    }

    // Log an error and flush immediately; use in catch blocks before rethrowing
    public static void errorAndFlush(String source, Exception e) {
        error(source, e);
        flush();
    }

    // ---------- Internals ----------
    private static void add(Level lvl, String source, String message, String stack, String exType, Id recordId) {
        if (!isEnabled(lvl)) { return; }
        buffer.add(new Log_Event__e(
            Level__c = lvl.name(),
            Source__c = source,
            Message__c = message?.left(131072),
            Stack_Trace__c = stack?.left(32768),
            Exception_Type__c = exType,
            Record_Id__c = recordId,
            User_Id__c = UserInfo.getUserId(),
            Transaction_Id__c = TRANSACTION_ID,
            Quiddity__c = String.valueOf(Request.getCurrent().getQuiddity()) // TRIGGER, BATCH_APEX, AURA...
        ));
    }

    private static Boolean isEnabled(Level lvl) {
        Log_Setting__c s = Log_Setting__c.getInstance(); // hierarchy: user > profile > org
        String configured = (s == null || s.Level__c == null) ? 'INFO' : s.Level__c;
        return lvl.ordinal() <= Level.valueOf(configured).ordinal();
    }
}

// ---------- Subscriber ----------
trigger LogEventTrigger on Log_Event__e (after insert) {
    List<Log__c> logs = new List<Log__c>();
    for (Log_Event__e e : Trigger.new) {
        logs.add(new Log__c(
            Level__c = e.Level__c, Source__c = e.Source__c, Message__c = e.Message__c,
            Stack_Trace__c = e.Stack_Trace__c, Exception_Type__c = e.Exception_Type__c,
            Record_Id__c = e.Record_Id__c, User__c = e.User_Id__c,
            Transaction_Id__c = e.Transaction_Id__c, Context__c = e.Quiddity__c));
    }
    Database.insert(logs, false);
}

// ---------- Usage in a service ----------
public with sharing class ScholarshipService {
    public static void award(Set<Id> applicationIds) {
        Savepoint sp = Database.setSavepoint();
        try {
            // ... business logic + DML
        } catch (Exception e) {
            Database.rollback(sp);
            Logger.errorAndFlush('ScholarshipService.award', e); // survives the rollback
            throw e;
        }
    }
}
```

Notes:

- `Request.getCurrent().getRequestId()` and `getQuiddity()` (the `System.Request` class) give a correlation Id and execution context.
- `EventBus.publish` counts against the **DML statement limit** (150). Buffering into one publish matters.
- Platform event allocations apply: hourly or daily publishing limits vary by edition and add-ons. Don't log at DEBUG level in high-volume production paths.
- Retention: schedule a cleanup batch to delete old `Log__c` records, for example after 30–90 days.

**Follow-up:** "Why not just use debug logs?" They're temporary, size-limited, require trace flags set **before** the issue, and aren't queryable for reporting or alerting.

**Mention Nebula Logger:** the widely used open-source logging framework (by Jonathan Gillespie). It uses this same publish-immediately platform event approach, supports Apex, LWC, Aura and Flow logging, and offers tagging, scenarios, related record linking and log retention. "I'd build a simple version to show understanding, but on a real project I'd evaluate Nebula Logger first rather than reinvent it."

**Tie to your experience:** "For the Data Cloud sync batches, partial failures were logged per chunk with the job Id and failed record Ids, so support could re-run only the failed records instead of the whole 500K."

---

### Q32. [Intermediate] What's the difference between "Publish Immediately" and "Publish After Commit"?

| | Publish Immediately | Publish After Commit |
|---|---|---|
| When sent | At `EventBus.publish` | Only if the transaction commits successfully |
| Survives rollback? | Yes | No: discarded if the transaction fails |
| Use for | Logging and monitoring | Business events ("Learner enrolled") that must reflect committed data |
| Risk | A subscriber may act on data that was later rolled back | None of that kind |

For business events, use **Publish After Commit**, otherwise subscribers could process an enrollment that never committed. For logs, use **Publish Immediately**.

---

### Q33. [Advanced] How do you handle errors in batch jobs processing large volumes?

1. Use **partial-success DML**: `Database.update(scope, false)` and inspect `SaveResult`s. One bad record shouldn't fail 199 good ones.
2. Use **`Database.Stateful`** to accumulate counts or failed Ids carefully. Keep the state small, because large stateful state increases serialization cost per chunk.
3. Implement **`Database.RaisesPlatformEvents`** so that unhandled exceptions publish `BatchApexErrorEvent` (with `JobScope` = failed Ids) for retry or logging.
4. In **`finish`**, write a summary log, notify, or chain a retry job for failed Ids.
5. Make it **idempotent and restartable**: track `Sync_Status__c` = `Pending` / `Synced` / `Failed` so re-runs pick up only unprocessed records.

```apex
public void execute(Database.BatchableContext bc, List<Contact> scope) {
    List<Database.SaveResult> results = Database.update(scope, false);
    List<Log_Event__e> errors = new List<Log_Event__e>();
    for (Integer i = 0; i < results.size(); i++) {
        if (!results[i].isSuccess()) {
            failedIds.add(scope[i].Id);
            errors.add(new Log_Event__e(
                Level__c = 'ERROR', Source__c = 'LearnerSyncBatch',
                Record_Id__c = scope[i].Id,
                Message__c = results[i].getErrors()[0].getMessage()));
        }
    }
    if (!errors.isEmpty()) { EventBus.publish(errors); }
}
```

---

### Q34. [Intermediate] When do you use `Database.setSavepoint` / `rollback`, and what are the caveats?

Use savepoints for **multi-step operations** that must be all-or-nothing when you catch the exception (if you don't catch, the whole transaction rolls back anyway).

Caveats:

- Each `setSavepoint` and `rollback` **counts as a DML statement**.
- Ids assigned to records inserted after the savepoint **remain on the in-memory sObjects** after rollback. Re-inserting them fails, so clone without Ids or rebuild.
- Static variables are **not** reset by rollback.
- You can't roll back callouts that already happened. After a savepoint is set, you can't make callouts unless you roll back first, because of the uncommitted work restriction.
- Savepoints from a different trigger invocation or transaction can't be used.

---

## 6. SOLID in Apex

### Q35. [Intermediate] What is SOLID? Give a one-line Apex mapping of each principle.

| Principle | Apex meaning |
|---|---|
| **S**ingle Responsibility | A class has one reason to change: separate Selector, Service, Mapper and Client |
| **O**pen/Closed | Add behavior via new classes (Strategy + CMDT), not by editing `if/else` chains |
| **L**iskov Substitution | Subclasses and implementations honor the contract: a mock selector behaves like the real one |
| **I**nterface Segregation | Small focused interfaces (`ISyncSource`, `ISyncTarget`), not one god interface |
| **D**ependency Inversion | Depend on interfaces (`IZohoClient`), inject implementations |

Each principle is shown in Q36 to Q40.

---

### Q36. [Intermediate] Show a Single Responsibility violation and its fix.

**Violation:** one controller queries, applies business rules, maps JSON, makes the callout and writes the log.

```apex
// BAD: 5 reasons to change
public class ZohoController {
    @AuraEnabled
    public static void syncContact(Id id) {
        Contact c = [SELECT Id, Email, LastName FROM Contact WHERE Id = :id];
        if (c.Email == null) { throw new AuraHandledException('No email'); }
        String body = '{"data":[{"Email":"' + c.Email + '","Last_Name":"' + c.LastName + '"}]}';
        HttpRequest r = new HttpRequest();
        r.setEndpoint('https://www.zohoapis.in/crm/v2/Contacts'); // hardcoded
        r.setHeader('Authorization', 'Zoho-oauthtoken 1000.abc...'); // secret in code!
        r.setMethod('POST'); r.setBody(body);
        HttpResponse res = new Http().send(r);
        insert new Log__c(Message__c = res.getBody());
    }
}
```

**Fix:** split into `StudentsSelector` (query), `ZohoMapper` (JSON via typed DTO and `JSON.serialize`), `ZohoApiClient` (Named Credential callout), `Logger`, and a `ZohoIntegrationFacade` orchestrating them. The controller only calls the facade and translates errors.

---

### Q37. [Intermediate] Show Open/Closed in Apex.

**Violation:** every new notification channel requires editing this method.

```apex
// BAD
if (channel == 'EMAIL') { ... } else if (channel == 'SMS') { ... } else if (channel == 'WHATSAPP') { ... }
```

**Fix:** use a Strategy interface plus CMDT-driven `Type.forName` (Q17 / Q28). A new channel means a new class and a new metadata record. Existing, tested code stays **closed for modification** and **open for extension**.

---

### Q38. [Advanced] Show Liskov Substitution in Apex, including a violation.

LSP: anywhere the base type is used, a subtype must work **without surprising behavior**: no stronger preconditions, no weaker postconditions, no unexpected exceptions.

```apex
public virtual class BaseSyncTarget {
    // Contract: accepts any list (including empty), returns one result per record
    public virtual List<Boolean> push(List<SObject> records) { ... }
}

// VIOLATION: stronger precondition plus a different-size result
public class BrokenTarget extends BaseSyncTarget {
    public override List<Boolean> push(List<SObject> records) {
        if (records.size() > 100) { throw new IllegalArgumentException('Max 100'); } // surprises callers
        return new List<Boolean>{ true }; // one result instead of one per record
    }
}
```

`BaseSyncBatch` (Q21) indexes `results[i]` and would break. The fix: the subtype chunks internally into 100s and returns a full result list, honoring the contract.

In Apex, LSP also matters for **mocks**: a fake selector that returns records missing fields the real one queries breaks substitution, and tests pass while production fails.

---

### Q39. [Intermediate] Show Interface Segregation in Apex.

```apex
// BAD: fat interface. A read-only source must implement write methods it doesn't support
public interface ICrmConnector {
    List<Object> fetchContacts(Datetime since);
    void upsertContacts(List<Object> contacts);
    void deleteContacts(List<String> ids);
    Blob exportReport(String reportId);
}

// GOOD: segregated
public interface IContactSource { List<Object> fetchContacts(Datetime since); }
public interface IContactSink   { void upsertContacts(List<Object> contacts); }
public interface IContactPurger { void deleteContacts(List<String> ids); }

public class ZohoConnector implements IContactSource, IContactSink { ... }
public class DataCloudReadOnlySource implements IContactSource { ... }
```

Apex classes can implement multiple interfaces, so clients depend only on what they use.

---

### Q40. [Intermediate] Show Dependency Inversion in Apex.

High-level modules (the sync service) shouldn't depend on low-level modules (the Zoho HTTP client). Both should depend on an **abstraction**.

```apex
// BAD: high-level service hard-wired to a concrete client
public class LearnerSync {
    public void run(Set<Id> ids) {
        ZohoHttpClient client = new ZohoHttpClient(); // concrete, can't swap or mock
        // ...
    }
}

// GOOD
public class LearnerSync {
    private final IContactSink sink;
    public LearnerSync(IContactSink sink) { this.sink = sink; }
    public void run(List<Object> payload) { sink.upsertContacts(payload); }
}

// Composition root (entry point) chooses implementation
new LearnerSync((IContactSink) Injector.getInstance(IContactSink.class)).run(payload);
```

**Interview tip:** Distinguish **Dependency Inversion** (a design principle about abstractions) from **Dependency Injection** (a technique to supply the dependencies).

---

## 7. Clean Code, Naming and Configuration

### Q41. [Beginner] Explain DRY, KISS and YAGNI with Apex examples.

- **DRY (Don't Repeat Yourself).** One source of truth for each piece of knowledge. Examples: one selector method instead of the same SOQL in 8 classes, one `TestDataFactory`, one `HttpRequestBuilder`. Be careful, though: duplicate *code* that represents *different* business rules may legitimately diverge, so don't over-abstract.
- **KISS (Keep It Simple).** Prefer a formula field, validation rule or record-triggered flow over Apex where it fits. Prefer a simple `Map<Id, List<Contact>>` over a clever generic framework.
- **YAGNI (You Aren't Gonna Need It).** Don't build a plugin system for one implementation. Introduce the Strategy and CMDT setup when the second variant actually appears.

```apex
// Not DRY: the "active learner" rule repeated in several places
if (c.Status__c == 'Active' && c.Enrollment_End__c >= Date.today()) { ... }

// DRY: rule lives in the domain
public static Boolean isActiveLearner(Contact c) {
    return c.Status__c == 'Active' && c.Enrollment_End__c != null && c.Enrollment_End__c >= Date.today();
}
```

---

### Q42. [Beginner] What naming conventions do you follow in Apex?

| Element | Convention | Example |
|---|---|---|
| Classes | PascalCase noun, suffix by role | `EnrollmentService`, `StudentsSelector`, `ContactTriggerHandler`, `ZohoApiClient`, `LearnerSyncBatch`, `NightlySyncScheduler`, `EnrollmentServiceTest` |
| Interfaces | `I` prefix (common Salesforce convention) | `IGradingStrategy` |
| Methods | camelCase verb | `enrollLearners`, `selectById`, `calculateGpa` |
| Variables | camelCase, meaningful, collections plural | `learnerIds`, `contactsByAccountId` |
| Maps | `valueByKey` | `Map<Id, Account> accountsById` |
| Constants | UPPER_SNAKE_CASE, `static final` | `MAX_RETRY_ATTEMPTS` |
| Triggers | `<Object>Trigger` | `ContactTrigger` |
| Test methods | `method_expectedResult_condition` | `enroll_throws_whenProgramFull` |
| Custom exceptions | suffix `Exception` | `EnrollmentCapacityException` |
| Custom fields | Clear labels, API names without abbreviations | `Enrollment_End_Date__c` |

Also: **Apex is case-insensitive**, but be consistent anyway. Avoid abbreviations like `accLst` and `tmp`. One top-level class per file. Add ApexDoc comments on public APIs.

---

### Q43. [Beginner] Why should you never hardcode Ids, and what are the alternatives?

Record Ids (record types, profiles, queues, users, records) **differ between orgs**: sandbox, production and scratch orgs. Hardcoded Ids break on deployment or after a sandbox refresh, and make code untestable.

| Need | Alternative |
|---|---|
| Record type | `Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Student').getRecordTypeId()` (no SOQL) |
| Profile, queue, group, permission set | Query by `DeveloperName`/`Name` and cache in a singleton |
| Specific config record or user | Custom metadata or custom setting holding a stable key |
| Endpoints and credentials | **Named Credentials / External Credentials** |
| Org-specific values | Custom metadata |

```apex
// BAD
if (c.RecordTypeId == '0125g000000ABCDAAA') { ... }

// GOOD
private static final Id STUDENT_RT = Schema.SObjectType.Contact
    .getRecordTypeInfosByDeveloperName().get('Student').getRecordTypeId();

Id admissionsQueueId = [SELECT Id FROM Group
                        WHERE Type = 'Queue' AND DeveloperName = 'Admissions' LIMIT 1].Id;
```

Hardcoded **URLs** are a related issue. Use `URL.getOrgDomainUrl()` for the org's own domain, and Named Credentials for external endpoints.

---

### Q44. [Intermediate] Compare custom metadata types, custom settings and custom labels. When do you use each?

| | Custom Metadata Types (`__mdt`) | Custom Settings (Hierarchy / List) | Custom Labels |
|---|---|---|---|
| Nature | **Metadata.** Records deploy with change sets, packages and the CLI | **Data.** Records don't deploy as metadata and must be loaded per org | Metadata, translatable text |
| Deployable records | Yes | No (type yes, records no) | Yes |
| Visible in tests | Yes (can't DML) | No (insert in test) | Yes |
| Read cost | `getInstance()`/`getAll()` with no SOQL count; SOQL on `__mdt` also doesn't count against the SOQL query limit | `getInstance()`/`getOrgDefaults()`/`getValues()` cached, no SOQL | `System.Label.Name`, no SOQL |
| Per-user / per-profile values | No (build your own) | **Yes (Hierarchy)** | Per **language** via Translation Workbench |
| Writable from Apex | Only via Metadata API (`Metadata.Operations.enqueueDeployment`), asynchronous | Yes, normal DML | No |
| Relationships | Metadata relationship fields (to other CMDT, entity/field definitions) | No | No |
| Protected in packages | Yes (protected/public) | Yes | Yes |
| Typical use | Mappings, routing rules, strategy bindings, feature config, integration field maps | Per-user switches (bypass triggers, log level), frequently changed values, counters | UI text, error messages, translations |

Rules of thumb:

- **Config that should move with the code** goes in **CMDT**: the Strategy bindings (Q17), trigger kill-switches, Zoho field mappings.
- **Per-user or per-profile toggles**, or values Apex must update at runtime, go in a **hierarchy custom setting**.
- **User-facing messages and translation** go in **custom labels**. Newer releases also support dynamic access via `System.Label.get(namespace, labelName)` (version-dependent; check your API version).
- **List custom settings** are effectively legacy. Salesforce recommends CMDT instead.

**Tie to your experience:** "For the Data Cloud multi-org sync, the per-org field mappings and source-to-target object pairs lived in custom metadata, so adding a field to the sync was a metadata deploy, not a code change."

---

### Q45. [Intermediate] How do you keep magic numbers and strings out of code?

- `static final` constants in a dedicated class, or in the class that owns the concept
- Picklist values: constants, or `Schema` describe to validate
- Limits-related numbers such as batch size or retry count: **CMDT** so they're tunable without deployment
- Enums for closed sets, like `Logger.Level`

```apex
public class EnrollmentConstants {
    public static final String STATUS_ACTIVE = 'Active';
    public static final String STATUS_WITHDRAWN = 'Withdrawn';
    public static final Integer DEFAULT_BATCH_SIZE = 200;
}

public enum SyncStatus { PENDING, SYNCED, FAILED }
// c.Sync_Status__c = SyncStatus.SYNCED.name();
```

---

### Q46. [Intermediate] Which governor-limit-aware best practices should every Apex developer apply?

- **No SOQL or DML in loops.** Collect Ids, query once, build maps, DML once.
- **Use maps** for lookups: `Map<Id, Account>(accounts)`, `Map<Id, List<Contact>>`.
- **Select only needed fields.** Use selective `WHERE` clauses on indexed fields (Id, Name, external Ids, lookup fields, unique fields) for large data volumes.
- **SOQL for loops** (`for (List<Contact> chunk : [SELECT ...])`) to reduce heap with large query results.
- **Async for heavy work:** Queueable (chainable, accepts objects), Batch (millions of records), `@future` (simple and legacy).
- **Check limits** where needed: `Limits.getQueries()` vs `Limits.getLimitQueries()`.
- **Avoid unnecessary describe calls** in loops. Cache them.
- **Efficient collections:** use `Set.contains`, avoid nested loops (O(n²)) over large lists, and use maps to join.
- **Strings:** use `String.join` and lists rather than repeated concatenation in loops, which saves CPU and heap.

Key per-transaction limits (synchronous / asynchronous): 100 / 200 SOQL queries, 150 DML statements, 50,000 rows retrieved, 10,000 DML rows, 10 s / 60 s CPU, 6 MB / 12 MB heap, 100 callouts with 120 s cumulative callout time.

---

## 8. Integration Patterns

### Q47. [Intermediate] What are the main Salesforce integration patterns?

From Salesforce's *Integration Patterns and Practices* guide:

| Pattern | Description | Apex mechanism |
|---|---|---|
| **Remote Process Invocation: Request and Reply** | Salesforce calls an external system and **waits** for the response | Synchronous callout (from LWC controller or Queueable); Continuation for long-running calls from UI |
| **Remote Process Invocation: Fire and Forget** | Salesforce sends a message and **doesn't wait** for processing | Platform event / outbound message / async Queueable callout |
| **Batch Data Synchronization** | Periodic bulk sync | Batch Apex + callouts, Bulk API 2.0 (inbound), ETL/middleware |
| **Remote Call-In** | External system calls Salesforce | REST/SOAP API, Apex REST (`@RestResource`), Composite API |
| **UI Update Based on Data Changes** | UI reacts to server changes | Platform events / CDC + `lightning/empApi` in LWC |
| **Data Virtualization** | Access external data without storing it | Salesforce Connect (External Objects, OData) |

**Tie to your experience:** "Zoho was mainly request-reply plus fire-and-forget: a trigger enqueues a queueable callout, so the user isn't blocked. The Data Cloud multi-org sync was batch data synchronization."

---

### Q48. [Intermediate] Implement a request-reply integration properly.

Checklist: Named Credential, timeout, typed DTOs, status code handling, error mapping and logging.

```apex
public with sharing class ZohoApiClient {

    public class ZohoApiException extends Exception {
        public Integer statusCode;
    }

    // Typed DTOs: safer than deserializeUntyped
    public class ContactDto {
        public String id;
        public String Email;
        public String Last_Name;
    }
    private class SearchResponse {
        public List<ContactDto> data;
    }

    public static ContactDto findByEmail(String email) {
        HttpRequest req = new HttpRequestBuilder()
            .namedCredential('Zoho_CRM', '/crm/v2/Contacts/search')
            .method('GET')
            .param('email', email)
            .timeoutMs(15000)
            .build();

        HttpResponse res = new Http().send(req);
        switch on res.getStatusCode() {
            when 200 {
                SearchResponse parsed = (SearchResponse) JSON.deserialize(res.getBody(), SearchResponse.class);
                return (parsed.data == null || parsed.data.isEmpty()) ? null : parsed.data[0];
            }
            when 204 {
                return null; // Zoho returns 204 for no results
            }
            when else {
                ZohoApiException ex = new ZohoApiException(
                    'Zoho search failed: ' + res.getStatusCode() + ' ' + res.getBody().left(500));
                ex.statusCode = res.getStatusCode();
                throw ex;
            }
        }
    }
}
```

- The default callout timeout is 10 s. The maximum is 120 s per callout, and 120 s cumulative per transaction.
- For long-running calls from **LWC/Aura**, use a **Continuation** (asynchronous callout from UI that doesn't hold an Apex thread).
- `JSON.deserialize` into typed classes ignores unknown fields by default. Use `deserializeStrict` if unknown fields should fail.

---

### Q49. [Intermediate] Implement fire-and-forget from a trigger.

You **can't make a synchronous callout in a trigger**. Use a Queueable with `Database.AllowsCallouts` (or a platform event subscriber that enqueues).

```apex
public with sharing class ContactTriggerHandler extends TriggerHandler {
    protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> newMap, Map<Id, SObject> oldMap) {
        Set<Id> changed = new Set<Id>();
        for (Contact c : (List<Contact>) newList) {
            Contact old = (Contact) oldMap.get(c.Id);
            if (c.Email != old.Email || c.LastName != old.LastName) { changed.add(c.Id); }
        }
        if (!changed.isEmpty() && !System.isBatch() && !System.isQueueable()) {
            System.enqueueJob(new ZohoPushQueueable(changed));  // one job per transaction (bulk)
        } else if (!changed.isEmpty()) {
            // Mark for the nightly sync batch instead of enqueueing from async contexts
            ContactSyncMarker.markPending(changed);
        }
    }
}

public class ZohoPushQueueable implements Queueable, Database.AllowsCallouts {
    private Set<Id> contactIds;
    public ZohoPushQueueable(Set<Id> ids) { this.contactIds = ids; }

    public void execute(QueueableContext ctx) {
        try {
            ZohoIntegrationFacade.syncLearners(contactIds);
        } catch (Exception e) {
            Logger.errorAndFlush('ZohoPushQueueable', e);
            ContactSyncMarker.markFailed(contactIds);
        }
    }
}
```

A Queueable can be enqueued from another queueable (chaining, one child per job), so the guard above is a design choice. It avoids uncontrolled fan-out in data loads and leaves those to a batch path.

Alternative: publish a platform event (Publish After Commit), and let a subscriber or middleware (MuleSoft) do the delivery. This is fully decoupled.

---

### Q50. [Advanced] Implement retry with exponential backoff in Apex.

Apex has no `sleep`, so backoff means **re-scheduling** the work later:

- **Queueable with delay:** `System.enqueueJob(job, delayInMinutes)` supports delays from 0 to 10 minutes (Winter '24+), or use `AsyncOptions.MinimumQueueableDelayInMinutes`.
- For longer waits: a **scheduled job** with `System.scheduleBatch` (a batch starting after N minutes), or a `Retry_At__c` timestamp picked up by a periodic scheduler.

```apex
public class ResilientCalloutQueueable implements Queueable, Database.AllowsCallouts {

    private static final Integer MAX_ATTEMPTS = 5;
    private static final Integer MAX_DELAY_MINUTES = 10; // platform cap for enqueue delay

    private Set<Id> recordIds;
    private Integer attempt;

    public ResilientCalloutQueueable(Set<Id> recordIds) { this(recordIds, 1); }

    private ResilientCalloutQueueable(Set<Id> recordIds, Integer attempt) {
        this.recordIds = recordIds;
        this.attempt = attempt;
    }

    public void execute(QueueableContext ctx) {
        HttpResponse res;
        try {
            res = ZohoApiClient.pushContacts(recordIds);
        } catch (CalloutException e) {
            scheduleRetryOrFail('Callout exception: ' + e.getMessage());
            return;
        }

        Integer code = res.getStatusCode();
        if (code >= 200 && code < 300) {
            ContactSyncMarker.markSynced(recordIds);
        } else if (code == 429 || code >= 500) {
            scheduleRetryOrFail('Transient error ' + code);       // retryable
        } else {
            ContactSyncMarker.markFailed(recordIds);              // 4xx: don't retry
            Logger.error('ResilientCalloutQueueable', 'Permanent failure ' + code + ': ' + res.getBody());
            Logger.flush();
        }
    }

    private void scheduleRetryOrFail(String reason) {
        if (attempt >= MAX_ATTEMPTS) {
            ContactSyncMarker.markFailed(recordIds);
            Logger.error('ResilientCalloutQueueable', 'Giving up after ' + attempt + ' attempts: ' + reason);
            Logger.flush();
            return;
        }
        // Exponential backoff: 1, 2, 4, 8 ... minutes, capped; add jitter to avoid thundering herd
        Integer delay = Math.min(MAX_DELAY_MINUTES, (Integer) Math.pow(2, attempt - 1));
        delay = Math.min(MAX_DELAY_MINUTES, delay + Math.mod(Math.abs(Crypto.getRandomInteger()), 2));
        Logger.warn('ResilientCalloutQueueable', reason + '. Retry #' + attempt + ' in ' + delay + ' min');
        Logger.flush();
        System.enqueueJob(new ResilientCalloutQueueable(recordIds, attempt + 1), delay);
    }
}
```

Design points to mention:

- **Classify errors:** retry on 429, 5xx and timeouts. Don't retry on 400, 401 (refresh the token instead), 404 or 422.
- **Respect `Retry-After`** headers from 429 responses where provided.
- **Cap attempts** and dead-letter: mark the record `Failed`, log it, and alert.
- **Idempotency** (Q51) is required, because retries may duplicate a request that actually succeeded but timed out.
- **Async limits:** daily async Apex execution limits (250,000 or user licenses × 200, whichever is greater) and the 50-jobs-per-transaction enqueue limit.
- A **circuit breaker** (Q52) stops retries when the remote system is down.

**Tie to your experience:** "In the Zoho integration we hit Zoho's API rate limits during bulk updates. We added 429 handling with backoff and moved large volumes to a nightly batch."

---

### Q51. [Advanced] What are idempotency keys, and how do you implement idempotent integrations?

**Idempotent** means processing the same request twice has the same effect as processing it once. This is critical because:

- Callouts can **time out after the remote system already processed** them, and retries then duplicate the request.
- Platform events and CDC are **at-least-once**.
- Users double-click; batch jobs get re-run.

Techniques:

1. **Upsert by external Id** instead of insert: `Database.upsert(records, Contact.External_Student_Id__c, false)`. Use the remote API's upsert endpoint when one exists (Zoho has `/upsert` with duplicate check fields).
2. **Idempotency key header:** generate a unique key per logical operation, persist it, and send it (many APIs support `Idempotency-Key`). The server dedupes.
3. **Inbound dedup:** store processed message Ids or `ReplayId`s in a field or object with a **unique** constraint, and skip duplicates.
4. **State machines:** process only when `Sync_Status__c = 'Pending'`, and move to `'In Progress'` with a `FOR UPDATE` lock to avoid double processing.

```apex
public with sharing class PaymentRequestService {

    public static void requestRefund(Id paymentId) {
        Payment__c p = [SELECT Id, Amount__c, Refund_Idempotency_Key__c
                        FROM Payment__c WHERE Id = :paymentId FOR UPDATE];

        if (p.Refund_Idempotency_Key__c == null) {
            // Generate once, persist before sending, reuse on every retry
            p.Refund_Idempotency_Key__c = new Uuid().toString(); // System.UUID class (Spring '24+)
            update p;
        }
        System.enqueueJob(new RefundCalloutQueueable(p.Id, p.Refund_Idempotency_Key__c));
    }
}

// In the queueable:
// req.setHeader('Idempotency-Key', idempotencyKey);
```

`System.UUID` (`UUID.randomUUID()`) became available in Spring '24. In older orgs, generate a key with `EncodingUtil.convertToHex(Crypto.generateAESKey(128))`.

Inbound dedup with a unique field:

```apex
// Inbound_Message__c.Message_Id__c is marked Unique + External Id
Database.UpsertResult[] r = Database.upsert(messages, Inbound_Message__c.Message_Id__c, false);
// Already-seen message Ids update instead of inserting duplicates; process only r[i].isCreated()
```

**Follow-up:** "How did the multi-org sync avoid duplicates?" "Each record carried a global external Id from the source org, and all target writes were upserts on that key, so re-running a failed batch was safe."

---

### Q52. [Advanced] What is a circuit breaker, and how would you implement one in Salesforce?

A **circuit breaker** stops calling a failing remote system after N consecutive failures (the circuit is "open"), waits for a cool-down, then tries a probe request ("half-open"). This prevents wasting callouts, async jobs and remote system load.

Implementation idea: store the state in **Platform Cache** (fast, but can be evicted) or a **custom setting / custom object** (durable).

```apex
public with sharing class CircuitBreaker {
    private static final Integer FAILURE_THRESHOLD = 5;
    private static final Integer COOLDOWN_MINUTES = 15;

    public static Boolean isOpen(String serviceName) {
        Circuit_State__c s = Circuit_State__c.getInstance(serviceName); // list custom setting or use an object
        if (s == null || s.Opened_At__c == null) { return false; }
        return s.Opened_At__c.addMinutes(COOLDOWN_MINUTES) > Datetime.now(); // after cooldown: half-open
    }

    public static void recordFailure(String serviceName) { /* increment; set Opened_At__c at threshold */ }
    public static void recordSuccess(String serviceName) { /* reset counters */ }
}

// Usage
if (CircuitBreaker.isOpen('Zoho')) {
    ContactSyncMarker.markPending(ids); // defer to the next scheduled run
    return;
}
```

Updating a custom setting from a callout context means DML after the callout, which is fine. Callouts **after** DML in the same transaction aren't allowed, so order the operations accordingly.

---

### Q53. [Intermediate] How do you design a large-volume sync (500K+ records) between Salesforce orgs or systems?

Key design choices:

1. **Batch Apex** with `Database.QueryLocator` (up to 50 million records), and a scope sized to the callout payload limits and the target API's batch size.
2. **Delta detection:** `SystemModstamp`/`LastModifiedDate` high-water mark stored in a custom setting, or a `Sync_Status__c` flag set by a trigger or CDC.
3. **Bulk endpoints:** composite or bulk APIs on the target, for example the Salesforce Composite sObject Collections API (up to 200 records per request) or Bulk API 2.0 for very large volumes.
4. **Idempotent upserts** by external Id (Q51).
5. **Partial-failure handling** with `allOrNone=false` and per-record status.
6. **Observability:** a summary log per job, `BatchApexErrorEvent`, and alerts.
7. **Restartability:** status flags make re-runs process only the remainder.
8. **Scheduling and concurrency:** avoid overlapping runs by checking `AsyncApexJob` for running instances before starting. The flex queue holds up to 100 batch jobs, and at most 5 run concurrently.
9. **Security:** Named Credentials with OAuth (JWT bearer) between orgs, and a dedicated integration user with minimum permissions.
10. **Large data volume** concerns: selective queries, skinny tables or indexes for big filters, and avoiding data skew (more than 10K child records on one parent leads to locking).

**Tie to your experience:** Walk through your Data Cloud multi-org sync. Cover the scope size, how deltas were found, how failures were retried, and how runtime and success rates were monitored.

---

## 9. Code Review Checklist and Anti-Patterns

### Q54. [Intermediate] Give a full Apex code review checklist.

**Bulkification and limits**

- [ ] No SOQL, DML, callouts or `EventBus.publish` inside loops
- [ ] Triggers handle 200 records per chunk; tests prove it with 200+
- [ ] Collections (`Set`/`Map`) used for lookups; no O(n²) nested loops over large lists
- [ ] Queries are selective (indexed filters) and select only needed fields; `LIMIT` where appropriate
- [ ] Heavy work is async; the correct async type is chosen (Queueable over `@future` for new code)
- [ ] No async enqueue in loops (50 per transaction); no `@future` from batch or future contexts
- [ ] Describe results and config are cached

**Security**

- [ ] Class declares `with sharing` / `inherited sharing` explicitly; `without sharing` is justified in a comment
- [ ] CRUD/FLS enforced: `WITH USER_MODE`, `AccessLevel.USER_MODE`, `insert as user`, or `Security.stripInaccessible`
- [ ] No SOQL injection: bind variables, `Database.queryWithBinds`, or `String.escapeSingleQuotes` for dynamic parts; field and object names validated against `Schema` describe
- [ ] No secrets in code; Named / External Credentials used
- [ ] `@AuraEnabled` methods validate input and don't expose more data than needed
- [ ] No sensitive data in debug logs or error messages
- [ ] `global` used only where needed (packages, web services)

**Design and readability**

- [ ] Thin triggers and controllers; logic in services and domain classes; queries in selectors
- [ ] Single responsibility; methods under ~50 lines; no god classes
- [ ] Meaningful names; no magic strings or numbers; no hardcoded Ids or URLs
- [ ] No dead code, commented-out blocks or leftover `System.debug`
- [ ] Config in CMDT / custom settings / labels as appropriate

**Error handling**

- [ ] No empty catch blocks; exceptions logged with context and rethrown or translated
- [ ] User-facing errors are friendly (`AuraHandledException` with `setMessage`); stack traces aren't leaked
- [ ] Partial success (`allOrNone=false`) handled with `SaveResult` inspection where appropriate
- [ ] Savepoints used for multi-step all-or-nothing operations
- [ ] Integrations handle timeouts, 4xx/5xx, retries and idempotency

**Testing**

- [ ] Meaningful asserts (with messages) on results and side effects
- [ ] Positive, negative, bulk, permission (runAs + permission set) and edge-case (null/empty) tests
- [ ] No `SeeAllData=true`; test data factory used; `@TestSetup` where it helps
- [ ] Callouts mocked; request payloads asserted
- [ ] Async logic wrapped in `startTest/stopTest`
- [ ] Coverage at or above the team threshold (for example 85–90%) for new and changed code, not just the 75% org minimum

**Deployment and operations**

- [ ] Metadata dependencies included (fields, permission sets, CMDT records, Named Credentials)
- [ ] Permission set updated for new fields and objects (FLS)
- [ ] API version current and consistent
- [ ] Static analysis (Salesforce Code Analyzer / PMD) clean for high-severity rules
- [ ] Logging and monitoring in place for async and integration code

**Tie to your experience:** "When enforcing FLS across 20+ controllers, I added the security items to our PR template, so every new `@AuraEnabled` method needed `WITH USER_MODE` or a documented exception."

---

### Q55. [Intermediate] List common Apex anti-patterns and their fixes.

| Anti-pattern | Why it's bad | Fix |
|---|---|---|
| SOQL/DML in loops | Hits 100 SOQL / 150 DML limits | Bulkify with collections and maps |
| Multiple triggers per object | Undefined order | One trigger plus a handler |
| Logic in triggers | Untestable, not reusable | Handler → Service/Domain |
| Hardcoded Ids or URLs | Breaks across orgs | Describe, CMDT, Named Credentials |
| Static Boolean recursion flag | Skips records after the first 200 | Track processed Ids |
| `@future` called in a loop, or from batch | Limit errors | Queueable, collect Ids, call once |
| Empty `catch` | Silent data loss | Log plus rethrow or translate |
| `without sharing` by default | Data exposure | `with sharing` default; justify exceptions |
| No FLS/CRUD enforcement in `@AuraEnabled` | Security review failure | `USER_MODE`, `stripInaccessible` |
| String-concatenated dynamic SOQL with user input | SOQL injection | Binds, `queryWithBinds` |
| `Test.isRunningTest()` branches | Prod path untested | DI and mocks |
| `SeeAllData=true` | Flaky, org-dependent tests | Factory data |
| Tests without asserts | False coverage | Meaningful asserts |
| God class ("Utils" with 3,000 lines) | Hard to change | Split by responsibility |
| Querying in a getter called repeatedly by UI | Repeated SOQL | Cache in a variable or singleton |
| Large `Database.Stateful` state | Serialization overhead per chunk | Keep counters only; persist details |
| Callouts after DML | `CalloutException: uncommitted work pending` | Callout first, or move to async |
| Ignoring `SaveResult` with `allOrNone=false` | Silent failures | Inspect and log |
| Data skew (one account with 10K+ contacts) | Lock contention, sharing recalculation | Distribute ownership and parents |
| Re-implementing platform features | Maintenance cost | Use flows, rollup summaries, duplicate rules, etc. where suitable |

---

### Q56. [Intermediate] How do you decide between Flow and Apex, and how should they coexist?

Choose **Flow** for straightforward record-triggered automation, screen flows, simple updates and admin-maintainable logic. Choose **Apex** for complex logic, high volume, complex error handling, callouts with sophisticated handling, reusable services, and performance-critical code.

Coexistence best practices:

- Expose Apex services to Flow via **`@InvocableMethod`** (bulkified: list in, list out). Flow orchestrates and Apex does the heavy lifting.
- Avoid having **both** a flow and a trigger update the same fields on the same object, which creates order-of-execution confusion. Use **before-save flows** for same-record field updates (fast) and Apex for complex cases.
- Document the automation per object, and consider a metadata-driven framework (Trigger Actions Framework) that orders Apex and Flow actions together.
- Watch for recursion: flows updating records re-fire triggers.

---

### Q57. [Advanced] Which security best practices are part of good Apex design?

- **Sharing:** declare `with sharing` by default and `inherited sharing` for utilities and selectors. `without sharing` only in narrowly scoped, documented classes (for example, a rollup helper), never in controllers.
- **User mode by default** for user-initiated operations: `WITH USER_MODE`, `Database.query(q, AccessLevel.USER_MODE)`, `insert as user`. System mode is allowed for background jobs, but document why.
- `Security.stripInaccessible` when you want to **silently remove** inaccessible fields rather than fail (for example, a read-only UI).
- **Injection:** bind variables; whitelist dynamic field names against `Schema.SObjectType.X.fields.getMap()`.
- **XSS:** in Visualforce, use `HTMLENCODE`/`JSENCODE`. LWC escapes by default, but avoid `lwc:dom="manual"` with untrusted HTML.
- **Secrets:** Named / External Credentials, protected custom metadata or settings in packages. Never put secrets in code or debug logs.
- **Least privilege:** permission sets and permission set groups instead of profiles; a dedicated integration user with an API-only profile.
- **Custom permissions** for feature gating: `FeatureManagement.checkPermission`.

```apex
// Dynamic field whitelist for a sortable LWC datatable
public with sharing class LearnerTableController {
    private static final Set<String> SORTABLE = new Set<String>{ 'LastName', 'Email', 'CreatedDate' };

    @AuraEnabled(cacheable=true)
    public static List<Contact> getLearners(String sortField, String sortDir) {
        if (!SORTABLE.contains(sortField)) { sortField = 'LastName'; }
        String dir = (sortDir == 'desc') ? 'DESC' : 'ASC';
        return Database.query(
            'SELECT Id, LastName, Email FROM Contact ORDER BY ' + sortField + ' ' + dir + ' LIMIT 200',
            AccessLevel.USER_MODE);
    }
}
```

---

### Q58. [Intermediate] How do you choose the right async mechanism?

| Need | Choose |
|---|---|
| Simple fire-and-forget with primitive params (legacy) | `@future` |
| Complex params, chaining, job Id, callouts, delays | **Queueable** (with `AsyncOptions` / `Finalizer` for robustness) |
| Millions of records, chunked processing | **Batch Apex** |
| Time-based recurring work | **Schedulable** (usually starting a batch or queueable) |
| Decoupled, event-driven, multiple subscribers | **Platform events** |
| React to record changes externally or asynchronously | **Change Data Capture** |

**Transaction Finalizers** (`System.Finalizer` attached with `System.attachFinalizer(...)` inside a Queueable) run after the queueable completes, **even if it failed with an unhandled exception**, which makes them ideal for logging and retry logic.

```apex
public class SyncFinalizer implements Finalizer {
    private Set<Id> ids;
    public SyncFinalizer(Set<Id> ids) { this.ids = ids; }
    public void execute(FinalizerContext ctx) {
        if (ctx.getResult() == ParentJobResult.UNHANDLED_EXCEPTION) {
            Logger.error('SyncFinalizer', ctx.getException());
            Logger.flush();
            // optional: re-enqueue a retry (finalizers can enqueue one job)
        }
    }
}

public class LearnerSyncQueueable implements Queueable, Database.AllowsCallouts {
    private Set<Id> ids;
    public LearnerSyncQueueable(Set<Id> ids) { this.ids = ids; }
    public void execute(QueueableContext ctx) {
        System.attachFinalizer(new SyncFinalizer(ids));
        ZohoIntegrationFacade.syncLearners(ids);
    }
}
```

---

### Q59. [Advanced] How would you refactor a 2,000-line legacy "Helper" class that a trigger calls?

A structured approach:

1. **Characterize** the current behavior with tests first. Add integration tests around the trigger and key methods to create a safety net.
2. **Identify responsibilities:** queries go to selectors, per-object rules to domain classes, processes to services, callouts to clients, and formatting to utils.
3. **Strangler approach:** extract one responsibility at a time and delegate the old method to the new class, keeping the signatures.
4. **Introduce a trigger handler** with bypass and recursion control.
5. **Bulkify** as you go (fix SOQL in loops) and add 200-record tests.
6. **Add security** (`USER_MODE`) in the extracted selectors.
7. **Remove dead code** once coverage shows it's unused, and confirm with stakeholders.
8. **Deploy in increments** behind CMDT kill-switches.

**Interview tip:** Emphasize **safety, meaning tests before refactoring, and incremental delivery**. Interviewers are looking for judgment, not a big-bang rewrite.

---

### Q60. [Advanced] Design question: "Design the integration and code structure for syncing student enrollments from Salesforce to an external LMS." How do you answer?

Structure your answer:

1. **Clarify requirements:** volume, latency (real-time or nightly), direction (one- or two-way), source of truth, error SLAs, and the LMS's API capabilities (bulk, upsert, rate limits).
2. **Pattern choice:**
   - Near real-time: an enrollment trigger or after-save flow publishes `Enrollment_Changed__e` (**Publish After Commit**). The subscriber enqueues a Queueable callout.
   - Nightly reconciliation: a Batch on `Sync_Status__c = 'Pending' OR 'Failed'`, scheduled.
3. **Code structure:**
   - `ProgramEnrollmentTrigger` → `ProgramEnrollmentTriggerHandler` (marks `Pending`, publishes the event)
   - `EnrollmentsSelector` (all queries, `USER_MODE` or documented system mode)
   - `LmsSyncService` (orchestration) using an `ILmsClient` interface with `LmsHttpClient`, decorated with logging and retry
   - `LmsMapper` (DTOs), `LmsSyncQueueable` (plus a Finalizer), `LmsReconciliationBatch` (Template Method base)
   - `Logger` (platform event, publish immediately), `CircuitBreaker`
4. **Config:** a Named Credential plus External Credential (OAuth client credentials), and CMDT for field mappings and batch size.
5. **Reliability:** idempotent upsert on `Enrollment_External_Id__c`, retries with backoff for 429/5xx, a dead-letter `Failed` status, and an alert on failure counts.
6. **Security:** an integration user with a minimal permission set, and FLS on the sync status fields.
7. **Testing:** a routing HTTP mock (success, 429 then success, 500 until giving up), a batch test with 200 records, stubbed selector unit tests, and event delivery tests.
8. **Monitoring:** a dashboard on `Log__c` and sync status, plus `AsyncApexJob` checks.

**Tie to your experience:** Map this to Education Cloud (`ProgramEnrollment`, `CourseOfferingParticipant`) and your Zoho and Data Cloud experience. Using real constraints you've met, like rate limits, partial failures and 500K-record volumes, makes the answer credible.

---

## Quick Revision Summary

- **Layers:** Trigger/Controller → Service → Domain + Selector → Unit of Work → DB; Integration client behind interfaces.
- **fflib:** Domain, Selector, UoW, Application factories, ApexMocks. Know the concepts even if you don't use the library.
- **Patterns:** Singleton (per-transaction static), Factory, Strategy (CMDT + `Type.forName`), Decorator (logging/retry clients), Facade (integration entry point), Builder (HTTP requests), Template Method (base sync batch), Observer (platform events), Command (`Callable`), Adapter (vendor DTOs).
- **DI:** constructor, `@TestVisible` setter, factory, CMDT + `Type.forName`, Stub API.
- **Logging:** a Publish Immediately platform event so logs survive rollback; buffer and flush; Nebula Logger.
- **SOLID** with concrete Apex examples; DRY/KISS/YAGNI.
- **Config:** CMDT (deployable config), hierarchy custom settings (per-user toggles), labels (UI text and translation).
- **Integrations:** request-reply, fire-and-forget, batch sync, remote call-in; retries with backoff (queueable delay up to 10 min); idempotency keys and external Id upserts; circuit breaker.
- **Reviews:** bulk, limits, security, error handling, tests, naming, deployability.
