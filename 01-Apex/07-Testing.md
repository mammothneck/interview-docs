# Apex Testing: Interview Q&A (3+ Years Level)

Interview questions on Apex testing, from test class basics to mocking, async testing, the Stub API and fixing flaky tests, with full code examples.

## Table of Contents

1. [Test Class Fundamentals](#1-test-class-fundamentals) (Q1–Q8)
2. [Test Data: @TestSetup, Factories, Test.loadData](#2-test-data-testsetup-factories-testloaddata) (Q9–Q15)
3. [Test.startTest / stopTest and Governor Limits](#3-teststarttest--stoptest-and-governor-limits) (Q16–Q18)
4. [System.runAs, Users, Permissions and Security Testing](#4-systemrunas-users-permissions-and-security-testing) (Q19–Q25)
5. [Callout Mocking: HTTP and SOAP](#5-callout-mocking-http-and-soap) (Q26–Q32)
6. [Testing Asynchronous Apex](#6-testing-asynchronous-apex) (Q33–Q40)
7. [Platform Events, CDC and SOSL](#7-platform-events-cdc-and-sosl) (Q41–Q43)
8. [Mocking and Dependency Injection (Stub API, ApexMocks)](#8-mocking-and-dependency-injection-stub-api-apexmocks) (Q44–Q48)
9. [Assertions, Negative and Bulk Tests](#9-assertions-negative-and-bulk-tests) (Q49–Q53)
10. [Coverage, Deployment and Test Execution](#10-coverage-deployment-and-test-execution) (Q54–Q57)
11. [Flaky Tests, Parallelism and Real-World Scenarios](#11-flaky-tests-parallelism-and-real-world-scenarios) (Q58–Q62)

---

## 1. Test Class Fundamentals

### Q1. [Beginner] What makes a class a test class, and what are the basic rules?

A test class is annotated with `@IsTest`. Rules and conventions:

- Test classes are usually `private`. They can be `public` only when other test classes need to share them, for example a public `@IsTest` `TestDataFactory`.
- Test methods are `static void`, take no arguments and are annotated with `@IsTest`. The old `testMethod` keyword is deprecated, so don't use it in new code.
- Code in an `@IsTest` class does **not** count against the org's Apex code size limit (6 MB of Apex characters by default) and is **not** included in coverage calculations.
- Test methods cannot make real callouts or send real emails. Email sends are accepted but not delivered.
- Every DML a test does is **rolled back** when the test method finishes. Nothing persists.
- Test methods cannot be called from non-test code.

```apex
@IsTest
private class EnrollmentServiceTest {

    @TestSetup
    static void makeData() {
        TestDataFactory.createAccounts(5, true);
    }

    @IsTest
    static void enrollStudent_createsEnrollment_whenSeatsAvailable() {
        // Arrange
        Account school = [SELECT Id FROM Account LIMIT 1];

        // Act
        Test.startTest();
        Id enrollmentId = EnrollmentService.enroll(school.Id, 'MATH-101');
        Test.stopTest();

        // Assert
        Assert.isNotNull(enrollmentId, 'Enrollment should be created');
    }
}
```

**Interview tip:** Name test methods `methodUnderTest_expectedBehavior_condition`. The names then read like a specification, and a failure tells you exactly what broke.

---

### Q2. [Beginner] Can test methods see existing org data by default?

No. Since API version 24.0, test methods are **isolated from org data**. They see only the data they create. The exceptions are setup and metadata-like objects that are always visible:

- `User`, `Profile`, `Organization`, `UserRole`, `RecordType`, `ApexClass`, `ApexTrigger`, `ApexComponent`, `ApexPage`, `CronTrigger` (for jobs the test schedules) and similar setup objects
- Custom metadata types (`__mdt`) are visible, because they are metadata, not data
- Custom **settings** are **not** visible. They are data, so you must insert them in the test.

```apex
@IsTest
static void customSettingsAreNotVisible() {
    // Returns an empty object with null fields: test data isolation
    Integration_Settings__c s = Integration_Settings__c.getOrgDefaults();
    Assert.isNull(s.Id, 'Org defaults are not visible in tests unless inserted');

    insert new Integration_Settings__c(SetupOwnerId = UserInfo.getOrganizationId(),
                                       Endpoint__c = 'https://example.test');
    Assert.areEqual('https://example.test',
        Integration_Settings__c.getOrgDefaults().Endpoint__c);
}
```

**Follow-up:** "Why is this isolation good?" Tests become deterministic and portable. They pass the same way in a fresh scratch org, a sandbox and production, and they don't break when someone deletes a record.

---

### Q3. [Intermediate] When is `@IsTest(SeeAllData=true)` acceptable?

Rarely. Legitimate cases:

- Objects you cannot create in tests, or that depend on org configuration you can't reproduce. Historically some reporting objects, and certain managed package or Connect API scenarios. `ConnectApi` methods generally need `SeeAllData=true` unless you use their test-specific setters.
- Reading data like `Report` metadata records in old patterns.

The classic historical reason, the **standard price book**, no longer applies. Use `Test.getStandardPricebookId()`:

```apex
@IsTest
static void createOpportunityLineItem() {
    Id stdPbId = Test.getStandardPricebookId();

    Product2 p = new Product2(Name = 'Semester Fee', IsActive = true);
    insert p;

    PricebookEntry stdPbe = new PricebookEntry(
        Pricebook2Id = stdPbId, Product2Id = p.Id, UnitPrice = 1000, IsActive = true);
    insert stdPbe;

    // A custom price book needs a standard price entry first
    Pricebook2 custom = new Pricebook2(Name = 'Education', IsActive = true);
    insert custom;
    insert new PricebookEntry(Pricebook2Id = custom.Id, Product2Id = p.Id,
                              UnitPrice = 900, IsActive = true);
}
```

Downsides of `SeeAllData=true`:

- Tests depend on org data and break when that data changes.
- They can't use `@TestSetup`. A class with `SeeAllData=true` can't have `@TestSetup` methods.
- They can't run with `isParallel=true`.
- They are slower and can collide with real records, for example duplicate rules and unique fields.

**Interview tip:** Saying "I've never needed `SeeAllData=true`, even for price books, because `Test.getStandardPricebookId()` exists" signals maturity.

---

### Q4. [Beginner] What does a good test structure look like? Explain Arrange-Act-Assert.

- **Arrange:** create data, set mocks and configure users.
- **Act:** call exactly the unit under test, inside `Test.startTest()/stopTest()`.
- **Assert:** verify outcomes such as returned values, DB state, sent events and enqueued jobs, each with a meaningful message.

A test without assertions is a coverage test, not a real test. Reviewers and Salesforce Code Analyzer (PMD rule `ApexUnitTestClassShouldHaveAsserts`) flag it.

```apex
@IsTest
static void calculateGpa_returnsWeightedAverage() {
    // Arrange
    List<Course_Grade__c> grades = new List<Course_Grade__c>{
        new Course_Grade__c(Credits__c = 3, Grade_Points__c = 4.0),
        new Course_Grade__c(Credits__c = 1, Grade_Points__c = 2.0)
    };

    // Act
    Test.startTest();
    Decimal gpa = GpaCalculator.calculate(grades);
    Test.stopTest();

    // Assert
    Assert.areEqual(3.5, gpa, 'GPA should be weighted by credits: (12 + 2) / 4');
}
```

---

### Q5. [Intermediate] Which test-related annotations and `Test` methods should you know?

| Item | Purpose |
|---|---|
| `@IsTest` | Marks a class or method as test code. Can also mark non-test helper classes, such as mocks and factories, so they're excluded from coverage. |
| `@IsTest(SeeAllData=true)` | Opens access to org data (avoid). |
| `@IsTest(isParallel=true)` | Lets the test class run in parallel even when parallel testing is disabled org-wide. |
| `@TestSetup` | Creates common data once per class. Rolled back to that state for each method. |
| `@TestVisible` | Makes private members visible to test classes. |
| `Test.startTest()/stopTest()` | Fresh limits; async runs synchronously at `stopTest`. |
| `Test.setMock()` | Registers `HttpCalloutMock` or `WebServiceMock`. |
| `Test.createStub()` | Stub API mocking. |
| `Test.setFixedSearchResults()` | Defines SOSL results. |
| `Test.loadData()` | Loads CSV from a static resource. |
| `Test.getStandardPricebookId()` | Standard price book Id. |
| `Test.getEventBus().deliver()` | Delivers published platform events synchronously. |
| `Test.enableChangeDataCapture()` | Enables CDC event generation in tests. |
| `Test.setCreatedDate(Id, Datetime)` | Back-dates `CreatedDate` of a test record. |
| `Test.isRunningTest()` | True when running test code (use sparingly). |
| `Test.setCurrentPage()` | For Visualforce controller tests. |
| `Test.calculatePermissionSetGroup()` | Forces recalculation of a permission set group's aggregated permissions in a test. |

---

### Q6. [Intermediate] What is `@TestVisible` and when should you use it?

`@TestVisible` lets test classes access `private` or `protected` members, such as fields, methods, inner classes and constructors, without widening their visibility for production code.

Good uses:

- Injecting a dependency: `@TestVisible private static IStudentSelector selector = new StudentSelector();`
- Overriding a configuration value in tests: `@TestVisible private static Integer batchSize = 200;`
- Flags that control chaining in async jobs, or simulating a failure path

Bad use: exposing everything so tests can poke at internals. Testing implementation instead of behavior makes tests brittle.

```apex
public with sharing class ZohoSyncService {
    @TestVisible
    private static Boolean simulateTimeout = false;

    @TestVisible
    private static IZohoClient client = new ZohoHttpClient();

    public static void syncContacts(List<Contact> contacts) {
        client.upsertContacts(contacts);
    }
}
```

---

### Q7. [Beginner] Can a test method make a real HTTP callout or send a real email?

- **Callouts:** No. Without a mock, the test fails with *"Methods defined as TestMethod do not support Web service callouts"*. Register a mock with `Test.setMock()`.
- **Email:** `Messaging.sendEmail` executes but no email is delivered. You can verify the send with `Limits.getEmailInvocations()` inside `startTest/stopTest`.

```apex
@IsTest
static void sendsWelcomeEmail() {
    Contact c = new Contact(LastName = 'Student', Email = 's@example.test');
    insert c;

    Test.startTest();
    WelcomeEmailService.send(new List<Id>{ c.Id });
    Integer invocations = Limits.getEmailInvocations();
    Test.stopTest();

    Assert.areEqual(1, invocations, 'One sendEmail call expected (bulkified)');
}
```

Read `Limits.getEmailInvocations()` **before** `Test.stopTest()`. After `stopTest`, the limits context resets to the outer context.

---

### Q8. [Intermediate] Which things don't run, or run differently, in tests?

- **Async Apex** (future, queueable, batch, schedulable) runs only when `Test.stopTest()` is called, or at the end of the test if `startTest` is absent. With no `startTest/stopTest`, async jobs may never execute in a way you can assert on.
- **Platform events** are delivered after `Test.stopTest()` or on `Test.getEventBus().deliver()`.
- **Emails** are not delivered.
- **Callouts** need mocks.
- **Workflow rules, process builders, flows, validation rules, duplicate rules and assignment rules** do run when the DML happens. Your test exercises the whole automation stack, which is a common source of flaky failures when admins add a validation rule.
- **Approval processes** can be tested with `Approval.process`.
- **Sharing recalculation**: sharing rules are evaluated, but some deferred recalculation scenarios behave differently.

**Tie to your experience:** When an admin adds a required field or validation rule on an Education Cloud object such as `Contact` or `IndividualApplication`, tests that use a central `TestDataFactory` only need one fix in the factory instead of 40 test classes.

---

## 2. Test Data: @TestSetup, Factories, Test.loadData

### Q9. [Intermediate] How does `@TestSetup` work? What are its rules and gotchas?

A method annotated with `@TestSetup` runs **once per test class** before the test methods. Its records are created once. Each test method then starts from that state, and changes a test method makes are **rolled back** before the next method runs.

Rules and gotchas:

1. **Re-query in every test method.** Static variables set in `@TestSetup` are **not** retained. Each test method runs in its own context, so only the database state carries over.
2. A class can have only one `@TestSetup` method.
3. It is not allowed in classes with `@IsTest(SeeAllData=true)`.
4. If `@TestSetup` throws, every test method in the class fails.
5. Setup DML counts against a separate limit context, not each test method's limits.
6. It improves speed because data is inserted once rather than once per method.

```apex
@IsTest
private class StudentTriggerHandlerTest {

    // Static vars set here are NOT visible in test methods
    static Id setupAccountId;

    @TestSetup
    static void setup() {
        Account school = TestDataFactory.createAccount('Riverside High', true);
        setupAccountId = school.Id; // lost after setup finishes
        TestDataFactory.createStudents(school.Id, 10, true);
    }

    @IsTest
    static void updateStudents_setsStatus() {
        Assert.isNull(setupAccountId, 'Static from @TestSetup is not retained');

        // Re-query instead
        List<Contact> students = [SELECT Id, Status__c FROM Contact];
        for (Contact s : students) { s.Status__c = 'Enrolled'; }

        Test.startTest();
        update students;
        Test.stopTest();

        Assert.areEqual(10, [SELECT COUNT() FROM Contact WHERE Status__c = 'Enrolled']);
    }

    @IsTest
    static void deleteStudents_isolatedFromOtherTest() {
        // Still sees all 10 students: changes from other methods were rolled back
        Assert.areEqual(10, [SELECT COUNT() FROM Contact]);
    }
}
```

**Follow-up:** "How do you find a specific record created in setup?" Query by a unique, meaningful value such as `Name` or an external Id. Don't rely on `LIMIT 1` ordering.

---

### Q10. [Intermediate] Implement a reusable Test Data Factory. What makes a good one?

Characteristics of a good factory:

- `@IsTest` and `public`, so it's excluded from coverage and code size but usable by all test classes.
- **Bulk-first** methods: `createX(Integer count, Boolean doInsert)`.
- Sets **all required fields** and valid defaults that satisfy validation rules.
- Allows **overrides**, for example with a `Map<SObjectField, Object>` or by returning unsaved records the caller can tweak.
- Generates **unique values** such as usernames and external Ids to avoid duplicate or unique-constraint failures.
- Centralizes user creation.

```apex
@IsTest
public class TestDataFactory {

    private static Integer uniqueCounter = 0;

    private static String uniqueSuffix() {
        uniqueCounter++;
        return String.valueOf(uniqueCounter) + '_' +
               String.valueOf(Crypto.getRandomInteger()).replace('-', '');
    }

    // ---------- Accounts ----------
    public static Account createAccount(String name, Boolean doInsert) {
        return createAccounts(1, doInsert, new Map<SObjectField, Object>{ Account.Name => name })[0];
    }

    public static List<Account> createAccounts(Integer count, Boolean doInsert) {
        return createAccounts(count, doInsert, null);
    }

    public static List<Account> createAccounts(Integer count, Boolean doInsert,
                                               Map<SObjectField, Object> overrides) {
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < count; i++) {
            Account a = new Account(
                Name = 'Test Institution ' + i,
                Industry = 'Education',
                BillingCountry = 'India'
            );
            applyOverrides(a, overrides);
            accounts.add(a);
        }
        if (doInsert) { insert accounts; }
        return accounts;
    }

    // ---------- Contacts (students) ----------
    public static List<Contact> createStudents(Id accountId, Integer count, Boolean doInsert) {
        List<Contact> students = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            students.add(new Contact(
                AccountId = accountId,
                FirstName = 'Student',
                LastName = 'Test' + i,
                Email = 'student' + i + '_' + uniqueSuffix() + '@example.test'
            ));
        }
        if (doInsert) { insert students; }
        return students;
    }

    // ---------- Users ----------
    public static User createUser(String profileName, Boolean doInsert) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        String suffix = uniqueSuffix();
        User u = new User(
            ProfileId = p.Id,
            LastName = 'TestUser',
            Alias = 'tu' + suffix.left(6),
            Email = 'testuser' + suffix + '@example.test',
            Username = 'testuser' + suffix + '@example.test.myridius',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Asia/Kolkata'
        );
        if (doInsert) { insert u; }
        return u;
    }

    public static void assignPermissionSet(Id userId, String permSetApiName) {
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permSetApiName LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = ps.Id);
    }

    // ---------- Helpers ----------
    private static void applyOverrides(SObject record, Map<SObjectField, Object> overrides) {
        if (overrides == null) { return; }
        for (SObjectField f : overrides.keySet()) {
            record.put(f, overrides.get(f));
        }
    }
}
```

**Interview tip:** Mention that the factory is the one place to fix things when an admin adds a required field. It also makes tests readable, because each test states only the fields that matter to it.

**Follow-up:** "Builder-style factories?" Some teams use fluent builders, for example `new StudentBuilder().withStatus('Enrolled').inSchool(acc).build()`. This is more readable for complex objects.

---

### Q11. [Intermediate] How do you create test data for Education Cloud-style objects?

Education Cloud, the newer Education Data Architecture (EDA successor on core), uses standard objects such as `LearningProgram`, `LearningCourse`, `AcademicTerm`, `CourseOffering`, `ProgramEnrollment`, `CourseOfferingParticipant`, `IndividualApplication` and `ContactProfile`, plus `Account`/`Contact` with person account or household models. Exact required fields depend on the org's release and setup, so keep creation logic in the factory and verify field names in your org.

Key points:

- Follow the **dependency order**: Account (institution) → Contact (learner) → LearningProgram → ProgramEnrollment, and so on.
- Insert parents in bulk first, then build children with the parent Ids.
- If the org uses person accounts, query the person account record type and populate `FirstName`/`LastName` on Account.

```apex
@IsTest
public class EduTestDataFactory {

    public static Map<String, SObject> createEnrollmentGraph(Integer learnerCount) {
        Account institution = new Account(Name = 'Test University');
        insert institution;

        List<Contact> learners = new List<Contact>();
        for (Integer i = 0; i < learnerCount; i++) {
            learners.add(new Contact(LastName = 'Learner' + i, AccountId = institution.Id));
        }
        insert learners;

        LearningProgram program = new LearningProgram(Name = 'B.Sc Computer Science');
        insert program;

        List<ProgramEnrollment> enrollments = new List<ProgramEnrollment>();
        for (Contact c : learners) {
            enrollments.add(new ProgramEnrollment(
                Name = 'PE-' + c.LastName,
                LearnerContactId = c.Id,
                LearningProgramId = program.Id,
                AccountId = institution.Id,
                Status = 'Active'
            ));
        }
        insert enrollments;

        return new Map<String, SObject>{
            'institution' => institution,
            'program' => program
        };
    }
}
```

**Tie to your experience:** "In my Education Cloud project the factory built the full learner → program enrollment → course offering participant graph. Each trigger test then needed two or three lines of setup, which is a big part of how we kept 90% coverage maintainable."

---

### Q12. [Intermediate] What is `Test.loadData`, and when would you use it?

`Test.loadData(SObjectType, staticResourceName)` inserts records from a CSV file stored as a static resource and returns `List<SObject>`. The first CSV row holds field API names.

```apex
// Static resource "TestStudents" (CSV):
// LastName,FirstName,Email
// Rao,Anita,anita@example.test
// Khan,Imran,imran@example.test

@IsTest
static void loadStudentsFromCsv() {
    List<SObject> loaded = Test.loadData(Contact.SObjectType, 'TestStudents');
    Assert.areEqual(2, loaded.size());
}
```

Pros: non-developers can maintain large reference datasets. Cons: CSV files must be kept in sync with schema changes, relationships between files are awkward, and the dataset is static. Most teams prefer code factories, using `loadData` for reference or lookup data such as a list of course codes.

---

### Q13. [Advanced] How do you test logic that depends on `CreatedDate`, `LastModifiedDate` or other system fields?

- `Test.setCreatedDate(recordId, datetime)` back-dates `CreatedDate` for a record inserted in the test.
- Read-only fields like `LastModifiedDate` or formula fields can't be set directly. Options:
  - **Deserialize JSON** into an SObject to build an **in-memory** record with read-only fields populated. This is useful for unit tests that don't hit the DB.
  - Abstract "now" behind a clock class you can override in tests.

```apex
@IsTest
static void staleApplications_areFlagged() {
    IndividualApplication app = new IndividualApplication(/* required fields */);
    insert app;
    Test.setCreatedDate(app.Id, Datetime.now().addDays(-45));

    Test.startTest();
    Database.executeBatch(new StaleApplicationBatch());
    Test.stopTest();

    // assert flagged
}

@IsTest
static void inMemoryRecordWithReadOnlyField() {
    Account a = (Account) JSON.deserialize(
        '{"attributes":{"type":"Account"},"Name":"X","LastModifiedDate":"2025-01-01T00:00:00.000Z"}',
        Account.class);
    Assert.areEqual(2025, a.LastModifiedDate.year());
}
```

Clock abstraction:

```apex
public class Clock {
    @TestVisible private static Datetime fixedNow;
    public static Datetime now() { return fixedNow != null ? fixedNow : Datetime.now(); }
}
```

---

### Q14. [Intermediate] How do you create records with relationships efficiently in a factory without DML in loops?

Insert by **layer**: all parents in one DML, then all children, then grandchildren. Alternatively, use a Unit of Work, where `fflib_SObjectUnitOfWork.registerNew(child, Contact.AccountId, parent)` resolves the relationships.

You can also use **external Id foreign keys**: set the parent reference with `new Account(External_Id__c = 'X')` on the child's relationship field. Parent and child can then be inserted in one `Database.insert` call **when using a list containing both types**, as long as parents are listed before children and the external Id is defined.

```apex
Account parentRef = new Account(Institution_Code__c = 'UNI-001');
Contact child = new Contact(LastName = 'Learner', Account = parentRef);
Account parent = new Account(Name = 'Uni', Institution_Code__c = 'UNI-001');

Database.insert(new List<SObject>{ parent, child }); // parent before child
```

---

### Q15. [Intermediate] How do you handle custom metadata in tests, since you can't insert it with DML?

Custom metadata records are visible in tests, but you **can't DML them**, so your test depends on whatever records are deployed. Options:

1. **Inject** the records. Wrap the CMDT access in a selector or provider with a `@TestVisible` override and build in-memory records:

```apex
public with sharing class RoutingConfig {
    @TestVisible
    private static List<Routing_Rule__mdt> rulesOverride;

    public static List<Routing_Rule__mdt> getRules() {
        if (rulesOverride != null) { return rulesOverride; }
        return Routing_Rule__mdt.getAll().values();
    }
}

@IsTest
static void routesByRule() {
    RoutingConfig.rulesOverride = new List<Routing_Rule__mdt>{
        new Routing_Rule__mdt(DeveloperName = 'Test', Queue__c = 'Admissions', Active__c = true)
    };
    // ... act + assert
}
```

2. Read-only fields like `DeveloperName` can be set on an in-memory `__mdt` instance via the constructor, as shown above. For other system fields, use JSON deserialization.
3. You can't use the Metadata API deploy (`Metadata.Operations.enqueueDeployment`) to create records in a test synchronously, and doing so would be wrong for a unit test anyway.

---

## 3. Test.startTest / stopTest and Governor Limits

### Q16. [Intermediate] What exactly do `Test.startTest()` and `Test.stopTest()` do?

1. **Fresh governor limits.** Code between `startTest` and `stopTest` gets its own set of limits, so setup DML and SOQL don't eat into the limits of the code under test.
2. **Async execution.** All async work enqueued after `startTest` (future, queueable, batch, scheduled jobs, and platform events published) **runs synchronously when `stopTest()` is called**, before the next line executes. You can then assert its results.
3. Each test method can call `startTest` and `stopTest` **only once**.

```apex
@IsTest
static void queueableUpdatesRecords() {
    Account a = TestDataFactory.createAccount('Uni', true);   // setup limits

    Test.startTest();                      // new limits context
    System.enqueueJob(new AccountEnricher(new List<Id>{ a.Id }));
    Integer queries = Limits.getQueries(); // queries used in this context
    Test.stopTest();                       // queueable executes here, synchronously

    Account updated = [SELECT Description FROM Account WHERE Id = :a.Id];
    Assert.areEqual('Enriched', updated.Description);
}
```

**Follow-up:** "What if you don't call `stopTest`?" Async work runs at the end of the test method, after your assertions, so you can't assert on it. Always wrap async calls in `startTest/stopTest`.

---

### Q17. [Advanced] How do you prove code is bulk-safe, and how do you assert on limit usage?

Run your logic with 200+ records inside `startTest/stopTest` and capture `Limits.*` values **before** `stopTest`.

```apex
@IsTest
static void triggerIsBulkSafe() {
    Account school = TestDataFactory.createAccount('Uni', true);
    List<Contact> students = TestDataFactory.createStudents(school.Id, 200, false);

    Test.startTest();
    insert students;
    Integer soqlUsed = Limits.getQueries();
    Integer dmlUsed = Limits.getDmlStatements();
    Test.stopTest();

    Assert.isTrue(soqlUsed <= 5, 'Trigger must not query per record. Used: ' + soqlUsed);
    Assert.isTrue(dmlUsed <= 3, 'Trigger must not DML per record. Used: ' + dmlUsed);
}
```

Asserting exact limit numbers can be brittle, because other automation like flows adds queries. Use upper bounds and document them.

**Tie to your experience:** "For our Data Cloud sync jobs processing 500K+ records, we tested each batch's `execute` with a full 200-record scope and asserted SOQL/DML stayed constant. That catches the classic query-in-a-loop regression in code review."

---

### Q18. [Advanced] How do you test a callout that has to happen after DML, given "You have uncommitted work pending"?

In real transactions you can't make a callout after DML in the same transaction. In tests, a common situation is inserting setup data and then calling a method that makes a callout. The standard pattern is:

- Do setup DML **before** `Test.startTest()`, ideally in `@TestSetup`.
- Make the callout **inside** `startTest/stopTest` after `Test.setMock`.

If the **code under test itself** does DML and then a callout, that is a real production bug. Fix the design by moving the callout into a Queueable with `Database.AllowsCallouts`, or doing the callout first and the DML after. The test is correctly telling you something.

```apex
@IsTest
static void syncAfterSetupData() {
    Contact c = new Contact(LastName = 'Learner');
    insert c;                                // setup DML

    Test.setMock(HttpCalloutMock.class, new ZohoMock(200, '{"status":"ok"}'));

    Test.startTest();
    ZohoSyncService.pushContact(c.Id);       // callout
    Test.stopTest();
}
```

---

## 4. System.runAs, Users, Permissions and Security Testing

### Q19. [Intermediate] What does `System.runAs` enforce, and what doesn't it enforce?

`System.runAs(user) { ... }` changes the **user context** for the block:

- **Enforced:** record-level sharing for code running `with sharing`, based on the user's role, ownership and sharing rules. `UserInfo` methods return that user.
- **Not enforced:** user permissions, object CRUD and field-level security. Apex runs in system mode for CRUD/FLS unless the code itself enforces them with `WITH USER_MODE`, `AccessLevel.USER_MODE`, `Security.stripInaccessible` or `Schema` describe checks.
- `runAs` doesn't check user license limits, so you can create users beyond license counts in tests.
- `runAs` can only be used in test methods.
- Inside `runAs`, setup and non-setup DML are in separate contexts, which is how you avoid **mixed DML** errors.

So `runAs` alone doesn't prove your FLS works. It proves FLS checks work only if your code performs them.

```apex
@IsTest
static void sharing_restrictsVisibility() {
    User advisor = TestDataFactory.createUser('Standard User', true);
    Account privateAcc = TestDataFactory.createAccount('Private', true); // owned by test runner

    System.runAs(advisor) {
        // With OWD Private and a with-sharing selector, the advisor can't see it
        List<Account> visible = AccountSelector.selectAll();
        Assert.areEqual(0, visible.size(), 'Advisor should not see records they do not own');
    }
}
```

Note that the outcome depends on the org's OWD. Tests that assume a sharing model are org-config dependent and should document that assumption.

---

### Q20. [Intermediate] What is a Mixed DML error and how do you avoid it in tests?

Mixed DML happens when one transaction performs DML on **setup objects** (`User`, `UserRole`, `Group`, `GroupMember`, `PermissionSetAssignment`, `QueueSObject` and others) and **non-setup objects** (`Account`, custom objects) together. The error is `MIXED_DML_OPERATION`.

In tests, wrap one set of operations in `System.runAs`:

```apex
@IsTest
static void createUserAndAccount() {
    User admin = TestDataFactory.createUser('System Administrator', false);

    // Setup-object DML inside runAs isolates it
    System.runAs(new User(Id = UserInfo.getUserId())) {
        insert admin;
        TestDataFactory.assignPermissionSet(admin.Id, 'Admissions_Officer');
    }

    // Non-setup DML outside
    insert new Account(Name = 'Uni');
}
```

In production code, separate the two with `@future` or a Queueable for the setup DML.

**Follow-up:** "`runAs(new User(Id = UserInfo.getUserId()))`?" Running as the current user is the usual trick just to get a separate DML context.

---

### Q21. [Intermediate] How do you test permission-set-based behavior?

Create a user with a **minimal profile** such as "Minimum Access - Salesforce" (or "Standard User"), assign the permission set, then `runAs`. Using minimal profiles makes the test verify your permission set, not the profile.

```apex
@IsTest
private class AdmissionsControllerPermissionTest {

    @TestSetup
    static void setup() {
        User officer = TestDataFactory.createUser('Minimum Access - Salesforce', false);
        officer.LastName = 'Officer';
        User noPerm = TestDataFactory.createUser('Minimum Access - Salesforce', false);
        noPerm.LastName = 'NoPerm';
        insert new List<User>{ officer, noPerm };

        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Admissions_Officer'];
        insert new PermissionSetAssignment(AssigneeId = officer.Id, PermissionSetId = ps.Id);
    }

    @IsTest
    static void officerCanReadApplications() {
        User officer = [SELECT Id FROM User WHERE LastName = 'Officer' LIMIT 1];
        System.runAs(officer) {
            Test.startTest();
            List<IndividualApplication> apps = AdmissionsController.getApplications();
            Test.stopTest();
            Assert.isNotNull(apps);
        }
    }

    @IsTest
    static void userWithoutPermissionGetsError() {
        User noPerm = [SELECT Id FROM User WHERE LastName = 'NoPerm' LIMIT 1];
        System.runAs(noPerm) {
            try {
                AdmissionsController.getApplications();
                Assert.fail('Expected an exception for user without access');
            } catch (AuraHandledException e) {
                Assert.isTrue(true);
            }
        }
    }
}
```

**Permission set groups:** aggregated permissions are calculated asynchronously. In tests, call `Test.calculatePermissionSetGroup(psgId)` before relying on a group's permissions.

Using Custom Permissions? Check with `FeatureManagement.checkPermission('Can_Approve_Scholarship')` in code. In tests, assign a permission set containing the custom permission.

---

### Q22. [Advanced] How do you test FLS/CRUD enforcement with `WITH USER_MODE` and `AccessLevel.USER_MODE`?

User mode (`WITH USER_MODE` in SOQL, `Database.query(q, AccessLevel.USER_MODE)`, `insert as user`, `Database.insert(records, AccessLevel.USER_MODE)`) enforces CRUD, FLS **and** sharing for the running user. Test it by running as a user who lacks access:

```apex
// Code under test
public with sharing class ScholarshipSelector {
    public static List<Scholarship__c> selectAll() {
        return [SELECT Id, Name, Amount__c FROM Scholarship__c WITH USER_MODE];
    }
}

@IsTest
static void userWithoutObjectAccess_getsQueryException() {
    User u = TestDataFactory.createUser('Minimum Access - Salesforce', true);
    System.runAs(u) {
        try {
            ScholarshipSelector.selectAll();
            Assert.fail('Expected QueryException due to missing object/field access');
        } catch (QueryException e) {
            // Message mentions the inaccessible object or field
            Assert.isNotNull(e.getMessage());
        }
    }
}

@IsTest
static void stripInaccessible_removesRestrictedField() {
    User u = TestDataFactory.createUser('Minimum Access - Salesforce', true);
    TestDataFactory.assignPermissionSet(u.Id, 'Scholarship_Read_No_Amount'); // read object, no Amount__c FLS
    insert new Scholarship__c(Name = 'Merit', Amount__c = 5000);

    System.runAs(u) {
        List<Scholarship__c> raw = [SELECT Id, Name, Amount__c FROM Scholarship__c];
        SObjectAccessDecision d = Security.stripInaccessible(AccessType.READABLE, raw);
        Scholarship__c cleaned = (Scholarship__c) d.getRecords()[0];
        Assert.isFalse(cleaned.isSet('Amount__c'), 'Amount__c should be stripped');
        Assert.isTrue(d.getRemovedFields().get('Scholarship__c').contains('Amount__c'));
    }
}
```

`WITH SECURITY_ENFORCED` (older) throws `System.QueryException` on inaccessible fields. `WITH USER_MODE` is now recommended over it because it also covers WHERE-clause fields and polymorphic fields and reports all errors.

**Tie to your experience:** "I enforced FLS/CRUD across 20+ LWC controllers. For each controller we had a positive test as a user with the permission set and a negative test as a Minimum Access user, asserting the `AuraHandledException`. That stopped regressions when someone added a field to a query but not to the permission set."

---

### Q23. [Intermediate] How do you test `@AuraEnabled` methods used by LWC?

They're plain static methods, so call them directly. Important points:

- Wrap errors in `AuraHandledException` in the controller so LWC gets a readable message. In tests, `AuraHandledException.getMessage()` returns "Script-thrown exception" unless you call `setMessage()`. A common pattern is `AuraHandledException e = new AuraHandledException(msg); e.setMessage(msg); throw e;`.
- `cacheable=true` methods can't do DML. Test that they're read-only.
- Test as the actual persona with `runAs`, plus a permission set.

```apex
public with sharing class StudentPortalController {
    @AuraEnabled(cacheable=true)
    public static List<Contact> getMyClassmates(Id courseOfferingId) {
        try {
            return [SELECT Id, Name FROM Contact
                    WHERE Id IN (SELECT ParticipantContactId FROM CourseOfferingParticipant
                                 WHERE CourseOfferingId = :courseOfferingId)
                    WITH USER_MODE];
        } catch (Exception ex) {
            AuraHandledException ahe = new AuraHandledException(ex.getMessage());
            ahe.setMessage(ex.getMessage());
            throw ahe;
        }
    }
}

@IsTest
static void getMyClassmates_wrapsErrors() {
    User u = TestDataFactory.createUser('Minimum Access - Salesforce', true);
    System.runAs(u) {
        try {
            StudentPortalController.getMyClassmates(null);
            Assert.fail('Expected AuraHandledException');
        } catch (AuraHandledException e) {
            Assert.isFalse(e.getMessage().contains('Script-thrown'),
                'Message should be human readable, got: ' + e.getMessage());
        }
    }
}
```

---

### Q24. [Intermediate] How do you create test users safely, without unique username clashes?

- Usernames must be unique **across all Salesforce orgs**, not just yours. Use a random or timestamp suffix plus a unique domain: `'u' + DateTime.now().getTime() + Crypto.getRandomInteger() + '@test.myridius.example'`.
- Query `Profile` by `Name`, which is visible in tests, never by a hardcoded Id. Note that profile names can be localized in some orgs, so querying by `UserType`/`PermissionsXxx` or using a well-known profile is safer.
- Wrap user insertion in `runAs` when non-setup DML also happens.
- For portal or community users, the Contact's Account owner must have a role. Create a user with a `UserRole` to own the account, inside `runAs`.

```apex
@IsTest
static void createCommunityUser() {
    UserRole r = new UserRole(Name = 'Test Role');
    insert r;
    User owner = TestDataFactory.createUser('System Administrator', false);
    owner.UserRoleId = r.Id;
    insert owner;

    User portalUser;
    System.runAs(owner) {
        Account acc = new Account(Name = 'Student Household', OwnerId = owner.Id);
        insert acc;
        Contact c = new Contact(LastName = 'Learner', AccountId = acc.Id);
        insert c;

        portalUser = TestDataFactory.createUser('Customer Community User', false);
        portalUser.ContactId = c.Id;
        insert portalUser;
    }
    Assert.isNotNull(portalUser.Id);
}
```

The profile name `Customer Community User` must exist in your org, which depends on the licenses you have.

---

### Q25. [Advanced] Does `runAs` affect `with sharing` vs `without sharing` classes differently?

Yes. `runAs` sets the user, but whether sharing is applied depends on the **class's sharing declaration**:

- `with sharing`: the running user's record access is enforced.
- `without sharing`: all records are visible regardless of the running user.
- `inherited sharing`: takes the caller's mode. If it's an entry point, such as an Aura/LWC controller, it defaults to `with sharing`.
- No keyword: inherits from the caller. As an entry point it historically runs without sharing, except that Aura/LWC-invoked code defaults to with sharing in newer API versions. Always declare explicitly.

Test both: a `with sharing` selector should return 0 rows for an unprivileged user, and a `without sharing` "system" helper (for example, rollups) should still work.

---

## 5. Callout Mocking: HTTP and SOAP

### Q26. [Intermediate] Write a full `HttpCalloutMock` implementation and test for a REST integration.

```apex
// ---------- Production code ----------
public with sharing class ZohoCrmClient {
    public class ZohoException extends Exception {}

    public static String createLead(String lastName, String email) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_CRM/crm/v2/Leads'); // Named Credential
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(20000);
        req.setBody(JSON.serialize(new Map<String, Object>{
            'data' => new List<Object>{
                new Map<String, Object>{ 'Last_Name' => lastName, 'Email' => email }
            }
        }));

        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() != 201 && res.getStatusCode() != 200) {
            throw new ZohoException('Zoho error ' + res.getStatusCode() + ': ' + res.getBody());
        }
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        List<Object> data = (List<Object>) body.get('data');
        Map<String, Object> first = (Map<String, Object>) data[0];
        Map<String, Object> details = (Map<String, Object>) first.get('details');
        return (String) details.get('id');
    }
}

// ---------- Mock (reusable, @IsTest so excluded from coverage) ----------
@IsTest
public class ZohoHttpMock implements HttpCalloutMock {
    private Integer statusCode;
    private String body;
    public HttpRequest lastRequest; // capture for assertions

    public ZohoHttpMock(Integer statusCode, String body) {
        this.statusCode = statusCode;
        this.body = body;
    }

    public HttpResponse respond(HttpRequest req) {
        lastRequest = req;
        HttpResponse res = new HttpResponse();
        res.setStatusCode(statusCode);
        res.setHeader('Content-Type', 'application/json');
        res.setBody(body);
        return res;
    }
}

// ---------- Test ----------
@IsTest
private class ZohoCrmClientTest {

    @IsTest
    static void createLead_returnsZohoId_on201() {
        ZohoHttpMock mock = new ZohoHttpMock(201,
            '{"data":[{"code":"SUCCESS","details":{"id":"4876876000000123"}}]}');
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        String zohoId = ZohoCrmClient.createLead('Sharma', 'sharma@example.test');
        Test.stopTest();

        Assert.areEqual('4876876000000123', zohoId);
        Assert.areEqual('POST', mock.lastRequest.getMethod());
        Assert.isTrue(mock.lastRequest.getEndpoint().startsWith('callout:Zoho_CRM'));
        Map<String, Object> sent = (Map<String, Object>) JSON.deserializeUntyped(mock.lastRequest.getBody());
        Assert.isTrue(sent.containsKey('data'), 'Payload must wrap records in data[]');
    }

    @IsTest
    static void createLead_throws_on500() {
        Test.setMock(HttpCalloutMock.class, new ZohoHttpMock(500, '{"message":"server error"}'));
        Test.startTest();
        try {
            ZohoCrmClient.createLead('Sharma', 'sharma@example.test');
            Assert.fail('Expected ZohoException');
        } catch (ZohoCrmClient.ZohoException e) {
            Assert.isTrue(e.getMessage().contains('500'));
        }
        Test.stopTest();
    }
}
```

Points to make in an interview:

- **Capture the request** in the mock and assert on endpoint, method, headers and body. Many candidates only test the response path.
- Test **success, 4xx, 5xx, malformed JSON and timeout** paths. Simulate a timeout by throwing `CalloutException` from `respond`.
- Mark mocks `@IsTest` so they don't count toward coverage.

**Tie to your experience:** "For the Zoho integration, the 90% coverage came from mocks covering success, token-expired 401 with refresh, rate-limit 429 and 500 responses, plus assertions on the outgoing payload."

---

### Q27. [Intermediate] How do you simulate a timeout or `CalloutException` in a mock?

Throw from `respond()`:

```apex
@IsTest
public class TimeoutMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
        CalloutException e = new CalloutException();
        e.setMessage('Read timed out');
        throw e;
    }
}

@IsTest
static void sync_logsAndRetries_onTimeout() {
    Test.setMock(HttpCalloutMock.class, new TimeoutMock());
    Test.startTest();
    ZohoSyncService.syncPending(); // should catch, log, and schedule retry
    Test.stopTest();
    Assert.areEqual(1, [SELECT COUNT() FROM Integration_Log__c WHERE Status__c = 'Retry']);
}
```

---

### Q28. [Intermediate] What are `StaticResourceCalloutMock` and `MultiStaticResourceCalloutMock`?

These are built-in mocks that return the body of a **static resource**, which is useful for large realistic JSON payloads.

```apex
@IsTest
static void parseLargeResponse() {
    StaticResourceCalloutMock mock = new StaticResourceCalloutMock();
    mock.setStaticResource('ZohoLeadsResponse');     // static resource name
    mock.setStatusCode(200);
    mock.setHeader('Content-Type', 'application/json');
    Test.setMock(HttpCalloutMock.class, mock);

    Test.startTest();
    List<ZohoLead> leads = ZohoLeadService.fetchLeads();
    Test.stopTest();
    Assert.areEqual(50, leads.size());
}

@IsTest
static void multipleEndpoints() {
    MultiStaticResourceCalloutMock multi = new MultiStaticResourceCalloutMock();
    multi.setStaticResource('callout:Zoho_CRM/oauth/token', 'ZohoTokenResponse');
    multi.setStaticResource('callout:Zoho_CRM/crm/v2/Leads', 'ZohoLeadsResponse');
    multi.setStatusCode(200);
    multi.setHeader('Content-Type', 'application/json');
    Test.setMock(HttpCalloutMock.class, multi);
    // ...
}
```

Limitations: `MultiStaticResourceCalloutMock` uses **one status code** for all endpoints, and matching is on the **exact endpoint string**. For different statuses per endpoint, or for query parameters, write a custom routing mock (Q29).

---

### Q29. [Advanced] Write a custom multi-request mock that routes by endpoint and method and supports sequences.

```apex
@IsTest
public class RoutingHttpMock implements HttpCalloutMock {

    public class MockResponse {
        public Integer status;
        public String body;
        public Map<String, String> headers = new Map<String, String>();
        public MockResponse(Integer status, String body) {
            this.status = status;
            this.body = body;
        }
    }

    // key: METHOD + ' ' + endpoint-contains fragment; value: queue of responses
    private Map<String, List<MockResponse>> routes = new Map<String, List<MockResponse>>();
    public List<HttpRequest> requests = new List<HttpRequest>();

    public RoutingHttpMock addRoute(String method, String endpointFragment, MockResponse res) {
        String key = method.toUpperCase() + ' ' + endpointFragment;
        if (!routes.containsKey(key)) { routes.put(key, new List<MockResponse>()); }
        routes.get(key).add(res);
        return this;
    }

    public HttpResponse respond(HttpRequest req) {
        requests.add(req);
        for (String key : routes.keySet()) {
            String method = key.substringBefore(' ');
            String fragment = key.substringAfter(' ');
            if (req.getMethod() == method && req.getEndpoint().contains(fragment)) {
                List<MockResponse> queue = routes.get(key);
                // Return responses in order; keep returning the last one
                MockResponse mr = queue.size() > 1 ? queue.remove(0) : queue[0];
                HttpResponse res = new HttpResponse();
                res.setStatusCode(mr.status);
                res.setBody(mr.body);
                for (String h : mr.headers.keySet()) { res.setHeader(h, mr.headers.get(h)); }
                return res;
            }
        }
        throw new CalloutException('No mock route for ' + req.getMethod() + ' ' + req.getEndpoint());
    }
}

@IsTest
static void refreshesTokenOn401ThenSucceeds() {
    RoutingHttpMock mock = new RoutingHttpMock()
        .addRoute('POST', '/oauth/v2/token',
            new RoutingHttpMock.MockResponse(200, '{"access_token":"new-token","expires_in":3600}'))
        .addRoute('GET', '/crm/v2/Contacts',
            new RoutingHttpMock.MockResponse(401, '{"code":"INVALID_TOKEN"}'))
        .addRoute('GET', '/crm/v2/Contacts',
            new RoutingHttpMock.MockResponse(200, '{"data":[{"id":"1"}]}'));
    Test.setMock(HttpCalloutMock.class, mock);

    Test.startTest();
    List<Object> contacts = ZohoContactService.fetchAll();
    Test.stopTest();

    Assert.areEqual(1, contacts.size());
    Assert.areEqual(3, mock.requests.size(), 'GET(401) -> token refresh -> GET(200)');
}
```

**Interview tip:** A routing mock with **response sequences** is the cleanest way to test retry and token-refresh logic. Interviewers love this answer.

---

### Q30. [Intermediate] How do you mock SOAP callouts made through WSDL2Apex-generated classes?

Implement `WebServiceMock` and register it with `Test.setMock(WebServiceMock.class, mock)`. `doInvoke` receives the request object and a `response` map. Put the generated response type under the key `'response_x'`.

```apex
@IsTest
public class StudentVerificationSoapMock implements WebServiceMock {
    public void doInvoke(
        Object stub,
        Object request,
        Map<String, Object> response,
        String endpoint,
        String soapAction,
        String requestName,
        String responseNS,
        String responseName,
        String responseType) {

        // Types come from the WSDL2Apex-generated class
        VerificationService.verifyStudentResponse_element res =
            new VerificationService.verifyStudentResponse_element();
        res.result = 'VERIFIED';
        response.put('response_x', res);
    }
}

@IsTest
static void verifyStudent_soap() {
    Test.setMock(WebServiceMock.class, new StudentVerificationSoapMock());
    Test.startTest();
    String status = StudentVerificationService.verify('STU-001');
    Test.stopTest();
    Assert.areEqual('VERIFIED', status);
}
```

Branch on `requestName` or `soapAction` to support multiple operations in one mock.

---

### Q31. [Intermediate] How do you test a callout made from a Queueable or `@future(callout=true)`?

Set the mock **before** `Test.stopTest()`. The async job runs at `stopTest` and uses the registered mock.

```apex
@IsTest
static void queueableCallout() {
    Test.setMock(HttpCalloutMock.class, new ZohoHttpMock(200, '{"data":[]}'));
    Contact c = new Contact(LastName = 'Learner');
    insert c;

    Test.startTest();
    System.enqueueJob(new ZohoPushQueueable(new List<Id>{ c.Id })); // implements Database.AllowsCallouts
    Test.stopTest();   // runs synchronously with the mock

    Contact after = [SELECT Zoho_Sync_Status__c FROM Contact WHERE Id = :c.Id];
    Assert.areEqual('Synced', after.Zoho_Sync_Status__c);
}
```

Since the job runs in a fresh async context, the uncommitted-work issue doesn't arise for DML done before the enqueue.

---

### Q32. [Intermediate] How do you test Named Credential and External Credential callouts?

You can't call real endpoints, and the mock intercepts the request **before** Named Credential resolution. Your mock sees the endpoint as `callout:My_NC/path`. So:

- Assert the endpoint starts with `callout:Zoho_CRM` to prove the code uses the Named Credential rather than a hardcoded URL with secrets.
- Merge fields such as `{!$Credential.Password}` are not resolved in tests. Assert on the literal header if needed.
- Authentication flows such as OAuth token exchange by External Credentials are platform-managed and aren't exercised in Apex tests.

---

## 6. Testing Asynchronous Apex

### Q33. [Intermediate] How do you test a `@future` method?

Call it between `startTest` and `stopTest`. It executes at `stopTest`.

```apex
public class StudentPhotoService {
    @future(callout=true)
    public static void fetchPhotos(Set<Id> contactIds) {
        // callout + update
    }
}

@IsTest
static void futureRunsAtStopTest() {
    Test.setMock(HttpCalloutMock.class, new ZohoHttpMock(200, '{"url":"https://img"}'));
    Contact c = new Contact(LastName = 'L');
    insert c;

    Test.startTest();
    StudentPhotoService.fetchPhotos(new Set<Id>{ c.Id });
    Assert.areEqual(1, Limits.getFutureCalls(), 'One future call enqueued');
    Test.stopTest();

    // assert post-conditions
}
```

---

### Q34. [Intermediate] How do you test a Queueable, including the job record?

```apex
@IsTest
static void queueableEnqueuedAndExecuted() {
    Account a = TestDataFactory.createAccount('Uni', true);

    Test.startTest();
    Id jobId = System.enqueueJob(new AccountEnricher(new List<Id>{ a.Id }));
    Test.stopTest();

    AsyncApexJob job = [SELECT Status, NumberOfErrors FROM AsyncApexJob WHERE Id = :jobId];
    Assert.areEqual('Completed', job.Status);
    Assert.areEqual(0, job.NumberOfErrors);
}
```

For a **unit-level** test, you can also call `new AccountEnricher(ids).execute(null)` directly when `execute` doesn't use the `QueueableContext`. This avoids async limits entirely.

---

### Q35. [Advanced] How does chaining Queueables behave in tests, and how do you test chains?

Salesforce documentation states that you **can't chain queueable jobs in an Apex test**: enqueuing a job from a queueable running in a test context results in an error. (Production chaining depth is unlimited for most orgs, except Developer Edition and trial orgs, where the stack depth is 5 including the parent. You can also set `AsyncOptions.MaximumQueueableStackDepth`.)

Testing strategy:

1. **Guard the chain** with a `@TestVisible` flag, which is better than scattering `Test.isRunningTest()`:

```apex
public class DataCloudSyncQueueable implements Queueable, Database.AllowsCallouts {
    @TestVisible
    private static Boolean chainingEnabled = !Test.isRunningTest();
    @TestVisible
    private static Integer chainedCount = 0;

    private List<Id> remaining;
    public DataCloudSyncQueueable(List<Id> ids) { this.remaining = ids; }

    public void execute(QueueableContext ctx) {
        List<Id> current = new List<Id>();
        while (!remaining.isEmpty() && current.size() < 100) {
            current.add(remaining.remove(0));
        }
        // ... process current
        if (!remaining.isEmpty()) {
            chainedCount++;
            if (chainingEnabled) {
                System.enqueueJob(new DataCloudSyncQueueable(remaining));
            }
        }
    }
}

@IsTest
static void chainsWhenMoreWorkRemains() {
    List<Id> ids = new List<Id>();
    for (Account a : TestDataFactory.createAccounts(150, true)) { ids.add(a.Id); }

    Test.startTest();
    System.enqueueJob(new DataCloudSyncQueueable(ids));
    Test.stopTest();

    Assert.areEqual(1, DataCloudSyncQueueable.chainedCount, 'Should request one more link for remaining 50');
}
```

2. **Test each link independently** by constructing it with the input it would receive and asserting its output.
3. **Abstract enqueueing** behind an `IJobEnqueuer` interface that the test replaces with a recorder.

Note on `Test.isRunningTest()` here: putting it in a `@TestVisible` default keeps one test-aware line, which tests can override to `true` to exercise the enqueue call itself.

---

### Q36. [Advanced] How do you test Batch Apex? Why must test data be at most the scope size?

`Database.executeBatch` inside `startTest/stopTest` runs `start`, **one** `execute`, and `finish` synchronously at `stopTest`. Salesforce docs state that **in tests you can test only one execution of `execute`**. If the start query returns more records than the scope size, which defaults to 200, the extra chunks aren't processed reliably and the test can fail. Keep test data at or below the scope size, or pass an explicit scope larger than your data.

```apex
public class LearnerDataCloudSyncBatch implements Database.Batchable<SObject>, Database.Stateful {
    public Integer processed = 0;
    public Integer failed = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, Email, Sync_Status__c FROM Contact WHERE Sync_Status__c = \'Pending\'');
    }

    public void execute(Database.BatchableContext bc, List<Contact> scope) {
        for (Contact c : scope) { c.Sync_Status__c = 'Synced'; }
        List<Database.SaveResult> results = Database.update(scope, false);
        for (Database.SaveResult r : results) {
            if (r.isSuccess()) { processed++; } else { failed++; }
        }
    }

    public void finish(Database.BatchableContext bc) {
        insert new Integration_Log__c(
            Process__c = 'LearnerDataCloudSync',
            Message__c = 'Processed: ' + processed + ', Failed: ' + failed);
    }
}

@IsTest
private class LearnerDataCloudSyncBatchTest {
    @TestSetup
    static void setup() {
        Account a = TestDataFactory.createAccount('Uni', true);
        List<Contact> cs = TestDataFactory.createStudents(a.Id, 200, false); // == scope size
        for (Contact c : cs) { c.Sync_Status__c = 'Pending'; }
        insert cs;
    }

    @IsTest
    static void batchSyncsAllPending() {
        Test.startTest();
        Id jobId = Database.executeBatch(new LearnerDataCloudSyncBatch(), 200);
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Contact WHERE Sync_Status__c = 'Pending']);
        Assert.areEqual(1, [SELECT COUNT() FROM Integration_Log__c]);
        AsyncApexJob job = [SELECT Status, JobItemsProcessed, NumberOfErrors
                            FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', job.Status);
    }

    @IsTest
    static void executeUnitTest_directCall() {
        // Unit-test execute logic directly, without the async machinery
        LearnerDataCloudSyncBatch b = new LearnerDataCloudSyncBatch();
        List<Contact> scope = [SELECT Id, Email, Sync_Status__c FROM Contact LIMIT 50];
        b.execute(null, scope);
        Assert.areEqual(50, b.processed);
    }
}
```

Other gotchas:

- You can call `Database.executeBatch` only once per test inside `startTest/stopTest`. A batch that starts another batch in `finish` won't run the second one in the test.
- `Database.Stateful` member values can be asserted only by calling methods directly, because the instance that runs at `stopTest` is a serialized copy. That's why the direct-call test checks `b.processed`.

**Tie to your experience:** "Our Data Cloud multi-org sync batches process 500K+ records in production. Tests use exactly 200 records for the full async path, and direct `execute` calls for edge cases like partial failures with `Database.update(scope, false)`."

---

### Q37. [Intermediate] How do you test a Schedulable class and assert on `CronTrigger`?

```apex
public class NightlySyncScheduler implements Schedulable {
    public static final String CRON = '0 0 2 * * ?'; // 2 AM daily

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new LearnerDataCloudSyncBatch(), 200);
    }
}

@IsTest
static void schedulesNightlyJob() {
    Test.startTest();
    String jobId = System.schedule('Nightly Sync Test', NightlySyncScheduler.CRON, new NightlySyncScheduler());
    Test.stopTest();

    CronTrigger ct = [SELECT Id, CronExpression, TimesTriggered, NextFireTime, State
                      FROM CronTrigger WHERE Id = :jobId];
    Assert.areEqual(NightlySyncScheduler.CRON, ct.CronExpression);
    Assert.areEqual(0, ct.TimesTriggered);
    Assert.isNotNull(ct.NextFireTime);
}
```

What runs at `stopTest`? The scheduled job's `execute` runs synchronously at `stopTest`, but a batch it starts from inside `execute` **won't** run as part of that `stopTest`. To test the batch logic, test the batch separately (Q36), or call `new NightlySyncScheduler().execute(null)` inside `startTest/stopTest` so that the batch it enqueues runs.

---

### Q38. [Advanced] How do you test error handling in batch jobs with `BatchApexErrorEvent`?

A batch class that implements `Database.RaisesPlatformEvents` publishes a `BatchApexErrorEvent` when an **unhandled** exception occurs in `start`, `execute` or `finish`. You subscribe with a trigger on `BatchApexErrorEvent` to log or retry failed scopes.

```apex
public class RiskyBatch implements Database.Batchable<SObject>, Database.RaisesPlatformEvents {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator('SELECT Id FROM Account');
    }
    public void execute(Database.BatchableContext bc, List<Account> scope) {
        throw new IllegalArgumentException('Boom for test');
    }
    public void finish(Database.BatchableContext bc) {}
}

trigger BatchApexErrorTrigger on BatchApexErrorEvent (after insert) {
    List<Batch_Error_Log__c> logs = new List<Batch_Error_Log__c>();
    for (BatchApexErrorEvent evt : Trigger.new) {
        logs.add(new Batch_Error_Log__c(
            Async_Job_Id__c = evt.AsyncApexJobId,
            Exception_Type__c = evt.ExceptionType,
            Message__c = evt.Message,
            Scope__c = evt.JobScope,        // comma-separated record Ids of failed chunk
            Stack_Trace__c = evt.StackTrace
        ));
    }
    insert logs;
}

@IsTest
static void batchErrorIsLogged() {
    insert new Account(Name = 'A');

    try {
        Test.startTest();
        Database.executeBatch(new RiskyBatch());
        Test.stopTest();          // unhandled exception surfaces here in test context
    } catch (Exception e) {
        // expected: the batch threw
    }
    Test.getEventBus().deliver(); // deliver the BatchApexErrorEvent to the trigger

    List<Batch_Error_Log__c> logs = [SELECT Message__c, Scope__c FROM Batch_Error_Log__c];
    Assert.areEqual(1, logs.size());
    Assert.isTrue(logs[0].Message__c.contains('Boom'));
}
```

The `try/catch` around `stopTest` plus `Test.getEventBus().deliver()` is the established pattern.

---

### Q39. [Intermediate] How do you assert that a job was enqueued without running it?

- Read `Limits.getQueueableJobs()` or `Limits.getFutureCalls()` **inside** `startTest/stopTest`, before `stopTest`.
- Query `AsyncApexJob` after `stopTest`.
- For pure unit tests, inject an enqueuer interface and record calls.

```apex
Test.startTest();
StudentService.processAsync(ids);
Assert.areEqual(1, Limits.getQueueableJobs(), 'Exactly one queueable expected (bulkified)');
Test.stopTest();
```

---

### Q40. [Advanced] What's the limit on async calls in tests, and why might `System.enqueueJob` fail inside a test?

Common failure reasons:

- **Chaining** from a running queueable in tests (Q35).
- **Too many queueable jobs** added in one synchronous transaction. The limit is 50, so enqueuing in a loop fails, in tests and in production alike.
- Calling `executeBatch` more than once inside `startTest/stopTest` fails with *"No more than one executeBatch can be called from within a test method"*.
- Calling a `@future` method from a future or batch context isn't allowed: you get *"Future method cannot be called from a future or batch method"*. Use `System.isFuture()`/`System.isBatch()` guards or switch to Queueable.

---

## 7. Platform Events, CDC and SOSL

### Q41. [Intermediate] How do you test platform event publishing and subscribers?

- `EventBus.publish()` in a test is **queued**. Events are delivered to triggers and flows at `Test.stopTest()`, or immediately when you call `Test.getEventBus().deliver()`.
- Use `deliver()` when you need several rounds, for example a subscriber that publishes another event.
- Check `Database.SaveResult` from `publish` for success.

```apex
// Event: Student_Enrolled__e (Contact_Id__c, Program__c)
trigger StudentEnrolledSubscriber on Student_Enrolled__e (after insert) {
    List<Task> tasks = new List<Task>();
    for (Student_Enrolled__e e : Trigger.new) {
        tasks.add(new Task(WhoId = e.Contact_Id__c, Subject = 'Welcome call: ' + e.Program__c));
    }
    insert tasks;
}

@IsTest
static void enrollmentEventCreatesTask() {
    Contact c = new Contact(LastName = 'Learner');
    insert c;

    Test.startTest();
    Database.SaveResult sr = EventBus.publish(
        new Student_Enrolled__e(Contact_Id__c = c.Id, Program__c = 'MBA'));
    Assert.isTrue(sr.isSuccess());
    Test.getEventBus().deliver();   // deliver now (optional before stopTest)
    Test.stopTest();

    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhoId = :c.Id]);
}
```

For "Publish Immediately" events, publishing in a test is still captured and delivered on `deliver()`/`stopTest`. Events aren't actually sent to the bus in tests.

---

### Q42. [Advanced] How do you test Change Data Capture triggers?

Call `Test.enableChangeDataCapture()` at the start of the test. This enables CDC event generation for all entities in the test, whether or not they're selected in Setup. DML then generates change events, which are delivered at `Test.stopTest()` or with `Test.getEventBus().deliver()`.

```apex
trigger ContactChangeTrigger on ContactChangeEvent (after insert) {
    List<Sync_Queue__c> queue = new List<Sync_Queue__c>();
    for (ContactChangeEvent evt : Trigger.new) {
        EventBus.ChangeEventHeader h = evt.ChangeEventHeader;
        for (String recordId : h.getRecordIds()) {
            queue.add(new Sync_Queue__c(Record_Id__c = recordId, Change_Type__c = h.getChangeType()));
        }
    }
    insert queue;
}

@IsTest
static void contactChangeQueuesSync() {
    Test.enableChangeDataCapture();

    insert new Contact(LastName = 'Learner');
    Test.getEventBus().deliver();

    Sync_Queue__c q = [SELECT Change_Type__c FROM Sync_Queue__c LIMIT 1];
    Assert.areEqual('CREATE', q.Change_Type__c);
}
```

**Tie to your experience:** CDC-driven sync to an external system, or across orgs in a Data Cloud architecture, is a natural place to talk about this.

---

### Q43. [Intermediate] Why do SOSL queries return nothing in tests, and how does `Test.setFixedSearchResults` work?

SOSL relies on the search index, which isn't populated for test-inserted records, so SOSL in tests returns **empty results** by default. `Test.setFixedSearchResults(List<Id>)` defines the Ids that any subsequent SOSL returns. The WHERE/LIMIT clauses of the SOSL are still applied to those Ids.

```apex
@IsTest
static void globalSearchFindsStudent() {
    Contact c = new Contact(LastName = 'Ramanujan', Email = 'r@example.test');
    insert c;

    Test.setFixedSearchResults(new List<Id>{ c.Id });

    Test.startTest();
    List<List<SObject>> results = [FIND 'Ramanujan' IN ALL FIELDS RETURNING Contact(Id, LastName)];
    Test.stopTest();

    Assert.areEqual(1, results[0].size());
}
```

---

## 8. Mocking and Dependency Injection (Stub API, ApexMocks)

### Q44. [Advanced] Explain the Stub API (`System.StubProvider` and `Test.createStub`) with a full example.

The Stub API lets you create a mock implementation of a class at runtime in tests, without writing an interface plus a hand-written fake. Steps:

1. Implement `System.StubProvider` with `handleMethodCall(...)`.
2. `Test.createStub(ClassType.class, provider)` returns an object of that type whose method calls are routed to `handleMethodCall`.
3. Inject the stub into the code under test, using a constructor, setter or `@TestVisible` field.

Limitations, from the docs:

- You can't stub **static methods**, **private methods**, **properties (getters/setters)**, **constructors**, triggers or system types.
- The class being mocked must be in the **same namespace** as the test and must be mockable: not `final`/sealed, not a batch-type system interface implementation, and so on.
- It works for classes and interfaces with non-static methods.

```apex
// ---------- Selector being mocked ----------
public virtual with sharing class StudentSelector {
    public virtual List<Contact> selectActiveByAccount(Id accountId) {
        return [SELECT Id, Name, Status__c FROM Contact
                WHERE AccountId = :accountId AND Status__c = 'Active' WITH USER_MODE];
    }
}

// ---------- Service using constructor injection ----------
public with sharing class GraduationService {
    private StudentSelector selector;

    public GraduationService() { this(new StudentSelector()); }

    @TestVisible
    private GraduationService(StudentSelector selector) { this.selector = selector; }

    public Integer countEligible(Id accountId) {
        Integer count = 0;
        for (Contact c : selector.selectActiveByAccount(accountId)) {
            count++;
        }
        return count;
    }
}

// ---------- Generic configurable stub provider ----------
@IsTest
public class MockProvider implements System.StubProvider {
    private Map<String, Object> returnValues = new Map<String, Object>();
    public Map<String, Integer> callCounts = new Map<String, Integer>();
    public Map<String, List<Object>> lastArgs = new Map<String, List<Object>>();

    public MockProvider whenCalled(String methodName, Object returnValue) {
        returnValues.put(methodName, returnValue);
        return this;
    }

    public Object handleMethodCall(
        Object stubbedObject,
        String stubbedMethodName,
        Type returnType,
        List<Type> listOfParamTypes,
        List<String> listOfParamNames,
        List<Object> listOfArgs) {

        Integer c = callCounts.containsKey(stubbedMethodName) ? callCounts.get(stubbedMethodName) : 0;
        callCounts.put(stubbedMethodName, c + 1);
        lastArgs.put(stubbedMethodName, listOfArgs);

        if (returnValues.containsKey(stubbedMethodName)) {
            Object rv = returnValues.get(stubbedMethodName);
            if (rv instanceof Exception) { throw (Exception) rv; }
            return rv;
        }
        return null;
    }
}

// ---------- Test: no DML, no SOQL ----------
@IsTest
private class GraduationServiceTest {
    @IsTest
    static void countEligible_usesSelectorResults() {
        Id fakeAccountId = fflibIdGenerator(Account.SObjectType);
        List<Contact> fakeStudents = new List<Contact>{
            new Contact(LastName = 'A'), new Contact(LastName = 'B'), new Contact(LastName = 'C')
        };

        MockProvider provider = new MockProvider()
            .whenCalled('selectActiveByAccount', fakeStudents);
        StudentSelector stub = (StudentSelector) Test.createStub(StudentSelector.class, provider);

        Test.startTest();
        Integer result = new GraduationService(stub).countEligible(fakeAccountId);
        Test.stopTest();

        Assert.areEqual(3, result);
        Assert.areEqual(1, provider.callCounts.get('selectActiveByAccount'));
        Assert.areEqual(fakeAccountId, provider.lastArgs.get('selectActiveByAccount')[0]);
        Assert.areEqual(0, Limits.getQueries(), 'No real SOQL in a pure unit test');
    }

    // Generate a syntactically valid fake Id without DML
    static Id fflibIdGenerator(Schema.SObjectType t) {
        String prefix = t.getDescribe().getKeyPrefix();
        return Id.valueOf(prefix + '0'.repeat(12 - 1) + '1');
    }
}
```

The fake Id generator builds `prefix (3) + 12 chars = 15-char Id`. fflib provides `fflib_IDGenerator.generate(SObjectType)` for this.

**Interview tip:** Explain why you'd do this: **speed** (no DML or SOQL, so tests run in milliseconds), **isolation** (a failure points at the service, not at a validation rule), and **edge cases** (simulating a selector exception is trivial).

---

### Q45. [Advanced] How do you mock selectors and services with interface-based dependency injection?

When classes depend on **interfaces**, tests can pass hand-written fakes. No Stub API is needed.

```apex
public interface IEnrollmentSelector {
    List<ProgramEnrollment> selectByLearner(Set<Id> learnerIds);
}

public with sharing class EnrollmentSelector implements IEnrollmentSelector {
    public List<ProgramEnrollment> selectByLearner(Set<Id> learnerIds) {
        return [SELECT Id, LearnerContactId, Status FROM ProgramEnrollment
                WHERE LearnerContactId IN :learnerIds WITH USER_MODE];
    }
}

public with sharing class TranscriptService {
    @TestVisible
    private static IEnrollmentSelector selector = new EnrollmentSelector();

    public static Map<Id, Integer> activeEnrollmentCounts(Set<Id> learnerIds) {
        Map<Id, Integer> result = new Map<Id, Integer>();
        for (ProgramEnrollment pe : selector.selectByLearner(learnerIds)) {
            if (pe.Status != 'Active') { continue; }
            Integer n = result.containsKey(pe.LearnerContactId) ? result.get(pe.LearnerContactId) : 0;
            result.put(pe.LearnerContactId, n + 1);
        }
        return result;
    }
}

@IsTest
private class TranscriptServiceTest {
    private class FakeSelector implements IEnrollmentSelector {
        List<ProgramEnrollment> data;
        FakeSelector(List<ProgramEnrollment> data) { this.data = data; }
        public List<ProgramEnrollment> selectByLearner(Set<Id> ids) { return data; }
    }

    @IsTest
    static void countsOnlyActive() {
        Id learner = '003000000000001AAA';
        TranscriptService.selector = new FakeSelector(new List<ProgramEnrollment>{
            new ProgramEnrollment(LearnerContactId = learner, Status = 'Active'),
            new ProgramEnrollment(LearnerContactId = learner, Status = 'Withdrawn')
        });

        Map<Id, Integer> counts = TranscriptService.activeEnrollmentCounts(new Set<Id>{ learner });
        Assert.areEqual(1, counts.get(learner));
    }
}
```

Hardcoding a fake Id literal in a test is fine because it's never persisted. Hardcoded Ids are a problem only in production code.

---

### Q46. [Advanced] What is fflib ApexMocks and how does it compare to the Stub API?

**ApexMocks** (from the open-source `apex-mocks` project used with `fflib-apex-common`) is a Mockito-style framework built **on top of** the Stub API. It provides:

- `fflib_ApexMocks mocks = new fflib_ApexMocks();`
- `mocks.mock(MySelector.class)` to create mocks
- `mocks.startStubbing()` / `mocks.when(sel.selectById(ids)).thenReturn(records)` / `mocks.stopStubbing()`
- `((MySelector) mocks.verify(sel, 1)).selectById(ids)` to verify calls
- Argument matchers (`fflib_Match.anyId()` and others), answers and exception stubbing
- Integration with `fflib_Application` factories: `Application.Selector.setMock(mockSelector)`

```apex
@IsTest
static void apexMocksExample() {
    fflib_ApexMocks mocks = new fflib_ApexMocks();
    IStudentsSelector selectorMock = (IStudentsSelector) mocks.mock(IStudentsSelector.class);

    Set<Id> ids = new Set<Id>{ fflib_IDGenerator.generate(Contact.SObjectType) };
    mocks.startStubbing();
    mocks.when(selectorMock.sObjectType()).thenReturn(Contact.SObjectType);
    mocks.when(selectorMock.selectById(ids)).thenReturn(new List<Contact>{ new Contact(LastName = 'X') });
    mocks.stopStubbing();

    Application.Selector.setMock(selectorMock);

    // ... call the service, then verify
    ((IStudentsSelector) mocks.verify(selectorMock, 1)).selectById(ids);
}
```

Trade-off: it's powerful and expressive, but it's a dependency, has a learning curve, and is most valuable in codebases already using the fflib layering.

---

### Q47. [Intermediate] Why is `Test.isRunningTest()` considered an anti-pattern? When is it acceptable?

Problems with `if (Test.isRunningTest()) { ... }` in production code:

- The test exercises **different code** than production, so the real branch is never tested.
- It pollutes business logic with test concerns.
- It hides design problems, such as a missing dependency injection seam.

Acceptable, minimal uses:

- Defaults for `@TestVisible` flags (Q35).
- Avoiding things that are impossible in tests and have no mock mechanism, for example certain `ConnectApi` calls or `Site`/`Network` calls. Even then, prefer an injectable wrapper.

Better alternatives: dependency injection, `@TestVisible` seams, `Test.setMock`, and the Stub API.

**Interview tip:** If asked "Have you used it?", say: "Only as the default value of a `@TestVisible` switch, never as an `if` around business logic."

---

### Q48. [Intermediate] Unit tests vs integration tests in Apex: what's the difference, and do you need both?

| | Unit test (mocked) | Integration test (DB) |
|---|---|---|
| Data | In-memory records, fake Ids | Real DML in test context |
| Dependencies | Stubs/mocks | Real triggers, flows, validation rules |
| Speed | Very fast | Slower |
| Catches | Logic bugs | Config interactions, trigger recursion, validation rules, sharing |

You need both. A healthy pattern is many unit tests for services and domain logic, plus a smaller number of integration tests per trigger and entry point (LWC controllers, REST resources, batch jobs).

---

## 9. Assertions, Negative and Bulk Tests

### Q49. [Beginner] What is the `Assert` class, and how does it compare to `System.assertEquals`?

The `System.Assert` class was introduced in **Winter '23** (API 56.0). Its methods:

| Method | Purpose |
|---|---|
| `Assert.areEqual(expected, actual, msg)` | Equality |
| `Assert.areNotEqual(notExpected, actual, msg)` | Inequality |
| `Assert.isTrue(condition, msg)` / `Assert.isFalse(condition, msg)` | Booleans |
| `Assert.isNull(value, msg)` / `Assert.isNotNull(value, msg)` | Null checks |
| `Assert.isInstanceOfType(instance, Type, msg)` / `Assert.isNotInstanceOfType(...)` | Type checks |
| `Assert.fail(msg)` | Unconditional failure, for example when an expected exception wasn't thrown |

The message parameter is optional on all of them.

Compared with `System.assert`, `System.assertEquals` and `System.assertNotEquals`:

- The `Assert` names are clearer about intent.
- `isNull`, `isInstanceOfType` and `fail` replace awkward constructs like `System.assert(false, 'should not reach')`.
- Both kinds throw `System.AssertException`, which can't be caught.

```apex
try {
    ScholarshipService.award(null);
    Assert.fail('Expected IllegalArgumentException');
} catch (Exception e) {
    Assert.isInstanceOfType(e, IllegalArgumentException.class, 'Wrong exception type');
}
```

**Interview tip:** Always pass a message. It makes CI failures self-explanatory. Also, `areEqual(expected, actual)`: put the expected value first, or the failure message will be misleading.

---

### Q50. [Intermediate] Show the standard pattern for testing expected exceptions (negative tests).

```apex
@IsTest
static void enroll_throwsWhenProgramFull() {
    LearningProgram p = new LearningProgram(Name = 'Full Program', Capacity__c = 0);
    insert p;
    Contact c = new Contact(LastName = 'Learner');
    insert c;

    Boolean thrown = false;
    Test.startTest();
    try {
        EnrollmentService.enroll(c.Id, p.Id);
    } catch (EnrollmentService.CapacityException e) {
        thrown = true;
        Assert.isTrue(e.getMessage().contains('capacity'), 'Unexpected message: ' + e.getMessage());
    }
    Test.stopTest();

    Assert.isTrue(thrown, 'CapacityException should have been thrown');
    Assert.areEqual(0, [SELECT COUNT() FROM ProgramEnrollment], 'No enrollment should be created');
}
```

Common mistakes:

- **Catching `Exception` and doing nothing.** The test passes even when no exception is thrown. Use `Assert.fail` in the `try`, or a boolean flag.
- Putting `Assert.fail()` inside the `try` and then catching `Exception` generically. `AssertException` can't be caught, so that pattern actually works, but it's clearer to catch the specific type.
- Not asserting the **side effects**: the transaction state after the failure, such as no partial records and an error log written.

Testing validation rules and trigger `addError`:

```apex
@IsTest
static void triggerBlocksDuplicateEmail() {
    insert new Contact(LastName = 'A', Email = 'dup@example.test');
    Database.SaveResult sr = Database.insert(
        new Contact(LastName = 'B', Email = 'dup@example.test'), false);
    Assert.isFalse(sr.isSuccess());
    Assert.isTrue(sr.getErrors()[0].getMessage().contains('Duplicate'));
}
```

---

### Q51. [Intermediate] Why test with 200+ records? What does a proper bulk trigger test look like?

Triggers receive up to **200 records per chunk** for API and DML operations. Data loads, integrations and batch jobs routinely send full chunks. A test with one record won't catch SOQL or DML in loops. Use **201+** to also cross a chunk boundary for code that processes chunks, and to prove limits hold across two trigger invocations.

```apex
@IsTest
static void bulkInsert_201Contacts() {
    Account school = TestDataFactory.createAccount('Uni', true);
    List<Contact> students = TestDataFactory.createStudents(school.Id, 201, false);

    Test.startTest();
    insert students;               // trigger fires twice: 200 + 1
    Test.stopTest();

    Account a = [SELECT Number_of_Students__c FROM Account WHERE Id = :school.Id];
    Assert.areEqual(201, a.Number_of_Students__c, 'Rollup must count all records across chunks');
}
```

Test **all trigger contexts**: insert, update (with field changes and without), delete and undelete, plus **mixed** batches where only some records meet criteria.

---

### Q52. [Intermediate] What makes an assertion meaningful? Give examples of weak vs strong tests.

| Weak | Strong |
|---|---|
| `Assert.isNotNull(result)` | `Assert.areEqual(3, result.size())` plus checks on specific field values |
| Assert only the return value | Also assert DB state, events published and jobs enqueued |
| One "happy path" | Happy path, edge cases (empty or null input), errors, bulk, permissions |
| `System.assert(true)` | Never |

Test **behavior through the public API**, not private internals.

---

### Q53. [Advanced] How do you test trigger recursion guards and trigger handler bypass logic?

```apex
public with sharing class TriggerControl {
    private static Set<String> bypassed = new Set<String>();
    public static void bypass(String handler) { bypassed.add(handler); }
    public static void clearBypass(String handler) { bypassed.remove(handler); }
    public static Boolean isBypassed(String handler) { return bypassed.contains(handler); }
}

@IsTest
static void bypassPreventsHandlerLogic() {
    Account school = TestDataFactory.createAccount('Uni', true);

    TriggerControl.bypass('ContactTriggerHandler');
    insert TestDataFactory.createStudents(school.Id, 5, false);
    TriggerControl.clearBypass('ContactTriggerHandler');

    Account a = [SELECT Number_of_Students__c FROM Account WHERE Id = :school.Id];
    Assert.isNull(a.Number_of_Students__c, 'Handler should not run while bypassed');
}

@IsTest
static void recursionGuard_updatesRunOncePerRecord() {
    // Update that triggers a workflow or flow field update causing a re-fire;
    // assert that side effects (e.g. Tasks created) happen exactly once.
}
```

**Follow-up:** "Static Boolean recursion flags are dangerous. Why?" A static `Boolean` flag blocks the **second chunk of 200** in the same transaction, so records 201+ get skipped. Use a `Set<Id>` of processed records instead. A 201-record test catches this bug.

---

## 10. Coverage, Deployment and Test Execution

### Q54. [Beginner] What are the code coverage requirements for deploying to production?

- At least **75% overall** code coverage across all Apex in the org, computed over the classes and triggers being deployed plus existing code, depending on test level.
- **Every trigger must have some coverage** (greater than 0%). A trigger with 0% blocks deployment, even if the overall figure is above 75%.
- All tests run must **pass**.
- Test classes and test methods themselves are **not counted** as covered or uncovered code.
- Coverage is calculated per line of executable code. Comments, blank lines, `System.debug`, braces and class declarations aren't counted.
- For **change sets and Metadata API deploys** with `RunLocalTests` (the default for production deploys that contain Apex), each deployed class and trigger is evaluated, and the org-wide 75% threshold must still be met.
- With `RunSpecifiedTests`, coverage is computed **per class or trigger in the deployment package**: each must individually reach 75%.

Packaging note: managed packages require 75% for upload. Second-generation packages require 75% for promotion to released.

**Interview tip:** "75% is the floor, not the goal. We targeted 90%+ with meaningful assertions, and coverage was never the goal by itself."

---

### Q55. [Intermediate] Explain the test levels: `NoTestRun`, `RunSpecifiedTests`, `RunLocalTests`, `RunAllTestsInOrg`, and newer options.

| Level | Behavior |
|---|---|
| `NoTestRun` | No tests. Default for non-production deploys. Not allowed for production deploys containing Apex. |
| `RunSpecifiedTests` | Runs only the listed tests. **Each** class and trigger in the deployment needs 75% coverage from those tests. |
| `RunLocalTests` | Runs all tests in the org except managed package tests. Default for production when Apex is deployed. |
| `RunAllTestsInOrg` | All tests, including managed packages. |
| `RunRelevantTests` | A newer option that lets the platform choose tests relevant to the deployed components. It's version-dependent and rolled out recently, so check the current Metadata API/CLI docs before relying on it. |

```bash
sf project deploy start --source-dir force-app --target-org prod \
  --test-level RunSpecifiedTests \
  --tests ZohoCrmClientTest --tests LearnerDataCloudSyncBatchTest
```

**Quick deploy:** if a validation (`sf project deploy validate`) passes with tests, you can quick-deploy within 10 days without rerunning tests, provided no Apex changed in between.

---

### Q56. [Intermediate] How do you run tests and get coverage from the CLI in CI/CD?

```bash
# Run all local tests with coverage, wait up to 30 minutes, JUnit output for CI
sf apex run test --target-org ci --test-level RunLocalTests \
  --code-coverage --result-format junit --output-dir test-results --wait 30

# Run one class
sf apex run test --class-names EnrollmentServiceTest --synchronous --target-org dev
```

In a pipeline: deploy to a scratch org or sandbox, run tests, publish JUnit results, and fail the build under a coverage threshold. Optionally run Salesforce Code Analyzer (PMD/ESLint) and fail on high-severity violations.

---

### Q57. [Intermediate] Why might coverage differ between sandbox and production, or between runs?

- Coverage depends on **which code paths ran**, and config such as active flows, validation rules, record types and custom settings changes the paths.
- **Stale coverage data:** in Setup → Apex Test Execution → Options, you can "Store Only Aggregated Code Coverage", and "Clear All Data" fixes inconsistent numbers.
- Tests using `SeeAllData=true` behave differently depending on org data.
- Removed or modified tests in one org.

The fix is to make tests self-contained and to run `RunLocalTests` with a validation deploy before the actual deployment.

---

## 11. Flaky Tests, Parallelism and Real-World Scenarios

### Q58. [Advanced] What causes flaky Apex tests, and how do you fix them?

| Cause | Fix |
|---|---|
| `SeeAllData=true` / org data dependence | Create your own data |
| Hardcoded Ids, record type Ids, user Ids | Query by `DeveloperName` and use `Schema` describe (`Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()`) |
| Date and time dependence (end of month, time zones, `Date.today()` near midnight, leap years) | Clock abstraction, fixed dates, `Test.setCreatedDate` |
| Ordering assumptions (`LIMIT 1` without `ORDER BY`, iteration order of a `Set`/`Map`) | `ORDER BY`, query by unique key |
| Parallel execution causing `UNABLE_TO_LOCK_ROW` | See Q59 |
| Admin-added validation rules or required fields | Central factory |
| Duplicate rules or unique fields colliding | Unique values in the factory |
| Async not run (missing `stopTest`) | Wrap in `startTest/stopTest` |
| Profile names differing per org or language | Query by a stable attribute |
| Custom metadata changes | Inject CMDT (Q15) |

---

### Q59. [Advanced] What is parallel test execution, why does `UNABLE_TO_LOCK_ROW` occur, and what does `@IsTest(isParallel=true)` do?

By default, Salesforce runs test classes **in parallel**, with several classes at once. Each test has its own rolled-back transaction, but they can still contend for **locks on shared rows**. Common culprits:

- Updating the same **custom setting** or org-wide record
- Inserting records that update a shared parent: a rollup on a shared record, the standard price book entry, or `Group` membership recalculation
- Inserting users with the same role hierarchy, which locks role and sharing tables
- Creating records under the same parent where master-detail locking applies

Symptoms: intermittent `UNABLE_TO_LOCK_ROW, unable to obtain exclusive access to this record` errors, or deadlocks.

Options:

1. **Setup → Apex Test Execution → Options → Disable Parallel Apex Testing.** This is org-wide. It's slower but avoids lock contention.
2. `@IsTest(isParallel=true)` explicitly marks a class as safe for parallel execution. Per the Apex docs, such classes aren't restricted by the default limits on the number of concurrent tests. Check the current docs for how this interacts with the org-level "Disable Parallel Apex Testing" setting. It can't be combined with `SeeAllData=true`. Don't mark classes that create users or perform other setup-object DML as parallel, because they are the main source of lock contention.
3. Reduce contention: avoid touching shared rows, create unique parents per test, and use mocks instead of DML.

```apex
@IsTest(isParallel=true)
private class GpaCalculatorTest {
    // Pure logic, no shared rows: safe to run in parallel
}
```

---

### Q60. [Advanced] How did you get to 90% coverage meaningfully? Walk through your testing strategy for an integration-heavy project.

A good structured answer:

1. **Layered tests.** Unit tests on services with mocked selectors and HTTP; integration tests per trigger and entry point.
2. **Factory-based data** with `@TestSetup` per class.
3. **HttpCalloutMock suite** for the Zoho integration: success, 401 refresh, 429 rate limiting, 500, malformed JSON and timeout, plus **assertions on outgoing payloads**.
4. **Async coverage:** batch tests with a 200-record scope, direct `execute` tests for edge cases, a schedulable `CronTrigger` assert, and queueable chaining guarded by a `@TestVisible` flag.
5. **Security tests:** a positive and a negative user for each of the 20+ LWC controllers. `WITH USER_MODE` and `stripInaccessible` are verified with Minimum Access users.
6. **Bulk tests** with 200/201 records for every trigger.
7. **CI:** `RunLocalTests` on validation, JUnit reports, and PMD.

**Tie to your experience:** Use concrete numbers in the interview: "Coverage went from ~70% to 90%. More importantly, we caught X regressions in CI before UAT."

---

### Q61. [Intermediate] How do you test a REST resource (`@RestResource`)?

Set `RestContext.request` and `RestContext.response` manually:

```apex
@RestResource(urlMapping='/learners/*')
global with sharing class LearnerRestResource {
    @HttpGet
    global static Contact getLearner() {
        String id = RestContext.request.requestURI.substringAfterLast('/');
        return [SELECT Id, LastName FROM Contact WHERE Id = :id WITH USER_MODE];
    }

    @HttpPost
    global static Id createLearner(String lastName) {
        Contact c = new Contact(LastName = lastName);
        insert as user c;
        RestContext.response.statusCode = 201;
        return c.Id;
    }
}

@IsTest
private class LearnerRestResourceTest {
    @IsTest
    static void getLearner() {
        Contact c = new Contact(LastName = 'Learner');
        insert c;

        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/learners/' + c.Id;
        req.httpMethod = 'GET';
        RestContext.request = req;
        RestContext.response = new RestResponse();

        Contact result = LearnerRestResource.getLearner();
        Assert.areEqual(c.Id, result.Id);
    }

    @IsTest
    static void createLearner_returns201() {
        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();

        Id newId = LearnerRestResource.createLearner('New');
        Assert.areEqual(201, RestContext.response.statusCode);
        Assert.isNotNull(newId);
    }
}
```

For a JSON body, set `req.requestBody = Blob.valueOf(json)` and have the method read `RestContext.request.requestBody`.

---

### Q62. [Intermediate] How do you test invocable methods (`@InvocableMethod`) called from Flow?

Call the static method directly with a `List` of requests. Test bulk too, because Flow batches interviews into one call.

```apex
public with sharing class AssignAdvisorAction {
    public class Request {
        @InvocableVariable(required=true) public Id learnerId;
    }
    public class Result {
        @InvocableVariable public Id advisorId;
    }

    @InvocableMethod(label='Assign Advisor' category='Education')
    public static List<Result> assign(List<Request> requests) {
        List<Result> results = new List<Result>();
        for (Request r : requests) {
            Result res = new Result();
            res.advisorId = UserInfo.getUserId(); // simplified
            results.add(res);
        }
        return results;
    }
}

@IsTest
static void assign_bulk() {
    List<AssignAdvisorAction.Request> reqs = new List<AssignAdvisorAction.Request>();
    for (Contact c : TestDataFactory.createStudents(null, 200, true)) {
        AssignAdvisorAction.Request r = new AssignAdvisorAction.Request();
        r.learnerId = c.Id;
        reqs.add(r);
    }
    Test.startTest();
    List<AssignAdvisorAction.Result> res = AssignAdvisorAction.assign(reqs);
    Test.stopTest();
    Assert.areEqual(200, res.size(), 'One result per request, in the same order');
}
```

The invocable contract requires the output list to be the **same size and order** as the input. Assert that.

You can also test a whole autolaunched Flow from Apex with `Flow.Interview.createInterview('My_Flow', inputs).start()` and read outputs with `getVariableValue`.

---

## Quick Revision Checklist

- `@IsTest` private classes; no org data access; never `SeeAllData=true` unless unavoidable.
- `@TestSetup`: once per class, rolled back per method, **re-query** and don't rely on statics.
- `startTest/stopTest`: fresh limits; async runs synchronously at `stopTest`.
- `runAs` enforces **sharing**, not CRUD/FLS; it avoids mixed DML.
- Mocks: `HttpCalloutMock`, `StaticResourceCalloutMock`, `MultiStaticResourceCalloutMock`, custom routing mock, `WebServiceMock`.
- Batch: one `execute` in tests; data at or below scope.
- Events: `Test.getEventBus().deliver()`; CDC: `Test.enableChangeDataCapture()`.
- SOSL: `Test.setFixedSearchResults`.
- Stub API: `StubProvider` plus `Test.createStub`; no static, private or constructor stubbing.
- `Assert` class (Winter '23).
- Coverage: 75% org-wide, every trigger above 0%, all tests pass.
- Flaky: locks, dates, ordering, hardcoded Ids, admin config.
