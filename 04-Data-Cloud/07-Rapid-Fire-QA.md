# 07 — Rapid-Fire Q&A

> 100 short answers. Items marked **(verify)** are release-dependent: check current docs. Data Cloud is now Data 360.

---

### Q1. What is Data Cloud?
Salesforce's customer data platform: it ingests, harmonizes, unifies and activates data from many sources. Now branded Data 360 (2025).

### Q2. What is a Data Stream?
The configured ingestion of a source object into a Data Cloud DLO, with a refresh schedule/mode.

### Q3. What is a DLO?
Data Lake Object: storage for raw ingested data, mirroring the source schema. API suffix `__dll`.

### Q4. What is a DMO?
Data Model Object: the standardized (or custom) harmonized model. Suffix `__dlm`.

### Q5. What is a CIO?
Calculated Insight Object: the output of a Calculated Insight. Suffix `__cio`.

### Q6. DLO to DMO: how?
Field mapping between the DLO and DMO in the data stream/Data Mapping UI.

### Q7. What does `ssot__` mean?
The namespace of standard Data Cloud model objects and fields.

### Q8. What is a data space?
A logical partition of data and access within Data Cloud, used for separation (brand, region, business unit).

### Q9. What is the Individual DMO?
The standard DMO representing a person; the anchor for profile data.

### Q10. What are the data stream categories?
Profile, Engagement and Other. Engagement needs an event time field.

### Q11. Why does Engagement need an event time?
It partitions and orders events and drives time-based processing.

### Q12. What is the primary key in a stream?
The field(s) that uniquely identify a row; upserts match on it.

### Q13. Which connector pulls from a Salesforce org?
The Salesforce CRM connector (plus others, such as Ingestion API, S3, Snowflake, MuleSoft **verify the list**).

### Q14. What is the Ingestion API for?
Pushing data from non-Salesforce systems via REST (streaming or bulk).

### Q15. Streaming vs bulk ingestion?
Streaming: small JSON batches, near real time. Bulk: CSV jobs, large volumes.

### Q16. Streaming ingestion URL pattern?
`/api/v1/ingest/sources/{source}/{object}` on the tenant endpoint **(verify)**.

### Q17. Is a 200 on streaming ingestion a success in the DMO?
No, it means accepted. Processing is asynchronous.

### Q18. What is a Data Transform?
A batch or streaming job that reshapes DLO/DMO data into a new DLO/DMO (SQL or visual builder).

### Q19. Batch vs streaming transform?
Batch: scheduled, complex SQL, joins. Streaming: continuous and more limited **(verify)**.

### Q20. What is identity resolution?
Matching and merging source profiles into Unified Individuals using match and reconciliation rules.

### Q21. What is a match rule?
Criteria (for example exact email + fuzzy name) that decide two profiles are the same person.

### Q22. What is a reconciliation rule?
Defines which source's value wins for a unified field (Last Updated, Most Frequent, Source Priority).

### Q23. What is a Unified Individual?
The merged profile produced by an identity resolution ruleset.

### Q24. What is a link table?
A table connecting unified IDs to source profile IDs (Unified Link Individual DMO).

### Q25. What is a Calculated Insight?
A scheduled SQL metric/dimension computation over data (for example lifetime value).

### Q26. What is a Streaming Insight?
Near-real-time aggregation over a short sliding window of events.

### Q27. What is a segment?
A filtered group of Unified Individuals (or other entities) used for activation or analysis.

### Q28. What is an activation?
Publishing a segment to a target such as Marketing Cloud, ads platforms or file storage.

### Q29. What is an activation target?
The configured destination plus its authentication.

### Q30. What are segment publish types?
Standard, rapid and similar schedules; availability varies by release **(verify)**.

### Q31. What is a Data Action?
A rule that emits an event or call when Data Cloud object records meet conditions.

### Q32. What are Data Action target types?
Platform Event, Webhook and Marketing Cloud (among current options **verify**).

### Q33. What is a Data Cloud-Triggered Flow?
A flow type that starts when a Data Cloud object record is created/updated and meets entry conditions.

### Q34. Where do triggered flows run?
In the Data Cloud home org.

### Q35. Can I create a DMO row from a flow directly?
No standard create action; write via the Ingestion API or use a data stream.

### Q36. What is a Copy Field enrichment?
Copies a value from a Data Cloud object onto a CRM field.

### Q37. What is a Data Cloud related list?
A record-page component that shows DMO rows live, without copying to CRM.

### Q38. How does Apex query Data Cloud?
`ConnectApi.CdpQuery` (SQL), SOQL on exposed `__dlm` objects, or HTTP to the Query API.

### Q39. Does Data Cloud SQL support bind variables?
No; validate and escape input to avoid injection.

### Q40. How do you unit-test CdpQuery code?
Wrap it in an interface and inject a stub; you cannot create Data Cloud rows in tests.

### Q41. Query API auth?
Salesforce token then exchange at `/services/a360/token` for a Data Cloud token and tenant endpoint.

### Q42. Which OAuth scopes exist for Data Cloud APIs?
For example `cdp_query_api`, `cdp_ingest_api`, `cdp_profile_api`, `cdp_api` **(verify)**.

### Q43. What is the Profile API?
Retrieves a single unified profile and related data by ID or lookup.

### Q44. What is a Data Graph?
A precomputed, denormalized JSON view of related objects for fast real-time lookups.

### Q45. Why use data graphs?
Fast reads (for example Agentforce or personalization) without runtime joins.

### Q46. What is a Data Kit?
A packaging bundle for moving Data Cloud metadata between orgs.

### Q47. What doesn't travel in a Data Kit?
Typically credentials, connection authentication and some runtime settings **(verify)**.

