# 04 — Data Transforms, Insights, Segments, Query, Data Graphs and Vector Search

> **Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced
> **Accuracy note:** SQL dialect rules, schedules, limits and API paths in this area change frequently. Example SQL is illustrative: the patterns are correct, but **field API names vary by org**. Anything marked **(verify in current docs)** should be checked before you quote it as fact.

---

## Table of Contents

- [Section A — Data Transforms (batch vs streaming)](#section-a--data-transforms) (Q1–Q14)
- [Section B — Calculated Insights](#section-b--calculated-insights) (Q15–Q28)
- [Section C — Streaming Insights](#section-c--streaming-insights) (Q29–Q33)
- [Section D — Segmentation](#section-d--segmentation) (Q34–Q44)
- [Section E — Activation and activation targets](#section-e--activation-and-activation-targets) (Q45–Q51)
- [Section F — Query API and SQL access](#section-f--query-api-and-sql) (Q52–Q58)
- [Section G — Data Graphs](#section-g--data-graphs) (Q59–Q63)
- [Section H — Unstructured data, vector search and RAG with Agentforce](#section-h--unstructured-data-vector-search-and-rag) (Q64–Q70)

---

## Section A — Data Transforms

### Q1. What are Data Transforms? 🟢

**Answer:**
Data Transforms process data **from DLOs into new or existing target DLOs**. They clean, join, aggregate, reshape and enrich data before it is mapped to DMOs. There are two types:

| | **Batch Data Transform** | **Streaming Data Transform** |
|---|---|---|
| Authoring | Visual drag-and-drop canvas (nodes) | SQL statement |
| Inputs | Multiple DLOs (and DMOs in some cases **(verify)**) | Typically a single source DLO **(verify current join support)** |
| Operations | Join, filter, aggregate, append (union), formula/transform, unpivot-style patterns, multiple outputs | Row-level select, filter, expressions, simple transformations |
| Execution | Scheduled or manual runs; processes the full or incremental dataset | Continuous, near-real-time as new rows arrive |
| Output | One or more target DLOs | A target DLO |
| Use case | Denormalization, aggregation, complex reshaping, historical backfill | Low-latency cleanup/routing of incoming records |

```
 DLO A ─┐
        ├─► [Batch Transform: join + filter + formula] ─► Target DLO ─map─► DMO
 DLO B ─┘

 DLO C ─► [Streaming Transform: SELECT ... WHERE ...] ─► Target DLO ─map─► DMO
```

---

### Q2. When would you use a batch transform vs a streaming transform? 🟡

**Answer:**
- **Batch:** you need **joins across objects** (e.g., attach parent course/term info to enrollments), **aggregations**, **unions**, or complex logic, and minutes-to-hours latency is fine.
- **Streaming:** you need data **quickly** (e.g., to trigger a Data Action or a Flow soon after the source change) and the logic is **row-level** (filter, normalize, rename, derive).
- **Neither:** for simple single-row derivations, use **data stream formula fields**. They're cheaper and simpler.

---

### Q3. What nodes are available in the batch transform builder? 🟡

**Answer (typical; verify current node list):**
- **Input:** source DLO/DMO
- **Filter:** row filters
- **Join:** inner, left, right, full outer **(verify)**, on one or more keys
- **Aggregate:** group by, with SUM/COUNT/AVG/MIN/MAX
- **Append:** union rows from multiple inputs
- **Transform:** formula-based field derivations (string, date, numeric and conditional functions), drop/rename columns
- **Output:** write to a target DLO (new or existing), with field mapping

Batch transforms are stored as a JSON definition behind the scenes, which matters for deployment and data kits.

---

### Q4. Write a streaming transform that normalizes emails and filters test records. 🟡

**Answer (illustrative SQL):**
```sql
SELECT
    src.Id__c                           AS Id__c,
    LOWER(TRIM(src.Email__c))           AS Email__c,
    src.FirstName__c                    AS FirstName__c,
    src.LastName__c                     AS LastName__c,
    'ORG_A'                             AS SourceOrg__c,
    src.LastModifiedDate__c             AS LastModifiedDate__c
FROM Contact_OrgA__dll src
WHERE src.Email__c IS NOT NULL
  AND LOWER(src.Email__c) NOT LIKE '%@example.com'
  AND LOWER(src.Email__c) NOT IN ('test@test.com', 'noemail@noemail.com')
```
- The target DLO must exist with matching field names and types **(the target is selected in the setup UI; verify how output field mapping is done)**.
- Supported functions are a subset of ANSI SQL **(verify the function list)**.

---

### Q5. Describe a batch transform that denormalizes parent data onto children (your project pattern). 🔴

**Answer:**
Goal: each enrollment row should carry everything the write-back flow needs: the child's source ID, the parent student's source ID **and natural key**, the course offering's source ID, and the term code.

```
Input: Course_Enrollment_OrgA__dll (e)
Input: Contact_OrgA__dll (c)
Input: Course_Offering_OrgA__dll (o)
Input: Term_OrgA__dll (t)

Join e LEFT JOIN c ON e.Contact_Id__c = c.Id__c
Join   LEFT JOIN o ON e.Course_Offering_Id__c = o.Id__c
Join   LEFT JOIN t ON o.Term_Id__c = t.Id__c

Transform:
  Enrollment_Key__c     = CONCAT('ORG_A|', e.Id__c)
  Student_Source_Id__c  = e.Contact_Id__c
  Student_Number__c     = c.Student_Id__c
  Offering_Source_Id__c = e.Course_Offering_Id__c
  Offering_Code__c      = o.Section_Code__c
  Term_Code__c          = t.Term_Code__c
  Parent_Present__c     = CASE WHEN c.Id__c IS NULL THEN false ELSE true END

Output: Enrollment_Flat__dll  → map to Enrollment_Sync__dlm
```

**Why LEFT JOIN?** An inner join would silently **drop** enrollments whose parent hasn't arrived yet. With a left join, the row is kept and **flagged** (`Parent_Present__c = false`), so the write-back logic can defer it instead of losing it.

---

### Q6. What are common pitfalls with batch transforms? 🔴

**Answer:**
1. **Inner joins dropping rows** when a parent is missing (see above)
2. **Fan-out duplicates:** joining to a non-unique key multiplies rows and breaks the target PK
3. **Primary key collisions** in the target DLO
4. **Schedule dependencies:** the transform runs before the source stream refreshes and uses stale data
5. **Type mismatches** between transform output and target DLO fields
6. **Cost:** a full reprocess of large inputs on a frequent schedule
7. **Deletes:** if a source row is deleted, does the target row disappear? It depends on whether the transform fully rewrites the target or upserts **(verify the transform's write semantics, full replace vs incremental)**

---

### Q7. How are transforms scheduled? 🟡

**Answer:**
Batch transforms can be **run manually** or on a **schedule** (e.g., hourly/daily options). Some can be triggered after upstream data refreshes **(verify current scheduling options)**. Streaming transforms run **continuously** once activated.

---

### Q8. Can a transform write to the same DLO it reads from? 🔴

**Answer:**
No. Avoid that design. It creates circular dependencies. Use a separate target DLO.

---

### Q9. Do transforms run before or after mapping? 🟡

**Answer:**
Transforms read **DLOs** (sources) and write **DLOs** (targets). The target DLO is then **mapped to DMOs**. Some batch transforms can read **DMOs** as input, e.g. to use unified data **(verify)**. Typical flow: `Source DLO → Transform → Target DLO → Mapping → DMO`.

---

### Q10. How do you debug a batch transform that produces fewer rows than expected? 🟡

**Answer:**
1. Check run history and errors.
2. Preview each node, if the builder supports it, or reproduce the logic in Query Editor step by step.
3. Look for inner joins and restrictive filters (null handling: `field != 'X'` excludes nulls in SQL semantics).
4. Check the input DLO row counts at run time.
5. Check target PK collisions: rows overwriting each other.

---

### Q11. How do you handle slowly changing data (history) in Data Cloud? 🔴

**Answer:**
DLOs keep the **current** version per primary key (upsert semantics). To keep **history**:
- Ingest change history as **Engagement** data with a unique key per change (e.g., Id + LastModifiedDate) and an event time
- Use the CRM's **Field History** objects, if needed, as separate streams
- Batch transform snapshots: append a dated snapshot into a history DLO with a composite key `Id|SnapshotDate`

---

### Q12. Can transforms call external services? 🟢

**Answer:**
No. Transforms are data-processing jobs inside Data Cloud. For external enrichment, use MuleSoft/the Ingestion API to bring the data in, or act on the data afterwards with Data Actions/Flows.

---

### Q13. Transform vs Calculated Insight: when to use which? 🟡

**Answer:**

| | Data Transform | Calculated Insight |
|---|---|---|
| Output | DLO (then mapped to DMO), row-level data | `__cio` insight object with measures and dimensions |
| Purpose | Shape and prepare data | Compute **metrics/KPIs** for segmentation, activation, CRM enrichment |
| Granularity | Any | Aggregated by dimensions |
| Consumers | Mapping → everything | Segments, activations, Copy Fields, Flows, Apex, Agentforce |

Rule of thumb: **transform to prepare, insight to measure**.

---

### Q14. How many transforms did you build in your project, and why so many? 🟡

**Model answer (adapt):**
"About ten. Roughly: one per major parent-child chain to **denormalize parent keys** onto child rows, a few to **normalize picklists** and record types into canonical values across the two orgs, one to **unpivot** multiple email fields into contact points, and a couple to build **sync-ready DLOs** that combine change-detection fields, so the Data Action/Flow only fires on meaningful changes. Each one was small and single-purpose, which made testing and debugging much easier than one giant transform."

---

## Section B — Calculated Insights

### Q15. What is a Calculated Insight (CI)? 🟢

**Answer:**
A **Calculated Insight** is a **SQL-defined, batch-computed** set of **measures** (aggregations) grouped by **dimensions**, built on DMOs (and other CIs). Results are stored in a `__cio` object. Used for:
- Segmentation filters (e.g., "Engagement Score > 50")
- Activation attributes
- Copy Fields to CRM
- Data Cloud-triggered Flows and Data Actions (on CI changes)
- Agentforce/Prompt grounding
- Lifetime value, recency/frequency, counts, sums, scores

They can be created with the **SQL editor** or a **visual builder** **(verify current builder availability)**.

---

### Q16. What are measures and dimensions? 🟢

**Answer:**
- **Measure:** a numeric **aggregate**: `SUM`, `COUNT`, `AVG`, `MIN`, `MAX`. Example: total credits enrolled.
- **Dimension:** a **group-by** attribute. Example: Individual Id, Term Code, Program.
To be usable for profile-level segmentation, the insight typically needs a dimension that is the **primary key of the segment's target entity** (e.g., Unified Individual Id or Individual Id).

---

### Q17. Write a Calculated Insight: total active credits per student per term. 🟡

**Answer:**
```sql
SELECT
    i.ssot__Id__c                        AS student_id__c,
    e.Term_Code__c                       AS term_code__c,
    SUM(e.Credits__c)                    AS total_credits__c,
    COUNT(e.Id__c)                       AS enrollment_count__c
FROM Course_Enrollment__dlm e
JOIN ssot__Individual__dlm i
    ON e.Student_Id__c = i.ssot__Id__c
WHERE e.Status__c = 'ACTIVE'
GROUP BY
    i.ssot__Id__c,
    e.Term_Code__c
```
**Rules to remember:**
- Aliases for measures and dimensions end in **`__c`**.
- Every non-aggregated selected field must be in `GROUP BY` (dimensions).
- At least one measure is required.
- After creation, you can generally **add** measures and dimensions but not remove or change existing ones **(verify)**.

---

### Q18. Write a CI at the Unified Individual level (cross-org view). 🔴

**Answer:**
```sql
SELECT
    ui.ssot__Id__c                              AS unified_individual_id__c,
    COUNT(DISTINCT e.Id__c)                     AS total_enrollments__c,
    SUM(CASE WHEN e.Status__c = 'ACTIVE' THEN 1 ELSE 0 END) AS active_enrollments__c,
    MAX(e.Enrollment_Date__c)                   AS last_enrollment_date__c
FROM Course_Enrollment__dlm e
JOIN ssot__Individual__dlm i
    ON e.Student_Id__c = i.ssot__Id__c
JOIN UnifiedLinkssotIndividualXXXX__dlm l
    ON i.ssot__Id__c = l.SourceRecordId__c
JOIN UnifiedssotIndividualXXXX__dlm ui
    ON l.UnifiedRecordId__c = ui.ssot__Id__c
GROUP BY ui.ssot__Id__c
```
**(Unified/link object API names and field names depend on your ruleset. Look them up in Data Explorer. `MAX` on a date as a "measure" may need to be treated as a dimension or is subject to type rules. Verify measure data type support.)**

This counts a student's enrollments **across both orgs** because the link object maps both orgs' Individuals to one unified ID.

---

### Q19. Write an engagement-based CI: emails opened in the last 30 days. 🟡

**Answer:**
```sql
SELECT
    ee.ssot__IndividualId__c                    AS individual_id__c,
    COUNT(ee.ssot__Id__c)                       AS opens_30d__c
FROM ssot__EmailEngagement__dlm ee
WHERE ee.ssot__EngagementChannelActionId__c = 'Open'
  AND ee.ssot__EngagementDateTm__c >= CURRENT_DATE - INTERVAL '30' DAY
GROUP BY ee.ssot__IndividualId__c
```
**(Field names on Email Engagement and the date-arithmetic syntax vary. Verify both. The pattern, filtering engagement by time and grouping by person, is the important part.)**

---

### Q20. Can a Calculated Insight reference another Calculated Insight? 🟡

**Answer:**
Yes. CIs can be built on other CIs (nested insights), within limits **(verify depth limits)**. Example: CI #1 computes per-term credits, CI #2 computes the average credits per student across terms from CI #1.

---

### Q21. How often do Calculated Insights refresh? 🟡

**Answer:**
On a **schedule** (e.g., every 1, 6, 12 or 24 hours, or system-defined) **(verify current options)**. They're **batch**, so they're not suitable for "react within seconds". For near-real-time aggregates, use **Streaming Insights**.

---

### Q22. What SQL restrictions apply to Calculated Insights? 🔴

**Answer (commonly cited; verify current list):**
- Must aggregate: at least one measure using an aggregate function
- Aliases need `__c`
- Limited support for some constructs: certain window functions, subqueries or functions may be unsupported or restricted
- Joins should follow keys. Fan-out joins inflate measures (use `COUNT(DISTINCT ...)`).
- Data types: measures numeric; dimensions text/date/number **(verify)**
- Limits on the number of measures, dimensions and total insights per org

---

### Q23. How do you use a CI in a segment? 🟢

**Answer:**
In the segment canvas, CI measures appear as **attributes** (under Calculated Insights) when the CI's dimension aligns with the segment's target entity (e.g., Unified Individual Id). Example: "Unified Individual where `active_enrollments__c` ≥ 3".

---

### Q24. How do you use a CI in CRM? 🟡

**Answer:**
- **Copy Fields:** map CI measures to fields on Contact/Account/Lead, so values appear on records and in reports
- **Data Cloud-triggered Flow** on the CI object, when values change **(verify that CI objects are supported as flow triggers in your release)**
- **Apex:** query the `__cio` via `ConnectApi.CdpQuery`
- **Agentforce:** grounding

---

### Q25. A CI shows double the expected values. Why? 🟡

**Answer:**
**Join fan-out.** For example, joining Enrollments to Individuals through a link object where an Individual links to several rows, or joining to a non-unique contact point table. Fix it with `COUNT(DISTINCT ...)`, by pre-aggregating in a sub-step/CI, or by correcting the join key.

---

### Q26. Can you write a CI that finds orphan children for data quality? 🔴

**Answer:**
A CI must aggregate with dimensions, so you can build a **per-object orphan count** with a constant dimension:
```sql
SELECT
    'COURSE_ENROLLMENT'        AS object_name__c,
    COUNT(e.Id__c)             AS orphan_count__c
FROM Course_Enrollment__dlm e
LEFT JOIN ssot__Individual__dlm i
    ON e.Student_Id__c = i.ssot__Id__c
WHERE i.ssot__Id__c IS NULL
GROUP BY 'COURSE_ENROLLMENT'
```
**(Grouping by a literal may not be supported. An alternative is to group by `e.SourceOrg__c`, which is more useful anyway: orphan counts per org. Verify the syntax.)** This is easier as an ad-hoc **Query Editor** query or a scheduled Query API job.

---

### Q27. How do Calculated Insights consume credits? 🟢

**Answer:**
Under a **batch calculated insights** usage type, based on rows processed per run. Frequent schedules over large engagement tables are expensive. Tune the schedules and filters.

---

### Q28. Calculated Insight vs Report/Dashboard in CRM? 🟡

**Answer:**
CRM reports run on CRM data and are limited by row counts and the CRM schema. CIs run on **harmonized, cross-source, high-volume** Data Cloud data, and their results are **reusable in automation, segmentation and activation**. For BI visualization of Data Cloud data, use CRM Analytics/Tableau or Data Cloud reports **(verify the availability of Data Cloud reports/dashboards)**.

---

## Section C — Streaming Insights

### Q29. What is a Streaming Insight? 🟡

**Answer:**
A **near-real-time** aggregation over **streaming engagement data** using **time windows** (e.g., 5 minutes, 1 hour). The typical purpose is to **trigger Data Actions** when a condition is met in a window, e.g. "a student visited the financial aid page 3+ times in 10 minutes".

---

### Q30. Show an example Streaming Insight. 🔴

**Answer (pattern; verify exact syntax):**
```sql
SELECT
    COUNT(ev.Id__c)                  AS page_views__c,
    ev.Individual_Id__c              AS individual_id__c,
    WINDOW.START                     AS window_start__c,
    WINDOW.END                       AS window_end__c
FROM Web_Event__dlm ev
WHERE ev.Page_Category__c = 'FINANCIAL_AID'
GROUP BY
    WINDOW(ev.Event_Time__c, '10 MINUTE'),
    ev.Individual_Id__c
```
Then a **Data Action** on this streaming insight with the condition `page_views__c >= 3` sends a Platform Event that creates a task for an advisor, or calls a webhook.

---

### Q31. What sources can Streaming Insights use? 🟡

**Answer:**
Streaming-capable **engagement** data, e.g. from the Web/Mobile SDK, the Streaming Ingestion API, and some streaming connectors **(verify the supported source list)**. Not batch-ingested data.

---

### Q32. Streaming Insight vs Calculated Insight? 🟢

**Answer:**

| | Calculated Insight | Streaming Insight |
|---|---|---|
| Processing | Batch, scheduled | Continuous, windowed |
| Data | Any DMOs | Streaming engagement DMOs |
| Typical consumer | Segments, Copy Fields, analytics | Data Actions, real-time reactions |
| History | Full historical | Recent windows |

---

### Q33. Can Data Cloud-triggered Flows react to Streaming Insights? 🔴

**Answer:**
The documented primary consumer of streaming insights is **Data Actions**. Whether flows can trigger directly on streaming insight objects depends on the release **(verify)**. The common pattern is **Streaming Insight → Data Action (Platform Event) → Platform Event-triggered Flow or Apex trigger**.

---

## Section D — Segmentation

### Q34. What is a segment in Data Cloud? 🟢

**Answer:**
A **segment** is a filtered audience built on a **target entity** ("Segment On"), most often **Unified Individual**, but it can be Individual, Account, Unified Account, or another profile-category DMO. You build it with **attribute filters** (direct attributes, related attributes via relationships, calculated insights), optionally **nested segments** and **exclusions**, and then **publish** it to activation targets.

---

### Q35. What's the difference between direct and related attributes? 🟡

**Answer:**
- **Direct attributes:** fields on the target entity itself or on objects with a **1:1** relationship to it (e.g., Unified Individual first name)
- **Related attributes:** fields on objects with a **1:N** relationship (e.g., enrollments, email engagements). Filters on these use **containers** with aggregations like "has at least one enrollment where Term = 'FA26'" or "count of opens > 5"

---

### Q36. What is a container in segmentation? 🟡

**Answer:**
A **container** groups conditions on the **same related object row**. "Enrollment where Term = FA26 AND Status = ACTIVE" in **one container** means the same enrollment must satisfy both. In **two separate containers**, it means *any* enrollment with FA26 and *any* (possibly different) enrollment that is ACTIVE. That's a classic interview trap.

---

### Q37. What segment types exist? 🟡

**Answer (verify current names):**
- **Standard segments:** batch publish on a schedule
- **Rapid publish / real-time segments:** more frequent or real-time membership evaluation for a subset of data and filter types
- **Waterfall segments:** prioritized sub-segments where each person lands in only the first matching tier
- **Nested segments:** a segment used as a filter in another
- **Einstein / AI-assisted segment creation** from natural language
- **Lookalike segments** **(verify availability)**

---

### Q38. How often do segments publish? 🟡

**Answer:**
Standard publish runs on schedules such as every **12 or 24 hours**. **Rapid publish** offers shorter intervals (e.g., **1 or 4 hours**) for qualifying segments **(verify current intervals and restrictions, e.g. a lookback limit on engagement data for rapid publish)**. Real-time segments evaluate faster but have feature constraints.

---

### Q39. How do you exclude people who opted out? 🟡

**Answer:**
- Use **consent** data (Contact Point Consent / Data Use Purpose) in segment exclusion criteria or in activation consent settings
- Use an **exclusion** segment (e.g., "Do Not Contact")
- Activation targets can honor consent automatically for some channels **(verify)**

---

### Q40. Segment counts differ from what marketing expected. How do you investigate? 🟡

**Answer:**
1. **Target entity:** Unified Individual (deduplicated) vs Individual (source records)?
2. **Container logic:** same-row vs any-row conditions
3. **Data freshness:** CI/IR schedules
4. **Data space:** filters may exclude data
5. **Nulls:** "not equal" filters exclude null values
6. Recompute in **Query Editor** with SQL to compare

---

### Q41. Can a segment drive CRM automation? 🔴

**Answer:**
Indirectly:
- Activate to a target and have the destination act
- **Data Cloud-triggered Flow** on segment membership changes **(verify whether segment membership objects are supported triggers)**
- **Copy Fields** of segment-related insights to CRM, then a CRM record-triggered flow
- Query segment membership DMOs from Apex **(verify membership object names, e.g. `..._SegmentMembership__dlm`)**

---

### Q42. What are segment membership objects? 🔴

**Answer:**
When a segment publishes, Data Cloud records membership in **segment membership DMOs** (latest membership and membership history) per target entity **(verify current naming)**. They can be queried for analytics, used in nested logic, or used to drive downstream automation.

---

### Q43. How would you segment "students enrolled in Org A this term but not yet in Org B"? 🔴

**Answer:**
Target: **Unified Individual**.
- Container 1: Enrollment where `SourceOrg = 'ORG_A'` AND `Term = 'FA26'` AND `Status = ACTIVE` (count ≥ 1)
- **Exclude** container 2: Enrollment where `SourceOrg = 'ORG_B'` AND `Term = 'FA26'` (count ≥ 1)
This only works because identity resolution links the student's Org A and Org B records under one unified profile, and every enrollment carries its source org.

---

### Q44. What's Einstein segment creation? 🟢

**Answer:**
Generative AI that builds a segment definition from a **natural-language description** ("students who attended an open day in the last 60 days but haven't applied"), which you then review and adjust **(verify the current naming and availability)**.

---

## Section E — Activation and activation targets

### Q45. What is activation? 🟢

**Answer:**
**Activation** publishes a segment's members, with selected **contact points** and **attributes**, to an **activation target** on a schedule. Setup: create an **activation target** (connection to the destination), then an **activation** (segment + target + contact points + attributes + schedule).

---

### Q46. Name common activation targets. 🟢

**Answer (verify current list):**
- **Marketing Cloud Engagement:** creates/updates shared data extensions for journeys
- **Marketing Cloud Personalization**
- **Cloud file storage:** Amazon S3, Google Cloud Storage, Azure Blob (CSV/JSON exports)
- **Advertising platforms:** Meta, Google Ads, Amazon Ads, LinkedIn, etc. (with consent and hashing)
- **B2C Commerce**, Loyalty, and **Data Cloud** itself (activation to Data Cloud for use in other features) **(verify)**
- **External activation platforms** through partner integrations

---

### Q47. What are "activation attributes"? 🟡

**Answer:**
Fields sent along with members, either **direct attributes** (e.g., first name) or **related attributes** (e.g., the list of courses enrolled). Related attributes are sent as nested data, which Marketing Cloud handles in specific ways **(verify current support and limits)**.

---

### Q48. How is the contact point chosen for activation? 🟡

**Answer:**
You pick the contact point type (e.g., Email). If a unified profile has several emails, **source priority** or other selection rules decide which one is used **(verify configuration options)**. Consent is evaluated per contact point.

---

### Q49. Is activation the right tool for org-to-org data sync? 🔴

**Answer:**
Generally **no**. Activation is designed for **audiences** (marketing/advertising destinations), not for transactional record replication with relationships. For your use case (moving related records into a CRM org), **Data Actions + Platform Events/Flows** or **Data Cloud-triggered Flows** are the right tools. That's a great point to make in an interview.

---

### Q50. What's the difference between activation and Data Actions? 🟡

**Answer:**

| | Activation | Data Action |
|---|---|---|
| Unit | Segment (audience), batch | Single record change / insight condition, event-driven |
| Timing | Scheduled publish | Near real time |
| Targets | Marketing/ad/storage platforms | Platform Event, Webhook, Marketing Cloud |
| Use | Campaigns | Operational triggers, integration |

---

### Q51. How would you troubleshoot an activation that sent fewer records than the segment count? 🟡

**Answer:**
- Members without the required **contact point** (no email) are dropped
- **Consent** filtering
- Destination-side rules (e.g., ad platforms' match rates, MC data extension constraints)
- Check activation run history and the error details

---

## Section F — Query API and SQL

### Q52. How can you query Data Cloud programmatically? 🟡

**Answer:**
1. **Query API** on the Data Cloud tenant endpoint (Data Cloud token): ANSI SQL over DLOs, DMOs and CIs. Versions have evolved (e.g., `/api/v2/query` with batching/pagination) **(verify the current recommended version)**.
2. **Connect REST API** on the core org (normal OAuth token), e.g. `POST /services/data/vXX.X/ssot/query-sql`, including asynchronous/paginated query support in newer releases **(verify the endpoint and version)**.
3. **Apex:** `ConnectApi.CdpQuery.queryAnsiSqlV2(...)`, plus **SOQL on DMOs** with restrictions.
4. **Profile API / Calculated Insights API / Data Graph API** for specific lookups **(verify)**.
5. **JDBC/Python connector** for data science and BI **(verify)**.

---

### Q53. Show a Query API call. 🟡

**Answer (Connect API style; verify the path and API version):**
```http
POST /services/data/v64.0/ssot/query-sql HTTP/1.1
Host: yourdomain.my.salesforce.com
Authorization: Bearer <org_access_token>
Content-Type: application/json

{
  "sql": "SELECT ssot__Id__c, ssot__FirstName__c, ssot__LastName__c FROM ssot__Individual__dlm WHERE ssot__LastName__c = 'Doe' LIMIT 50"
}
```
Response (shape illustrative): metadata (column names/types), rows (arrays), and a status/next-page indicator for large results.

**Tenant Query API style (legacy/V2, verify):**
```http
POST https://<tenant>.c360a.salesforce.com/api/v2/query
Authorization: Bearer <data_cloud_token>
Content-Type: application/json

{ "sql": "SELECT COUNT(*) FROM ssot__Individual__dlm" }
```

---

### Q54. What SQL dialect does Data Cloud use? 🟡

**Answer:**
**ANSI SQL**-based (historically built on a Presto/Trino-style engine for the query service; Salesforce documents supported functions) **(verify; don't over-claim the engine)**. Supports `SELECT`, `JOIN`s, `GROUP BY`, `WHERE`, `ORDER BY`, `LIMIT`, aggregates, many string/date functions, and `CASE`. **Read-only:** no `INSERT`/`UPDATE`/`DELETE`.

---

### Q55. What should you watch out for when querying Data Cloud from integrations? 🔴

**Answer:**
- **Latency:** analytical queries take longer than SOQL lookups. Don't put them in synchronous UI paths that need <100 ms.
- **Pagination** for large results
- **Credits:** queries consume credits
- **Freshness:** results reflect the pipeline's state
- **Rate limits** on API calls **(verify)**
- For per-profile low-latency lookups, prefer **Data Graphs / Profile APIs**

---

### Q56. What is Query Editor (Query Workspace)? 🟢

**Answer:**
An in-app SQL workspace for ad-hoc queries over DLOs, DMOs and CIs. Essential for debugging pipelines. It's where you'd verify mappings, counts and joins.

---

### Q57. Write a query to reconcile record counts by source org. 🟡

**Answer:**
```sql
SELECT SourceOrg__c, COUNT(*) AS cnt
FROM Course_Enrollment__dlm
GROUP BY SourceOrg__c
ORDER BY SourceOrg__c
```
Compare against `SELECT COUNT() FROM Course_Enrollment__c` in each source org, and against the target org's synced records.

---

### Q58. How would you query Data Cloud from Python for analysis? 🟡

**Answer:**
Salesforce provides a **Python connector** for the Data Cloud Query API (an open-source library on GitHub/PyPI) that handles authentication and returns pandas DataFrames **(verify the current library name and maintenance status)**. You can also call the Query API with `requests`. Or use **Zero Copy sharing** to query from Snowflake/Databricks notebooks.

---

## Section G — Data Graphs

### Q59. What is a Data Graph? 🟡

**Answer:**
A **Data Graph** is a **precomputed, denormalized JSON representation** of a primary DMO (e.g., Unified Individual) plus selected **related DMOs and calculated insights**, traversed through relationships. It's designed for **fast, single-profile lookups**: the whole "profile + related data" is retrieved in one call, without multiple joins at query time.

```json
{
  "UnifiedIndividualId": "UI-001",
  "FirstName": "Jane",
  "LastName": "Doe",
  "ContactPointEmail": [{ "EmailAddress": "jane.doe@uni.edu" }],
  "CourseEnrollment": [
    { "CourseCode": "CS101", "Term": "FA26", "Status": "ACTIVE" },
    { "CourseCode": "MA201", "Term": "FA26", "Status": "ACTIVE" }
  ],
  "Insights": { "active_enrollments": 2, "opens_30d": 7 }
}
```
(Shape illustrative.)

---

### Q60. What are Data Graphs used for? 🟡

**Answer:**
- **Agentforce / Prompt Builder grounding:** give the LLM a full profile context
- **Real-time personalization** (real-time data graphs)
- **Flows and Apex** retrieving profile context quickly **(verify the current access methods: Flow actions, Apex/Connect APIs)**
- Custom UIs/LWCs that need a 360 view

---

### Q61. Standard vs real-time data graphs? 🔴

**Answer:**
- **Standard data graphs:** refreshed on a schedule from the lakehouse data
- **Real-time data graphs:** kept in a low-latency store and updated from streaming data (e.g., web events), for in-session personalization, with millisecond-level reads **(verify current capabilities, supported sources and limits)**

---

### Q62. What constraints apply to Data Graph design? 🔴

**Answer:**
- The primary object must be a **Profile**-category DMO **(verify)**
- Related objects must have relationships defined
- Limits on depth, number of objects and fields, and JSON size **(verify)**
- Once created, editing fields may require rebuilding **(verify)**
- Include only what consumers need. Bigger graphs are slower and cost more.

---

### Q63. Data Graph vs Query API vs Calculated Insight? 🟡

**Answer:**
- **Data Graph:** "give me everything about *this one* person, fast"
- **Query API:** "run arbitrary analytical SQL across many records"
- **Calculated Insight:** "precompute a metric for everyone on a schedule"

---

## Section H — Unstructured data, vector search and RAG

### Q64. How does Data Cloud handle unstructured data? 🟡

**Answer:**
Data Cloud can ingest **unstructured content** (e.g., PDFs, documents, knowledge articles, transcripts, emails, case text) via **unstructured data lake objects (UDLOs)** and **unstructured data model objects (UDMOs)** **(verify current naming)**, from sources such as cloud storage and Salesforce Knowledge. Content is **chunked**, converted into **vector embeddings** with an embedding model, and stored in a **search index** (vector or **hybrid** index: vector plus keyword).

```
PDF / Knowledge / Transcripts
      │ ingest (UDLO → UDMO)
      ▼
  Chunking  ─►  Embedding model  ─►  Search Index (vector / hybrid)
                                           │
                                           ▼
                              Retriever (Einstein Studio)
                                           │
                     Prompt Builder template / Agentforce action / Data Library
                                           │
                                           ▼
                                 LLM response grounded in content
```

---

### Q65. What is RAG and how does Data Cloud support it for Agentforce? 🟡

**Answer:**
**Retrieval-Augmented Generation:** before calling the LLM, **retrieve** relevant content (chunks) and include it in the prompt, so answers are grounded in the company's data and not just the model's training.

Data Cloud provides the retrieval layer:
- **Search indexes** (vector/hybrid) over unstructured data
- **Retrievers** (configured in Einstein Studio) that query the index with filters
- **Prompt Builder** templates and **Agentforce** actions/topics that use retrievers
- **Agentforce Data Library** (ADL), which simplifies setup by creating the index and retriever from uploaded files or knowledge **(verify current naming and behavior)**

Structured grounding comes from DMOs, CIs and **data graphs**.

---

### Q66. What is hybrid search and why use it? 🔴

**Answer:**
**Hybrid search** combines **vector similarity** (semantic meaning) with **keyword/lexical** search (exact terms, codes, names) and merges the rankings. Pure vector search can miss exact identifiers like course codes ("CS101") or policy numbers. Hybrid improves precision for enterprise content **(verify current availability in Data Cloud search indexes)**.

---

### Q67. What are chunking strategies and why do they matter? 🔴

**Answer:**
Chunking splits documents into passages for embedding. Too large, and retrieval is imprecise and wastes tokens. Too small, and context is lost. Data Cloud offers configurable chunking (e.g., by section/passage with size settings) **(verify current options)**. Good practice: preserve headings, attach metadata (document type, program, effective date), and filter retrieval by metadata, e.g. only current-year policies.

---

### Q68. Can you query a vector index with SQL? 🔴

**Answer:**
Data Cloud exposes **vector search functions** in its SQL (e.g., a `vector_search` table function over a search index) so you can retrieve top-k chunks for a query string **(verify the exact function signature and availability; don't write it from memory in an interview without that caveat)**. Most implementations use **retrievers** through Prompt Builder/Agentforce rather than raw SQL.

---

### Q69. How would you ground an Agentforce agent for student advising using Data Cloud? 🔴

**Answer:**
- **Structured:** a data graph on Unified Individual with enrollments, program, holds and recent engagement, plus CIs (credits, GPA band), retrieved for the student in the conversation
- **Unstructured:** catalog PDFs, advising policies and FAQ knowledge in a hybrid search index, with a retriever filtered by program/year
- **Actions:** Flows/Apex for operations (book an advising appointment, create a case)
- **Guardrails:** data space/permission scoping, only non-sensitive fields in the grounding, Einstein Trust Layer (masking, zero data retention with the LLM provider) **(verify current Trust Layer features)**

---

### Q70. What are the risks of using Data Cloud data for AI grounding? 🔴

**Answer:**
- **Stale data:** batch pipelines mean the agent sees an older state
- **Over-exposure:** grounding sensitive fields (grades, financial info) to users who shouldn't see them
- **Retrieval quality:** poor chunking or metadata leads to irrelevant context and hallucinations
- **Cost:** embedding and search consume credits
- **Identity errors:** grounding on an over-merged unified profile leaks another person's data. This is a strong argument for conservative match rules.

---

*Next: [05 — Actions, Flows and Developer Topics](./05-Actions-Flows-and-Developer-Topics.md)*
