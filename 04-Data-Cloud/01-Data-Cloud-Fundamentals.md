# 01 — Data Cloud Fundamentals

> **Audience:** Salesforce Developer (~2 yrs, Data Cloud Consultant certified) preparing for 3+ year developer roles.
> **Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced
> **Accuracy note:** Data Cloud ships changes every release (three major releases a year plus monthly updates). Where a limit, name, or behavior depends on the release, it is marked **(verify in current docs)**. In an interview, saying "last time I checked it was X, but I'd confirm in the release notes" is a strength, not a weakness.

---

## A note on naming: "Data Cloud" vs "Data 360"

Around **Dreamforce 2025 (October 2025)**, Salesforce rebranded **Data Cloud** as **Data 360**. This is the same product: the same DLOs, DMOs, identity resolution, calculated insights, segments, activations and so on. You will see both names in Setup, Trailhead, job descriptions and interviews.

Naming history (useful if an interviewer has been in the ecosystem a while):

| Period | Name |
|---|---|
| ~2020–2022 | **Customer Data Platform (CDP)** / Salesforce CDP. That is why many API names still use `cdp`, e.g. `ConnectApi.CdpQuery` and the `cdp_ingest_api` OAuth scope |
| Dreamforce 2022 | Briefly marketed as **Salesforce Genie** |
| 2023 | **Data Cloud** |
| Dreamforce 2025 onward | **Data 360** |

Also in the API names: `ssot` ("single source of truth"), e.g. `ssot__Individual__dlm`, and `a360` in the token-exchange endpoint (`/services/a360/token`).

**What to say in an interview:** "Data Cloud, which Salesforce now brands as Data 360..." Then use whichever name the interviewer uses. This document mostly says "Data Cloud" because most existing docs, certifications (including your *Data Cloud Consultant* cert) and Trailhead content use that name. **(Check the current branding of the certification and Setup labels before the interview.)**

---

## Table of Contents