### Q48. What is the Data Cloud home org?
The Salesforce org where Data Cloud is provisioned and set up.

### Q49. Can one home org have multiple source orgs?
Yes; each additional org connects via the CRM connector.

### Q50. How do you avoid ID collisions across orgs?
Use a source/org prefix or composite key, never raw Salesforce IDs alone.

### Q51. What is an External ID?
An indexed custom field holding the source system's unique key; used for upsert and relationships.

### Q52. What is upsert?
Update the row if the key exists, otherwise insert.

### Q53. Why is upsert good for integrations?
Idempotent: replays don't create duplicates.

### Q54. How do you model deletes safely?
Soft-delete flag (an update) that triggers actions; reconcile periodically.

### Q55. What causes sync loops?
Bidirectional writes retriggering each other; fix with origin flags and change checks.

### Q56. What is a key qualifier (KQ_) field?
An auto-generated companion field used to keep keys unique across sources.

### Q57. What is Zero Copy?
Federated access to data in external warehouses (Snowflake, BigQuery, etc.) without copying **(verify the partners)**.

### Q58. What is Data Explorer?
A UI to browse and inspect rows in DLOs and DMOs.

### Q59. What is the Query Editor/Workspace?
A UI for running Data Cloud SQL against objects.

### Q60. What dialect is Data Cloud SQL?
ANSI-style SQL with Data Cloud specifics (Trino/Presto-like; **verify**).

### Q61. What do you check first when a segment is empty?
Filters, data space, DMO has rows, identity ruleset ran, and consent filters.

### Q62. What do you check when ingestion is stuck?
Stream status and refresh history, connector credentials, schema errors.

### Q63. Why is a field missing in the DMO?
Field not mapped from the DLO, or mapped to a different DMO field.

### Q64. What does a stale stream indicate?
Schedule paused, failing refresh, or source permission changes.

### Q65. What is a full refresh vs incremental?
Full reloads everything; incremental takes only changes. Incremental is cheaper.

### Q66. Is Data Cloud real time?
Near real time for streaming paths (minutes); batch paths are slower.

### Q67. What is consumption pricing?
Credits consumed per activity: ingestion, processing, queries, segments, and so on.

### Q68. How to reduce credits?
Incremental loads, filter columns/rows, fewer schedules, delete unused objects.

### Q69. Can you use SOQL on all DMOs?
No; support is limited and release-dependent **(verify)**.

### Q70. What is `LIMIT` advice for Apex queries?
Always set it and select only needed columns.

### Q71. What is an invocable Apex method?
A method exposed to Flow with `@InvocableMethod`; it takes and returns lists.

### Q72. What is a Platform Event?
A publish/subscribe event message; Data Actions can emit them.

### Q73. Delivery guarantee for Data Actions?
At-least-once style; design for duplicates and no strict ordering **(verify)**.

### Q74. How do you secure a webhook?
HTTPS, signed payloads (HMAC with a shared secret) and verification.

### Q75. Which permission set creates streams?
Data Cloud Admin or Data Aware Specialist **(verify names)**.

### Q76. What is least privilege for integrations?
Dedicated user, minimal object/field permissions, only required scopes.

### Q77. What is consent in Data Cloud?
Privacy/Consent DMOs that record purpose, channel and status, used to filter audiences.

### Q78. How is a data deletion request honored?
Delete at the source, propagate to DLO/DMO, and rerun processing; verify in unified profiles.

### Q79. What is a Data Cloud sandbox?
A non-production Data Cloud environment for testing config **(verify the availability)**.

### Q80. What is the Data Cloud Digital Wallet?
The usage and credit consumption view **(verify the current name)**.

### Q81. What is a composite key?
A key built from multiple fields (or a hash) when no single unique field exists.

### Q82. How do you keep the latest row per key in SQL?
`ROW_NUMBER() OVER (PARTITION BY key ORDER BY updated_at DESC) = 1`.

### Q83. What is a Data Space filter?
Restricts which records of a DMO appear in a space.

### Q84. What does a Contact Point DMO hold?
Channel details such as email, phone or address.

### Q85. What is Party Identification?
A DMO storing external IDs (for example loyalty or student number) used in matching.

### Q86. Why map Party Identification?
Exact-match rules on stable IDs are more reliable than fuzzy matching.

### Q87. What is the difference between a segment and a calculated insight?
A segment selects people; a CI computes a metric.

### Q88. Can a CI be used in a segment?
Yes, as a filter attribute **(verify the constraints)**.

### Q89. What is the Marketing Cloud connection used for?
Activating segments and receiving data via the connector.

### Q90. What is Education Cloud in Data Cloud terms?
A Salesforce industry product whose objects (such as Learner/Academic data) can be ingested and mapped to DMOs **(verify the model)**.

### Q91. What is a bulk job state flow?
Open, UploadComplete, InProgress, JobComplete (or Failed/Aborted).

### Q92. What is the Ingestion API schema file?
An OpenAPI YAML defining objects and fields.

### Q93. What date format for ingestion?
ISO 8601 (UTC recommended).

### Q94. What happens if the schema changes in the source?
Streams or mappings may break; update the schema/mapping and re-run.

### Q95. How do you validate a pipeline end to end?
Compare counts and samples at source, DLO, DMO and target; count orphans.

### Q96. What is an orphan child?
A child row whose parent key has no matching parent row.

### Q97. What do you log for retries?
Record key, payload, error, attempt count, timestamp.

### Q98. What is Data 360?
The 2025 rebrand of Data Cloud.

### Q99. Why a hub-and-spoke pattern?
A central Data Cloud org avoids point-to-point links between orgs.

### Q100. Name three reconciliation checks.
Row counts per object, orphan counts per relationship, and field checksums on keys.
