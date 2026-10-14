# Apex Fundamentals – Interview Q&A (3+ Years Level)

Language-level Apex questions and answers, from data types through transactions, written for a developer moving into a 3+ year role.

## Table of Contents

1. [Data Types, Null Handling & Operators](#1-data-types-null-handling--operators) (Q1–Q9)
2. [Collections](#2-collections) (Q10–Q18)
3. [OOP in Apex](#3-oop-in-apex) (Q19–Q29)
4. [Static vs Instance & Constructors](#4-static-vs-instance--constructors) (Q30–Q33)
5. [Sharing Keywords](#5-sharing-keywords) (Q34–Q38)
6. [Exceptions](#6-exceptions) (Q39–Q44)
7. [DML, Database Methods, Savepoints & Transactions](#7-dml-database-methods-savepoints--transactions) (Q45–Q54)
8. [Switch, Enums, Strings & JSON](#8-switch-enums-strings--json) (Q55–Q62)
9. [Apex vs Flow & Design Judgment](#9-apex-vs-flow--design-judgment) (Q63–Q66)

---

## 1. Data Types, Null Handling & Operators

### Q1. [Basic] What are the primitive data types in Apex?

Apex primitives: `Blob`, `Boolean`, `Date`, `Datetime`, `Decimal`, `Double`, `Id`, `Integer`, `Long`, `Object`, `String`, `Time`.

| Type | Notes |
|---|---|
| `Integer` | 32-bit signed. Overflow wraps around **silently**, with no exception. |
| `Long` | 64-bit signed. Use the `L` suffix: `Long big = 2147483648L;` |
| `Double` | 64-bit binary floating point. |
| `Decimal` | Arbitrary-precision decimal. Currency fields map to `Decimal`. |
| `Id` | 18-character record identifier. Assigning a 15-character Id converts it to 18. Assigning an invalid value throws `System.StringException`. |
| `Blob` | Binary data (attachments, crypto, `EncodingUtil.base64Encode`). |
| `Object` | Supertype of everything. Cast it before use. |

Key point: **every uninitialized variable is `null`**, including `Boolean` and `Integer`. Apex has no default `false` or `0`.

```apex
Boolean flag;              // null, not false
if (flag) { }              // NullPointerException
if (flag == true) { }      // safe, evaluates to false
Integer i = 2147483647;
i++;                       // -2147483648 (silent overflow)
```

**Interview tip:** Mentioning that `Boolean` defaults to `null` and that `Integer` overflows silently shows real experience with the language, not just textbook knowledge.

---

### Q2. [Intermediate] Decimal vs Double: when do you use each?

- **Double** is IEEE 754 binary floating point. It is fast but cannot represent values like 0.1 exactly. `0.1 + 0.2` in Double is not exactly 0.3.
- **Decimal** is arbitrary-precision base-10. Use it for money, percentages, and anything you compare for equality or show to users. Currency, Number, and Percent fields are returned as `Decimal`.

```apex
Decimal price = 19.999;
Decimal rounded = price.setScale(2, RoundingMode.HALF_UP); // 20.00
Decimal a = 10, b = 3;
Decimal ratio = a.divide(b, 4, RoundingMode.HALF_EVEN);    // 3.3333

Integer x = 7 / 2;      // 3 (integer division truncates)
Decimal y = 7.0 / 2;    // 3.5
```

Gotchas:
- Integer division truncates. Cast one operand to `Decimal`.
- `Decimal.setScale()` returns a **new** Decimal. Decimal is immutable, so you must assign the result.
- `Decimal.valueOf(String)` throws `TypeException` on bad input.

**Follow-up:** *"What does `Math.round()` return?"* For a Decimal or Double argument it returns a Long, so cast with `.intValue()` if you need an Integer.

---

### Q3. [Intermediate] How does the `Id` type behave and how do you get the object type from an Id?

- `Id` validates format on assignment. `Id x = 'abc';` throws `StringException: Invalid id`.
- A 15-character Id assigned to an `Id` variable becomes the 18-character case-insensitive version. Comparing two `Id` variables handles 15 vs 18 correctly. Comparing them as **Strings** does not.
- `Id.getSObjectType()` returns the `Schema.SObjectType`. This is useful in polymorphic code such as `WhatId` and `WhoId` on Task/Event.

```apex
Id recId = someTask.WhatId;
if (recId != null && recId.getSObjectType() == Account.SObjectType) {
    // handle Account
}
String prefix = String.valueOf(recId).left(3); // key prefix, e.g. '001'
```

**Interview tip:** Prefer `getSObjectType()` over hard-coded key prefixes. Custom object prefixes differ between orgs.

---

### Q4. [Basic] How are sObjects typed? Generic `SObject` vs concrete types.

- Concrete: `Account a = new Account(Name = 'Acme');` Fields are checked at compile time.
- Generic: `SObject s = new Account();` Use `s.get('Name')`, `s.put('Name', 'X')`, `s.getSObjectType()`, `s.getSObject('Account')` for parent relationships, and `s.getSObjects('Contacts')` for child relationships.
- Create generically: `SObject s = Schema.getGlobalDescribe().get('Account').newSObject();`. A cheaper option is `((SObject) Type.forName('Account').newInstance())`.

Accessing a field that was not queried throws `System.SObjectException: SObject row was retrieved via SOQL without querying the requested field`.

**Tie to your experience:** For Data Cloud multi-org sync, generic `SObject` handling with `get/put` and describe calls lets one batch class sync several objects using field mappings from metadata, so you don't need one class per object.

---

### Q5. [Intermediate] What is the safe navigation operator `?.` and what are its limits?

`a?.b` evaluates to `null` when `a` is null, so it does not throw a `NullPointerException`. It is available in Apex since Winter '21.

```apex
// Before
String city;
if (acc != null && acc.Owner != null) { city = acc.Owner.City; }
// After
String city = acc?.Owner?.City;

// Works on method calls and map lookups
Integer len = myString?.length();
String name = accountMap.get(someId)?.Name;
```

Limits and rules:
- You can't use it on the left side of an assignment. `acc?.Name = 'x';` is invalid.
- It short-circuits the rest of the chain, so `a?.b.c` returns null if `a` is null.
- It does not protect against a **SOQL query that returns no rows**. `[SELECT Id FROM Account WHERE ...]?.Name` still throws `QueryException` when there are 0 rows, because the single-row assignment fails before `?.` runs. Query into a `List` and check the list instead.

---

### Q6. [Intermediate] What is the null coalescing operator `??`?

`a ?? b` returns `a` if `a` is not null, otherwise `b`. It is GA in **Spring '24 (API version 60.0)**, so the class must be saved at API version 60.0 or higher.

```apex
String label = acc?.Description ?? 'No description';
Integer retries = config.Max_Retries__c?.intValue() ?? 3;

// Common pattern with a single-row query
Account a = [SELECT Id FROM Account WHERE Name = 'Acme' LIMIT 1] ?? null; // still throws on 0 rows
// Safer:
List<Account> accs = [SELECT Id FROM Account WHERE Name = 'Acme' LIMIT 1];
Account acc = accs.isEmpty() ? null : accs[0];
```

Rules:
- Both operands must be type-compatible.
- `??` has low precedence. Use parentheses when you combine it with arithmetic: `(x ?? 0) + 1`.
- It can't be used as the left side of an assignment.

**Interview tip:** Combining `?.` and `??` replaces many lines of defensive null checks in controllers. Name the API version when you mention it.

---

### Q7. [Basic] How do String comparisons behave with `==`?

In Apex, `==` on Strings is **case-insensitive**. `'ABC' == 'abc'` is `true`. Use `.equals()` for a case-sensitive check.

Collections behave differently:
- `Set<String>` and `Map<String, ...>` keys are **case-sensitive**. `new Set<String>{'a'}.contains('A')` is `false`.
- So when you de-duplicate emails, normalize first with `.toLowerCase()`.

```apex
System.assert('Hello' == 'HELLO');          // true
System.assert(!'Hello'.equals('HELLO'));    // case-sensitive
Set<String> emails = new Set<String>();
emails.add(c.Email?.toLowerCase());
```

---

### Q8. [Intermediate] What are the main null-handling pitfalls in Apex?

1. Calling a method on a null String: `s.trim()` throws. Use `String.isBlank(s)`, which is null-safe.
2. A null `Boolean` in an `if` throws.
3. Iterating a null list throws. SOQL always returns a non-null list, but your own variables can be null.
4. `Map.get(key)` returns null for a missing key. Check with `containsKey`, or use `?.`.
5. Arithmetic with null: `Integer x; x + 1` throws NPE. Number fields that are blank on a record are null, not 0. This is a very common bug in rollups.
6. Concatenating null into a String yields `'null'` literally: `'Value: ' + null` gives `'Value: null'`.

```apex
Decimal total = 0;
for (Opportunity o : opps) {
    total += (o.Amount ?? 0);   // API 60+
}
```

---

### Q9. [Intermediate] What is type casting in Apex and what happens on a bad cast?

- Upcasting (child to parent) is implicit.
- Downcasting needs an explicit cast: `Account a = (Account) sObj;`. If the runtime type doesn't match, you get `System.TypeException`.
- Use `instanceof` before casting.

```apex
Object o = JSON.deserializeUntyped(body);
if (o instanceof Map<String, Object>) {
    Map<String, Object> m = (Map<String, Object>) o;
}
```

Numbers cast between types: `Integer i = (Integer) 5L;` compiles but may truncate. `Integer.valueOf(String)` parses a string.

---

## 2. Collections

### Q10. [Basic] Compare List, Set, and Map.

| | List | Set | Map |
|---|---|---|---|
| Ordering | Ordered, index-based | Unordered (iteration order is predictable but don't depend on it) | Unordered keys |
| Duplicates | Allowed | Not allowed | Unique keys |
| Typical use | DML, query results, ordered output | De-duplication, IN filters, `contains` checks | Lookups by key, grouping |
| Null element | Allowed | One null allowed | Null key allowed |

```apex
List<String> l = new List<String>{'a', 'b', 'a'};
Set<String> s = new Set<String>(l);           // {'a','b'}
Map<Id, Account> m = new Map<Id, Account>(accounts);
```

**Interview tip:** Collections have no size limit of their own. The only cap is the **heap size limit**: 6 MB synchronous and 12 MB asynchronous.

---

### Q11. [Basic] How do you build a Map directly from a SOQL query?

```apex
Map<Id, Account> accMap = new Map<Id, Account>(
    [SELECT Id, Name FROM Account WHERE Industry = 'Education']
);
Set<Id> accIds = accMap.keySet();
List<Account> accs = accMap.values();
```

- The key is always the record Id.
- `Map.putAll(List<SObject>)` does the same thing for an existing map.
- To key by something else, such as email or an external Id, loop and `put` manually.
- Note: `keySet()` returns a Set that is backed by the map, so changes to it affect the map. Copy it if you need to change it independently: `new Set<Id>(accMap.keySet())`.

---

### Q12. [Intermediate] How do you group child records by parent Id (Map of Lists)?

```apex
Map<Id, List<Contact>> contactsByAcc = new Map<Id, List<Contact>>();
for (Contact c : [SELECT Id, AccountId, Email FROM Contact WHERE AccountId IN :accIds]) {
    if (!contactsByAcc.containsKey(c.AccountId)) {
        contactsByAcc.put(c.AccountId, new List<Contact>());
    }
    contactsByAcc.get(c.AccountId).add(c);
}
```

You can also use a subquery: `[SELECT Id, (SELECT Id FROM Contacts) FROM Account WHERE Id IN :ids]` and read `acc.Contacts`. If a parent has more than about 200 child records, iterate the subquery with a SOQL `for` loop to avoid `QueryException: Aggregate query has too many rows for direct assignment`.

---

### Q13. [Basic] Why use a `Set<Id>` instead of a `List<Id>` for query filters?

- It de-duplicates automatically, for example when 200 Contacts share 5 Accounts.
- `contains()` on a Set is a hash lookup. On a List it is a linear scan.
- Binding works the same in SOQL: `WHERE Id IN :idSet`.

```apex
Set<Id> accountIds = new Set<Id>();
for (Contact c : Trigger.new) {
    if (c.AccountId != null) accountIds.add(c.AccountId);
}
```

Also useful: `retainAll` (intersection), `removeAll` (difference), `addAll` (union), and `containsAll`.

---

### Q14. [Intermediate] How does sorting work on Lists in Apex?

- `List.sort()` sorts primitives in ascending order. Strings sort in a case-sensitive way (by Unicode code points).
- Sorting `List<SObject>` uses a built-in default order. Don't rely on it for business logic.
- For custom objects (wrapper classes), implement `Comparable`, or since **Winter '24 (API 59)** pass a `System.Comparator<T>`.

```apex
List<Integer> nums = new List<Integer>{5, 2, 9};
nums.sort();  // [2, 5, 9]
```

---

### Q15. [Intermediate] Implement `Comparable` for a wrapper class.

```apex
public class OpportunityWrapper implements Comparable {
    public Opportunity opp;
    public OpportunityWrapper(Opportunity o) { this.opp = o; }

    // Return negative if this < other, 0 if equal, positive if this > other
    public Integer compareTo(Object other) {
        OpportunityWrapper that = (OpportunityWrapper) other;
        Decimal a = this.opp.Amount ?? 0;
        Decimal b = that.opp.Amount ?? 0;
        if (a == b) return 0;
        return a > b ? -1 : 1;   // descending by Amount
    }
}

List<OpportunityWrapper> wrappers = new List<OpportunityWrapper>();
for (Opportunity o : opps) wrappers.add(new OpportunityWrapper(o));
wrappers.sort();
```

Downside: a class implementing `Comparable` has only **one** natural ordering.

---

### Q16. [Advanced] What is the `Comparator` interface and how does it differ from `Comparable`?

`System.Comparator<T>` (Winter '24, API 59.0) lets you define **several external sort strategies** and pass one to `List.sort(comparator)`. It works for sObjects directly, so you don't need a wrapper.

```apex
public class AmountComparator implements Comparator<Opportunity> {
    public Integer compare(Opportunity a, Opportunity b) {
        Decimal x = a.Amount ?? 0, y = b.Amount ?? 0;
        return x == y ? 0 : (x < y ? -1 : 1);
    }
}

public class CloseDateComparator implements Comparator<Opportunity> {
    public Integer compare(Opportunity a, Opportunity b) {
        if (a.CloseDate == b.CloseDate) return 0;
        if (a.CloseDate == null) return 1;   // nulls last
        if (b.CloseDate == null) return -1;
        return a.CloseDate < b.CloseDate ? -1 : 1;
    }
}

opps.sort(new AmountComparator());
opps.sort(new CloseDateComparator());
```

Salesforce also ships `Collator` for locale-aware String sorting (`Collator.getInstance()` with `List.sort`).

**Follow-up:** *"Is Apex sort stable?"* Don't assume it is in interviews or code. If ties matter, add a secondary key in `compare`.

---

### Q17. [Intermediate] What happens if you modify a collection while iterating over it?

Adding or removing elements of a List or Set **inside a `for-each` loop over that same collection** throws `System.FinalException: Cannot modify a collection while it is being iterated`. Options:
- Iterate with an index loop (`for (Integer i = list.size() - 1; i >= 0; i--) list.remove(i);`).
- Build a separate result collection.

Changing **fields** on the sObjects inside the loop is fine.

---

### Q18. [Intermediate] How do you use a composite key in a Map?

Concatenate the key parts into a String, or use a custom class that overrides `equals` and `hashCode`.

```apex
// String key
Map<String, Enrollment__c> byKey = new Map<String, Enrollment__c>();
for (Enrollment__c e : enrollments) {
    byKey.put(e.Student__c + '|' + e.Course__c, e);
}

// Custom key class
public class Key {
    Id a; Id b;
    public Key(Id a, Id b) { this.a = a; this.b = b; }
    public Boolean equals(Object o) {
        if (!(o instanceof Key)) return false;
        Key k = (Key) o;
        return a == k.a && b == k.b;
    }
    public Integer hashCode() {
        return (31 * String.valueOf(a).hashCode()) ^ String.valueOf(b).hashCode();
    }
}
```

**Tie to your experience:** For Education Cloud objects, matching program enrollments or course offerings by (Contact, Course) during sync or dedup logic is exactly this pattern.

---

## 3. OOP in Apex

### Q19. [Basic] Explain the access modifiers in Apex.

| Modifier | Visibility |
|---|---|
| `private` | Default for methods, variables, and inner classes. Visible only in the defining class. |
| `protected` | Visible in the defining class, its inner classes, and classes that **extend** it. |
| `public` | Visible anywhere in **the same namespace** (your org, or your package). |
| `global` | Visible across namespaces: managed packages, `webservice` methods, and some entry points such as `Database.Batchable` when called from outside the package. |

Rules:
- A top-level class must be `public` or `global`.
- A method that implements an interface method must be `public` or `global`.
- Once you release a `global` member in a managed package, you can't remove or change its signature. Avoid `global` unless you need it.

---

### Q20. [Intermediate] Interface vs abstract class in Apex?

| Interface | Abstract class |
|---|---|
| Only method signatures. No bodies, no state. | Can have implemented methods, member variables, and constructors. |
| A class can implement **many** interfaces. | A class can extend only **one** class. |
| Defines a contract ("can do"). | Shares base behavior ("is a"). |

```apex
public interface PaymentGateway {
    PaymentResult charge(Decimal amount, String token);
}

public abstract class BaseIntegrationService {
    protected String endpoint;
    // Template method: shared flow
    public HttpResponse send(String body) {
        HttpRequest req = buildRequest(body);
        return new Http().send(req);
    }
    protected abstract HttpRequest buildRequest(String body);   // subclasses must implement
    protected virtual Integer timeoutMs() { return 20000; }     // subclasses may override
}
```

**Tie to your experience:** For the Zoho integration, an abstract base class could own token handling, logging, and retry, while concrete subclasses build object-specific payloads. This is the template method pattern.

---

### Q21. [Intermediate] What do `virtual`, `abstract`, and `override` mean?

- Apex classes and methods are **final by default**. You can't extend a class or override a method unless the parent marks it `virtual` or `abstract`.
- `virtual` class: can be extended **and** instantiated.
- `abstract` class: can be extended but **not** instantiated. It may contain `abstract` methods with no body.
- `virtual` method: has a body, and a subclass may override it.
- `abstract` method: has no body, and a concrete subclass must implement it.
- The child must use the `override` keyword. Use `super.method()` to call the parent's version.

```apex
public virtual class Notifier {
    public virtual String format(String msg) { return msg; }
}
public class SlackNotifier extends Notifier {
    public override String format(String msg) { return ':bell: ' + super.format(msg); }
}
```

---

### Q22. [Intermediate] Explain polymorphism in Apex with a practical example.

You call the same method through a parent or interface type, and the runtime type decides which implementation runs.

```apex
public interface DiscountStrategy { Decimal apply(Decimal amount); }
public class StudentDiscount implements DiscountStrategy {
    public Decimal apply(Decimal amt) { return amt * 0.8; }
}
public class AlumniDiscount implements DiscountStrategy {
    public Decimal apply(Decimal amt) { return amt * 0.9; }
}

// Runtime selection, e.g. from Custom Metadata
DiscountStrategy s = (DiscountStrategy) Type.forName(config.Strategy_Class__c).newInstance();
Decimal price = s.apply(1000);
```

`Type.forName(...).newInstance()` needs a public no-arg constructor. It is the basis of metadata-driven frameworks such as trigger action frameworks and pluggable integrations.

---

### Q23. [Intermediate] How do inner classes behave in Apex?

- You can nest only **one level** deep. An inner class can't contain another inner class.
- An inner class is like a Java *static nested* class. It has **no implicit access to the outer class's instance members**.
- **Static variables and static methods can only be declared in top-level classes**, not in inner classes.
- Inner classes are `private` by default.
- Inner classes **do not inherit the sharing setting** of the outer class (see Q37).
- Common uses: wrapper classes for LWC/Aura (`@AuraEnabled` properties), request and response DTOs for JSON, custom exceptions.

```apex
public with sharing class StudentController {
    public class StudentDTO {
        @AuraEnabled public String name;
        @AuraEnabled public Decimal gpa;
    }
}
```

---

### Q24. [Basic] What is inheritance in Apex and what are its limits?

- Single inheritance only: `extends` exactly one class.
- A class can extend a `virtual` or `abstract` class and implement several interfaces: `public class A extends Base implements I1, I2`.
- Constructors are not inherited. Call `super(args)` as the first statement.
- Every class implicitly extends `Object`, so you can override `equals`, `hashCode`, and `toString`.

---

### Q25. [Intermediate] What is the difference between `this` and `super`?

- `this.field` or `this.method()` refers to the current instance. `this(args)` calls another constructor of the same class (constructor chaining) and must be the first statement.
- `super.method()` calls the parent's implementation. `super(args)` calls the parent constructor.

---

### Q26. [Intermediate] Explain properties (getters/setters) in Apex.

```apex
public class Config {
    public Integer batchSize { get; set; }              // auto-property
    public String  name      { get; private set; }      // read-only outside
    public Boolean isProd {
        get {
            if (isProd == null) {
                isProd = ![SELECT IsSandbox FROM Organization LIMIT 1].IsSandbox;
            }
            return isProd;
        }
        private set;
    }
}
```

Lazy loading in a getter, as shown above, avoids repeated queries. This is also a good place to cache `static` values per transaction.

---

### Q27. [Advanced] How would you implement a Singleton in Apex, and what is its scope?

```apex
public class OrgSettings {
    private static OrgSettings instance;
    public Integration_Settings__c settings { get; private set; }

    private OrgSettings() {
        settings = Integration_Settings__c.getOrgDefaults();
    }
    public static OrgSettings getInstance() {
        if (instance == null) instance = new OrgSettings();
        return instance;
    }
}
```

The scope is **one transaction**, not the org, because static variables reset for every transaction. That is still useful for caching describe results, custom metadata, or a query result shared by many trigger handlers in one save.

---

### Q28. [Advanced] What are `Type.forName` and dependency injection, and why do they matter for testing?

Dependency injection means a class receives its collaborators instead of creating them. That lets you swap a mock in tests.

```apex
public with sharing class EnrollmentService {
    @TestVisible private static IZohoClient client = new ZohoClient();
    public static void syncToZoho(List<Contact> cons) {
        client.pushContacts(cons);
    }
}
// In the test
EnrollmentService.client = new MockZohoClient();
```

Other options: Apex `StubProvider` with `Test.createStub()` for mocking without callouts, and `HttpCalloutMock` for HTTP.

**Tie to your experience:** You used `HttpCalloutMock` for the Zoho integration. Expect a follow-up on how you would unit-test the service layer without HTTP. Answer with interface injection or `Test.createStub`.

---

### Q29. [Intermediate] What does `@TestVisible` do?

It makes a `private` or `protected` member visible to test classes only. Use it to inject mocks or check internal state without making the member `public`. It changes nothing at runtime outside tests.

---

## 4. Static vs Instance & Constructors

### Q30. [Intermediate] What is the lifetime of a static variable in Apex?

A static variable lives for **one transaction (one execution context)**.
- It is shared by all code in that transaction: every trigger, handler, and class.
- It is **reset for every new transaction**. It is not shared between users or requests, and it is not persisted.
- In Batch Apex, `start`, each `execute`, and `finish` run as separate transactions, so static variables don't survive across chunks. Use `Database.Stateful` with **instance** variables to keep state across `execute` calls.
- In Visualforce, static variables are not stored in view state.
- In triggers, the same static variable is visible across all 200-record chunks of one DML call, and across recursive trigger calls. That makes static variables useful for recursion control, and it is also why a static Boolean is dangerous (covered in the triggers doc).

```apex
public class TriggerContext {
    public static Set<Id> processedIds = new Set<Id>();
}
```

**Tie to your experience:** In your 500K-record batch jobs, a counter of processed or failed records must be an instance variable on a `Database.Stateful` class, not a static, or it resets on every `execute`.

---

### Q31. [Basic] Can a static method access instance variables?

No. A static method has no `this`. It can only use static members, or instance members of an object it creates or receives. Instance methods can access static members.

A **static initialization block** (`static { ... }`) runs once per transaction, when the class is first used.

---

### Q32. [Basic] How do constructors work in Apex?

- The constructor has the same name as the class and no return type.
- Overloading is supported.
- Use `this(...)` to chain constructors.
- If you declare **no** constructor, a public no-arg default constructor exists. If you declare any constructor, the no-arg one disappears unless you write it yourself. This breaks `Type.newInstance()` and some framework code.
- A private constructor stops outside code from creating instances (singletons and utility classes).

```apex
public class ApiRequest {
    public String endpoint; public Integer timeout;
    public ApiRequest(String endpoint) { this(endpoint, 20000); }
    public ApiRequest(String endpoint, Integer timeout) {
        this.endpoint = endpoint; this.timeout = timeout;
    }
}
```

---

### Q33. [Intermediate] What is the order of initialization when you instantiate a subclass?

1. Static initializers of the parent class, then the child class (first use in the transaction).
2. The parent constructor (`super(...)`, implicit or explicit) along with the parent's instance initializers.
3. The child's instance field initializers, then the child constructor body.

In practice, interviewers mostly want to hear that `super()` must be first and that statics initialize once per transaction.

---

## 5. Sharing Keywords

### Q34. [Basic] Explain `with sharing`, `without sharing`, and `inherited sharing`.

- **`with sharing`**: enforces the running user's **record-level access** (OWD, role hierarchy, sharing rules, manual shares). SOQL returns only records the user can see, and DML on records they can't edit fails.
- **`without sharing`**: ignores record-level sharing. Code sees all records (system context).
- **`inherited sharing`**: uses the sharing mode of the **calling** class. If the class is the entry point (no caller, such as a Lightning controller or VF controller), it runs **with sharing**.

Important: sharing keywords control **record visibility only**. They do **not** enforce **CRUD or FLS**. You need `WITH USER_MODE`, `Security.stripInaccessible`, `AccessLevel.USER_MODE`, or describe checks for that.

**Tie to your experience:** You enforced FLS/CRUD in 20+ controllers. State clearly that you did it *in addition to* `with sharing`, because the two solve different problems.

---

### Q35. [Intermediate] What is the default sharing if a class declares no keyword?

- A class with no keyword does not set a sharing mode. It **runs in the sharing mode of whatever called it**.
- If it is the entry point, for example an Apex REST class or a handler called directly from a trigger, it effectively runs **without sharing** (system mode).
- Exception: `@AuraEnabled` controllers used by Lightning components with no declaration run **with sharing**. A Summer '18 critical update enforced this.
- **Triggers always run in system context** (without sharing). The handler's keyword decides sharing for its own queries.

Best practice (and what security review / PMD expects): **always declare a keyword**. Use `inherited sharing` for utility or service classes, `with sharing` for controllers, and `without sharing` only for narrow, documented, deliberate elevation.

---

### Q36. [Intermediate] When would you deliberately use `without sharing`?

- To count or validate across records the user can't see. Example: "prevent duplicate student email" must check **all** Contacts, not only visible ones.
- Rollups to a parent the user can't edit.
- System integrations and batch jobs that must process all data.

Pattern: keep a **small** `without sharing` inner or helper class for the elevated operation, and keep the outer class `with sharing`.

```apex
public with sharing class StudentService {
    public static Boolean emailExists(String email) {
        return new SystemContext().emailExists(email);
    }
    private without sharing class SystemContext {
        Boolean emailExists(String email) {
            return [SELECT COUNT() FROM Contact WHERE Email = :email] > 0;
        }
    }
}
```

---

### Q37. [Intermediate] Do inner classes inherit the outer class's sharing?

**No.** An inner class doesn't inherit the sharing setting of its outer class. With no keyword, it uses the sharing of its caller, like any other class. Declare the keyword on each inner class that runs queries or DML. This is also why the pattern in Q36 works.

Related rules:
- A subclass that extends a parent **does** inherit the parent's sharing setting if it declares none.
- Sharing is decided by the class in which **the method is defined**, not the class that called it (except for `inherited sharing`).

---

### Q38. [Advanced] How do sharing keywords compare with user mode (`WITH USER_MODE` / `AccessLevel.USER_MODE`)?

| | `with sharing` | User mode |
|---|---|---|
| Record-level sharing | Yes | Yes |
| Object CRUD | No | Yes |
| Field-level security | No | Yes |
| Scope | Whole class | Per query or DML statement |

```apex
List<Contact> cons = [SELECT Id, Email FROM Contact WITH USER_MODE];
insert as user newContacts;
Database.insert(newContacts, AccessLevel.USER_MODE);
List<SObject> rs = Database.query(q, AccessLevel.USER_MODE);
```

User-mode DML and SOQL have been GA since Spring '23. `WITH SECURITY_ENFORCED` is the older option. It covers only SELECT and WHERE-clause fields for read, and Salesforce now recommends `WITH USER_MODE` instead. `Security.stripInaccessible(AccessType.READABLE, records)` silently removes fields instead of throwing.

**Interview tip:** Explain the tradeoff. `WITH USER_MODE` **throws** on inaccessible fields. `stripInaccessible` **degrades gracefully**, which is better for UI controllers that show partial data.

---

## 6. Exceptions

### Q39. [Basic] Name common built-in exceptions and when they occur.

| Exception | Cause |
|---|---|
| `NullPointerException` | Dereferencing null |
| `QueryException` | Single-row assignment with 0 or more than 1 rows; `WITH SECURITY_ENFORCED`/`USER_MODE` violations |
| `DmlException` | DML failure (validation rule, required field, duplicate rule, `FIELD_CUSTOM_VALIDATION_EXCEPTION`, etc.) |
| `ListException` | Index out of bounds; duplicate Ids in a list passed to update |
| `SObjectException` | Field not queried; invalid field on `get/put` |
| `TypeException` | Bad cast or bad conversion (`Integer.valueOf('abc')`) |
| `StringException` | Invalid Id string, etc. |
| `MathException` | Divide by zero |
| `CalloutException` | Callout timeout or failure; callout after uncommitted DML |
| `JSONException` | Malformed JSON or type mismatch while deserializing |
| `LimitException` | Governor limit exceeded (uncatchable) |
| `AsyncException` | Queueable or future enqueue issues (e.g. too many jobs enqueued) |
| `NoAccessException` | Access violations |
| `FinalException` | Modifying a read-only value (e.g. `Trigger.new` in after triggers) |

---

### Q40. [Intermediate] Explain try/catch/finally and exception methods.

```apex
Savepoint sp = Database.setSavepoint();
try {
    insert accounts;
    insert contacts;
} catch (DmlException e) {
    Database.rollback(sp);
    for (Integer i = 0; i < e.getNumDml(); i++) {
        System.debug(e.getDmlIndex(i) + ' ' + e.getDmlStatusCode(i) + ' ' + e.getDmlMessage(i));
    }
    throw new EnrollmentException('Enrollment failed: ' + e.getDmlMessage(0), e);
} catch (Exception e) {
    System.debug(e.getTypeName() + ': ' + e.getMessage() + '\n' + e.getStackTraceString());
    throw e;
} finally {
    // Always runs: cleanup, logging
}
```

Common methods: `getMessage()`, `getTypeName()`, `getLineNumber()`, `getStackTraceString()`, `getCause()`. DmlException also has `getNumDml()`, `getDmlMessage(i)`, `getDmlFieldNames(i)`, `getDmlId(i)`, `getDmlIndex(i)`, and `getDmlType(i)`.

Order the catch blocks from most specific to least specific. `catch (Exception e)` goes last.

---

### Q41. [Intermediate] Which exceptions can't be caught?

`System.LimitException`. When any governor limit is exceeded, the transaction ends and rolls back, and no `catch` block can handle it. Avoid it proactively:
- Check the `Limits` class (`Limits.getQueries()` vs `Limits.getLimitQueries()`, `Limits.getCpuTime()`, etc.).
- Bulkify, and move heavy work to async.

`finally` blocks don't run on a LimitException either. If you need to record a failure, use Platform Events published with "Publish Immediately" behavior, or the `Transaction Finalizer` on Queueables (`System.Finalizer`), which runs even when the queueable fails on limits.

**Tie to your experience:** In 500K-record batch processing, a LimitException in one `execute` fails only that chunk. Mention tuning the scope size and logging failures via `Database.Stateful`, or a `Database.RaisesPlatformEvents` / `BatchApexErrorEvent` subscriber.

---

### Q42. [Basic] How do you create a custom exception?

Extend `Exception`. The class name **must end with `Exception`**.

```apex
public class EnrollmentException extends Exception {}

// Inherited constructors you get for free:
throw new EnrollmentException();
throw new EnrollmentException('Student already enrolled');
throw new EnrollmentException(causeEx);
throw new EnrollmentException('Wrap message', causeEx);
```

You can add fields and methods, for example an error code:

```apex
public class IntegrationException extends Exception {
    public Integer statusCode;
    public IntegrationException(String msg, Integer code) {
        this(msg);
        this.statusCode = code;
    }
}
```

**Follow-up:** *"Can you declare `IntegrationError extends Exception`?"* No. It fails to compile because the name must end with `Exception`.

---

### Q43. [Intermediate] How should exceptions surface to LWC/Aura?

Throw `AuraHandledException`. Otherwise the client sees a generic "An internal server error has occurred" in some contexts.

```apex
@AuraEnabled
public static void enrollStudent(Id studentId, Id courseId) {
    try {
        EnrollmentService.enroll(studentId, courseId);
    } catch (Exception e) {
        AuraHandledException ae = new AuraHandledException(e.getMessage());
        ae.setMessage(e.getMessage()); // so getMessage() in tests returns the real text
        throw ae;
    }
}
```

Don't leak stack traces or internal details to users. Log those server-side.

---

### Q44. [Intermediate] Is it good practice to catch generic `Exception` and swallow it?

No. An empty catch hides failures and leaves data half-processed. Good practice:
- Catch specific exceptions you can recover from.
- Log with context (record Ids, operation), for example to a custom `Error_Log__c` object or a logging framework such as Nebula Logger.
- Rethrow or return a meaningful error.
- In batch jobs, use partial-success DML and collect errors instead of `try/catch` around everything.

---

## 7. DML, Database Methods, Savepoints & Transactions

### Q45. [Basic] DML statements vs Database class methods: what is the difference?

| DML statement (`insert acc;`) | Database method (`Database.insert(acc, false)`) |
|---|---|
| All-or-nothing. Any failure throws `DmlException` and rolls back the whole statement. | `allOrNone` parameter. When `false`, valid records save and failed ones return errors. |
| No result objects. | Returns `SaveResult[]`, `UpsertResult[]`, `DeleteResult[]`, `UndeleteResult[]`, `MergeResult[]`. |
| No options. | Accepts `Database.DMLOptions` and `AccessLevel`. |
| `insert as user` / `as system` for user mode. | `AccessLevel.USER_MODE` / `SYSTEM_MODE`. |

Both count the same toward governor limits: 150 DML statements and 10,000 DML rows per transaction.

Use DML statements when all records must succeed together, such as a parent and its children in a UI save. Use Database methods with `allOrNone=false` for bulk and integration loads where one bad row must not block the rest.

---

### Q46. [Intermediate] How do you handle partial success with `Database.SaveResult`?

```apex
List<Database.SaveResult> results = Database.insert(contacts, false);
List<Error_Log__c> logs = new List<Error_Log__c>();
for (Integer i = 0; i < results.size(); i++) {
    Database.SaveResult sr = results[i];
    if (!sr.isSuccess()) {
        for (Database.Error err : sr.getErrors()) {
            logs.add(new Error_Log__c(
                Record_Ref__c = contacts[i].Email,
                Status_Code__c = String.valueOf(err.getStatusCode()),
                Message__c = err.getMessage().left(255),
                Fields__c = String.join(err.getFields(), ',')
            ));
        }
    }
}
if (!logs.isEmpty()) insert logs;
```

- Results come back **in the same order** as the input list. Use the index to map a failure back to its source record, because a failed insert has no Id (`sr.getId()` is null).
- `Database.Error` has `getMessage()`, `getStatusCode()` (a `StatusCode` enum such as `DUPLICATE_VALUE` or `REQUIRED_FIELD_MISSING`), and `getFields()`.
- `UpsertResult.isCreated()` tells you whether the row was inserted or updated.

**Tie to your experience:** In the Data Cloud multi-org sync batch jobs (500K+ records), `allOrNone=false` plus a stateful error collector lets a bad row fail on its own while the other 199 in the chunk commit. That is a strong talking point.

---

### Q47. [Intermediate] What happens to triggers when you use `allOrNone = false` and some records fail?

The runtime does a retry in up to three attempts:
1. The first attempt runs triggers on all records.
2. If some fail, the runtime **rolls back** the whole attempt and **re-runs** the DML (and triggers) on only the records that succeeded.
3. This repeats up to the retry limit.

Consequences:
- Triggers can run **more than once** for the successful records. Any non-transactional side effect, such as a static counter or a static "already processed" set, may be out of sync with what actually committed. Static variables are **not** rolled back.
- Governor limits used in the rolled-back attempts still count.

**Interview tip:** Few candidates know this. It is the reason recursion guards keyed on static sets can occasionally skip logic in partial-success scenarios.

---

### Q48. [Intermediate] What is `Database.DMLOptions` used for?

It sets save-time options that plain DML can't express:

```apex
Database.DMLOptions dmo = new Database.DMLOptions();
dmo.allowFieldTruncation = true;                       // truncate long strings instead of failing
dmo.assignmentRuleHeader.useDefaultRule = true;         // run Lead/Case assignment rules
dmo.emailHeader.triggerUserEmail = true;                // send emails, e.g. case assignment
dmo.DuplicateRuleHeader.allowSave = true;               // save despite duplicate-rule alerts
dmo.DuplicateRuleHeader.runAsCurrentUser = true;
dmo.optAllOrNone = false;                               // same as allOrNone=false

Lead l = new Lead(LastName = 'Doe', Company = 'Acme');
l.setOptions(dmo);
insert l;
// or
Database.insert(leads, dmo);
```

A common interview example: running Lead or Case assignment rules from Apex, because records inserted through Apex skip them by default.

---

### Q49. [Intermediate] How do savepoints and rollback work, and what are the gotchas?

```apex
Savepoint sp = Database.setSavepoint();
try {
    insert program;
    insert enrollments;
} catch (Exception e) {
    Database.rollback(sp);
    throw e;
}
```

Gotchas, which are commonly asked:
1. **Both `setSavepoint` and `rollback` count against the DML statement limit (150).**
2. **Static variables are not reverted** by rollback.
3. **Ids are not cleared** on sObjects you inserted after the savepoint. Re-inserting the same instances fails because they already have an Id. Clone them or set the Id to null.
4. If you roll back to savepoint SP1, any savepoints created **after** SP1 become invalid. Using them throws a runtime error.
5. Savepoint references **can't cross trigger invocations**.
6. A **callout after setting a savepoint** fails with `CalloutException` (uncommitted work pending). Make callouts before any DML or savepoints, or move them to async.

---

### Q50. [Intermediate] What is a transaction in Salesforce and what defines its boundaries?

A transaction (execution context) is a set of operations that run as one unit and commit or roll back together. Governor limits apply per transaction. It starts at an entry point:
- A UI save, API call, Apex REST or SOAP request
- A trigger fired by any DML (it runs inside the caller's transaction)
- An `@AuraEnabled` method call
- Each async job: `@future`, a Queueable `execute`, **each** batch `start` / `execute` / `finish`, a Schedulable `execute`
- Anonymous Apex

It ends when everything completes (commit) or an unhandled exception occurs (full rollback).

Key sync vs async limits:

| Limit | Sync | Async |
|---|---|---|
| SOQL queries | 100 | 200 |
| SOQL rows | 50,000 | 50,000 |
| DML statements | 150 | 150 |
| DML rows | 10,000 | 10,000 |
| CPU time | 10,000 ms | 60,000 ms |
| Heap | 6 MB | 12 MB |
| Callouts | 100 | 100 |

---

### Q51. [Advanced] Give a high-level order of execution for a record save.

At a high level (the trigger doc covers every step):
1. Load the record and apply the new values. System validation runs for UI saves.
2. **Before-save record-triggered flows** (fast field updates)
3. **Before triggers**
4. System validation again, plus **custom validation rules**
5. **Duplicate rules**
6. Record is saved but **not committed**
7. **After triggers**
8. Assignment rules, auto-response rules, **workflow rules** (field updates re-fire before and after update triggers **once**)
9. Escalation rules, processes, then **after-save record-triggered flows**
10. Entitlement rules, **roll-up summary** recalculation on the parent (the parent goes through its own save), criteria-based sharing
11. **Commit**
12. **Post-commit**: emails sent, async work (future, queueable) actually enqueued and run, async paths of flows

**Interview tip:** Remember "before-save flow, before trigger, validation, duplicate rules, save, after trigger, ..., after-save flow, rollups, commit, post-commit".

---

### Q52. [Intermediate] What are `upsert` and external Ids, and why use them in integrations?

`upsert` inserts or updates in one call, based on Id or on a field marked **External ID**.

```apex
List<Contact> incoming = parseZohoContacts(body); // Zoho_Id__c populated
Database.UpsertResult[] res = Database.upsert(incoming, Contact.Zoho_Id__c, false);
```

- If the key matches 0 records, it inserts. If it matches 1, it updates. If it matches more than 1, that row errors (`DUPLICATE_EXTERNAL_ID`).
- You can also relate parents by external Id without querying: `c.Account = new Account(Zoho_Account_Id__c = 'Z123');`
- External Ids are indexed, so lookups are fast.

**Tie to your experience:** The Zoho integration is the textbook case. An upsert on the Zoho Id makes the sync **idempotent**, so retries don't create duplicates.

---

### Q53. [Intermediate] What is the "mixed DML" error, briefly?

You can't do DML on **setup objects** (User, Group, GroupMember, PermissionSetAssignment, UserRole, QueueSObject, etc.) and **non-setup objects** (Account, Contact, custom objects) in the same transaction. Typical fixes: move one part to `@future` or a Queueable, or in tests wrap the setup DML in `System.runAs()`. The triggers doc covers this in depth.

---

### Q54. [Intermediate] Explain `Database.merge`, `Database.convertLead`, and `emptyRecycleBin` briefly.

- `merge masterRecord duplicateRecords;` or `Database.merge(master, dupIds, allOrNone)` works on Account, Contact, Lead, Case, and Individual. You can merge up to **2 duplicates** into the master per call (3 records in total). Children are reparented and the duplicates are deleted.
- `Database.convertLead(Database.LeadConvert)` converts a Lead to an Account, Contact, and optionally an Opportunity.
- `Database.emptyRecycleBin(records)` permanently deletes records from the recycle bin.

---

## 8. Switch, Enums, Strings & JSON

### Q55. [Basic] How does the Apex `switch` statement work?

```apex
switch on opp.StageName {
    when 'Closed Won' { createInvoice(opp); }
    when 'Closed Lost', 'Withdrawn' { notifyOwner(opp); }
    when null { opp.addError('Stage required'); }
    when else { /* default */ }
}
```

- It supports `Integer`, `Long`, `String`, `Id`, **sObject types**, and **Enum**.
- There is no fall-through and no `break`.
- `when else` must be last.
- String `when` values are **case-sensitive**, unlike `==`.
- When values must be literals or constants. You can't use expressions like `when x > 5`.

**sObject type matching**, which is useful for polymorphic lookups:

```apex
switch on record {
    when Account a { handleAccount(a); }
    when Contact c { handleContact(c); }
    when else      { }
}
```

The trigger operation switch, the most common one in frameworks:

```apex
switch on Trigger.operationType {
    when BEFORE_INSERT { handler.beforeInsert(Trigger.new); }
    when AFTER_UPDATE  { handler.afterUpdate(Trigger.newMap, Trigger.oldMap); }
}
```

---

### Q56. [Basic] What are enums and their built-in methods?

```apex
public enum SyncStatus { PENDING, IN_PROGRESS, SUCCESS, FAILED }

SyncStatus s = SyncStatus.PENDING;
s.name();               // 'PENDING'
s.ordinal();            // 0
SyncStatus.values();    // List<SyncStatus>
SyncStatus.valueOf('FAILED'); // String -> enum (throws if no match)
```

- Enums give type safety compared with string constants. Use them for status machines and integration states.
- To store one in a field, use `s.name()`. Map picklist values back carefully.
- Built-in system enums include `System.TriggerOperation`, `StatusCode`, `RoundingMode`, `LoggingLevel`, and `AccessType`.

---

### Q57. [Basic] What String methods do you use most?

```apex
String s = '  Hello World  ';
String.isBlank(s);            // null, empty, or whitespace-only -> true
String.isNotBlank(s);
String.isEmpty(s);            // only null or ''
s.trim(); s.normalizeSpace(); s.toLowerCase(); s.toUpperCase();
s.contains('World'); s.containsIgnoreCase('world');
s.startsWith('He'); s.endsWith('ld');
s.indexOf('o'); s.substring(0, 5); s.left(5); s.right(3); s.mid(2, 4);
s.replace('World', 'Apex'); s.replaceAll('\\s+', ' ');   // regex
s.split(',');                 // List<String>; argument is a regex
String.join(new List<String>{'a', 'b'}, ';');           // 'a;b'
s.abbreviate(10); s.leftPad(10, '0'); s.capitalize();
s.equalsIgnoreCase('hello world');
String.valueOf(123); String.format('Hi {0}, you owe {1}', new List<Object>{'Ann', 50});
String.escapeSingleQuotes(userInput);  // dynamic SOQL injection defense
s.isNumeric(); s.isAlpha();
s.length(); s.reverse(); s.countMatches('l');
```

Gotcha: `split('.')` and `split('|')` need escaping (`'\\.'`, `'\\|'`) because the argument is a regex.

---

### Q58. [Intermediate] How do you serialize and deserialize JSON in Apex?

```apex
// Typed
public class ZohoContact {
    public String id;
    public String email;
    public String first_name;
}
List<ZohoContact> zc = (List<ZohoContact>) JSON.deserialize(body, List<ZohoContact>.class);

// Strict: throws if the JSON has fields the class doesn't define
ZohoContact c = (ZohoContact) JSON.deserializeStrict(body, ZohoContact.class);

// Untyped: dynamic structure
Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(body);
List<Object> data = (List<Object>) root.get('data');
for (Object o : data) {
    Map<String, Object> rec = (Map<String, Object>) o;
    String email = (String) rec.get('Email');
}

// Serialize
String json = JSON.serialize(requestObj);
String jsonNoNulls = JSON.serialize(requestObj, true);   // suppressApexObjectNulls
String pretty = JSON.serializePretty(requestObj);
```

- `JSON.deserialize` **ignores unknown fields**. `deserializeStrict` throws `JSONException` on them.
- Numbers in untyped JSON can come back as `Integer`, `Long`, or `Decimal`. Cast through `Decimal` or use `Decimal.valueOf(String.valueOf(o))` to be safe.
- Reserved Apex words as JSON keys (for example `"number"`, `"date"`, `"currency"`, `"limit"`) can't be property names. Common fixes: `body.replace('"date":', '"date_x":')` before deserializing, or parse with `deserializeUntyped` or `JSONParser`.
- `JSONGenerator` and `JSONParser` give streaming control for very large or irregular payloads.

**Tie to your experience:** In the Zoho integration, explain why you chose typed wrapper classes (compile-time safety, readable) and where you fell back to `deserializeUntyped` (dynamic custom fields from Zoho).

---

### Q59. [Intermediate] How do you serialize sObjects, and what does the output look like?

`JSON.serialize(acc)` includes an `"attributes": {"type": "Account", "url": ...}` node plus the populated fields. Relationship fields serialize as nested objects. Deserializing sObject JSON back with `JSON.deserialize(str, Account.class)` works, and fields you can't normally write (such as formula fields) can be set this way in **tests**. That is a known trick for testing logic that depends on formula or roll-up values.

---

### Q60. [Intermediate] What is dynamic Apex (describe) and when do you use it?

```apex
Map<String, Schema.SObjectField> fields = Schema.SObjectType.Contact.fields.getMap();
Schema.DescribeFieldResult dfr = fields.get('Email').getDescribe();
Boolean canRead = dfr.isAccessible();
Boolean canEdit = dfr.isUpdateable();
Boolean canCreate = Schema.SObjectType.Contact.isCreateable();
List<Schema.PicklistEntry> ples = Contact.LeadSource.getDescribe().getPicklistValues();

// Dynamic SOQL with bind variables (safer than concatenation)
Map<String, Object> binds = new Map<String, Object>{ 'status' => 'Active' };
List<SObject> rows = Database.queryWithBinds(
    'SELECT Id FROM Contact WHERE Status__c = :status', binds, AccessLevel.USER_MODE);
```

`Database.queryWithBinds` is GA as of Spring '23.

**Tie to your experience:** Before user-mode SOQL existed, FLS enforcement in many controllers was done with describe checks (`isAccessible`, `isUpdateable`). If your 20+ controllers used that pattern, be ready to explain how you would refactor to `WITH USER_MODE` or `stripInaccessible` today.

---

### Q61. [Basic] Date and Datetime handling: what are the common gotchas?

- `Datetime` is stored in **GMT** and displayed in the user's time zone. `Datetime.now()` is GMT internally. `format()` uses the user's time zone.
- `Date.today()` uses the **running user's time zone**.
- Use `dt.date()` for the local date and `dt.dateGmt()` for the GMT date.
- `Date.daysBetween`, `addDays`, `addMonths`, `toStartOfMonth`, `toStartOfWeek` (locale dependent).
- In batch or integration code, sync timestamps should be stored and compared in GMT. Use `Datetime.newInstanceGmt` and `formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'')` for ISO strings.

**Tie to your experience:** Data Cloud and Zoho delta syncs depend on "last modified since". If time zones are handled wrong, records are skipped or duplicated.

---

### Q62. [Intermediate] What are `Limits` class methods and why use them?

`Limits.getQueries()` / `Limits.getLimitQueries()`, `getDmlStatements()`, `getDmlRows()`, `getCpuTime()`, `getHeapSize()`, `getCallouts()`, `getQueueableJobs()`.

Use them to:
- Fail gracefully or switch to async when near a limit (for example, chain a Queueable when CPU time passes 80%).
- Add diagnostics in logs.
- Assert efficiency in tests: wrap the logic in `Test.startTest()`/`stopTest()`, which gives the code a fresh set of limits, and check query counts.

---

## 9. Apex vs Flow & Design Judgment

### Q63. [Intermediate] When do you choose Apex over Flow?

| Choose Flow when | Choose Apex when |
|---|---|
| Simple same-record field updates (before-save flow is very fast) | Complex logic, heavy loops, or a large data volume |
| Admin-maintainable requirements | Complex callout handling, retries, parsing |
| Screen-based guided UI | Precise transaction control (savepoints, partial success) |
| Simple related-record create or update | Reusable services shared by LWC, REST, batch |
| Scheduled paths and simple async | Batch over millions of rows, chaining, stateful processing |
| | Requirements that need unit tests with assertions and strict code review |

Good-practice talking points:
- Mixing flows and triggers on the same object makes the order of execution hard to reason about. Pick a primary tool per object, or use **Flow Trigger Explorer** and trigger order settings.
- Use **invocable Apex** (`@InvocableMethod`) to give admins bulk-safe building blocks inside flows.
- Workflow Rules and Process Builder are legacy. Salesforce ended their support at the end of 2025, and new automation should be Flow or Apex.

**Tie to your experience:** Processing 500K+ records with Data Cloud sync is clearly Apex batch territory. Small field defaults on Education Cloud objects might be better as before-save flows.

---

### Q64. [Advanced] What is an `@InvocableMethod` and its constraints?

```apex
public with sharing class EnrollStudentAction {
    public class Request {
        @InvocableVariable(required=true) public Id studentId;
        @InvocableVariable(required=true) public Id courseId;
    }
    public class Result {
        @InvocableVariable public Boolean success;
        @InvocableVariable public String message;
    }
    @InvocableMethod(label='Enroll Student' description='Creates enrollment' category='Education')
    public static List<Result> enroll(List<Request> requests) {
        // Bulkified: Flow batches many interviews into one call
        List<Result> out = new List<Result>();
        // ... process all requests together
        return out;
    }
}
```

- There can be only **one** `@InvocableMethod` per class. It must be `static` and `public` or `global`.
- It takes a single parameter, which is a List (of primitives, sObjects, or a class with `@InvocableVariable`s). It returns a List of the same size, aligned by index.
- Flow **bulkifies** calls across interviews, so the method must be bulk-safe.

---

### Q65. [Advanced] How do you structure a large Apex codebase (separation of concerns)?

A common enterprise layering, inspired by fflib / Apex Enterprise Patterns:
- **Trigger**: one per object, with no logic. It delegates to the handler.
- **Handler / Domain**: object-specific behavior and validation.
- **Service**: business processes, transaction boundaries, used by controllers, batch, REST, and invocables.
- **Selector**: all SOQL for an object in one place, with consistent fields and security mode.
- **Unit of Work**: collects DML and commits it in the right order.
- **Integration layer**: callouts behind interfaces, so they can be mocked.

Benefits: testability, reuse, a single place to apply FLS (in selectors), and fewer governor limit issues.

**Tie to your experience:** Putting FLS enforcement in 20+ controllers is a natural lead-in to "I would centralize this in a selector layer with `WITH USER_MODE` so controllers can't forget it."

---

### Q66. [Advanced] Code review scenario: what is wrong with this code?

```apex
public class ContactUtil {
    public static void updateTitles(List<Contact> cons) {
        for (Contact c : cons) {
            Account a = [SELECT Id, Industry FROM Account WHERE Id = :c.AccountId];
            if (a.Industry == 'Education') {
                c.Title = 'Student';
                update c;
            }
        }
    }
}
```

Problems:
1. **SOQL inside a loop**. More than 100 contacts hits the query limit.
2. **DML inside a loop**. More than 150 contacts hits the DML statement limit.
3. The single-row query throws `QueryException` when `AccountId` is null or the Account isn't visible.
4. **No sharing keyword**. The sharing mode is implicit and inherited.
5. **No FLS or CRUD enforcement** on the update.
6. If this is called from a before trigger, the explicit `update` is unnecessary and can cause recursion.

Fixed version:

```apex
public inherited sharing class ContactUtil {
    public static void updateTitles(List<Contact> cons) {
        Set<Id> accIds = new Set<Id>();
        for (Contact c : cons) if (c.AccountId != null) accIds.add(c.AccountId);
        if (accIds.isEmpty()) return;

        Map<Id, Account> accs = new Map<Id, Account>(
            [SELECT Id, Industry FROM Account WHERE Id IN :accIds WITH USER_MODE]);

        List<Contact> toUpdate = new List<Contact>();
        for (Contact c : cons) {
            if (accs.get(c.AccountId)?.Industry == 'Education') {
                toUpdate.add(new Contact(Id = c.Id, Title = 'Student'));
            }
        }
        if (!toUpdate.isEmpty()) Database.update(toUpdate, AccessLevel.USER_MODE);
    }
}
```

**Interview tip:** Interviewers often show deliberately bad code. Walk through the issues in order of severity: limits, then correctness, then security, then style.