- [Section A — What Data Cloud is](#section-a--what-data-cloud-is) (Q1–Q8)
- [Section B — Architecture: lakehouse, Hyperforce, data spaces](#section-b--architecture) (Q9–Q18)
- [Section C — The data lifecycle](#section-c--the-data-lifecycle) (Q19–Q24)
- [Section D — Data Streams](#section-d--data-streams) (Q25–Q32)
- [Section E — Connectors](#section-e--connectors) (Q33–Q44)
- [Section F — Zero Copy / Data Federation](#section-f--zero-copy--data-federation) (Q45–Q51)
- [Section G — Data Spaces](#section-g--data-spaces) (Q52–Q56)
- [Section H — Licensing and credit consumption](#section-h--licensing-and-credit-consumption) (Q57–Q61)
- [Section I — Data Kits, packaging and sandboxes](#section-i--data-kits-packaging-and-sandboxes) (Q62–Q66)
- [Section J — Positioning and comparison questions](#section-j--positioning-and-comparison) (Q67–Q72)

---

## Section A — What Data Cloud is

### Q1. What is Salesforce Data Cloud? 🟢

**Answer:**
Data Cloud (now branded **Data 360**) is Salesforce's **real-time data platform**. It is built into the Salesforce platform. It does the following:

1. **Connects and ingests** data from many sources: Salesforce CRM orgs, Marketing Cloud, Commerce Cloud, cloud storage, APIs, MuleSoft, and external warehouses through Zero Copy.
2. **Harmonizes** that data into a common canonical model, the **Customer 360 Data Model** (DMOs).
3. **Unifies** records that represent the same person or account into a single profile using **identity resolution**.
4. **Analyzes** the data with Calculated Insights, Streaming Insights, segments and BI tools (Tableau, CRM Analytics).
5. **Acts** on the data with activations (to Marketing Cloud, ad platforms, storage), Data Actions, Data Cloud-triggered Flows, Copy Fields to CRM, and grounding for **Agentforce**/Einstein.

It is not a replacement for the CRM's transactional database. It is a **high-volume analytical and unification layer** that sits beside the core platform and is deeply integrated with it: metadata, permissions, Flow, Apex and Lightning.

**Follow-ups:**
- *"Is it a CDP?"* Yes, it started as Salesforce CDP. Today it is positioned more broadly as a data platform: unstructured data, vector search, Zero Copy and agent grounding.
- *"Where does the data physically live?"* In a Salesforce-managed lakehouse on Hyperforce. See Q9.

---

### Q2. What business problems does Data Cloud solve? 🟢

**Answer:**
- **Fragmented customer identity.** The same student or customer exists in several orgs and systems with different IDs. Identity resolution produces a **Unified Individual**.
- **Volume limits of the core platform.** Billions of engagement rows (web clicks, LMS events, transactions) are not practical in standard/custom objects because of storage cost and governor limits. Data Cloud's lakehouse is built for that scale.
- **Real-time personalization and action.** Streaming ingestion plus streaming insights plus Data Actions or Flows let you react to events in near-real time.
- **Segmentation and activation** for marketing without copying data into every marketing tool by hand.
- **AI grounding.** Agentforce and Prompt Builder can use harmonized, unified and unstructured (vectorized) data.
- **Multi-org consolidation.** Several orgs feed one harmonized model. This is your project's use case.

---

### Q3. Explain Data Cloud in 60 seconds to a non-technical stakeholder. 🟢

**Model answer:**
"Our customer data is spread across many systems, and each one only sees part of the picture. Data Cloud pulls the data into one place and translates it into a common language. It works out which records belong to the same person, so we get one profile per person. Then we can calculate things like engagement scores, build audiences, trigger automations, and give that context to sales reps, service agents and AI agents. Much of this happens close to real time. For data that already sits in Snowflake or Databricks, we don't even have to copy it."

---

### Q4. How is Data Cloud different from a traditional data warehouse? 🟡

**Answer:**

| Aspect | Traditional DW (e.g., on-prem, generic cloud DW) | Data Cloud |
|---|---|---|
| Primary purpose | BI and reporting | Customer/entity unification plus activation plus AI grounding |
| Data model | You design it | Prebuilt **Customer 360 Data Model** (extensible) |
| Identity resolution | You build it | Built in (match and reconciliation rules) |
| Integration with CRM | ETL/reverse ETL | Native: same metadata, permissions, Flow, Apex, Lightning components |
| Activation | Separate reverse-ETL tool | Built-in activation targets, Data Actions, Flows |
| Real-time | Usually batch | Streaming ingestion, streaming transforms/insights, real-time data graphs and segments |
| External warehouses | N/A | **Zero Copy** federation and sharing with Snowflake, Databricks, BigQuery, Redshift |

Key point: Data Cloud does not try to replace your enterprise warehouse. Zero Copy is designed so the two **coexist**.

---

### Q5. What is the relationship between Data Cloud and the core Salesforce platform ("home org")? 🟡

**Answer:**
- Data Cloud is provisioned **in a Salesforce org**, called the **home org** or Data Cloud org. Setup, permission sets, Flow, Apex, Lightning pages and metadata APIs all live there.
- The **data** lives in the Data Cloud lakehouse, not in the org's transactional database. DMOs appear to the platform as special objects with the `__dlm` suffix that you can query (with limitations) but that don't use org data storage like standard objects do.
- The home org can ingest from **itself** and from **other Salesforce orgs** through the CRM connector. That is how your 2-org integration worked.
- Data Cloud also creates a **tenant** with its own tenant-specific endpoint, used by the Ingestion API, Query API and others. (The endpoint format, a hashed hostname under a `c360a.salesforce.com` domain, may change, so verify in current docs.)

```
            ┌──────────────────────────── Home Org (Data Cloud org) ───────────────────────────┐
            │  Setup / Metadata / Permission Sets / Flow / Apex / Lightning                    │
            │                                                                                  │
            │   ┌───────────── Data Cloud tenant (lakehouse on Hyperforce) ─────────────┐      │
CRM Org B ──┼──►│  DSO ─► DLO ─► DMO ─► Identity Resolution ─► Unified profiles          │      │
Ext. APIs ──┼──►│                    └► Calculated / Streaming Insights ─► Segments      │      │
S3 / GCS ───┼──►│                    └► Data Actions / DC-triggered Flows / Activations │──────┼──► Targets
Snowflake ◄─┼──►│  (Zero Copy federation & sharing)                                       │      │
            │   └────────────────────────────────────────────────────────────────────────┘      │
            └──────────────────────────────────────────────────────────────────────────────────┘
```

---

### Q6. Name the main objects/artifacts you work with in Data Cloud. 🟢

**Answer (in roughly the order data flows through them):**

| Artifact | What it is |
|---|---|
| **Data Source / Connector** | Connection to a system (CRM org, S3, Ingestion API, etc.) |
| **Data Stream** | Configuration that ingests one source object into Data Cloud on a schedule or in streaming mode |
| **DSO** (Data Source Object) | Staging representation of the raw source data in its original format |
| **DLO** (Data Lake Object, `__dll`) | Storage container in the lake: typed, with a primary key, the persisted version of the stream's data |
| **DMO** (Data Model Object, `__dlm`) | Harmonized, canonical view over one or more DLOs via field mappings, e.g. Individual or Contact Point Email |
| **Data Transform** | Batch or streaming processing from DLOs to DLOs |
| **Identity Resolution Ruleset** | Match and reconciliation rules that produce Unified Individual/Account objects |
| **Calculated Insight** (`__cio`) | SQL-defined metrics and dimensions computed in batch |
| **Streaming Insight** | Windowed, near-real-time aggregations over engagement data |
| **Segment** | Filtered audience on a target entity, e.g. Unified Individual |
| **Activation / Activation Target** | Publishing segment members to a destination |
| **Data Action / Data Action Target** | Event-driven outbound signal: Platform Event, Webhook or Marketing Cloud |
| **Data Graph** | Precomputed, denormalized JSON view of related DMOs for low-latency lookups and AI grounding |
| **Data Space** | Logical partition of data and metadata |
| **Data Kit** | Packaging container for Data Cloud metadata |

---

### Q7. What are the suffixes for Data Cloud object API names? 🟢

**Answer:**
- `__dll`: Data Lake Object
- `__dlm`: Data Model Object
- `__cio`: Calculated Insight Object
- Standard DMO and field API names carry the `ssot__` namespace prefix, e.g. `ssot__Individual__dlm` and `ssot__FirstName__c`.
- Custom DMOs and custom fields on DMOs have **no** `ssot__` prefix, e.g. `Enrollment_Record__dlm`.
- Unified objects and link objects are generated per identity resolution ruleset. Their exact names depend on the ruleset, e.g. `UnifiedIndividual__dlm` for the default plus ruleset-specific variants. **(Verify generated names in your org's Data Explorer.)**

**Follow-up:** *"Where do you look up the API names?"* In **Data Explorer**, the object's detail page in Data Cloud Setup / Data Model tab, or **Query Editor** (Query Workspace).

---

### Q8. Who are the typical personas in a Data Cloud implementation, and where does a developer fit? 🟡

**Answer:**
- **Data Cloud Admin / Architect:** sets up connectors, data spaces, the model, identity resolution and permissions.
- **Data-aware specialist / data engineer:** builds data streams, mappings, transforms and calculated insights.
- **Marketer:** segments and activations.
- **Developer:** works on:
  - **Ingestion API** integrations (Connected App, OAuth token exchange, schema YAML, streaming/bulk jobs)
  - **Apex** reading Data Cloud via `ConnectApi.CdpQuery` or SOQL on `__dlm`
  - **Data Cloud-triggered Flows** and invocable Apex, **Data Actions** consumers (Platform Event triggers, webhook receivers)
  - LWC that shows Data Cloud data, **Query API** integrations, **DevOps** (Data Kits, packaging, sandbox promotion)
  - Debugging data quality and relationship issues across the pipeline

**Interview angle:** Your project sits at the developer/architect boundary. You designed the pipeline (DLO/DMO/transform modeling) **and** built the automation (Data Actions plus Flows) that pushed related records back into a CRM org with parent-child integrity. Say that clearly.

---

## Section B — Architecture

### Q9. Describe the Data Cloud architecture at a high level. 🟡

**Answer:**
Data Cloud runs on **Hyperforce**, Salesforce's public-cloud infrastructure, and uses a **lakehouse** architecture:

- **Storage layer:** data is stored in open, columnar formats on cloud object storage. Salesforce has publicly said the lakehouse uses **Apache Parquet** files with **Apache Iceberg** table format metadata. This open format is what makes Zero Copy sharing with Snowflake, Databricks and others possible.
- **Metadata layer:** DLO/DMO definitions, mappings, relationships and data spaces are stored as Salesforce metadata, so they deploy with Data Kits and packages.
- **Processing layer:** batch engines for ingestion, transforms, identity resolution, calculated insights and segmentation; streaming engines for streaming ingestion, streaming transforms and streaming insights.
- **Serving/real-time layer:** low-latency stores for Data Graphs (including real-time data graphs), profile lookups and real-time segments.
- **Access layer:** Query API (SQL), Profile API, Connect REST, Apex (`ConnectApi.CdpQuery`, SOQL on DMOs), Flows, Lightning components and BI connectors.

```
  Sources ─► [Ingestion: batch | streaming | Zero Copy federation]
               │
               ▼
      ┌──────────────── Lakehouse (Parquet + Iceberg on Hyperforce) ─────────────────┐
      │ DLOs (raw, typed) ─► DMOs (harmonized) ─► Unified objects (ID resolution)    │
      │        ▲ transforms          │                                            │
      │        └──────────── Calculated Insights / Segments / Vector indexes      │
      └───────────────────────────────────────────────────────────────────────────┘
               │
               ▼
  [Serving: Query API, Data Graphs, Profile API, Apex, Flows, Activations, Data Actions, Agentforce]
```

**Follow-up:** *"Why does a lakehouse matter to me as a developer?"*
- Queries are analytical (SQL over large columnar tables). They are not row-level OLTP lookups, so latency and consistency differ from SOQL on standard objects.
- No DML on DMOs from Apex. Data enters through streams, the Ingestion API or transforms.
- Freshness depends on pipeline schedules.

---

### Q10. What is Hyperforce and why does it matter for Data Cloud? 🟢

**Answer:**
Hyperforce is Salesforce's re-architected infrastructure that runs on public cloud providers (AWS and others). For Data Cloud it means:
- Elastic compute and storage for high-volume processing
- **Data residency** options (regional deployments)
- Data Cloud generally requires the home org to be on Hyperforce (or that the Data Cloud tenant be provisioned in a Hyperforce region) **(verify current provisioning requirements)**

---

### Q11. What is a "lakehouse" and how does it differ from a data lake or a warehouse? 🟡

**Answer:**
- **Data lake:** cheap object storage holding raw files. Flexible, but weak on schema, transactions and governance.
- **Data warehouse:** structured, schema-on-write, strong SQL performance. Usually proprietary storage and more expensive at scale.
- **Lakehouse:** combines the two. Data sits in open file formats (Parquet) on object storage, with a **table format** (Iceberg) that adds schemas, ACID-like transactions, snapshots and metadata, so warehouse-style SQL engines can query it efficiently.

Data Cloud's DLOs are lakehouse tables. DMOs are a logical, mapped layer over them.

---

### Q12. Does a DMO physically store data? 🔴

**Answer:**
Treat DMOs as a **harmonized, mapped layer over DLOs**. You map one or more DLOs to a DMO, and queries against the DMO resolve to the mapped DLO data. Identity resolution outputs (Unified objects, link objects) and Calculated Insights **are** materialized results produced by processing jobs.

Salesforce's internal storage and optimization details aren't fully documented publicly. The safe interview answer is: *"Conceptually, DLOs hold the data and DMOs are the canonical model mapped onto them, so one DMO can unify several DLOs. Some processing outputs, like unified profiles and insights, are materialized by jobs."* **(Don't claim specific internal implementation details.)**

---

### Q13. Where does Data Cloud sit relative to MuleSoft, Tableau and Agentforce? 🟡

**Answer:**
- **MuleSoft:** integration and API layer. It can feed Data Cloud (MuleSoft connector or Ingestion API calls from Mule flows) and orchestrate system-to-system processes. Data Cloud is not an integration bus.
- **Tableau / CRM Analytics:** visualization of Data Cloud data, through connectors or direct query.
- **Agentforce / Prompt Builder:** consume Data Cloud for **grounding**: DMO data, data graphs, retrievers over vector/hybrid search indexes. Agentforce depends heavily on Data Cloud. Many Agentforce features require Data Cloud to be provisioned **(verify which Agentforce features require Data Cloud in your edition)**.
- **Marketing Cloud:** major activation target and data source.

---

### Q14. What is a Data Cloud "tenant" and what is the tenant endpoint used for? 🟡

**Answer:**
When Data Cloud is provisioned, a tenant is created and associated with the home org. The **tenant-specific endpoint** is used for:
- Ingestion API calls (streaming and bulk)
- Query API (Data Cloud-native query endpoints)
- Other Data Cloud-native APIs (profile, insights)

You get it from **Data Cloud Setup → Home** or from the `instance_url` returned by the **Data Cloud token exchange** (`/services/a360/token`). Some APIs are also exposed through the core org's Connect REST API (`/services/data/vXX.X/ssot/...`), which uses the normal org access token. **(Verify which endpoint style your target API uses in the current API reference.)**

---

### Q15. What is the difference between "batch" and "streaming" processing paths in Data Cloud? 🟡

**Answer:**

| | Batch | Streaming |
|---|---|---|
| Ingestion | Scheduled data streams (cloud storage, CRM full/incremental refresh), Bulk Ingestion API | Streaming Ingestion API, Web/Mobile SDK, some near-real-time connector paths |
| Transforms | Batch Data Transforms (visual builder, many inputs, joins, aggregations) | Streaming Data Transforms (SQL, row-level, near-real-time) |
| Insights | Calculated Insights (scheduled) | Streaming Insights (time windows) |
| Typical latency | Minutes to hours | Seconds to minutes ("near real time") |
| Typical consumers | Segments, Copy Fields, BI | Data Actions, real-time personalization |

"Streaming" in Data Cloud means **near-real-time micro-batches** (for the Ingestion API, Salesforce documents processing roughly every few minutes). It is not sub-second. Real-time data graphs and real-time segments are a separate, lower-latency layer. **(Verify current latency guidance.)**

---

### Q16. How is security enforced in Data Cloud? 🟡

**Answer:**
- **Permission sets** (Data Cloud Admin, Marketing Manager, Data Aware Specialist, User, etc.) control feature access. See file 05.
- **Data spaces** restrict which data and metadata a user sees. Users are granted data-space access through permission sets.
- **Object/field-level access** on DMOs for platform features (e.g., SOQL on DMOs and Copy Fields) follows the platform permission model **(verify specifics for DMO FLS in current docs)**.
- **Data Cloud encryption:** data is encrypted at rest by default. Customer-managed keys (BYOK) are offered for Data Cloud through Shield/Data Cloud encryption **(verify edition/licensing)**.
- **Consent and policy:** the Consent data model (Contact Point Consent, Data Use Purpose) and policy-based governance/tagging features in newer releases **(verify current naming)**.
- **Connected App / External Client App** scopes control API access, e.g. `cdp_ingest_api` and `cdp_query_api`.

---

### Q17. What is the "Customer 360 Data Model"? 🟢

**Answer:**
It is the **standard canonical data model** that Data Cloud provides as a set of standard DMOs with the `ssot__` prefix: Individual, Account, Contact Point Email/Phone/Address/App/Social, Party Identification, Sales Order, Engagement objects, Case, Product, and more. Mapping source data into it gives every downstream feature a common schema: identity resolution, segmentation, insights, activations and Agentforce. Details are in file 02.

---

### Q18. Can you modify standard DMOs? 🟡

**Answer:**
You **can add custom fields** to standard DMOs. You can't delete standard fields or change their types. You can also create entirely **custom DMOs**. Best practice is to map to standard DMOs wherever semantics match, because identity resolution and many features (contact points, consent, activation) depend on specific standard DMOs.

---

## Section C — The data lifecycle

### Q19. Walk me through the Data Cloud data lifecycle end to end. 🟢

**Answer:**

```mermaid
flowchart LR
    A[Connect<br/>connectors, data sources] --> B[Ingest<br/>data streams → DSO → DLO]
    B --> C[Harmonize<br/>map DLO → DMO,<br/>transforms]
    C --> D[Unify<br/>identity resolution →<br/>Unified Individual/Account]
    D --> E[Analyze<br/>Calculated & Streaming<br/>Insights, Query, BI]
    E --> F[Act<br/>Segments/Activations,<br/>Data Actions, Flows,<br/>Copy Fields, Agentforce]
```

1. **Connect:** configure connectors, e.g. Salesforce CRM connector for both orgs, S3 bucket, Ingestion API connector with schema.
2. **Ingest:** create **data streams**. Each picks a source object, a **category** (Profile/Engagement/Other), a **primary key**, optional **formula fields**, and a refresh mode. Data lands in a **DLO**.
3. **Harmonize:** **map** DLO fields to DMO fields and define **DMO relationships**. Use **Data Transforms** to clean, join, denormalize or reshape data before mapping.
4. **Unify:** run **identity resolution** rulesets (match plus reconciliation) to produce **Unified Individual** / **Unified Account** and **link** objects.
5. **Analyze:** **Calculated Insights** (SQL), **Streaming Insights**, Query Editor/Query API, Tableau/CRM Analytics.
6. **Act:** **Segments plus activations**, **Data Actions** (Platform Event/Webhook/MC), **Data Cloud-triggered Flows**, **Copy Fields** / related lists in CRM, and **Agentforce grounding**.

**Tie to your project:** "In my project, *Act* meant pushing harmonized, related records into the second org with Data Actions and Data Cloud-triggered Flows while keeping parent-child and lookup relationships intact."

---

### Q20. Is identity resolution mandatory? 🟡

**Answer:**
No. You can ingest, map, transform, query, build calculated insights on DMOs and trigger Flows without it. Identity resolution is needed when you want **unified profiles**, e.g. segmenting on Unified Individual or deduplicating people across sources. In an org-to-org data movement project like yours, you may rely mainly on **source keys and key qualifiers** rather than unified profiles. Unification is often added later for analytics.

---

### Q21. In what order must things be set up (dependencies)? 🟡

**Answer:**
1. Provision Data Cloud and assign permission sets. (Optionally set up data spaces first; the default data space exists.)
2. Configure connectors / data sources.
3. Create data streams → DLOs.
4. Map DLO → DMO (data space–specific) and define relationships.
5. (Optional) Data Transforms. These need source DLOs, and their output DLOs must then be mapped.
6. Identity resolution. This needs Individual plus contact point/party identification DMOs mapped.
7. Calculated Insights. Their SQL references DMOs, so mappings must exist.
8. Segments → Activation targets → Activations.
9. Data Action targets → Data Actions, Data Cloud-triggered Flows.

**Gotcha:** you can't delete a DLO that is mapped or used by downstream objects. You have to work backward: remove the activation, then the segment, the insight and the mapping, and then delete the stream/DLO.

---

### Q22. How do "full refresh" and "incremental" ingestion differ? 🟡

**Answer:**
- **Full refresh:** the entire source dataset is re-read and **replaces** the DLO contents. This is how hard deletes in the source disappear in file-based sources. Costs more credits and time.
- **Incremental / upsert:** only new or changed rows are processed, matched on the **primary key**. Cheaper and faster, but deletes need separate handling: CRM connector delete detection, Ingestion API delete endpoints, or a soft-delete flag.
- Cloud storage streams typically let you choose **Upsert** vs **Full Refresh** as the refresh mode. The CRM connector manages incremental sync and periodic full refreshes itself **(verify the current schedule)**.

---

### Q23. What is the difference between Data Cloud data freshness and CRM data freshness? Why does it matter? 🟡

**Answer:**
CRM data is transactional and immediately consistent within the org. Data Cloud data goes through stages, each with its own schedule: ingestion, mapping, transforms, identity resolution, insights and segments. A record updated in CRM may take minutes or more to show in a DMO, longer in a unified profile, and longer still in a calculated insight.

**Design implication:** don't build synchronous UX that writes to CRM and immediately expects to read the result from Data Cloud. Design for **eventual consistency**: Flows triggered on DMO changes, idempotent upserts, retries.

---

### Q24. What is a "data source object (DSO)"? 🟡

**Answer:**
The DSO is the **raw, as-ingested representation** of a source object. It is an intermediate staging layer in the source's native format before data is persisted to the DLO. You don't normally query DSOs. They show up in the architecture diagrams and the exam. The sequence is **Source → DSO → DLO → DMO**. File 02 covers this in depth.

---

## Section D — Data Streams

### Q25. What is a Data Stream and what do you configure when you create one? 🟢

**Answer:**
A data stream is the ingestion job definition for **one source object**. Configuration:

1. **Connector/source:** e.g. Salesforce CRM (which org), S3, Ingestion API, Marketing Cloud.
2. **Object:** e.g. `Contact`, `hed__Course_Enrollment__c`, or a file pattern.
3. **Category:** **Profile**, **Engagement** or **Other**. **Immutable once created.**
4. **Primary key:** a unique field. If none exists, create a formula field (e.g., concatenation or UUID).
5. **Event time field:** **required for Engagement** category.
6. **Record modified field** (optional but recommended): used for ordering updates.
7. **Fields:** include/exclude, data types, **formula fields**.
8. **Data space:** where the DLO and mappings live.
9. **Refresh schedule / mode** for non-CRM sources: full refresh vs upsert, frequency.
10. Then **map** to DMOs.

---

### Q26. What are the three data stream categories and why do they matter? 🟢

**Answer:**

| Category | Meaning | Examples | Special rules |
|---|---|---|---|
| **Profile** | Who: entities that describe people/accounts | Contact, Lead, Student, Account | Used for identity resolution and segment targets |
| **Engagement** | What happened when: time-series events | Email opens, web visits, LMS logins, orders (often) | **Requires an event time (date-time) field**. Supports time-based segmentation and streaming insights. Typically immutable events |
| **Other** | Everything else: reference/lookup data | Product catalog, course catalog, term definitions | No event-time requirement |

**Why it matters:**
- The DLO category must be **compatible with the DMO category** it maps to. A DMO takes its category from the first DLO mapped to it **(verify current rule)**, and Profile DLOs map to Profile DMOs, etc.
- Category is **set at creation and cannot be changed**. Picking the wrong one means recreating the stream.
- Engagement data is partitioned and queried by event time, which matters for performance and some segment filters.

**Gotcha:** Education Cloud records such as Course Connection/enrollment are *transactional*. Whether you model them as Engagement (if they have a meaningful event timestamp and you want time-based filters) or Other (if they are updatable reference-like entities) is a design decision. If records get **updated** over time (status changes), "Other" or "Profile" is usually safer than Engagement. Be ready to defend your choice.

---

### Q27. What happens if the source has no unique primary key? 🟡

**Answer:**
Create a **formula field** in the data stream to build one, e.g. concatenate several fields, or use a UUID formula function for append-only data **(verify the available formula functions)**. A composite key such as `SourceOrgId + '_' + RecordId` is also how you avoid collisions when two orgs can produce the same key. In practice Salesforce 18-char IDs are globally unique across orgs, but the **key qualifier** pattern (file 02) is still the documented approach for distinguishing sources.

```text
// Data stream formula field example (conceptual syntax)
CONCAT(sourceField['OrgCode'], "_", sourceField['Id'])
```
**(The data stream formula expression language has its own function library, separate from Salesforce formula syntax. Verify exact syntax in the "Formula Field" docs.)**

---

### Q28. What are formula fields in data streams used for? 🟡

**Answer:**
They are **derived fields computed at ingestion time** and stored on the DLO:
- Build primary keys or composite keys
- Add a **source identifier / key qualifier** constant, e.g. `"ORG_A"`
- Normalize values: trim, upper/lower case, date parsing
- Derive flags, e.g. `IF(status == "Withdrawn", true, false)`
- Split or concatenate names

They are cheaper and simpler than a transform for row-level, single-object logic. For **joins or aggregations** across objects, use a **Data Transform**.

---

### Q29. Can you change a data stream after creation? 🟡

**Answer:**
- **Can:** add new fields (including formula fields), change the schedule, add or edit mappings, and in many cases refresh to pick up new source fields.
- **Cannot (generally):** change the category or primary key, or change the data type of an existing field. These usually require deleting and recreating the stream and DLO, which means removing downstream dependencies first.
**(Verify current editability, because Salesforce has been relaxing some restrictions.)**

---

### Q30. How do you monitor a data stream? 🟢

**Answer:**
- **Data Streams tab:** last run status, records processed and failed, last refresh time.
- **Data Explorer / Query Editor:** check row counts in the DLO and DMO.
- **Data stream refresh history:** per-run detail.
- For the Ingestion API, bulk job status via `GET /api/v1/ingest/jobs/{jobId}`.
- Monitoring/consumption pages in Data Cloud Setup show credit consumption.
- Newer releases added more monitoring and alerting features **(verify names in current docs)**.

---

### Q31. What is the "record modified date" / sequence field on a stream, and why does it matter? 🔴

**Answer:**
When updates can arrive out of order (common with streaming APIs and multi-source sync), Data Cloud needs to know which version of a row is newest. The **record modified field** (e.g. `LastModifiedDate`) is used so an older update doesn't overwrite a newer one. Without it, the last processed write wins, and that may not be the latest business change. In multi-org pipelines this is a real source of "the value flipped back" bugs.

---

### Q32. How are data stream deletes handled? 🔴

**Answer:**

| Source type | Delete behavior |
|---|---|
| **Salesforce CRM connector** | Detects record deletions from the source org and removes them from the DLO during sync **(verify the latency and whether hard deletes are captured in all cases, e.g. after the recycle bin is emptied)** |
| **Cloud storage, full refresh** | Rows missing from the new file disappear |
| **Cloud storage, upsert** | Deletes are not inferred. Use a delete file pattern if supported, a soft-delete flag column, or periodic full refresh **(verify whether delete files are supported for your connector)** |
| **Ingestion API, streaming** | `DELETE` request with record IDs |
| **Ingestion API, bulk** | Job with `"operation": "delete"` and a CSV of primary keys |

Downstream, deletes in a DLO propagate to mapped DMOs. Identity resolution and insights reflect them on their next run. **Data Cloud-triggered Flows and Data Actions do not necessarily fire on deletes** (verify), so for downstream CRM cleanup a **soft-delete pattern** (e.g., an `IsDeleted` / `Status = 'Deleted'` field that is updated, and therefore triggers a change) is often more reliable.

---

## Section E — Connectors

### Q33. What connector types does Data Cloud support? 🟢

**Answer (categories; the exact list grows every release):**
- **Salesforce apps:** Salesforce CRM (Sales, Service, Education Cloud, Industries, any standard/custom object), **Marketing Cloud Engagement**, **Marketing Cloud Personalization**, **Marketing Cloud Account Engagement** (Pardot) **(verify)**, **B2C Commerce**, Loyalty, Omnichannel Inventory, etc.
- **Cloud storage:** **Amazon S3**, **Google Cloud Storage**, **Azure Blob/ADLS**, SFTP.
- **APIs and SDKs:** **Ingestion API** (streaming and bulk), **Web SDK / Mobile SDK** (engagement events).
- **MuleSoft:** MuleSoft Anypoint connector for Data Cloud.
- **Zero Copy / external data platforms:** Snowflake, Databricks, Google BigQuery, Amazon Redshift (federation and sharing), plus others added over time.
- **Other prebuilt connectors** for third-party systems (the connector catalog has expanded significantly) **(verify the current catalog)**.

---

### Q34. How does the Salesforce CRM connector work? 🟡

**Answer:**
- Connects Data Cloud to the **home org** automatically and to **external Salesforce orgs** via a **login-based connection** that authorizes an integration user in the source org.
- You pick objects (standard or custom) and fields. Starter **data bundles** exist for common clouds, e.g. Sales and Service: prebuilt streams plus mappings to standard DMOs.
- Ingestion is **incremental with periodic full refresh** by default, managed by Salesforce. Newer releases support near-real-time sync for CRM data streams **(verify current frequency and which objects qualify)**.
- Respects the **source user's permissions**. The connector's integration user needs read access (object + FLS) to everything you ingest. A missing FLS is a common cause of "field not found / null values".
- **Formula fields** in the source org can be ingested, but formulas that depend on related records may not trigger change detection when the parent changes. That means stale values. Recompute in Data Cloud instead.

**Tie to your project:** "Both Education Cloud orgs were connected through the CRM connector: one as the home org and one as an external org. I selected 15+ standard and custom objects, created streams per object, and made sure the integration user had FLS on every lookup field. Lookups are just ID fields, and if they're not visible you lose the relationship."

---

### Q35. What permissions does the CRM connector need in the source org? 🟡

**Answer:**
- A user with **API Enabled** and **read access + FLS** to all ingested objects and fields. Commonly a dedicated **integration user**.
- Data Cloud setup in the home org needs the Data Cloud Admin permission set.
- For external orgs, the authorizing user needs to be able to authorize the connection, which requires admin-level rights in that org **(verify the exact required permissions in current docs, e.g. "Data Cloud Salesforce Connector" permission set in the source org)**.

---

### Q36. How does the Marketing Cloud (Engagement) connector work? 🟡

**Answer:**
- Connects a Marketing Cloud Engagement account (business units) to Data Cloud.
- Ingests **email/SMS/push engagement data** (sends, opens, clicks, bounces, unsubscribes) via starter bundles, plus **Data Extensions** that you select.
- Marketing Cloud is also an **activation target**: segments are published as shared/sendable Data Extensions. It is also a **Data Action target** that triggers journeys.
- Requires an installed package / API integration in Marketing Cloud and BU selection **(verify setup specifics)**.

---

### Q37. Explain the Ingestion API. When do you use streaming vs bulk? 🟡

**Answer:**
The Ingestion API is a REST API for pushing data from **any external system** into Data Cloud.

| | Streaming | Bulk |
|---|---|---|
| Pattern | Small JSON payloads, frequent | Large CSV files, scheduled |
| Endpoint | `POST /api/v1/ingest/sources/{connector}/{object}` | Job lifecycle: create job → upload CSV batches → close job (`UploadComplete`) → poll |
| Payload | JSON `{"data": [ {...}, {...} ]}` | CSV |
| Latency | Near real time: processed in micro-batches, roughly every few minutes **(verify)** | Depends on job processing |
| Use case | Events, record changes from apps | Initial loads, nightly syncs, backfills |
| Deletes | `DELETE` with ids | Job with `operation: delete` |
| Limits | Per-request payload size limit (200 KB documented historically) **(verify)** | Per-file size limit (150 MB documented historically), limited concurrent jobs **(verify)** |

Setup steps:
1. Create an **Ingestion API connector** in Data Cloud Setup.
2. Upload an **OpenAPI 3.0 YAML schema** describing the objects and fields.
3. Create **data streams** from that connector (one per object), choosing category and primary key.
4. Create a **Connected App** (or External Client App) with OAuth scopes including `cdp_ingest_api` (plus `api` and `refresh_token` as needed), typically using **JWT bearer flow** for server-to-server.
5. Get a Salesforce access token, then **exchange it** for a Data Cloud token at `/services/a360/token`.
6. Call the tenant endpoint.

Full code is in file 05.

---

### Q38. What does an Ingestion API schema look like? 🟡

**Answer (OpenAPI 3.0 YAML, simplified):**
```yaml
openapi: 3.0.3
components:
  schemas:
    lms_event:
      type: object
      properties:
        event_id:
          type: string
        student_external_id:
          type: string
        course_code:
          type: string
        event_type:
          type: string
        event_ts:
          type: string
          format: date-time
        duration_seconds:
          type: number
    student:
      type: object
      properties:
        student_external_id:
          type: string
        email:
          type: string
          format: email
        first_name:
          type: string
        last_name:
          type: string
        updated_at:
          type: string
          format: date-time
```
Rules to remember:
- Each schema under `components.schemas` becomes an **object** that you can create a data stream for.
- Supported formats are limited: string, number, boolean, date, date-time, email, phone, url, etc. **(verify the exact supported list)**.
- Schemas can be extended with **new fields** later. Removing or retyping fields is restricted.

---

### Q39. How does cloud storage ingestion (S3/GCS/Azure) work? 🟢

**Answer:**
- Create a **connection** with credentials (e.g., S3 access key/secret or IAM role-based auth **(verify supported auth methods)**), a bucket and a path.
- Create a data stream with a **file name pattern** (wildcards), file type (CSV; Parquet is supported for some connectors **(verify)**), and refresh mode (**Upsert** or **Full Refresh**) plus a schedule.
- Files must have a header row, and data types are inferred or configured.
- Good for batch feeds from legacy systems and data exports.

---

### Q40. What is the MuleSoft connector's role? 🟡

**Answer:**
MuleSoft Anypoint has a **Data Cloud connector** that wraps the Ingestion API (streaming and bulk), Query and other operations in Mule flows. Use it when:
- The source requires complex orchestration, protocol conversion or legacy system access (SAP, mainframes, on-prem databases).
- You already run MuleSoft as the enterprise integration layer, so retries, DLQ and monitoring are centralized.
- You need to fan data out to Data Cloud **and** other systems.

**Positioning:** MuleSoft moves data. Data Cloud stores, harmonizes, unifies and activates it. They complement each other.

---

### Q41. What are the Web SDK and Mobile SDK used for? 🟡

**Answer:**
They capture **behavioral engagement events** (page views, clicks, cart and product interactions, custom events) from websites and apps and stream them to Data Cloud. You configure a **website connector** with a **sitemap** (JavaScript that maps page events to the event schema) and an **event schema**. Common for personalization and real-time segments. **(Some branding: "Salesforce Interactions SDK". Verify current naming.)**

---

### Q42. Can Data Cloud ingest from another Data Cloud org or share between orgs? 🔴

**Answer:**
There are org-to-org patterns, e.g. **Data Cloud One** (announced 2025), which lets a single Data Cloud instance serve multiple "companion" Salesforce orgs **(verify availability, naming and licensing)**. Data can also be shared out via Zero Copy sharing targets. For your project's design, the CRM connector to multiple orgs is the established pattern. If asked, say "I'm aware Salesforce introduced capabilities for connecting multiple orgs to one Data Cloud instance more natively; for my implementation we used the CRM connector to bring both orgs' data into one Data Cloud home org."

---

### Q43. What is a "starter data bundle"? 🟢

**Answer:**
A prebuilt package of **data streams plus DMO mappings** for a standard source, e.g. Sales Cloud bundle (Account, Contact, Lead, Opportunity...), Service Cloud bundle (Case...), and Marketing Cloud email engagement bundles. They speed up setup and map to the standard model correctly. You can extend the mappings afterward.

---

### Q44. A source system can only send data once a day via SFTP CSV. Another sends events in real time. How do you design ingestion? 🟡

**Answer:**
- **Nightly CSV:** SFTP or S3 connector data stream with **upsert** mode on a daily schedule. If the source can't send deletes, use a **full refresh** or a soft-delete column.
- **Real-time events:** **Streaming Ingestion API** (directly or via MuleSoft) as an **Engagement** stream with an event-time field.
- Map both to DMOs with shared keys, e.g. a student external ID, so identity resolution and insights can relate them.
- Downstream: streaming insights or Data Actions on the real-time stream, and calculated insights after the nightly load.

---

## Section F — Zero Copy / Data Federation

### Q45. What is Zero Copy? 🟢

**Answer:**
Zero Copy is Salesforce's term for **using data across Data Cloud and external data platforms without ETL-copying it**. There are two directions:

1. **Zero Copy data federation (into Data Cloud).** Data Cloud queries data in **Snowflake, Databricks, Google BigQuery, Amazon Redshift** (and other supported sources) **in place**. The external tables show up as DLOs (external DLOs) that can be mapped to DMOs and used in segments, insights and so on.
   - **Live query:** each query goes to the external system.
   - **Acceleration/caching:** Data Cloud caches a copy on a schedule for performance. Technically that is a cached copy.
   - **File federation:** reading open-format (Iceberg) tables directly from the partner's storage **(verify the current support matrix)**.
2. **Zero Copy data sharing (out of Data Cloud).** Data Cloud exposes DLOs, DMOs and calculated insights to Snowflake, Databricks, BigQuery and Redshift, where they can be queried without exporting files. This is possible because the lakehouse uses open formats.

---

### Q46. When would you choose federation over ingestion? 🟡

**Answer:**

| Choose **federation** when | Choose **ingestion** when |
|---|---|
| Data is large, already curated in the warehouse, and the warehouse is the source of truth | You need streaming/real-time processing (streaming insights, data actions) |
| You want to avoid duplicate storage and governance overhead | The source can't serve queries efficiently or reliably |
| Data residency or policy requires it to stay put | You need features that require ingested data **(verify feature support for external DLOs: identity resolution, streaming, etc.)** |
| Freshness needs to match the warehouse | You need predictable performance without depending on the external system |

**Trade-offs:** federated queries consume compute **on both sides** (warehouse credits plus Data Cloud credits), latency depends on the external system, and not every Data Cloud feature fully supports federated objects. Always verify the feature matrix.

---

### Q47. What does "acceleration" mean for federated data? 🔴

**Answer:**
For federated DLOs, you can enable **acceleration**, which periodically caches the external data inside Data Cloud so downstream processes (segmentation, identity resolution, insights) don't hit the external system on every query. It trades freshness and storage for performance. Without acceleration, queries are **live**. **(Verify current options and refresh intervals.)**

---

### Q48. How is Zero Copy sharing to Snowflake set up conceptually? 🔴

**Answer:**
1. Create a **data share target** for Snowflake (account details, authentication).
2. Create a **data share** in Data Cloud and select DLOs, DMOs and calculated insights.
3. Link the share to the target.
4. In Snowflake, the shared objects appear (e.g., as a database or schema) and can be queried with SQL.
Data stays in Data Cloud storage, and Snowflake reads it through the sharing mechanism. **(Exact steps differ per platform. Verify.)**

---

### Q49. Does Zero Copy mean "no cost"? 🟡

**Answer:**
No. "Zero copy" refers to **no ETL data duplication**. Queries still consume **Data Cloud credits** (federated query/acceleration usage types) and **compute on the partner side** (warehouse credits). Security, network and governance setup is still required.

---

### Q50. What are the governance considerations for Zero Copy? 🟡

**Answer:**
- Least-privilege credentials for the external connection (dedicated role/warehouse in Snowflake, service principal in Databricks).
- Shared objects should exclude sensitive fields unless needed. Respect data spaces.
- Network: IP allowlisting and private connectivity options **(verify, e.g. AWS PrivateLink availability)**.
- Consent: federated profile data still needs consent handling in Data Cloud's model if used for activation.

---

### Q51. Name the main Zero Copy partners. 🟢

**Answer:**
**Snowflake, Databricks, Google BigQuery and Amazon Redshift** are the headline partners. Salesforce has added others over time (e.g., Microsoft-related offerings, Teradata) **(verify the current list)**.

---

## Section G — Data Spaces

### Q52. What is a data space? 🟢

**Answer:**
A data space is a **logical partition** in Data Cloud that separates data, metadata and processes by **brand, region, department or business unit**, within one Data Cloud instance. Each data space has its own:
- DMO mappings (the same DLO can be mapped in multiple data spaces, with filters)
- Identity resolution rulesets
- Calculated insights, segments, activations
- Data actions **(verify per-feature scoping)**

Every org has a **default** data space. Additional data spaces require appropriate licensing **(verify)**.

---

### Q53. How do data spaces control access? 🟡

**Answer:**
Users are granted access to specific data spaces through **permission sets** (each data space can be added to permission sets). A user without access to a data space can't see its segments, insights or data. It's similar to a hard partition, not row-level sharing.

---

### Q54. Can a DLO be shared across data spaces? Can you filter it? 🟡

**Answer:**
Yes. A data stream/DLO is created in a data space. You can **add it to other data spaces**, optionally with **data space filters** (row filters), so only certain rows are visible in that data space. Example: one `Student` DLO with a `Campus__c` field; the "North Campus" data space filter is `Campus__c = 'North'`.

---

### Q55. When would you use data spaces vs separate Data Cloud orgs? 🔴

**Answer:**
- **Data spaces:** same company, a need for **logical separation plus some sharing**, centralized admin, lower cost.
- **Separate Data Cloud instances:** strict legal or regulatory separation (different legal entities or residency regions), separate admin teams, very different data models.
- Multi-org CRM landscapes, like your two orgs, usually still use **one** Data Cloud instance with data spaces as needed. That avoids duplicate identity resolution and licensing.

---

### Q56. In your project, would you have used data spaces? 🟡

**Model answer (adapt):**
"We used the default data space, because the goal was to integrate both orgs' data into one harmonized model and move related records between them. If the two orgs had represented separate institutions with stricter separation, for example a university and an affiliated college with different data-sharing agreements, I would have used separate data spaces with filters on a source-org field and given each team's permission set access only to its data space."

---

## Section H — Licensing and credit consumption

### Q57. How is Data Cloud licensed? 🟡

**Answer (conceptual; specifics change):**
- **Consumption-based** pricing using **credits** (historically called "Data Services Credits"). Each operation type consumes credits at a rate defined in a **rate card / multiplier table**, typically per million rows processed or per unit of work.
- **Storage** is licensed separately (per TB).
- Add-ons: data spaces, Data Cloud for Marketing, Shield/encryption, etc.
- Salesforce has offered Data Cloud **provisioning with some free credits** for certain editions (e.g., Enterprise and above) to encourage adoption **(verify the current offer and amounts)**.
- Agentforce usage has its own consumption model (Flex Credits), separate from Data Cloud credits **(verify current packaging)**.

**Interview tip:** you aren't expected to quote prices. You are expected to know that **design choices affect consumption**.

---

### Q58. Which operations consume credits? 🟡

**Answer (typical usage types; verify the current rate card):**
- **Batch data pipeline:** batch ingestion (rows processed)
- **Streaming data pipeline:** streaming ingestion
- **Batch/streaming data transforms**
- **Data federation / data sharing** queries and acceleration
- **Unification (identity resolution)**, rows processed
- **Batch/streaming calculated insights**
- **Data queries** (Query API, segment counts, and so on)
- **Segmentation** and **activation**
- **Data actions**
- **Unstructured data processing / vector embedding / search** for RAG
- **Profile API / real-time** data graph usage

Streaming usage types typically have a **higher multiplier** than batch per million rows.

---

### Q59. How would you reduce credit consumption in a design? 🔴

**Answer:**
1. **Ingest only needed objects and fields.** Every row counts.
2. Prefer **incremental/upsert** over full refresh.
3. Use **batch** instead of streaming where real time isn't needed.
4. Push filtering **upstream**: filter at the source or in a stream filter before transforms.
5. Avoid redundant transforms (transform → transform → transform chains).
6. **Schedule calculated insights and segments** at business-appropriate frequencies (daily vs hourly).
7. Use **Zero Copy** for large warehouse datasets used occasionally, but watch query-volume costs.
8. Don't over-trigger Data Actions. Use conditions so only meaningful changes fire.
9. Monitor through the **consumption/usage** pages in Setup and digital wallet features **(verify current naming, e.g. "Digital Wallet")**.

---

### Q60. What is "Digital Wallet"? 🟡

**Answer:**
Salesforce introduced **Digital Wallet** as a consumption-tracking experience that shows credit balance and usage by usage type across consumption-based products (Data Cloud, Agentforce) **(verify current availability and naming)**. It is useful for spotting runaway pipelines.

---

### Q61. A pipeline unexpectedly burned through credits. How do you investigate? 🔴

**Answer:**
1. Check the consumption breakdown by **usage type** and date to see which category spiked.
2. Correlate with deployments: did someone switch a stream to full refresh, increase a schedule frequency, or add a streaming transform?
3. Look for **loops**: e.g. a Flow writes back to the CRM, the CRM connector re-ingests, the DMO changes, and the Flow fires again. A feedback loop like that multiplies processing.
4. Check segment refresh frequency and activations.
5. Fix the issue, add guardrails (Data Action conditions, change detection in flows), and document expected volumes.

**Tie to your project:** "A loop risk existed in my design, because writing into Org B could re-ingest into Data Cloud through the CRM connector. I prevented it by excluding records whose origin was Data Cloud (a source/origin marker field) from triggering outbound sync, and by only acting on changes to relevant fields."

---

## Section I — Data Kits, packaging and sandboxes

### Q62. What is a Data Kit? 🟡

**Answer:**
A **Data Kit** is a container that bundles **Data Cloud metadata**: data stream definitions (as templates), DLO/DMO definitions and mappings, calculated insights, identity resolution rulesets, data transforms, segments, etc. **(verify which component types are currently supported)**. It is used to:
- Deploy Data Cloud configuration **from sandbox to production** (via change sets, Metadata API/SFDX, or DevOps Center **(verify current support)**)
- **Package** Data Cloud features into **managed or unmanaged packages** for ISVs or reuse

After deploying a data kit, you usually need to **deploy/instantiate** its components in the target org, e.g. "create data streams from the data kit" and connect them to the target org's data sources.

---

### Q63. Why can't you deploy Data Cloud config with just a change set of DMOs? 🔴

**Answer:**
Data Cloud metadata has **environment-specific dependencies**: connections (credentials), source org IDs, data space assignments, and the **data** itself, which isn't moved. Data kits package the **definitions** as templates so the target org can bind them to its own connections. Some components were historically only deployable through data kits, not as standalone metadata **(verify the current Metadata API coverage)**.

---

### Q64. Are Data Cloud sandboxes supported? 🟡

**Answer:**
Yes. Salesforce added **Data Cloud support in sandboxes**: when a sandbox is created from a Data Cloud-enabled production org, a corresponding Data Cloud sandbox environment can be provisioned with the **metadata** (not the data) **(verify current behavior and supported sandbox types)**. Before that, teams used separate Data Cloud-enabled dev orgs. You need to reconfigure connections and re-ingest test data in the sandbox.

**Gotcha:** sandbox Data Cloud consumes credits too **(verify)**.

---

### Q65. Describe a CI/CD process for a Data Cloud project. 🔴

**Answer:**
1. Build in a sandbox or dev org with Data Cloud.
2. Add components to a **Data Kit**: streams, mappings, transforms, insights, rulesets.
3. Retrieve the data kit and related metadata (e.g., `DataPackageKitDefinition` and related types **(verify current metadata type names)**) with SFDX into source control.
4. Deploy core platform metadata (custom objects/fields, flows, Apex, permission sets) **plus** the data kit to the target org.
5. In the target org: create connections, **deploy data kit components** (create streams from the kit), map to the target's data space, and verify mappings.
6. Activate Data Cloud-triggered flows and data actions **after** data is flowing.
7. Run smoke tests with test records and verify via Query Editor.

**Order matters:** CRM custom fields used by streams must exist first, and the DMOs/mappings must exist before flows that reference DMO fields can be deployed.

---

### Q66. How did you deploy your project? 🟡

**Model answer (adapt honestly to what you actually did):**
"We built and tested in a sandbox pair. The core metadata (custom fields such as external ID fields for source IDs, Flows, Apex, permission sets) moved through our normal deployment pipeline. The Data Cloud side (streams, DMO mappings, transforms, data actions) was packaged in a Data Kit. In production we deployed the kit, connected the production orgs through the CRM connector, created the streams from the kit, validated mappings, and only activated the Data Cloud-triggered Flows and Data Actions after the initial ingestion completed and row counts reconciled. That ordering prevented flows from firing on a half-loaded dataset and creating orphan children."

---

## Section J — Positioning and comparison

### Q67. Data Cloud vs Salesforce Connect (External Objects)? 🟡

**Answer:**

| | Salesforce Connect | Data Cloud |
|---|---|---|
| Data movement | None: real-time query via OData/cross-org adapter | Ingested (or federated) into the lakehouse |
| Use case | View/edit a small number of external records in the UI | High-volume harmonization, unification, analytics, activation |
| Relationships | External lookups / indirect lookups | DMO relationships, identity resolution |
| Automation | Limited (no standard triggers on external objects; change events require special setup) | DC-triggered Flows, Data Actions, insights |
| Scale | Bounded by callouts and limits | Built for billions of rows |
| Cost | Per-connection licensing | Credits plus storage |

---

### Q68. Data Cloud vs Salesforce-to-Salesforce (S2S)? 🟡

**Answer:**
S2S is a **legacy** record-sharing feature between orgs. It is limited, hard to extend, and not recommended for new designs. Data Cloud provides harmonization, transformations, unification and event-driven actions across many orgs and systems. See file 06 for how to justify the choice in your project.

---

### Q69. Data Cloud vs MuleSoft for org-to-org sync? 🟡

**Answer:**
- **MuleSoft:** an integration platform. Excellent for **transactional, point-to-point or API-led** sync with complex orchestration, error handling and immediate consistency. You write and maintain the mapping and dedup logic.
- **Data Cloud:** a **data platform**. Best when you also need a **harmonized model, unification, analytics and activation**, and when near-real-time (not instantaneous) consistency is acceptable.
- Many enterprises use **both**: MuleSoft for system APIs, Data Cloud for unified data and insights.

---

### Q70. What is NOT a good use case for Data Cloud? 🟡

**Answer:**
- **Transactional writes** that require immediate consistency (e.g., payment posting, inventory reservation)
- A **replacement for the CRM database** or for application data that users edit in the UI
- Simple low-volume integrations that a Platform Event or REST callout handles well. Data Cloud would add cost and latency.
- Workloads needing complex OLTP joins with row-level locks

---

### Q71. What are common misconceptions about Data Cloud? 🟡

**Answer:**
1. "It's real time." Parts are near real time; many processes are scheduled batch.
2. "DMOs are like custom objects." You can't do DML on them, and SOQL support is limited.
3. "Zero Copy is free." It still consumes credits and warehouse compute.
4. "Identity resolution merges source records." It doesn't modify or merge source records. It creates **unified** records and **links**.
5. "Data Cloud writes back to CRM automatically." Write-back requires Flows, Copy Fields, Data Actions plus a consumer, or activations.

---

### Q72. What changed in Data Cloud recently that you'd mention in an interview? 🟡

**Answer (keep it high level and verify before speaking):**
- **Rebrand to Data 360** (Dreamforce 2025).
- Deeper **Agentforce** integration: data graphs, retrievers, vector/hybrid search over unstructured data.
- **Zero Copy** expansion: more partners and file federation.
- **Real-time** capabilities: real-time data graphs and segments.
- Developer/DevOps improvements: sandboxes, data kits, metadata support.
- Multi-org / "Data Cloud One" style capabilities **(verify)**.

**Tip:** check the latest release notes (Winter '27 is the current/next release cycle as of October 2026; verify) and pick **one or two** features you have actually read about. Interviewers can tell when a candidate is reciting names.

---

*Next: [02 — Data Modeling: DSO, DLO, DMO](./02-Data-Modeling-DLO-DMO.md)*
