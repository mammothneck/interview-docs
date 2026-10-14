# 02 — Data Modeling: DSO, DLO, DMO and the Customer 360 Data Model

> **Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced
> **Accuracy note:** API names and modeling rules are stable at the concept level but details shift between releases. Items marked **(verify in current docs)** should be checked in Data Explorer or the Data Cloud Developer Guide before you quote them.
> **Naming:** Data Cloud is now branded **Data 360** (since Dreamforce 2025). The modeling concepts are unchanged.

---

## Table of Contents

- [Section A — DSO vs DLO vs DMO](#section-a--dso-vs-dlo-vs-dmo) (Q1–Q10)
- [Section B — The Customer 360 Data Model](#section-b--the-customer-360-data-model) (Q11–Q17)
- [Section C — Categories and primary keys](#section-c--categories-and-primary-keys) (Q18–Q24)
- [Section D — Field mapping](#section-d--field-mapping) (Q25–Q32)
- [Section E — Relationships between DMOs](#section-e--relationships-between-dmos) (Q33–Q39)
- [Section F — Standard vs custom DMOs, data types, formula fields](#section-f--standard-vs-custom-dmos) (Q40–Q46)
- [Section G — Party / Individual / Contact Point model](#section-g--party--individual--contact-point-model) (Q47–Q54)
- [Section H — Multi-org modeling and preserving relationships](#section-h--multi-org-modeling-and-preserving-relationships) (Q55–Q66)
- [Section I — Education Cloud modeling](#section-i--education-cloud-modeling) (Q67–Q70)

---

## Section A — DSO vs DLO vs DMO

### Q1. Explain DSO, DLO and DMO. 🟢

**Answer:**

```
 Source system ──► DSO ──────────► DLO ─────────────► DMO
                  (Data Source     (Data Lake         (Data Model
                   Object)          Object, __dll)     Object, __dlm)
                  raw, as-is       stored, typed,     harmonized, canonical,
                  staging          primary key,       mapped from 1+ DLOs,
                                   formula fields     relationships,
                                                      used by everything downstream
```

| | DSO | DLO | DMO |
|---|---|---|---|
| Purpose | Raw staging of source data | Persisted storage in the lake | Canonical, harmonized business view |
| Schema | Source's schema | Source schema plus formula fields, typed | Customer 360 model (standard) or custom |
| Created by | Data stream | Data stream (or transform output) | Standard (pre-built) or custom; populated via mapping |
| API suffix | n/a (not queried directly) | `__dll` | `__dlm` |
| Used by | Ingestion internals | Transforms, mapping, (some) queries | Identity resolution, insights, segments, flows, Apex, Agentforce |

**One-liner:** *DSO is what came in, DLO is what we stored, DMO is what it means.*

---

### Q2. Why have DLOs **and** DMOs? Why not map the source straight to the model? 🟡

**Answer:**
- **Decoupling.** Source schemas change and differ across systems. DLOs keep the source shape. DMOs give one stable model to downstream consumers. If Org A and Org B both have "Student" data in different shapes, both DLOs map to the **same** DMO.
- **Many-to-one harmonization.** Many DLOs → one DMO (e.g., contacts from 2 orgs plus an LMS → Individual).
- **One-to-many.** One DLO → several DMOs. A Contact DLO feeds Individual, Contact Point Email and Contact Point Phone.
- **Reprocessing.** Transforms read DLOs and write DLOs, so you can reshape data without touching sources.
- **Governance.** Raw data is kept separately from the business view.

---

### Q3. Can you query a DLO directly? 🟡

**Answer:**
Yes. DLOs are queryable in **Query Editor / Data Explorer** and through the Query API using the `__dll` API name **(verify that the access path you need supports DLOs)**. Most consumer features (segments, identity resolution, flows, Copy Fields) work on **DMOs**, so production logic should reference DMOs. DLO queries are useful for **debugging**: "was the row ingested at all, or is the mapping wrong?"

---

### Q4. A record exists in the source org but you can't find it in the DMO. How do you debug? 🟡

**Answer:**
Walk the pipeline from left to right:
1. **Source:** does the CRM connector's integration user have access to the record and fields? (Sharing, FLS)
2. **Data stream:** did the last run succeed? Were any rows rejected? Is there a stream filter excluding it?
3. **DLO:** query the `__dll` by primary key. Is the row there?
4. **Mapping:** is the DLO mapped to the DMO? Is the **primary key mapped**? Is the DMO in the right **data space**? Is there a data space filter excluding the row?
5. **DMO:** query `__dlm` by primary key.
6. **Timing:** has processing caught up? Mappings over freshly ingested rows can lag.
7. **Transforms:** if the DMO is fed by a transform output DLO, did the transform run, and does its join drop the row (an inner join where you needed a left join)?

```sql
-- Query Editor checks
SELECT Id__c, LastModifiedDate__c FROM Contact_OrgB__dll WHERE Id__c = '003XXXXXXXXXXXXXXX';
SELECT ssot__Id__c, ssot__FirstName__c FROM ssot__Individual__dlm WHERE ssot__Id__c = '003XXXXXXXXXXXXXXX';
```
**(Exact DLO field API names depend on your stream. Check Data Explorer.)**

---

### Q5. Can one DLO map to multiple DMOs? 🟢

**Answer:**
Yes. A typical CRM Contact DLO maps to:
- `Individual` (FirstName, LastName, BirthDate, Id)
- `Contact Point Email` (Email, with Party = Contact Id)
- `Contact Point Phone` (Phone)
- `Contact Point Address` (Mailing address)
- `Party Identification` (e.g., Student ID)

This "normalization" step is what lets identity resolution use contact points independently.

---

### Q6. Can multiple DLOs map to one DMO? 🟢

**Answer:**
Yes. That's the essence of harmonization. `Contact_OrgA__dll`, `Contact_OrgB__dll` and `LMS_Student__dll` can all map to `ssot__Individual__dlm`. Each DLO's rows become rows in the DMO. Primary keys must not collide (see the key qualifier section).

---

### Q7. What happens to DMO data when you remove a mapping? 🟡

**Answer:**
The rows from that DLO no longer appear in the DMO, and dependent features (identity resolution, insights, segments) reflect it on their next run. You usually **can't remove a mapping** while downstream objects depend on the mapped fields, e.g. a calculated insight that references the field or a ruleset that uses it. You have to remove the dependencies first.

---

### Q8. What's the difference between a DLO created by a data stream and one created by a transform? 🟡

**Answer:**
- **Stream DLO:** populated by ingestion from a source. It has a data stream with a schedule/mode.
- **Transform output DLO:** created as a **target** of a batch or streaming data transform and populated by transform runs. Its category and primary key are defined when you create it.
Both are mapped to DMOs in the same way.

---

### Q9. What are system fields you might see on DLOs/DMOs? 🟡

**Answer:**
- `DataSource__c`, `DataSourceObject__c` (and on standard DMOs `ssot__DataSourceId__c`, `ssot__DataSourceObjectId__c`): identify which source and object a row came from **(verify exact names)**
- `InternalOrganization__c` / org identifiers for CRM sources **(verify)**
- `cdp_sys_...` system fields, e.g. a source version or record modified fields, in some contexts **(verify)**
- `KQ_` key qualifier fields (see Q58)

**Practical use:** filtering a DMO by data source is how you tell "came from Org A" from "came from Org B" in insights and flows.

---

### Q10. What is Data Explorer? 🟢

**Answer:**
A UI in Data Cloud to browse records in DLOs, DMOs, calculated insights and unified objects, with filters and selected columns. It is good for spot-checking data. **Query Editor (Query Workspace)** is the SQL equivalent for ad-hoc queries.

---

## Section B — The Customer 360 Data Model

### Q11. What are the major subject areas of the Customer 360 Data Model? 🟡

**Answer (typical groupings in Salesforce docs):**
- **Party:** Individual, Account, Account Contact, Party Identification, Contact Points (Email, Phone, Address, App, Social), Lead
- **Engagement:** Email Engagement, SMS/Message Engagement, Website/Device Engagement, Product Browse Engagement, Shopping Cart events
- **Sales Order:** Sales Order, Sales Order Product
- **Product:** Product, Product Category, Goods/Catalog
- **Case:** Case and related service objects
- **Loyalty:** Loyalty Program Member, Loyalty Ledger, etc.
- **Privacy / Consent:** Contact Point Consent, Data Use Purpose, Party Consent
- **Opportunity**, Campaign, and others for Sales/Marketing
- Industry-specific additions over time **(verify for Education-specific DMOs)**

---

### Q12. What's the Individual DMO and why is it central? 🟢

**Answer:**
`ssot__Individual__dlm` represents a **person**: customer, student, contact, lead. It is the **primary profile DMO for identity resolution** of people. Contact points and Party Identification rows hang off it through the **Party** field. Unified Individual is built from Individuals.

Key fields: `ssot__Id__c` (primary key), `ssot__FirstName__c`, `ssot__LastName__c`, `ssot__BirthDate__c`, `ssot__DataSourceId__c`, `ssot__DataSourceObjectId__c`, and more.

---

### Q13. What is the Account DMO used for? 🟢

**Answer:**
`ssot__Account__dlm` represents an organization (or a person account's account side). It supports **account-level unification** (Unified Account) for B2B use cases. `Account Contact` links Individuals to Accounts. In Education Cloud, Accounts represent institutions, departments, academic programs, households, or the administrative account in the Account model **(depends on your Education Cloud data model choice)**.

---

### Q14. Do you have to use standard DMOs? 🟡

**Answer:**
Not for everything. But to use **identity resolution** you must map to `Individual` (or `Account` for account unification) and at least one contact point or Party Identification DMO. For **activation**, contact points are needed for destinations (email, phone, etc.). For custom business entities (enrollments, course offerings, applications), **custom DMOs** are common and acceptable.

---

### Q15. What are the required mappings for identity resolution on Individuals? 🟡

**Answer:**
- **Individual** DMO with its **primary key (Id)** mapped
- At least one of **Contact Point Email/Phone/Address/App/Social** or **Party Identification**, with its **Party** field mapped to the same value as the Individual Id, so it links to the Individual
- The matching fields used in rules (e.g., Email Address, Phone, First/Last Name)
**(Verify the current minimum requirements in the identity resolution setup docs.)**

---

### Q16. What's the role of "Party" in the model? 🟡

**Answer:**
"Party" is an **abstract concept**: any person or organization that participates in a relationship. Individuals and Accounts are types of parties. Many DMOs (contact points, Party Identification) have a **Party** field (`ssot__PartyId__c`) that stores the Id of the Individual/Account they belong to. That's how the model links contact points to people without hard-wiring a separate object for each.

---

### Q17. Can you extend the standard model with industry objects? 🟡

**Answer:**
Yes: custom fields on standard DMOs, custom DMOs, and relationships between them. Salesforce also ships **industry data models/bundles** for some clouds **(verify Education Cloud availability)**. Map to standard objects where the semantics are the same, and create custom ones where they differ.

---

## Section C — Categories and primary keys

### Q18. How do categories apply to DMOs? 🟡

**Answer:**
DMOs have a category: **Profile, Engagement or Other**. A DMO's category is typically set by the **first DLO mapped to it** (for custom DMOs) or is predefined (for standard DMOs). After that, only DLOs of a **compatible category** can be mapped to it. You can't map an Engagement DLO to the Individual (Profile) DMO **(verify the current compatibility rules)**.

---

### Q19. What special requirements apply to the Engagement category? 🟡

**Answer:**
- An **Event Time** (DateTime) field is mandatory and is set when creating the stream.
- Data is organized by event time, which is efficient for time-windowed queries and segment filters like "in the last 30 days".
- Engagement records are best treated as **immutable events**. Updates to existing engagement rows are possible by primary key, but the category is optimized for append-style data.
- **Streaming Insights** operate on engagement-style data.

---

### Q20. What makes a good primary key? 🟢

**Answer:**
- **Unique** within the DLO and stable over time (never reused)
- Ideally **globally unique** across sources mapped to the same DMO, or made unique with a **key qualifier** or source prefix
- Not a mutable business value such as email (people change emails)
- For CRM: the 18-char record Id. For external: the system's surrogate ID. For events: a source event ID or a generated composite.

---

### Q21. What happens if two rows in a stream have the same primary key? 🟡

**Answer:**
They are treated as the **same record**. The later processed version (or the newer one by the record modified field, if configured) **overwrites** the earlier one. Accidental duplicates mean silent data loss, which is why composite keys matter for sources without natural keys.

---

### Q22. Why are primary keys critical for relationships? 🟡

**Answer:**
DMO relationships join a **foreign key field** on the child DMO to the **primary key** (or another key) field on the parent DMO. If keys don't line up (format differences, 15 vs 18-char IDs, different prefixes), the relationship silently returns no match, and segments, data graphs and flows that traverse it break.

**Classic bug:** one source sends 15-char Salesforce IDs (from a report export) and another sends 18-char ones. Normalize with a formula field (`CASESAFEID` isn't available in Data Cloud formulas, so standardize at the source or in a transform) **(verify available formula functions)**.

---

### Q23. Can you change a DLO's primary key after creation? 🟡

**Answer:**
Generally **no**. You recreate the stream/DLO. That's why key design is done upfront. **(Verify, as editability has improved over releases.)**

---

### Q24. What is a "fully qualified key" (FQK)? 🔴

**Answer:**
A **fully qualified key** combines a **key value** with a **key qualifier** that identifies its source context, e.g. `(OrgA, 003xx...)`. Salesforce introduced **key qualifiers** so that the same key value from different sources isn't treated as the same entity in joins. FQKs are used when joining DMOs in relationships, calculated insights and segments.

---

## Section D — Field mapping

### Q25. How do you map fields from a DLO to a DMO? 🟢

**Answer:**
In the data stream's **Data Mapping** canvas: drag DLO fields onto DMO fields. Rules:
- The DMO primary key must be mapped.
- Data types must be compatible (Text → Text, Number → Number, DateTime → DateTime).
- One DLO field can be mapped to fields on several DMOs.
- You can create **new custom fields** on the DMO from the mapping canvas.
- Unmapped DLO fields stay in the DLO and don't appear in the DMO.

---

### Q26. Can you transform values in a mapping? 🟡

**Answer:**
No. Mappings are **one-to-one field assignments**. Transformations happen either **before** the mapping (formula fields in the data stream, Data Transforms) or **after** it (calculated insights). Interviewers like this question because people assume ETL-style mapping expressions exist.

---

### Q27. Mapping a Contact DLO: show a typical mapping table. 🟡

**Answer:**

| DLO field (Contact_OrgA__dll) | DMO | DMO field |
|---|---|---|
| Id | Individual | Individual Id (PK) |
| FirstName | Individual | First Name |
| LastName | Individual | Last Name |
| Birthdate | Individual | Birth Date |
| Id | Contact Point Email | Contact Point Email Id (PK)* |
| Id | Contact Point Email | Party (FK → Individual) |
| Email | Contact Point Email | Email Address |
| Id | Contact Point Phone | Contact Point Phone Id (PK)* |
| Id | Contact Point Phone | Party |
| MobilePhone | Contact Point Phone | Telephone Number |
| Student_Id__c | Party Identification | Identification Number |
| Id | Party Identification | Party |
| (formula) `"StudentID"` | Party Identification | Identification Name / Type |
| AccountId | Account Contact / custom | Account (FK) |

\*Using the Contact Id as the PK for a contact point works when there's **one** email per contact. If there are several emails per contact (Email, Alternate Email), create **formula fields** such as `Id + "_EMAIL1"` and `Id + "_EMAIL2"` and use a separate mapping or stream for each, or use a transform to pivot them into rows.

---

### Q28. A contact has 3 email fields. How do you model that? 🔴

**Answer:**
Contact Point Email is **one row per email**. Options:
1. **Batch data transform:** unpivot (union of three selects) into a DLO with `(ContactPointId = ContactId + '_' + n, PartyId = ContactId, Email)`, then map that DLO to Contact Point Email.
2. Create **formula fields** for distinct PKs. A DLO can only map once to a given DMO **(verify)**, so in practice the transform approach is cleanest.
3. Ingest a source-side child object, if one exists (e.g., a separate Email object in the source).

```sql
-- Conceptual batch transform logic (visual builder or SQL-like)
SELECT CONCAT(Id__c, '_PRIMARY') AS cp_id, Id__c AS party_id, Email__c AS email FROM Contact_OrgA__dll WHERE Email__c IS NOT NULL
UNION ALL
SELECT CONCAT(Id__c, '_ALT') , Id__c, Alternate_Email__c FROM Contact_OrgA__dll WHERE Alternate_Email__c IS NOT NULL
UNION ALL
SELECT CONCAT(Id__c, '_UNI'), Id__c, University_Email__c FROM Contact_OrgA__dll WHERE University_Email__c IS NOT NULL
```

---

### Q29. What data types are supported on DLO/DMO fields? 🟢

**Answer:**
Text, Number, Date, DateTime, Boolean, Email, Phone, URL, Percent **(verify the current list; Boolean support was added later than the others)**. There are no picklist, lookup or rich text types. Picklists arrive as Text. Lookups arrive as Text IDs, and relationships are defined separately at the DMO level.

---

### Q30. What happens to a CRM lookup field when ingested? 🟡

**Answer:**
It becomes a **Text** field containing the referenced record's Id (e.g., `AccountId = 001...`). Data Cloud doesn't know it's a relationship until **you define a DMO relationship** between the child DMO's FK field and the parent DMO's PK field. This is the core of "preserving relationships" in your project.

---

### Q31. Can you map the same DLO into two data spaces with different mappings? 🔴

**Answer:**
Mappings are **data space–specific**. A DLO added to two data spaces can be mapped in each, and each data space can apply a **filter** on the DLO **(verify whether mappings can differ per data space or must be consistent)**.

---

### Q32. What's the risk of mapping too many fields? 🟡

**Answer:**
- More processing → more credits
- More PII → larger compliance surface
- Clutter for segment builders and flows
Map what you need for identity resolution, insights, segmentation, actions and AI. Keep the rest in the DLO.

---

## Section E — Relationships between DMOs

### Q33. How do you define relationships between DMOs? 🟡

**Answer:**
On a DMO's **Relationships** tab: choose the **field on this DMO**, the **related DMO** and its **field**, and the **cardinality**: **One-to-One** or **Many-to-One** (N:1) **(verify available options)**. Standard DMOs come with many relationships predefined (e.g., Contact Point Email.Party → Individual.Id). For custom DMOs, you define them.

```
 Course_Enrollment__dlm.Student_Id__c  ──N:1──►  ssot__Individual__dlm.ssot__Id__c
 Course_Enrollment__dlm.Course_Offering_Id__c ─N:1─► Course_Offering__dlm.Id__c
 Course_Offering__dlm.Course_Id__c ──N:1──► Course__dlm.Id__c
```

---

### Q34. Why do DMO relationships matter? 🟡

**Answer:**
They're used by:
- **Segmentation:** traversing from Unified Individual → Individual → related engagement/custom DMOs for attribute filters ("students with an enrollment in term X")
- **Calculated insights:** joins (although SQL can join on any fields, relationships drive some UI and validations)
- **Data Graphs:** built by traversing relationships from a primary DMO
- **Related lists in CRM** (Data Cloud related lists rely on the relationship path from the Individual/Unified to the engagement DMO)
- **Data Cloud-triggered flows** can access related data via the relationship paths available in Flow **(verify)**
- **Agentforce grounding**

---

### Q35. What is the "relationship path" in segmentation? 🔴

**Answer:**
When you segment on Unified Individual and filter by an attribute on `Course_Enrollment__dlm`, Data Cloud follows a path such as:
`Unified Individual → (Unified Link) → Individual → Course_Enrollment` (via Student_Id → Individual.Id).
If the relationship is missing, or the cardinality is wrong, the attribute doesn't show up in the segment canvas, or counts are wrong. Many-to-one from engagement → profile is the usual pattern.

---

### Q36. Can relationships span across categories? 🟡

**Answer:**
Yes. Engagement → Profile (e.g., Email Engagement → Individual) and Other → Profile are common. For segmentation, the path needs to resolve back to the segment's target entity.

---

### Q37. What happens if the parent record doesn't exist yet (orphan child)? 🔴

**Answer:**
In Data Cloud itself, **nothing breaks**. DMO relationships are **not enforced constraints**, unlike master-detail in CRM. The child row sits there with an FK value that matches no parent yet. When the parent arrives later, the join simply starts matching. This is a big advantage of using Data Cloud as the staging/harmonization layer for multi-org data: **ordering problems move to the write-back step**, where CRM lookups *are* enforced. See file 06 for how to handle that in Flows.

---

### Q38. Are relationships enforced like foreign keys? 🟡

**Answer:**
No. There's no referential integrity enforcement or cascade delete. They are **join definitions**. You need your own data-quality checks (e.g., a calculated insight counting children whose parent is missing).

```sql
-- Orphan check (calculated insight or Query Editor)
SELECT COUNT(e.Id__c) AS orphan_count
FROM Course_Enrollment__dlm e
LEFT JOIN ssot__Individual__dlm i ON e.Student_Id__c = i.ssot__Id__c
WHERE i.ssot__Id__c IS NULL
```
**(Calculated insights have SQL restrictions, e.g. aggregation requirements and dimension rules. An orphan count works best as an ad-hoc Query Editor query. See file 04.)**

---

### Q39. How do key qualifiers interact with relationships? 🔴

**Answer:**
When key qualifiers are configured, joins across the relationship match on **both** the key value **and** the key qualifier. A child from Org A with `Account = 001...` only matches the parent Account row from Org A, not a coincidental equal key from another source. See Q58.

---

## Section F — Standard vs custom DMOs

### Q40. When do you create a custom DMO vs extend a standard one? 🟡

**Answer:**

| Situation | Choice |
|---|---|
| Entity matches a standard concept (person, email, order, case) | Standard DMO (+ custom fields) |
| Domain-specific entity (Course Enrollment, Application, Academic Term) with no standard equivalent | Custom DMO |
| Need identity resolution on it | Must be Individual/Account + contact points/Party Identification (standard) |
| Want activation contact points | Standard contact point DMOs |

---

### Q41. How do you create a custom DMO? 🟢

**Answer:**
Either from the **Data Model** tab (New → Custom Data Model Object: name, category, fields, primary key) or **directly from the mapping canvas** ("New custom object", which copies the DLO fields). Custom DMO API names end in `__dlm` without the `ssot__` prefix.

---

### Q42. What are formula fields in data streams, and how do they differ from CRM formula fields? 🟡

**Answer:**
- **Data stream formula fields:** evaluated **at ingestion time** and **stored** in the DLO. They can only reference fields on that same source row. They have their own function library (text, math, date, logical functions; e.g. `UPPER`, `CONCAT`, `IF`, `SUBSTRING`, `TRIM`) **(verify exact function names and syntax in the Data Cloud formula reference)**.
- **CRM formula fields:** computed at read time in the org, can traverse lookups, and don't fire change events when a parent changes.

**Uses:** keys, key qualifiers, normalization, flags, splitting/combining values.

---

### Q43. When would you use a Data Transform instead of a formula field? 🟡

**Answer:**
Use a transform for:
- **Joins** across DLOs (e.g., denormalize parent fields onto child rows)
- **Aggregations**
- **Unpivot/pivot** (multiple emails → rows)
- **Filtering** rows into a new DLO
- **Multi-step** logic, or logic needing data from more than one row
Use formula fields for single-row derivations. Formulas are simpler and cheaper.

---

### Q44. Can a DMO field be computed from other DMO fields? 🟡

**Answer:**
Not on the DMO itself. DMOs don't have formula fields. Options: compute in the **data stream formula** (single source row), a **Data Transform** (writes a DLO which you then map), or a **Calculated Insight** (SQL metric/dimension output in a `__cio` object).

---

### Q45. How do you handle picklists coming from two orgs with different values? 🔴

**Answer:**
Normalize to a **canonical value set** before mapping:
- A batch transform with `CASE WHEN` mapping, or a join to a **reference/crosswalk DLO** (an "Other" category stream from a CSV or custom metadata export)
- Store both the **source value** and the **canonical value** on the DMO, for traceability
```sql
CASE
  WHEN Status__c IN ('Enrolled','Active','Registered') THEN 'ACTIVE'
  WHEN Status__c IN ('Dropped','Withdrawn')            THEN 'WITHDRAWN'
  ELSE 'OTHER'
END AS canonical_status
```

---

### Q46. Are there limits on fields per DMO or number of DMOs? 🟡

**Answer:**
Yes, there are limits on the number of fields per DLO/DMO, the number of data streams, mappings, etc., and they change over time. **Verify in the "Data Cloud Limits and Guidelines" doc.** In an interview, say you'd check that doc during design. Don't quote numbers from memory.

---

## Section G — Party / Individual / Contact Point model

### Q47. Draw the Party / Individual / Contact Point model. 🟡

**Answer:**
```mermaid
erDiagram
    INDIVIDUAL ||--o{ CONTACT_POINT_EMAIL : "Party"
    INDIVIDUAL ||--o{ CONTACT_POINT_PHONE : "Party"
    INDIVIDUAL ||--o{ CONTACT_POINT_ADDRESS : "Party"
    INDIVIDUAL ||--o{ CONTACT_POINT_APP : "Party"
    INDIVIDUAL ||--o{ PARTY_IDENTIFICATION : "Party"
    INDIVIDUAL ||--o{ ACCOUNT_CONTACT : "Individual"
    ACCOUNT ||--o{ ACCOUNT_CONTACT : "Account"
    INDIVIDUAL ||--o{ ENGAGEMENT_DMO : "Individual / Party"
    UNIFIED_INDIVIDUAL ||--o{ UNIFIED_LINK_INDIVIDUAL : ""
    UNIFIED_LINK_INDIVIDUAL }o--|| INDIVIDUAL : "source record"
```

---

### Q48. Why are contact points separate from Individual? 🟡

**Answer:**
- A person has **many** emails, phones and addresses over time and across sources.
- Identity resolution matches on contact points **independently** of the profile row.
- **Consent** is tracked per contact point (Contact Point Consent).
- **Activation** sends to a specific contact point (e.g., the best email per reconciliation rules).

---

### Q49. What is Party Identification and when do you use it? 🟡

**Answer:**
`ssot__PartyIdentification__dlm` stores **identifiers issued by a system or authority**: student ID, loyalty number, national ID, LMS user ID, CRM ID from another org. Key fields: **Party** (FK to the Individual), **Identification Number**, **Identification Name**, **Party Identification Type**.

It's used for **exact matching in identity resolution**. Example: "Match if Party Identification Type = 'StudentID' and the Identification Numbers are equal." This is often the **strongest** match rule, because emails and names are noisy.

**In your project:** a student ID (or the source system's unique learner ID) shared by both orgs is the ideal Party Identification for unifying students across orgs.

---

### Q50. What is Account Contact? 🟢

**Answer:**
The DMO that links **Individuals** to **Accounts** (like CRM's AccountContactRelation / Contact.AccountId). It is used for B2B segmentation (individuals at accounts) and account-level analysis.

---

### Q51. How are Person Accounts handled? 🔴

**Answer:**
Person Accounts in CRM have both Account and Contact facets. Typically, you map the Person Account's person fields to **Individual** and contact points, and its account facet to **Account** if needed. Salesforce provides guidance and starter bundle mappings for person accounts **(verify the current recommended mapping)**. Education Cloud implementations vary: the newer Education Cloud often uses **Person Accounts** for learners, while EDA used Contacts with the Administrative/Household Account model. Know which one your project used.

---

### Q52. How do you map Leads and Contacts that may represent the same person? 🟡

**Answer:**
Map **both** to `Individual` (each with its own Id), plus contact points. Identity resolution unifies them into one **Unified Individual** if they match on email/phone/name rules. Keep a field such as `Source Object Type` (or rely on the data source object field) so you know which one is which.

---

### Q53. What DMO stores consent? 🟡

**Answer:**
**Contact Point Consent** (consent status per contact point and **Data Use Purpose**), with related objects like **Party Consent** and **Data Use Purpose** **(verify current DMO names)**. Activation can honor consent so unsubscribed contact points are excluded.

---

### Q54. What's the Unified Individual? (Preview; details in file 03) 🟢

**Answer:**
The output of identity resolution: one record per resolved person, with reconciled attributes and contact points, linked to source Individuals via **Unified Link Individual** objects.

---

## Section H — Multi-org modeling and preserving relationships

### Q55. You ingest the same object from two orgs. How do you model it? 🔴

**Answer:**
Two common patterns:

**Pattern 1: separate streams → same DMO (most common)**
```
Contact (Org A) ─stream─► Contact_OrgA__dll ─┐
                                            ├─map─► ssot__Individual__dlm
Contact (Org B) ─stream─► Contact_OrgB__dll ─┘
```
- Each CRM connector instance gets its own stream and DLO.
- Both map to the same DMOs.
- Add a **source org indicator** (formula field constant `'ORG_A'` / `'ORG_B'`, or the system data source fields) and a **key qualifier**.

**Pattern 2: separate DMOs per org**
Used when the orgs' semantics differ substantially or you need to keep them separate. Downstream consumers then join or union. Less common for profile data, which you usually want unified.

**For your project:** "I mapped both orgs' standard objects into shared DMOs where semantics matched, and used custom DMOs for Education Cloud entities. Every row carried its source org and source record ID so relationships could be resolved per org."

---

### Q56. Salesforce IDs are globally unique. Why worry about key collisions across orgs? 🔴

**Answer:**
Fair point: 18-char Salesforce record IDs embed an instance/pod identifier and are **effectively unique across orgs**. But:
1. **Sandbox copies** of the same org share IDs with production. If test and prod data ever mix, or two orgs were cloned from the same source (common after org splits or acquisitions), IDs **can collide**.
2. **External systems** (LMS, SIS) use small integers or codes like `1001`, which definitely collide across systems.
3. **Clarity and traceability:** a composite `OrgCode|Id` makes debugging obvious.
4. **Relationships:** the join should only match records from the same org. That's what key qualifiers enforce.

---

### Q57. What is source-org prefixing? 🟡

**Answer:**
Creating keys like `ORGA_003xx...` / `ORGB_003xx...` via **formula fields** on each stream and using them as the DLO primary key **and** in foreign key fields (e.g., `ORGA_` + AccountId). Every FK must get the same prefix as the PK it points to, or the relationship breaks. It's simple and works everywhere, but it changes key values, so anything that needs the raw ID (like a write-back flow that must find the source record) has to keep the **raw ID in a separate field**.

---

### Q58. What are key qualifiers? 🔴

**Answer:**
**Key qualifiers** are a Data Cloud feature for exactly this multi-source problem. You add a **key qualifier field** to a DLO, typically a constant per data stream (e.g., `'ORG_A'`), and configure it as the qualifier for the primary key and for foreign key fields. On mapping, DMOs get corresponding **`KQ_` fields** (e.g., `KQ_Id__c`, `KQ_PartyId__c`), and **joins on relationships use both the key and the qualifier**.

Benefits over prefixing:
- Raw key values stay untouched (useful for write-back to the source org).
- Data Cloud-native: identity resolution, segmentation and insights respect the qualifier.

```
Org A Contact DLO:  Id='003A1', KQ='ORG_A'
Org B Contact DLO:  Id='003A1', KQ='ORG_B'   (hypothetical collision)
Enrollment DLO (Org B): StudentId='003A1', KQ_StudentId='ORG_B'
→ join matches only the ORG_B contact
```
**(Verify current setup UI and which features honor key qualifiers. In calculated insight SQL, you may need to include the `KQ_` fields in joins explicitly.)**

---

### Q59. How did you preserve parent-child and lookup relationships in the Data Cloud layer? 🔴

**Model answer (first person, adapt):**
"Three layers:
1. **Keys.** Every stream used the source 18-char Salesforce ID as the primary key, plus a source-org identifier as a key qualifier/formula field. Every lookup field (e.g., `Contact.AccountId`, `CourseConnection.ContactId`, `CourseConnection.CourseOfferingId`) was ingested as text with the same qualifier, so `(org, id)` pairs uniquely identified both ends.
2. **DMO relationships.** I defined N:1 relationships from each child DMO's FK to the parent DMO's PK, mirroring the CRM schema, e.g. Enrollment → Individual, Enrollment → Course Offering → Course → Account. That made the hierarchy navigable for segments, data graphs and flows.
3. **Transforms for denormalization.** Where the write-back flow needed parent context, like the parent's external ID in the target org, a batch transform joined child and parent DLOs and produced a flattened DLO with child ID, parent source ID and parent natural key. Data Actions/Flows then had everything in one record and could resolve lookups in the target org with an external ID lookup instead of chained queries."

---

### Q60. How do you resolve a lookup in the target org when writing data back? 🔴

**Answer:**
CRM lookups need **target org IDs**, but Data Cloud holds **source org IDs**. Options:
1. **External ID field** on the target object storing the source ID (e.g., `Source_Record_Id__c`, unique + external ID). The Flow/Apex looks up the parent by external ID to get its target Id. In Apex, upsert with a **relationship reference via external ID**:
   ```apex
   Course_Enrollment__c e = new Course_Enrollment__c(
       Source_Record_Id__c = '0SrcEnroll001',
       Contact__r = new Contact(Source_Record_Id__c = '003SrcContact01') // resolves lookup by external ID
   );
   Database.UpsertResult r = Database.upsert(e, Course_Enrollment__c.Source_Record_Id__c, false);
   ```
2. **Crosswalk/mapping object** (Source ID ↔ Target ID) maintained by the sync process.
3. **Natural keys** (e.g., course code + term code) when the source ID isn't meaningful in the target.

Option 1 is the cleanest. It's idempotent (upsert) and handles relationships in one DML.

---

### Q61. What about self-referencing / hierarchical relationships (Account → Parent Account)? 🔴

**Answer:**
- In Data Cloud: map `ParentId` as a text field on the Account DMO. A self-relationship can be defined **(verify support for self-relationships on DMOs)**, or handle hierarchy in transforms.
- On write-back: create all Accounts first **without** the parent link, then run a second pass that sets `Parent` using the external ID. Or upsert in depth order (roots first). Single-pass upsert with an external-ID reference fails if the parent isn't there yet.

---

### Q62. How do you model polymorphic lookups (e.g., WhoId, WhatId, OwnerId)? 🔴

**Answer:**
Ingest the ID plus a **type discriminator**. The 3-char key prefix identifies the object (`003` = Contact, `00Q` = Lead, `001` = Account). Use a formula field such as `LEFT(WhoId, 3)` to derive the type **(verify the available functions)**. Define separate relationships or transforms per type. On write-back, map OwnerId through a **user crosswalk** (users differ by org), usually by federation ID or email.

---

### Q63. How do you handle record types and users that differ between orgs? 🔴

**Answer:**
- **Record types:** map by **DeveloperName** rather than Id. Ingest `RecordType.DeveloperName` (via a formula field in the source org, or by ingesting RecordType as a reference stream), then resolve the target RecordTypeId in the Flow via a Get Records on RecordType.
- **Users/Owners:** maintain a crosswalk by FederationIdentifier/Email/Username pattern. Default to an integration owner or queue when there's no match.

---

### Q64. How do you prevent the unified model from mixing records that should stay separate? 🟡

**Answer:**
- Key qualifiers / source fields on every row
- Data space filters, if teams need separation
- Identity resolution rules designed to avoid false merges (e.g., don't match on a shared household email alone)
- Separate custom DMOs where semantics differ

---

### Q65. How do you validate that relationships were preserved end to end? 🔴

**Answer:**
1. **Count reconciliation** per object and per org: source count vs DLO vs DMO vs target org.
2. **Orphan queries:** children whose parent key doesn't resolve in the DMO (Query Editor) and in the target org (SOQL `WHERE Parent__c = null AND Source_Parent_Id__c != null`).
3. **Sample traversal:** pick records and verify the full chain (Account → Contact → Enrollment → Course Offering) in both orgs.
4. **Checksums:** compare key fields between source and target with a Query API export or report.
5. Automate as a **scheduled Apex or Flow health check** that reports discrepancies.

```soql
// Target org: children whose lookup failed to resolve
SELECT Id, Source_Record_Id__c, Source_Parent_Id__c
FROM Course_Enrollment__c
WHERE Contact__c = null AND Source_Parent_Id__c != null
```

---

### Q66. What's the difference between preserving relationships "in Data Cloud" and "in the target org"? 🟡

**Answer:**
- **In Data Cloud:** relationships are **logical joins on keys**. Orphans are tolerated. Order doesn't matter.
- **In the target org:** relationships are **physical lookup/master-detail fields with enforced integrity**. Parents must exist first, master-detail children can't exist without a parent, and lookups need target IDs.
Most complexity in your project lives in the second part.

---

## Section I — Education Cloud modeling

### Q67. What Education Cloud entities would you typically bring into Data Cloud? 🟡

**Answer (depends on the data model in use; adapt to your project):**
- **People:** Contact / Person Account (learners, alumni, applicants, faculty)
- **Institution structure:** Account (institution, departments, programs)
- **Academic:** Learning/Course, Course Offering, Academic Term, Learner Program, Program Enrollment, Course Offering Participant (enrollment) **(newer Education Cloud object names; verify against your org)**. With EDA/HEDA: `hed__Course__c`, `hed__Course_Offering__c`, `hed__Course_Enrollment__c` (Course Connection), `hed__Term__c`, `hed__Program_Enrollment__c`, `hed__Affiliation__c`
- **Recruitment/Admissions:** Individual Application, Application review objects, Opportunity
- **Engagement:** Case, Task/Event, Campaign Member, marketing engagement

---

### Q68. How would you model "Course Enrollment"? 🟡

**Answer:**
A **custom DMO** (`Course_Enrollment__dlm`), category **Other** (or **Engagement** if it is append-only with a meaningful event time, which is rare because enrollments change status). Fields: Id (PK), Student/Individual Id (FK), Course Offering Id (FK), Term Id (FK), Status, Grade, Credits, Start/End dates, Source Org (KQ), LastModifiedDate. Relationships: N:1 to Individual, N:1 to Course Offering.

---

### Q69. How would you identify the same student across two orgs? 🟡

**Answer:**
Use **Party Identification** with the **institutional Student ID** (exact match), backed by **normalized email** (personal and institutional) and **fuzzy first name + exact last name + birthdate** as a secondary rule. Avoid matching on household or shared emails, and on parent/guardian contact points (common in admissions data).

---

### Q70. What PII/compliance considerations apply in education data? 🔴

**Answer:**
- Student records may be governed by regulations such as **FERPA** (US) or **GDPR** (EU/UK). Only ingest and activate data with a legitimate purpose and consent.
- Restrict access with data spaces and permission sets. Exclude sensitive fields (grades, disability or financial aid data) unless required.
- Respect directory information opt-outs in activation and Copy Fields.
- Document data lineage (source → DLO → DMO → target) for audits.

---

*Next: [03 — Identity Resolution and Unification](./03-Identity-Resolution-and-Unification.md)*
