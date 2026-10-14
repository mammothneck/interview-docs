# SOQL & SOSL — Interview Q&A (3+ Years Developer Level)

Deep-dive Q&A on querying in Salesforce: relationships, aggregates, selectivity, security, dynamic SOQL, SOSL, large data volumes, plus hands-on "write-the-query" drills.

## Table of Contents

1. [Relationship Queries](#1-relationship-queries) — Q1–Q7
2. [Aggregate Queries](#2-aggregate-queries) — Q8–Q13
3. [Semi-Joins, Anti-Joins & Polymorphic Queries](#3-semi-joins-anti-joins--polymorphic-queries) — Q14–Q17
4. [Selectivity, Indexes & the Query Optimizer](#4-selectivity-indexes--the-query-optimizer) — Q18–Q26
5. [Security in SOQL](#5-security-in-soql) — Q27–Q30
6. [Dynamic SOQL & Injection Prevention](#6-dynamic-soql--injection-prevention) — Q31–Q34
7. [SOSL](#7-sosl) — Q35–Q39
8. [Clauses, Keywords & Limits](#8-clauses-keywords--limits) — Q40–Q47
9. [Large Data Volumes, Heap & Query Loops](#9-large-data-volumes-heap--query-loops) — Q48–Q52
10. [Write-the-Query Exercises](#10-write-the-query-exercises) — Q53–Q75

> Limits quoted here reflect current documented Salesforce behavior (as of the Winter '27 / late-2026 era). Where something is version-dependent or an approximation, it's called out. Always confirm against the current *Apex Developer Guide* and *SOQL and SOSL Reference* before quoting a number in production design docs.

---

## 1. Relationship Queries

### Q1. [Beginner] What are the two directions of relationship queries in SOQL and how do you write each?

**Answer:**

| Direction | Syntax | Returns |
|---|---|---|
| **Child-to-parent** (upward, "dot notation") | `SELECT Name, Account.Name, Account.Owner.Email FROM Contact` | A field path walking up lookup / master-detail relationships |
| **Parent-to-child** (downward, subquery) | `SELECT Name, (SELECT LastName FROM Contacts) FROM Account` | Each parent row with a nested list of child records |

```apex
// Child-to-parent: traverse lookups upward with dots
List<Contact> cons = [
    SELECT Id, LastName, Account.Name, Account.Owner.Name
    FROM Contact
    WHERE Account.Industry = 'Education'
];
for (Contact c : cons) {
    // Null-safe: Account may be null if AccountId is blank
    String accName = c.Account?.Name;
}

// Parent-to-child: subquery uses the CHILD RELATIONSHIP name (plural)
List<Account> accs = [
    SELECT Id, Name, (SELECT Id, LastName FROM Contacts WHERE IsDeleted = false)
    FROM Account
    LIMIT 100
];
for (Account a : accs) {
    for (Contact c : a.Contacts) { /* ... */ }
}
```

**Why it matters:** One relationship query replaces N+1 queries in a loop — the #1 cause of `Too many SOQL queries: 101`.

---

### Q2. [Intermediate] How deep can child-to-parent and parent-to-child relationships go? Are there other relationship limits?

**Answer:**
- **Child-to-parent:** up to **5 levels** of relationship traversal from the queried object, e.g. from Contact: `Account.Owner.Manager.Profile.Name` (Account → Owner → Manager → Profile = 4 hops, then a field). A 6th hop fails to compile.
- **Parent-to-child:** classically **one level** of subquery in Apex. Starting with **API v58.0 (Summer '23)**, SOQL supports nested parent-to-child subqueries up to **five levels** deep — but support differs by context (it was introduced primarily for REST/SOAP API queries), so verify for your API version and context before relying on it in Apex.
- A single query can reference at most **55 child-to-parent relationships** and **20 parent-to-child relationships (subqueries)**.
- In Apex, child rows returned by subqueries count toward the **50,000 query rows** limit. Salesforce also documents that in a query with parent-to-child subqueries, each subquery counts as an extra query against a separate "aggregate queries" limit (three times the top-level query limit, i.e. 300 sync — see `Limits.getAggregateQueries()`). Treat subqueries as "not free".

**Interview tip:** Mention the 55 / 20 numbers — interviewers rarely expect them and it signals you've read the reference.

---

### Q3. [Beginner] What is the `__r` naming convention and how do relationship names differ for standard vs custom objects?

**Answer:**
- **Custom lookup field** `Program__c` on `Enrollment__c` → relationship name for child-to-parent is `Program__r`: `SELECT Program__r.Name FROM Enrollment__c`.
- For **parent-to-child**, you use the **Child Relationship Name** defined on the lookup field (e.g. `Enrollments`) + `__r`: `SELECT Name, (SELECT Id FROM Enrollments__r) FROM Program__c`.
- **Standard relationships** have no suffix: `Account.Name`, `Owner.Email`, `(SELECT Id FROM Contacts)`, `(SELECT Id FROM Opportunities)`, `(SELECT Id FROM Cases)`.
- Custom relationships on standard objects follow the custom rule: `Contact.Primary_School__r.Name`.

```apex
// Education Cloud-style example: Learner Program + custom child
List<Program__c> programs = [
    SELECT Id, Name, Department__r.Name,           // child-to-parent (custom lookup)
           (SELECT Id, Status__c, Contact__r.Name  // parent-to-child, custom child rel name
            FROM Enrollments__r
            WHERE Status__c = 'Active')
    FROM Program__c
];
```

**Where to find the name:** Setup → Object Manager → child object → Fields → lookup field → "Child Relationship Name"; or Workbench / `Schema.DescribeSObjectResult.getChildRelationships()`.

**Tie to your experience:** In Education Cloud, standard objects like `LearnerProgram`, `ProgramEnrollment`, `CourseOffering`, `CourseOfferingParticipant` use standard relationship names (no `__r`), while your org's custom extensions use `__r` — be ready to explain that difference.

---

### Q4. [Intermediate] How do you filter parents based on children, and children based on parents?

**Answer:**
- **Filter children by parent fields** → dot notation in WHERE: `SELECT Id FROM Contact WHERE Account.Type = 'Customer'`.
- **Filter parents that have (or don't have) matching children** → semi-join / anti-join: `SELECT Id FROM Account WHERE Id IN (SELECT AccountId FROM Opportunity WHERE StageName = 'Closed Won')`.
- **Filter which children are returned** in a subquery → WHERE inside the subquery. This does **not** filter parents; parents without matching children are still returned with an empty child list.

```sql
-- Returns ALL accounts, each with only their open opps (possibly empty list)
SELECT Name, (SELECT Name FROM Opportunities WHERE IsClosed = false) FROM Account

-- Returns ONLY accounts that have at least one open opp
SELECT Name FROM Account WHERE Id IN (SELECT AccountId FROM Opportunity WHERE IsClosed = false)
```

**Interview tip:** A classic trick question — "Does a WHERE inside a subquery filter the parent?" No.

---

### Q5. [Intermediate] What happens to heap and governor limits with large parent-to-child subqueries? How do you safely iterate them?

**Answer:** If a parent has many children (e.g. an Account with thousands of Contacts), accessing `a.Contacts` directly may throw `System.QueryException: Aggregate query has too many rows for direct assignment, use FOR loop`. Salesforce recommends iterating child records with a **nested for loop**, which lets the platform use `queryMore` under the hood:

```apex
for (Account a : [SELECT Id, (SELECT Id, Email FROM Contacts) FROM Account WHERE Id IN :ids]) {
    // Safe: iterating the subquery list in a for loop allows chunked retrieval
    for (Contact c : a.Contacts) {
        // process
    }
}
```

Also, all child rows count toward the **50,000 query rows** limit. For truly large child sets, query the child object directly (`SELECT ... FROM Contact WHERE AccountId IN :ids`) inside a SOQL for loop or Batch Apex.

---

### Q6. [Intermediate] Can you use relationship fields in ORDER BY, GROUP BY, and WHERE? Any gotchas?

**Answer:** Yes, child-to-parent paths can be used in `WHERE`, `ORDER BY`, and `GROUP BY` (e.g. `GROUP BY Account.Industry`). Gotchas:
- Filtering on a parent field is usually **not selective** unless the parent field is indexed and the optimizer can use it — joins across objects can be expensive in LDV.
- A null parent (blank lookup) makes `Account.Name` null, not an error — in Apex, `c.Account.Name` throws `NullPointerException` if `c.Account` is null. Use the safe navigation operator `c.Account?.Name`.
- You can't ORDER BY a subquery field from the outer query.

---

### Q7. [Advanced] How do you query a self-relationship or hierarchy (e.g. Account parent chain, User manager chain)?

**Answer:** Use repeated dot notation up to the 5-level limit:

```sql
SELECT Id, Name,
       Parent.Name,
       Parent.Parent.Name,
       Parent.Parent.Parent.Name
FROM Account
WHERE Id = :accId
```

For **unknown depth**, SOQL can't recurse. Options: iteratively query level by level (one query per level, collecting IDs — careful of 100-query limit), or maintain a denormalized "Ultimate Parent" field via trigger/flow, or use a hierarchy custom setting/field. For downward traversal (all descendants), loop: `WHERE ParentId IN :currentLevelIds` until empty.

**Interview tip:** Mention denormalization as the LDV-friendly answer — it turns a recursive problem into a single indexed lookup.

---

## 2. Aggregate Queries

### Q8. [Beginner] What aggregate functions does SOQL support and what type do they return in Apex?

**Answer:** `COUNT()`, `COUNT(field)`, `COUNT_DISTINCT(field)`, `SUM()`, `AVG()`, `MIN()`, `MAX()`. With functions other than plain `COUNT()`, Apex returns `List<AggregateResult>`; values are read with `get('alias')` and cast.

```apex
List<AggregateResult> results = [
    SELECT AccountId acc, COUNT(Id) total, SUM(Amount) revenue, MAX(CloseDate) lastClose
    FROM Opportunity
    WHERE IsWon = true
    GROUP BY AccountId
];
for (AggregateResult ar : results) {
    Id accId        = (Id) ar.get('acc');
    Integer total   = (Integer) ar.get('total');
    Decimal revenue = (Decimal) ar.get('revenue');
    Date lastClose  = (Date) ar.get('lastClose');
}

// Plain COUNT() returns an Integer directly
Integer n = [SELECT COUNT() FROM Contact WHERE AccountId = :accId];
```

- Without an alias, keys default to `expr0`, `expr1`, …
- Grouped fields without alias are accessed by field name: `ar.get('AccountId')`.

---

### Q9. [Intermediate] Do aggregate queries consume query rows? What's the gotcha with COUNT()?

**Answer:** Yes. This is a frequent interview trap:
- In Apex, aggregate queries are subject to the **50,000 total query rows** limit, and the rows *aggregated* are what count — not the number of `AggregateResult` rows returned. `SELECT SUM(Amount) FROM Opportunity` over 80,000 opportunities fails with `Too many query rows: 50001` even though it returns a single row.
- `SELECT COUNT() FROM Contact` over a large table behaves the same way in Apex — each counted record consumes a query row. So you **cannot** "just count" a 500K-row table in a synchronous transaction.
- Additionally, an aggregate query that returns **more than 2,000 grouped rows** can't be fully returned via direct assignment (aggregate queries don't support `queryMore`); you'll see "Aggregate query does not support queryMore(), use LIMIT to restrict the results to a single batch". Use a SOQL for loop or redesign the grouping.

**Alternatives for big counts:** Batch Apex with `Database.Stateful` counter, a report/report API, roll-up summary fields, or `Database.countQuery` (still subject to the same row limit). For approximate org-wide counts, the REST `/limits/recordCount` resource returns record-count estimates (not usable for business logic).

**Tie to your experience:** With 500K+ records in your Data Cloud sync, explain that you never computed totals synchronously — counts were accumulated in a stateful batch or derived from the AsyncApexJob / custom log objects.

---

### Q10. [Intermediate] What's the difference between WHERE and HAVING?

**Answer:** `WHERE` filters **rows before aggregation** and cannot contain aggregate functions; `HAVING` filters **groups after aggregation** and can.

```sql
-- Accounts with more than 5 won opps over 10k in this fiscal year
SELECT AccountId, COUNT(Id) cnt
FROM Opportunity
WHERE IsWon = true AND Amount > 10000 AND CloseDate = THIS_FISCAL_YEAR
GROUP BY AccountId
HAVING COUNT(Id) > 5
```

Rules: HAVING requires GROUP BY; HAVING can reference grouped fields or aggregates; aliases defined in SELECT can't be used in HAVING (repeat the expression).

---

### Q11. [Advanced] Explain GROUP BY ROLLUP vs GROUP BY CUBE and the GROUPING() function.

**Answer:**
- `GROUP BY ROLLUP(a, b)` adds **subtotal rows** walking the hierarchy left-to-right: totals per (a,b), per (a), and a grand total.
- `GROUP BY CUBE(a, b)` adds subtotals for **every combination**: (a,b), (a), (b), and grand total.
- Up to **3 fields** are allowed in ROLLUP/CUBE.
- `GROUPING(field)` returns 1 if the row is a subtotal where that field was rolled up (its value is null because it's aggregated), 0 otherwise — this distinguishes "subtotal null" from "real null value".

```sql
SELECT LeadSource, Rating,
       GROUPING(LeadSource) grpSource, GROUPING(Rating) grpRating,
       COUNT(Name) cnt
FROM Lead
GROUP BY ROLLUP(LeadSource, Rating)
```

**Interview tip:** Use case — building a summary table on an LWC dashboard without writing Apex math for subtotals.

---

### Q12. [Intermediate] Which fields can and can't be grouped? Can you group by date parts?

**Answer:**
- Groupable fields have `isGroupable() = true` in describe. You **can't** group by long text area, rich text, multi-select picklist (not groupable), encrypted fields, or most formula fields that aren't groupable.
- Date functions let you group by parts: `CALENDAR_YEAR(CreatedDate)`, `CALENDAR_MONTH()`, `CALENDAR_QUARTER()`, `DAY_IN_MONTH()`, `DAY_IN_WEEK()`, `DAY_ONLY()`, `FISCAL_YEAR()`, `FISCAL_QUARTER()`, `HOUR_IN_DAY()`, `WEEK_IN_YEAR()`.
- `convertTimezone()` can wrap a datetime field to evaluate it in the user's time zone: `HOUR_IN_DAY(convertTimezone(CreatedDate))`.

```sql
SELECT CALENDAR_YEAR(CreatedDate) yr, CALENDAR_MONTH(CreatedDate) mon, COUNT(Id) cnt
FROM Case
WHERE CreatedDate = LAST_N_MONTHS:12
GROUP BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
ORDER BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
```

---

### Q13. [Advanced] Can you aggregate in a parent-to-child subquery? How do you get child counts per parent?

**Answer:** No — aggregate functions aren't supported inside parent-to-child subqueries. To get "number of contacts per account":
1. **Aggregate on the child grouped by the parent lookup** (most efficient):
```apex
Map<Id, Integer> countByAcc = new Map<Id, Integer>();
for (AggregateResult ar : [SELECT AccountId, COUNT(Id) c FROM Contact
                           WHERE AccountId IN :accIds GROUP BY AccountId]) {
    countByAcc.put((Id) ar.get('AccountId'), (Integer) ar.get('c'));
}
```
2. Or subquery and use `.size()` (costs all child rows in heap).
3. Or store it: roll-up summary (master-detail), DLRS, Flow, or trigger-maintained count — best for LDV and reporting.

---

## 3. Semi-Joins, Anti-Joins & Polymorphic Queries

### Q14. [Intermediate] What are semi-joins and anti-joins? Give examples.

**Answer:**
- **Semi-join:** `WHERE field IN (subquery)` — keep records that have a related match.
- **Anti-join:** `WHERE field NOT IN (subquery)` — keep records with no related match.

```sql
-- Semi-join: Accounts with at least one open Case
SELECT Id, Name FROM Account
WHERE Id IN (SELECT AccountId FROM Case WHERE IsClosed = false)

-- Anti-join: Accounts with no Opportunities at all
SELECT Id, Name FROM Account
WHERE Id NOT IN (SELECT AccountId FROM Opportunity)

-- Reference-field semi-join: Opportunities whose Account has a Contact in a given city
SELECT Id, Name FROM Opportunity
WHERE AccountId IN (SELECT AccountId FROM Contact WHERE MailingCity = 'Pune')
```

**Why:** Pushes the join to the database instead of two queries + Apex set logic; doesn't load the subquery rows into heap.

---

### Q15. [Advanced] What restrictions apply to semi-join / anti-join subqueries?

**Answer (key documented restrictions):**
- The left operand must be an **ID or reference (lookup) field**; the subquery must select exactly **one ID or reference field**.
- **At most two** semi-join/anti-join subqueries (`IN` / `NOT IN`) per query.
- **No nesting**: a semi-join subquery can't contain another semi-join.
- Can't be combined with **OR** in the WHERE clause (restructure into separate queries / Apex set logic if needed).
- Semi-joins are allowed in the main WHERE clause only, not inside a subquery's WHERE clause.
- The subquery **can't use** `ORDER BY`, `LIMIT`, `COUNT()`, `FOR UPDATE`, or `ALL ROWS`.
- **Not supported** on certain objects in subqueries, notably `Task`, `Event`, `ActivityHistory`, `OpenActivity`, `Note`, `Attachment`.
- `NOT` operator can't be applied to a semi-join — use `NOT IN`.

**Follow-up:** "How would you find Accounts with no Tasks?" → Since `Task` isn't allowed in the subquery, query `SELECT WhatId FROM Task WHERE What.Type = 'Account'` (or `AccountId`) into a `Set<Id>`, then `WHERE Id NOT IN :taskAccIds` with a bind variable (watch the 50K row limit), or maintain a flag/roll-up field.

---

### Q16. [Intermediate] What is a polymorphic relationship field? Which ones are common?

**Answer:** A lookup that can point to **more than one object type**:
- `Task.WhatId` / `Event.WhatId` (What → Account, Opportunity, Case, custom objects…)
- `Task.WhoId` / `Event.WhoId` (Who → Contact or Lead)
- `OwnerId` on most objects (Owner → User **or** Group/Queue)
- `ContentDocumentLink.LinkedEntityId`, `FeedItem.ParentId`

Using dot notation on them, you can only access fields common to the `Name` sObject (e.g. `What.Name`, `What.Type`, `Owner.Name`). To get type-specific fields, use `TYPEOF` or filter by `.Type`.

---

### Q17. [Advanced] How does TYPEOF work? Show an example and its limitations.

**Answer:**

```sql
SELECT Id, Subject,
  TYPEOF What
    WHEN Account     THEN Name, Phone, Industry
    WHEN Opportunity THEN Name, Amount, StageName
    ELSE Name
  END
FROM Task
WHERE What.Type IN ('Account', 'Opportunity')
```

In Apex, use `instanceof` to branch:

```apex
for (Task t : [SELECT Id, TYPEOF What WHEN Account THEN Phone WHEN Opportunity THEN Amount END FROM Task WHERE CreatedDate = TODAY]) {
    if (t.What instanceof Account) {
        Account a = (Account) t.What;
        System.debug(a.Phone);
    } else if (t.What instanceof Opportunity) {
        Opportunity o = (Opportunity) t.What;
        System.debug(o.Amount);
    }
}
```

**Limitations:** TYPEOF can't be used with `GROUP BY`, `GROUP BY ROLLUP/CUBE`, `HAVING`, or `COUNT()`; it's only for polymorphic relationship fields; it can't be used in a WHERE clause (filter with `What.Type` instead).

**Owner example** (Users vs Queues):
```sql
SELECT Id, TYPEOF Owner WHEN User THEN Email, Manager.Name WHEN Group THEN DeveloperName END FROM Case
```

---

## 4. Selectivity, Indexes & the Query Optimizer

### Q18. [Advanced] What does "selective query" mean and why does Salesforce care?

**Answer:** A query is **selective** when at least one WHERE filter uses an **index** and returns a small enough fraction of the table that the optimizer prefers an index lookup over a full table scan. On large objects (rule-of-thumb: **> 200,000 records**), a **non-selective query in a trigger** throws:

`System.QueryException: Non-selective query against large object type (more than 200000 rows). Consider an indexed filter or contact salesforce.com about custom indexing.`

Outside triggers, a non-selective query may simply run slowly or time out. The Lightning Platform Query Optimizer evaluates each filter, estimates cardinality using statistics, and picks the lowest-cost plan.

---

### Q19. [Advanced] What are the selectivity thresholds for standard and custom indexes?

**Answer (documented approximations — the optimizer uses statistics and these can change):**

| Index type | Threshold (records the filter may return and still be selective) | Cap |
|---|---|---|
| **Standard index** | **30%** of the first 1 million records + **15%** of records beyond 1 million | **1,000,000** |
| **Custom index** | **10%** of the first 1 million records + **5%** of records beyond 1 million | **333,333** |

Worked example — object with 3,000,000 records:
- Standard: 30% × 1M + 15% × 2M = 300,000 + 300,000 = **600,000**
- Custom: 10% × 1M + 5% × 2M = 100,000 + 100,000 = **200,000**

Composite conditions:
- **AND**: the optimizer can use any single selective indexed filter, and can also consider an index *intersection* (documented guideline: each filter under roughly twice its index threshold and the combined result under the threshold). Safest design: make at least one indexed filter selective on its own.
- **OR**: **every** filter in the OR must be indexed and the combined result must be under the threshold — one non-indexed term makes the whole OR non-selective.
- **LIKE** with a leading text (`'Acme%'`) can use an index; the optimizer samples results.

**Interview tip:** Say "these are documented guidelines from Salesforce's query-optimizer resources; the actual decision is statistics-based, so I validate with the Query Plan tool."

---

### Q20. [Intermediate] Which fields are indexed by default?

**Answer:** Standard indexes exist on:
- `Id`, `Name`, `OwnerId`, `CreatedDate`, `SystemModstamp`, `RecordTypeId`
- **All lookup and master-detail fields** (foreign keys)
- `Email` on Contact and Lead
- `Division` (if enabled)
- Fields marked **External ID** and fields marked **Unique** (custom indexes created automatically)

Notable: **`LastModifiedDate` is not indexed** but `SystemModstamp` is — prefer `SystemModstamp` for incremental/delta queries (the optimizer can sometimes translate, but don't rely on it).

**Tie to your experience:** For the Data Cloud multi-org sync, delta extraction should be `WHERE SystemModstamp > :lastSyncTime` — indexed and catches system-driven updates too.

---

### Q21. [Intermediate] How do you get a custom index? What can't be indexed?

**Answer:**
- Mark the field **External ID** or **Unique** → automatically indexed.
- Otherwise, open a case with **Salesforce Support** to request a custom index (single- or **two-column** index) — provide the query, the object volume, and the Query Plan output.
- **Can't be indexed (generally):** multi-select picklists, long text area, rich text area, non-deterministic formula fields (using `TODAY()`, `NOW()`, cross-object references, etc.), encrypted fields with probabilistic encryption, and some others. Some deterministic formula fields can be indexed by support.
- Custom indexes are **not** automatically copied to all sandboxes by refresh in every case — verify after refresh when performance testing.

---

### Q22. [Advanced] Which filter patterns make queries non-selective even on indexed fields?

**Answer:**
1. **Negative operators**: `!=`, `NOT LIKE`, `EXCLUDES`, `NOT IN` — the index can't be used efficiently. Rewrite as positive conditions (`Status__c IN ('Open','Pending')` instead of `Status__c != 'Closed'`).
2. **Leading wildcard**: `Name LIKE '%smith'` — can't use the index (B-tree needs a prefix). Use SOSL for "contains" searches.
3. **Comparing to null**: `Field__c = null` — by default custom indexes don't include null rows, so null filters on custom-indexed fields aren't selective (support can create an index that includes nulls in some cases). Standard-index behavior also varies — avoid relying on null filters.
4. **Non-deterministic formula fields** in WHERE — computed at runtime, so full scan.
5. **Functions on fields** in some contexts and `OR` where any branch is unindexed.
6. **Very common values** (data skew), e.g. `Status__c = 'Active'` when 90% of rows are Active — index exists but isn't selective.

**Interview tip:** Pair each anti-pattern with its fix — that's what separates a 3-year answer from a 1-year answer.

---

### Q23. [Advanced] What is the Query Plan tool and how do you read it?

**Answer:** In Developer Console → *Help → Preferences → Enable Query Plan*, then use the **Query Plan** button in the Query Editor (also available via REST: `/services/data/vXX.X/query/?explain=SELECT...`). It lists candidate plans sorted by cost:

| Column | Meaning |
|---|---|
| **Cardinality** | Estimated number of records the plan will return |
| **Fields** | Indexed field(s) used by that plan |
| **Leading Operation Type** | `Index`, `Sharing` (uses sharing tables), `TableScan` (full scan), `Other` |
| **Cost** | Relative cost vs the selectivity threshold; **< 1 means selective** — the optimizer picks the lowest |
| **sObject Cardinality** | Approximate total records in the object |
| **sObject Type** | Object queried |

If the top plan is `TableScan` with cost > 1 on a large object, the query is non-selective. Fix by adding an indexed filter, requesting a custom index, or narrowing the date range.

---

### Q24. [Intermediate] Are formula fields usable in WHERE clauses? What's the performance implication?

**Answer:** Yes, if the formula return type is filterable. But the value is computed at query time, so the optimizer **can't use an index** unless the formula is deterministic and support has created a custom index on it. Cross-object formulas (`Account.Industry` in a formula on Contact) and formulas with `TODAY()` are non-deterministic and never indexable. For LDV, replace with a **real field populated by trigger/flow** and index it.

---

### Q25. [Advanced] What is data skew and how does it affect queries and locking?

**Answer:**
- **Account data skew:** a single parent with **more than ~10,000 child records** (e.g. a "catch-all" Unassigned Account). Updating children locks the parent for sharing/roll-up recalcs → `UNABLE_TO_LOCK_ROW` and slow sharing.
- **Ownership skew:** a single user owning **more than ~10,000 records** of an object — role hierarchy/sharing recalculations become expensive when that user's role changes.
- **Lookup skew:** many records looking up to the same record of a lookup — lock contention during inserts/updates.

Mitigation: distribute children across multiple parents, use an integration user with no role or placed at the top of hierarchy, process batches sorted by parent Id so each batch touches few parents, reduce batch size.

**Tie to your experience:** In 500K-record jobs, ordering the batch QueryLocator by the parent lookup (e.g. `ORDER BY AccountId`) reduces cross-batch lock contention.

---

### Q26. [Advanced] What are skinny tables and when would you request one?

**Answer:** A **skinny table** is a Salesforce-maintained custom table containing a subset of frequently used fields from one object (standard + custom), kept in sync automatically, avoiding the joins between the standard and custom-field tables under the hood.
- Requested via **Salesforce Support**; useful for reports, list views and SOQL on objects with **millions of rows**.
- Constraints: up to **100 columns**; can't include fields from **other objects**; only certain field types; when you add a field to the query that isn't in the skinny table, it's not used. They're copied to **Full sandboxes** only (not other sandbox types) by default.
- Not a substitute for selective filters — they make scans/reads cheaper, they don't make filters selective.

---

## 5. Security in SOQL

### Q27. [Intermediate] Does SOQL in Apex enforce FLS and CRUD by default? Sharing?

**Answer:**
- **Sharing:** governed by the class's sharing keyword (`with sharing`, `without sharing`, `inherited sharing`). Apex classes without a keyword run in the sharing mode of the caller (or without sharing as entry point, historically) — always declare explicitly.
- **CRUD/FLS:** **not** enforced by default in Apex (system mode). You must enforce it with `WITH USER_MODE`, `WITH SECURITY_ENFORCED`, `Security.stripInaccessible()`, or describe checks (`Schema.sObjectType.Account.fields.Name.isAccessible()`).

---

### Q28. [Advanced] Compare WITH SECURITY_ENFORCED and WITH USER_MODE. Which is recommended?

**Answer:**

| Aspect | `WITH SECURITY_ENFORCED` | `WITH USER_MODE` (GA Summer '23, API 58.0) |
|---|---|---|
| Object & FLS checks | SELECT clause fields and objects | All clauses: **SELECT, WHERE, ORDER BY**, etc. |
| Sharing | Not affected (uses class's sharing) | **Enforces sharing rules** of the running user regardless of class keyword |
| Polymorphic fields | Limited support (e.g. issues with polymorphic lookups like Owner/What traversal) | Supported |
| Errors | Throws on the **first** inaccessible field | Reports **all** inaccessible fields: `QueryException.getInaccessibleFields()` |
| Dynamic SOQL | Embed in string | `Database.query(q, AccessLevel.USER_MODE)` |
| DML counterpart | none | `insert as user`, `Database.insert(recs, AccessLevel.USER_MODE)` |

Salesforce now **recommends `WITH USER_MODE`** over `WITH SECURITY_ENFORCED`.

```apex
try {
    List<Contact> cons = [SELECT Id, Name, Email, SSN__c FROM Contact WITH USER_MODE LIMIT 50];
} catch (QueryException e) {
    // Map<String, Set<String>> keyed by object name
    Map<String, Set<String>> inaccessible = e.getInaccessibleFields();
    System.debug(inaccessible);
}
```

**Tie to your experience:** "I enforced FLS/CRUD across 20+ controllers; for newer code we standardized on `WITH USER_MODE` and `AccessLevel.USER_MODE` for dynamic queries, and used `Security.stripInaccessible` where we wanted graceful degradation instead of an exception."

---

### Q29. [Intermediate] When would you use Security.stripInaccessible instead of USER_MODE?

**Answer:** When you want to **silently remove** fields the user can't see (graceful degradation) rather than fail the whole request — e.g. a generic LWC data table.

```apex
List<Account> raw = [SELECT Id, Name, AnnualRevenue, Rating FROM Account LIMIT 200];
SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
List<Account> safe = (List<Account>) decision.getRecords();
Map<String, Set<String>> removed = decision.getRemovedFields();
```

Note it doesn't enforce sharing and doesn't check WHERE-clause fields (the query already ran in system mode) — the filter itself could leak information via result presence. For strict cases, USER_MODE is safer.

---

### Q30. [Advanced] Can a WHERE clause leak data even if the SELECT fields are stripped? How does USER_MODE address it?

**Answer:** Yes. `SELECT Id FROM Contact WHERE Salary__c > 100000` returns only IDs, but tells the user which contacts earn > 100K even if they can't read `Salary__c`. `WITH SECURITY_ENFORCED` and `stripInaccessible` don't check WHERE fields; **`WITH USER_MODE` does** and throws if a filter field is inaccessible. This is a strong reason USER_MODE is recommended.

---

## 6. Dynamic SOQL & Injection Prevention

### Q31. [Intermediate] What is SOQL injection? Show a vulnerable example and fixes.

**Answer:** When user input is concatenated into a dynamic query string, an attacker can change the query's logic.

```apex
// VULNERABLE
String q = 'SELECT Id, Name FROM Contact WHERE Name = \'' + userInput + '\'';
// userInput = "x' OR Name != '"  → returns ALL contacts
List<Contact> res = Database.query(q);
```

**Fixes (best → acceptable):**
1. **Bind variables** — values are never parsed as SOQL:
```apex
String nameParam = userInput;
List<Contact> res = Database.query('SELECT Id, Name FROM Contact WHERE Name = :nameParam');
```
2. **`Database.queryWithBinds`** (GA Spring '23) — bind map, no reliance on local variable scope, plus access level:
```apex
Map<String, Object> binds = new Map<String, Object>{ 'nm' => userInput, 'lim' => 50 };
List<Contact> res = Database.queryWithBinds(
    'SELECT Id, Name FROM Contact WHERE Name = :nm LIMIT :lim',
    binds,
    AccessLevel.USER_MODE
);
```
3. **`String.escapeSingleQuotes(input)`** — escapes `'` only; fine for string literals but **does not** protect non-quoted contexts (field names, numbers, ORDER BY).
4. **Whitelisting** for identifiers (field/object names, sort direction) which **can't** be bound.

---

### Q32. [Advanced] How do you safely build dynamic field lists or ORDER BY clauses?

**Answer:** Identifiers can't be bind variables, so validate against schema/whitelists:

```apex
public with sharing class SafeQueryBuilder {
    private static final Set<String> ALLOWED_DIRECTIONS = new Set<String>{ 'ASC', 'DESC' };

    public static List<SObject> query(String objName, List<String> fields, String sortField, String dir) {
        Schema.SObjectType sType = Schema.getGlobalDescribe().get(objName);
        if (sType == null) throw new IllegalArgumentException('Invalid object');

        Map<String, Schema.SObjectField> fieldMap = sType.getDescribe().fields.getMap();
        List<String> safeFields = new List<String>();
        for (String f : fields) {
            if (fieldMap.containsKey(f.toLowerCase())) safeFields.add(f);
        }
        if (safeFields.isEmpty()) safeFields.add('Id');
        if (!fieldMap.containsKey(sortField.toLowerCase())) sortField = 'Id';
        dir = ALLOWED_DIRECTIONS.contains(dir?.toUpperCase()) ? dir.toUpperCase() : 'ASC';

        String soql = 'SELECT ' + String.join(safeFields, ',') +
                      ' FROM ' + sType.getDescribe().getName() +
                      ' ORDER BY ' + sortField + ' ' + dir + ' LIMIT 200';
        return Database.query(soql, AccessLevel.USER_MODE);
    }
}
```

**Interview tip:** Mention `Schema.getGlobalDescribe()` is expensive — prefer `Schema.describeSObjects(new List<String>{objName})` or cache.

---

### Q33. [Intermediate] What are the scoping rules for bind variables in Database.query?

**Answer:** With `Database.query(String)`, bind variables must be **simple local variables or member variables in scope** at the point of the call — e.g. `:accIds`, `:this.limitSize` isn't valid syntax, and method calls or expressions like `:acc.Id` (field of an object) are **not** supported in dynamic SOQL (they are in static SOQL). That's why `Database.queryWithBinds` exists — it decouples bind names from local variables. Related methods: `Database.countQueryWithBinds`, `Database.getQueryLocatorWithBinds`.

---

### Q34. [Intermediate] Static vs dynamic SOQL — trade-offs?

**Answer:**
| Static | Dynamic |
|---|---|
| Compile-time validated (field/object references create dependencies; can't delete a referenced field) | Runtime-validated; typos surface as `QueryException` |
| Supports complex bind expressions | Simple binds only (or `queryWithBinds`) |
| No injection risk | Injection risk if concatenating |
| Fixed shape | Flexible: configurable fields, filters, objects (e.g. generic batch jobs) |

**Tie to your experience:** A Data Cloud multi-org sync framework driven by Custom Metadata (object + field list per mapping) needs dynamic SOQL — explain how you validated field names against describe and used `AccessLevel`.

---

## 7. SOSL

### Q35. [Beginner] When do you use SOSL instead of SOQL?

**Answer:**
| SOSL | SOQL |
|---|---|
| Text search across **multiple objects** at once | Structured query on one object (+ relationships) |
| Uses the **search index** — good for "contains"/word matching, fuzzy-ish term matching | Uses database indexes; `LIKE '%x%'` is non-selective |
| You don't know which object/field holds the data | You know the object and fields |
| Returns `List<List<SObject>>` | Returns `List<SObject>` / single sObject / Integer |
| Max **2,000** results per query; **20** SOSL queries per transaction | 100 (sync) / 200 (async) queries; 50,000 rows |

Search index updates are **asynchronous** — newly inserted records may not be searchable immediately.

---

### Q36. [Intermediate] Explain the SOSL syntax: FIND, IN, RETURNING, WHERE, LIMIT.

**Answer:**

```apex
List<List<SObject>> results = [
    FIND 'Acme*' IN NAME FIELDS
    RETURNING
        Account (Id, Name, Industry WHERE Industry = 'Education' ORDER BY Name LIMIT 10),
        Contact (Id, Name, Email),
        Lead    (Id, Name, Company)
    LIMIT 100
];
List<Account> accs = (List<Account>) results[0];
List<Contact> cons = (List<Contact>) results[1];
List<Lead>    lds  = (List<Lead>)    results[2];
```

- **Search groups:** `IN ALL FIELDS` (default), `NAME FIELDS`, `EMAIL FIELDS`, `PHONE FIELDS`, `SIDEBAR FIELDS`.
- **Wildcards:** `*` (zero or more chars), `?` (single char). Logical operators `AND`, `OR`, `AND NOT`, quoted phrases.
- In Apex static SOSL the search term is in single quotes; in the API it's in braces `FIND {Acme*}`.
- Per-object `WHERE`, `ORDER BY`, `LIMIT`, `OFFSET` are allowed inside RETURNING.
- `WITH` clauses: `WITH DIVISION`, `WITH SNIPPET`, `WITH NETWORK`, `WITH SPELL_CORRECTION`, `WITH USER_MODE`... (availability varies).

---

### Q37. [Intermediate] How do you run dynamic SOSL safely?

**Answer:** Use `Search.query(String)` (returns `List<List<SObject>>`) or `Search.find(String)` (returns `Search.SearchResults`, supports snippets). Escape user input — reserved characters in the search term (e.g. `? & | ! { } [ ] ( ) ^ ~ * : \ " ' + -`) must be escaped with backslash, and use `String.escapeSingleQuotes` for the quote.

```apex
String term = String.escapeSingleQuotes(userInput);
String sosl = 'FIND \'' + term + '*\' IN NAME FIELDS RETURNING Contact(Id, Name), Lead(Id, Name) LIMIT 50';
List<List<SObject>> res = Search.query(sosl, AccessLevel.USER_MODE);
```

(The `AccessLevel` overload of `Search.query` is available in recent API versions.)

---

### Q38. [Intermediate] Why do SOSL queries return nothing in unit tests, and how do you fix it?

**Answer:** In test context, SOSL returns **empty results** by default (the search index isn't populated for test data). Use `Test.setFixedSearchResults(List<Id>)` to define which records a subsequent SOSL query returns (still subject to the query's RETURNING filters).

```apex
@IsTest
static void searchReturnsContact() {
    Contact c = new Contact(LastName = 'Sharma', Email = 's@example.com');
    insert c;
    Test.setFixedSearchResults(new List<Id>{ c.Id });

    Test.startTest();
    List<Contact> res = ContactSearchService.search('Sharma');
    Test.stopTest();

    Assert.areEqual(1, res.size());
}
```

---

### Q39. [Advanced] What are SOSL limits and gotchas?

**Answer:**
- **2,000** total records returned per SOSL query (across all objects).
- **20** SOSL queries per transaction (sync and async).
- Search term must be at least **2 characters** (with wildcard rules).
- Search is word/token-based; long-text fields and some field types are searchable only via `ALL FIELDS`.
- Results respect **sharing** of the running class context; with `WITH USER_MODE`/`AccessLevel.USER_MODE`, also FLS/CRUD.
- Index latency: newly created/updated records may take a short while to appear.
- Not all objects are searchable (check `isSearchable()` in describe).

---

## 8. Clauses, Keywords & Limits

### Q40. [Intermediate] What are the core SOQL governor limits in Apex?

**Answer:**

| Limit | Synchronous | Asynchronous |
|---|---|---|
| SOQL queries issued | 100 | 200 |
| Total rows retrieved by SOQL | 50,000 | 50,000 |
| Rows by `Database.getQueryLocator` | 10,000 (outside Batch start) | 50,000,000 in Batch `start()` |
| SOSL queries | 20 | 20 |
| SOSL rows per query | 2,000 | 2,000 |
| Heap | 6 MB | 12 MB |
| CPU time | 10 s | 60 s |

Also: SOQL statement length defaults to a maximum of **100,000 characters**; `OFFSET` max **2,000**.

**Interview tip:** The 10,000 QueryLocator limit applies to things like `StandardSetController` in Visualforce.

---

### Q41. [Intermediate] How does FOR UPDATE work and when would you use it?

**Answer:** `FOR UPDATE` locks the returned rows for the duration of the transaction, preventing other transactions from updating them until commit. Other transactions trying to lock the same rows wait (up to roughly **10 seconds**), then fail with `UNABLE_TO_LOCK_ROW`.

```apex
// Safely increment a sequence / counter (avoid lost updates)
Counter__c ctr = [SELECT Id, Value__c FROM Counter__c WHERE Name = 'Invoice' LIMIT 1 FOR UPDATE];
ctr.Value__c += 1;
update ctr;
```

Rules: can't use `ORDER BY` with `FOR UPDATE`; can't be used in subqueries; can't combine with `ALL ROWS`. Use sparingly — it increases lock contention. Use cases: auto-numbering, inventory decrement, preventing double-processing of a queue record.

---

### Q42. [Intermediate] What does ALL ROWS do?

**Answer:** In Apex only, `ALL ROWS` returns **deleted (Recycle Bin) and archived** records as well as active ones. Combine with `IsDeleted = true` to get only deleted rows. Can't be combined with `FOR UPDATE`.

```apex
List<Account> deleted = [SELECT Id, Name FROM Account WHERE IsDeleted = true ALL ROWS];
undelete deleted;
```

In the API, the equivalent is `queryAll`. Archived Tasks/Events (older than ~365 days) also require `ALL ROWS`.

---

### Q43. [Intermediate] What date literals do you commonly use? Any time zone gotchas?

**Answer:** Common: `TODAY`, `YESTERDAY`, `TOMORROW`, `LAST_WEEK`, `THIS_WEEK`, `THIS_MONTH`, `LAST_MONTH`, `LAST_90_DAYS`, `NEXT_90_DAYS`, `THIS_QUARTER`, `THIS_YEAR`, `THIS_FISCAL_QUARTER`, `THIS_FISCAL_YEAR`, and parameterized: `LAST_N_DAYS:n`, `NEXT_N_DAYS:n`, `N_DAYS_AGO:n`, `LAST_N_MONTHS:n`, `NEXT_N_WEEKS:n`, `LAST_N_FISCAL_YEARS:n`.

```sql
SELECT Id FROM Opportunity WHERE CloseDate = NEXT_N_DAYS:30
SELECT Id FROM Case WHERE CreatedDate = LAST_N_DAYS:7 AND CreatedDate != TODAY
```

**Gotchas:**
- Date literals on **DateTime** fields are evaluated in the **running user's time zone** boundaries. Hard-coded DateTime literals in SOQL (`2026-10-01T00:00:00Z`) are UTC.
- `LAST_N_DAYS:7` includes today. `N_DAYS_AGO:7` is the single day 7 days ago.
- Fiscal literals use the org's fiscal year settings.

---

### Q44. [Beginner] How does ORDER BY handle nulls, and what are LIMIT/OFFSET rules?

**Answer:**
- Default direction is `ASC`, and by default **null values sort first** — specify explicitly when it matters: `ORDER BY Amount DESC NULLS LAST`.
- Up to 32 fields in ORDER BY; non-sortable types (long text, multi-select picklist) not allowed.
- `LIMIT n` caps rows. `OFFSET n` skips rows — **max OFFSET 2,000**; beyond that you get `NUMBER_OUTSIDE_VALID_RANGE`. OFFSET must come after LIMIT/ORDER BY and is intended for paging small result sets.

```sql
SELECT Id, Name FROM Contact ORDER BY LastName ASC NULLS LAST, Id LIMIT 50 OFFSET 100
```

---

### Q45. [Advanced] How do you paginate beyond 2,000 records without OFFSET?

**Answer:** **Keyset (cursor) pagination**: order by a unique, indexed field and filter from the last seen value.

```apex
// Page forward by Id
public static List<Contact> nextPage(Id lastId, Integer pageSize) {
    if (lastId == null) {
        return [SELECT Id, Name FROM Contact ORDER BY Id LIMIT :pageSize];
    }
    return [SELECT Id, Name FROM Contact WHERE Id > :lastId ORDER BY Id LIMIT :pageSize];
}
```

For non-unique sort fields, use a composite: `WHERE (CreatedDate > :lastDate) OR (CreatedDate = :lastDate AND Id > :lastId) ORDER BY CreatedDate, Id`. Alternatives: `StandardSetController` (up to 10,000), Batch Apex for processing, or newer **Apex Cursors** (`Database.Cursor`) where available in your org's release — check GA status for your API version.

---

### Q46. [Intermediate] What is FIELDS(ALL), FIELDS(STANDARD), FIELDS(CUSTOM)? Limits?

**Answer:** Convenience functions to select groups of fields without listing them:
- `FIELDS(STANDARD)` — all standard fields; "bounded", works without LIMIT.
- `FIELDS(CUSTOM)` and `FIELDS(ALL)` — "unbounded"; the query **must include `LIMIT` of 200 or less**. Their support in some contexts (e.g. Apex, Bulk API) is restricted — check the reference for your API version.
- Can be mixed with explicit fields: `SELECT Name, FIELDS(CUSTOM) FROM Account LIMIT 200`.

**Interview tip:** Say you'd avoid them in production Apex: they hurt performance, bloat heap, and bypass compile-time field dependencies. Fine for exploration in Workbench/Dev Console.

---

### Q47. [Intermediate] What other SOQL clauses/keywords should a 3-year dev know?

**Answer:**
- `WITH DATA CATEGORY` (Knowledge), `WITH USER_MODE`/`SYSTEM_MODE`, `WITH SECURITY_ENFORCED`
- `USING SCOPE` (`mine`, `team`, `delegated`, `everything`, …) — filter by ownership scope like list views
- `FOR VIEW`, `FOR REFERENCE` — update `LastViewedDate` / `LastReferencedDate`
- `UPDATE TRACKING`, `UPDATE VIEWSTAT` (Knowledge)
- `toLabel(Picklist__c)` — translated picklist labels; `FORMAT()` — locale formatting of numbers/dates/currency; `convertCurrency()` — multi-currency
- `INCLUDES` / `EXCLUDES` for multi-select picklists: `WHERE Interests__c INCLUDES ('AI;ML', 'Data')` (semicolon = AND within a term)
- `DISTANCE()` / `GEOLOCATION()` for location fields

```sql
SELECT Name, toLabel(Status__c), FORMAT(Amount__c) FROM Application__c USING SCOPE mine
```

---

## 9. Large Data Volumes, Heap & Query Loops

### Q48. [Intermediate] What is a SOQL for loop and why does it help with heap?

**Answer:** A SOQL for loop retrieves records in chunks via `queryMore` instead of loading the entire result into memory:

```apex
// Single-record form: one record per iteration (chunks of 200 fetched internally)
for (Contact c : [SELECT Id, Email FROM Contact WHERE AccountId IN :ids]) { }

// List form (preferred when doing DML): 200 records per iteration
for (List<Contact> chunk : [SELECT Id, Email FROM Contact WHERE AccountId IN :ids]) {
    for (Contact c : chunk) { c.Email = c.Email?.toLowerCase(); }
    update chunk; // careful: DML in loop counts toward 150 DML statements
}
```

It reduces **heap**, but **not** the 50,000 query-row limit — all rows still count.

---

### Q49. [Advanced] What strategies do you use for querying Large Data Volumes (millions of rows)?

**Answer:**
1. **Selective filters** on indexed fields (`SystemModstamp`, External IDs, lookups); narrow date windows.
2. **Batch Apex with QueryLocator** (up to 50M rows) for processing; Bulk API 2.0 for extraction/loading (PK chunking for Bulk API 1.0 extraction).
3. **Custom indexes / two-column indexes / skinny tables** via support.
4. **Avoid data skew**; archive old data (Big Objects, external storage, Data Cloud).
5. **Denormalize** frequently filtered cross-object values into indexed fields.
6. **Async SOQL** was retired — use Batch Apex / Bulk API instead (don't propose it as current).
7. Use **Query Plan** to validate; test with production-like data in Full sandbox.

**Tie to your experience:** "Our nightly Data Cloud multi-org sync processed 500K+ records: QueryLocator on `SystemModstamp > :lastRun` (indexed), sorted by parent Id to reduce locking, scope tuned to 200 because of callout payload size, and a watermark stored in Custom Metadata/Custom Setting."

---

### Q50. [Intermediate] Explain Database.QueryLocator vs a List in Batch start and outside Batch.

**Answer:**
- `Database.getQueryLocator(query)` returns a server-side cursor. In Batch `start()`, it can return up to **50 million** rows. Outside Batch (e.g. StandardSetController), it's capped at **10,000** rows.
- `Iterable<SObject>` from `start()` is still bound by the **50,000-row** SOQL limit for queries executed in `start()`.
- QueryLocator rows are fetched per batch — they don't count against heap of the start transaction.

---

### Q51. [Advanced] What causes "Apex heap size too large" in query-heavy code and how do you fix it?

**Answer:** Causes: selecting unnecessary fields (especially long text), loading entire result sets into lists, keeping large collections in static variables or `Database.Stateful` batches, building big JSON strings.
Fixes: select only needed fields; SOQL for loops; null out collections after use (`records = null;`) and `.clear()`; process in Batch; serialize streams per chunk; check `Limits.getHeapSize()` vs `Limits.getLimitHeapSize()`.

---

### Q52. [Intermediate] Why should you never put SOQL inside a loop, and how do you bulkify a typical pattern?

**Answer:** Each SOQL in a loop multiplies queries; 101 iterations → `LimitException`. Collect keys first, query once, then use a Map.

```apex
// Trigger on Contact: set Region__c from Account
Set<Id> accIds = new Set<Id>();
for (Contact c : Trigger.new) if (c.AccountId != null) accIds.add(c.AccountId);

Map<Id, Account> accMap = new Map<Id, Account>(
    [SELECT Id, Region__c FROM Account WHERE Id IN :accIds]
);
for (Contact c : Trigger.new) {
    Account a = accMap.get(c.AccountId);
    if (a != null) c.Region__c = a.Region__c;
}
```

---
## 10. Write-the-Query Exercises

> Practice format: read the requirement, write the query yourself, then compare. Interviewers often ask these live on a shared screen — narrate selectivity and limits as you write.

### Q53. [Beginner] Exercise: Get all Contacts with their Account name and Account owner's email, only for Accounts in the 'Education' industry.

```sql
SELECT Id, FirstName, LastName, Account.Name, Account.Owner.Email
FROM Contact
WHERE Account.Industry = 'Education'
```

**Note:** Child-to-parent traversal, two levels.

---

### Q54. [Beginner] Exercise: Get each Account with its open Opportunities (Name, Amount), sorted by Amount descending within each Account.

```sql
SELECT Id, Name,
       (SELECT Id, Name, Amount FROM Opportunities
        WHERE IsClosed = false
        ORDER BY Amount DESC NULLS LAST)
FROM Account
```

---

### Q55. [Beginner] Exercise: Find Accounts that have at least one Contact with no email address.

```sql
SELECT Id, Name
FROM Account
WHERE Id IN (SELECT AccountId FROM Contact WHERE Email = null)
```

---

### Q56. [Beginner] Exercise: Find Accounts that have no Contacts.

```sql
SELECT Id, Name
FROM Account
WHERE Id NOT IN (SELECT AccountId FROM Contact WHERE AccountId != null)
```

**Note:** Filtering `AccountId != null` in the anti-join subquery is a defensive habit — null values in a `NOT IN` list can produce surprising results in SQL engines; it also documents intent.

---

### Q57. [Intermediate] Exercise: Count Opportunities and total Amount per StageName for this fiscal year, only stages with total Amount over 1,000,000.

```sql
SELECT StageName, COUNT(Id) oppCount, SUM(Amount) total
FROM Opportunity
WHERE CloseDate = THIS_FISCAL_YEAR
GROUP BY StageName
HAVING SUM(Amount) > 1000000
ORDER BY SUM(Amount) DESC
```

---

### Q58. [Intermediate] Exercise: Find duplicate Contacts by Email (emails appearing more than once).

```sql
SELECT Email, COUNT(Id) dupCount
FROM Contact
WHERE Email != null
GROUP BY Email
HAVING COUNT(Id) > 1
```

**Note:** On large tables this hits the 50,000-row limit in Apex — run in Batch or a report, or narrow with `CreatedDate = LAST_N_DAYS:30`.

---

### Q59. [Intermediate] Exercise: Get the 10 most recently modified Cases owned by a Queue (not a User).

```sql
SELECT Id, CaseNumber, Subject, Owner.Name, SystemModstamp
FROM Case
WHERE Owner.Type = 'Queue'
ORDER BY SystemModstamp DESC
LIMIT 10
```

---

### Q60. [Intermediate] Exercise: Get Tasks created this week, returning Account phone if related to an Account, Opportunity amount if related to an Opportunity.

```sql
SELECT Id, Subject,
  TYPEOF What
    WHEN Account THEN Name, Phone
    WHEN Opportunity THEN Name, Amount
  END
FROM Task
WHERE CreatedDate = THIS_WEEK
  AND What.Type IN ('Account', 'Opportunity')
```

---

### Q61. [Intermediate] Exercise: Get Leads created in the last 30 days but not today, from LeadSource 'Web' or 'Referral', with nulls in Company sorted last.

```sql
SELECT Id, Name, Company, LeadSource, CreatedDate
FROM Lead
WHERE CreatedDate = LAST_N_DAYS:30
  AND CreatedDate != TODAY
  AND LeadSource IN ('Web', 'Referral')
ORDER BY Company ASC NULLS LAST
```

---

### Q62. [Intermediate] Exercise: Count Cases per month for the last 12 months.

```sql
SELECT CALENDAR_YEAR(CreatedDate) yr, CALENDAR_MONTH(CreatedDate) mon, COUNT(Id) cnt
FROM Case
WHERE CreatedDate = LAST_N_MONTHS:12
GROUP BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
ORDER BY CALENDAR_YEAR(CreatedDate), CALENDAR_MONTH(CreatedDate)
```

---

### Q63. [Intermediate] Exercise: Get Opportunities whose Account has at least one open high-priority Case.

```sql
SELECT Id, Name, AccountId
FROM Opportunity
WHERE AccountId IN (
    SELECT AccountId FROM Case WHERE IsClosed = false AND Priority = 'High'
)
```

**Note:** Semi-join on a reference field (`AccountId`) — the subquery selects a reference to the same type.

---

### Q64. [Intermediate] Exercise: Get the Account with the highest AnnualRevenue in each Industry. (Trick: can SOQL do "top 1 per group"?)

**Answer:** SOQL has no window functions. Two-step approach:

```apex
Map<String, Decimal> maxByIndustry = new Map<String, Decimal>();
for (AggregateResult ar : [SELECT Industry, MAX(AnnualRevenue) mx
                           FROM Account WHERE Industry != null
                           GROUP BY Industry]) {
    maxByIndustry.put((String) ar.get('Industry'), (Decimal) ar.get('mx'));
}
List<Account> tops = new List<Account>();
for (Account a : [SELECT Id, Name, Industry, AnnualRevenue FROM Account
                  WHERE Industry IN :maxByIndustry.keySet()
                  AND AnnualRevenue IN :maxByIndustry.values()]) {
    if (a.AnnualRevenue == maxByIndustry.get(a.Industry)) tops.add(a);
}
```

**Interview tip:** Saying "SOQL has no window functions, here's the two-query pattern" is the expected answer.

---

### Q65. [Intermediate] Exercise: Write a bulk-safe Apex snippet that fetches Contacts for a set of Account Ids using a bind variable and enforces user permissions.

```apex
Set<Id> accIds = new Map<Id, Account>(accounts).keySet();
List<Contact> cons = [
    SELECT Id, Name, Email, AccountId
    FROM Contact
    WHERE AccountId IN :accIds
    WITH USER_MODE
];
```

---

### Q66. [Intermediate] Exercise: Get all deleted Contacts from the Recycle Bin deleted in the last 7 days.

```apex
List<Contact> recentlyDeleted = [
    SELECT Id, Name, LastModifiedDate
    FROM Contact
    WHERE IsDeleted = true AND LastModifiedDate = LAST_N_DAYS:7
    ALL ROWS
];
```

**Note:** `ALL ROWS` is Apex-only (API uses `queryAll`). Deletion sets `LastModifiedDate`/`SystemModstamp`.

---

### Q67. [Intermediate] Exercise: Return Accounts whose name contains 'tech' (case-insensitive), first 50 alphabetically. What's the performance concern?

```sql
SELECT Id, Name FROM Account WHERE Name LIKE '%tech%' ORDER BY Name LIMIT 50
```

**Note:** SOQL `LIKE` is case-insensitive. The leading `%` makes it non-selective — on LDV use SOSL: `FIND 'tech*' IN NAME FIELDS RETURNING Account(Id, Name ORDER BY Name LIMIT 50)` (SOSL matches word prefixes, so semantics differ slightly).

---

### Q68. [Intermediate] Exercise: Get Contacts with interests including 'Data Science' or both 'AI' and 'ML' (multi-select picklist Interests__c).

```sql
SELECT Id, Name, Interests__c
FROM Contact
WHERE Interests__c INCLUDES ('Data Science', 'AI;ML')
```

**Note:** Comma = OR between terms; semicolon within a term = AND.

---

### Q69. [Advanced] Exercise: Write a delta query for a nightly sync that picks up records changed since the last successful run, in a way that is selective and idempotent.

```apex
Datetime watermark = SyncSettings__c.getOrgDefaults().Last_Success__c; // stored after success
Datetime runStart  = Datetime.now();
String q = 'SELECT Id, External_Key__c, Name, SystemModstamp FROM Account ' +
           'WHERE SystemModstamp > :watermark AND SystemModstamp <= :runStart ' +
           'ORDER BY SystemModstamp, Id';
Database.QueryLocator ql = Database.getQueryLocatorWithBinds(
    q,
    new Map<String, Object>{ 'watermark' => watermark, 'runStart' => runStart },
    AccessLevel.SYSTEM_MODE
);
```

**Why:** `SystemModstamp` is indexed; an upper bound (`runStart`) prevents missing/duplicating records edited during the run; the watermark is advanced to `runStart` only in `finish()` when the job succeeded; downstream upsert by External ID makes reprocessing idempotent.

**Tie to your experience:** This is exactly the Data Cloud multi-org sync pattern — describe your watermark storage and how failed runs were re-run safely.

---

### Q70. [Intermediate] Exercise: Get each Account with its count of Contacts, only Accounts with more than 50 Contacts.

```sql
SELECT AccountId, COUNT(Id) contactCount
FROM Contact
WHERE AccountId != null
GROUP BY AccountId
HAVING COUNT(Id) > 50
```

**Note:** Aggregate on the child, not a subquery on the parent (aggregates aren't allowed in subqueries).

---

### Q71. [Intermediate] Exercise: Write a SOSL query to search for 'Sharma' across Contacts (name, email) and Leads (name, company), limited to 20 each.

```apex
List<List<SObject>> res = [
    FIND 'Sharma' IN ALL FIELDS
    RETURNING Contact(Id, Name, Email LIMIT 20), Lead(Id, Name, Company LIMIT 20)
];
```

---

### Q72. [Intermediate] Exercise: Get Users who are active and whose manager is in the 'Sales' department, including manager's name.

```sql
SELECT Id, Name, Manager.Name, Manager.Department
FROM User
WHERE IsActive = true AND Manager.Department = 'Sales'
```

---

### Q73. [Advanced] Exercise: Opportunity subtotals by Account Industry and Type with grand total; distinguish subtotal rows.

```sql
SELECT Account.Industry ind, Type,
       GROUPING(Account.Industry) gInd, GROUPING(Type) gType,
       SUM(Amount) total
FROM Opportunity
WHERE IsWon = true
GROUP BY ROLLUP(Account.Industry, Type)
```

---

### Q74. [Intermediate] Exercise: Education Cloud — find Contacts (learners) with an active Program Enrollment but no Course Offering Participant record. Assume standard Education Cloud objects `ProgramEnrollment` (with `LearnerContactId`, `Status`) and `CourseOfferingParticipant` (with `ParticipantContactId`).

```sql
SELECT Id, Name
FROM Contact
WHERE Id IN (SELECT LearnerContactId FROM ProgramEnrollment WHERE Status = 'Active')
  AND Id NOT IN (SELECT ParticipantContactId FROM CourseOfferingParticipant)
```

**Note:** Uses both allowed semi-join slots (max two). Verify field API names in your org's Education Cloud version (describe the object first) — field names and status values vary by data model/version.

**Tie to your experience:** A good opener to talk about the Education Cloud data model you worked with.

---

### Q75. [Advanced] Exercise: Lock and process the next 50 'Pending' queue records so two concurrent jobs don't pick the same records.

```apex
List<Work_Item__c> items = [
    SELECT Id, Status__c, Payload__c
    FROM Work_Item__c
    WHERE Status__c = 'Pending'
    LIMIT 50
    FOR UPDATE
];
for (Work_Item__c w : items) w.Status__c = 'Processing';
update items; // commit marks them claimed; the other job waits on the lock, then re-reads
```

**Note:** No `ORDER BY` allowed with `FOR UPDATE`. Ensure `Status__c` is indexed (or use a selective filter) if the table is large.

---

## Quick Revision Cheat Sheet

| Topic | Number to remember |
|---|---|
| Child-to-parent depth | 5 levels |
| Relationships per query | 55 child-to-parent, 20 parent-to-child |
| SOQL queries | 100 sync / 200 async |
| Query rows | 50,000 (aggregated rows count too) |
| QueryLocator | 10,000 outside batch, 50M in batch start |
| OFFSET | max 2,000 |
| SOSL | 20 per txn, 2,000 rows per query |
| Semi/anti-joins | max 2 per query, no nesting |
| ROLLUP/CUBE | max 3 fields |
| FIELDS(ALL/CUSTOM) | LIMIT ≤ 200 |
| Standard index threshold | 30% first 1M + 15% beyond, cap 1M |
| Custom index threshold | 10% first 1M + 5% beyond, cap 333,333 |
| Trigger non-selective error | objects > 200,000 rows |
| Data skew | > ~10,000 children / records per owner |
