# 03 — Identity Resolution and Unification

> **Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced
> **Accuracy note:** The concepts here (match rules, reconciliation rules, unified objects, link objects) are stable. Run cadence, ruleset limits, fuzzy-match field coverage and real-time identity resolution have changed across releases. Those items are marked **(verify in current docs)**.

---

## Table of Contents

- [Section A — Concepts](#section-a--concepts) (Q1–Q9)
- [Section B — Rulesets](#section-b--rulesets) (Q10–Q14)
- [Section C — Match rules](#section-c--match-rules) (Q15–Q26)
- [Section D — Reconciliation rules](#section-d--reconciliation-rules) (Q27–Q33)
- [Section E — Unified objects, link objects, key rings](#section-e--unified-objects-link-objects-key-rings) (Q34–Q41)
- [Section F — Party identification patterns](#section-f--party-identification-patterns) (Q42–Q45)
- [Section G — Run frequency, processing, consumption](#section-g--run-frequency-processing-consumption) (Q46–Q50)
- [Section H — Troubleshooting and design scenarios](#section-h--troubleshooting-and-design-scenarios) (Q51–Q62)

---

## Section A — Concepts

### Q1. What is identity resolution in Data Cloud? 🟢

**Answer:**
Identity resolution is the process that **finds source profile records that represent the same real-world person (or account)** and creates a **unified profile** for each one. It uses:
- **Match rules**, which decide *which* records belong together
- **Reconciliation rules**, which decide *which value wins* for each attribute when sources disagree

It **does not modify or merge the source records**. It creates new **Unified** objects (e.g., Unified Individual) plus **link** objects that map each source record to its unified record.

```
Source Individuals                      Unified Individual
┌───────────────────────┐
│ Org A Contact 003A..  │──┐
│ jane.doe@uni.edu       │  │  match: normalized email
└───────────────────────┘  ├───────────► UI-001 "Jane Doe"
┌───────────────────────┐  │             email: jane.doe@uni.edu
│ Org B Contact 003B..  │──┤             phone: +1 555...
│ JANE.DOE@UNI.EDU       │  │  match: party ID (StudentID 12345)
└───────────────────────┘  │
┌───────────────────────┐  │
│ LMS user 9981          │──┘
│ StudentID 12345        │
└───────────────────────┘
```

---

### Q2. Why is identity resolution needed? 🟢

**Answer:**
The same person appears in many systems under different IDs: two CRM orgs, an LMS, marketing, the website. Without unification you get:
- Duplicate marketing sends and inconsistent experiences
- Wrong counts and metrics (one student counted three times)
- An incomplete picture for service agents and AI agents

A unified profile lets segments, insights and Agentforce work on **people** rather than **records**.

---

### Q3. What objects does identity resolution operate on? 🟡

**Answer:**
- **Individual** rulesets: input is `ssot__Individual__dlm` plus related **contact point** DMOs (Email, Phone, Address, App, Social) and **Party Identification**. Output is **Unified Individual** and unified contact point objects plus link objects.
- **Account** rulesets: input is `ssot__Account__dlm` plus related contact points/party identification for accounts. Output is **Unified Account** and its link objects. **(Verify the account unification requirements in the current docs.)**

---

### Q4. What are the prerequisites to create an identity resolution ruleset? 🟡

**Answer:**
- Data mapped to the **Individual** (or Account) DMO with the **primary key** mapped
- At least one **contact point** or **Party Identification** DMO mapped, with its **Party** field linked to the Individual Id
- The fields you plan to match on must be mapped (e.g., Email Address, First Name, Last Name)
- Permission: Data Cloud Admin (or equivalent)
- A **data space**. Rulesets are created per data space.

---

### Q5. Does identity resolution change data in the source org or the DMO? 🟢

**Answer:**
No. Source CRM records and source DMO rows are untouched. Identity resolution produces **new** unified objects. That's why you can safely experiment with rulesets, and also why "dedupe in Data Cloud" doesn't dedupe your CRM. CRM deduplication requires Duplicate Rules/Management in the org itself, or a write-back process.

---

### Q6. What is the "consolidation rate"? 🟡

**Answer:**
A metric shown after a ruleset runs. It describes how much the source profiles collapsed into unified profiles:

```
consolidation rate ≈ 1 − (unified profiles ÷ source profiles)
e.g., 1,000,000 source Individuals → 700,000 Unified Individuals ≈ 30% consolidation
```
- **Very low** (near 0%) can mean match rules are too strict or key fields aren't mapped or normalized.
- **Unexpectedly high** can mean **over-matching**, e.g. matching on a shared email like `info@school.edu` or a parent's phone.
**(Verify the exact formula as shown in the UI.)**

---

### Q7. What is transitive matching and why does it matter? 🔴

**Answer:**
Matching is **transitive**. If A matches B (email) and B matches C (phone), then A, B and C all join one unified profile, even though A and C share nothing directly.

```
A ──email── B ──phone── C   ⇒   {A, B, C} → one Unified Individual
```
**Risk:** a single noisy identifier (a shared family phone, a generic email, a test email used across QA records, a default value like `noemail@noemail.com`) can **chain together** thousands of unrelated records into one "mega profile".

**Mitigations:**
- Clean or null out placeholder values with formula fields or transforms before mapping
- Avoid weak single-attribute rules. Combine them with name criteria.
- Monitor unified profiles with an abnormal number of source links (see Q55)

---

### Q8. What's the difference between "unification" and "deduplication"? 🟡

**Answer:**
- **Deduplication** in CRM usually means **merging** records so only one survives.
- **Unification** in Data Cloud **links** records under a unified profile and keeps every source record. It is reversible: change the rules, rerun, and the clusters change.

---

### Q9. Is identity resolution required for your multi-org data movement project? 🟡

**Model answer:**
"Not for the core record movement. That relied on source IDs, key qualifiers and external IDs in the target org. Identity resolution still added value in two places. It let us see the **same student across both orgs** as one Unified Individual for reporting and segmentation. And it let us **detect potential duplicates** before creating a contact in the target org: if the incoming record's unified profile already linked to a contact in Org B, the flow updated that contact instead of creating a new one."

---

## Section B — Rulesets

### Q10. What is an identity resolution ruleset? 🟢

**Answer:**
A ruleset is the configuration container for identity resolution. It holds:
- **Object type:** Individual or Account
- **Ruleset ID:** a short identifier, which affects the generated unified object API names for non-default rulesets **(verify the format/length constraints)**
- **Match rules** (one or more)
- **Reconciliation rules** (default plus per-field overrides)
- **Run schedule / automatic processing** settings

---

### Q11. How many rulesets can you have? 🟡

**Answer:**
There is a **limit per data space and object type**. It has historically been small (e.g., two per data space for testing alternatives) **(verify the current limit)**. Multiple rulesets let you **A/B test** matching strategies: compare consolidation rates, then point segments at the better one.

---

### Q12. Why would you have two rulesets in production? 🔴

**Answer:**
- **Different use cases need different strictness.** Marketing may accept broader matching (household-level reach). Service and compliance need strict person-level matching.
- **Migration:** run a new ruleset in parallel, validate it, then switch segments and insights to it.
Each ruleset produces its **own** unified objects, so segments are built against a specific ruleset's Unified Individual.

---

### Q13. Can you edit a ruleset after it has run? 🟡

**Answer:**
Yes, you can modify match and reconciliation rules. The next run reprocesses, and unified profiles can **split or merge** as a result. Downstream segment counts and insights change accordingly. Treat ruleset changes like schema changes: test in a sandbox, communicate, monitor. Some properties, such as the ruleset ID and object, can't be changed after creation **(verify)**.

---

### Q14. Can you delete a ruleset? What happens? 🟡

**Answer:**
Yes, but only after removing dependencies (segments, insights, activations using its unified objects). Deleting removes the ruleset's unified and link objects and their data. Plan for it, because it breaks anything built on those objects.

---

## Section C — Match rules

### Q15. How do match rules work logically? 🟡

**Answer:**
- A ruleset has **one or more match rules**. **Rules are OR'ed:** if **any** rule matches, the records are linked.
- Each rule has **one or more criteria**. **Criteria within a rule are AND'ed:** **all** criteria must match.

```
Rule 1: Fuzzy First Name AND Exact Last Name AND Normalized Email
   OR
Rule 2: Exact Party Identification (Type = StudentID)
   OR
Rule 3: Exact Last Name AND Normalized Phone AND Exact Birth Date
```

---

### Q16. What match methods are available? 🟡

**Answer:**

| Method | Behavior | Typical fields |
|---|---|---|
| **Exact** | Values must be identical, typically case-insensitive (verify) | Party Identification number, Birth Date, Last Name |
| **Exact Normalized** | Values are standardized first, then compared exactly | **Email** (trim and lowercase), **Phone** (normalized to a standard format, e.g. E.164-like), **Address** (standardized components) |
| **Fuzzy** | Similarity match that tolerates typos, nicknames and variants | **First Name** originally. Fuzzy support has expanded to other fields such as last name and city in later releases **(verify which fields support fuzzy now)** |

Fuzzy has **precision levels** (e.g., High / Medium / Low) that trade false positives against false negatives **(verify current option names)**.

**Example:** "Bob" vs "Robert" can match with fuzzy first name (nickname handling), while exact would not.

---

### Q17. What are the default/prebuilt match rules? 🟡

**Answer:**
Data Cloud offers **default rule templates** for Individuals, such as:
- Fuzzy Name and Normalized Email
- Exact Name and Normalized Email
- Exact Name and Normalized Phone
- Exact Name and Normalized Address
**(Verify the current list and names.)** They're a sensible starting point, and you can add custom rules, e.g. Party Identification.

---

### Q18. How does a Party Identification match criterion work? 🟡

**Answer:**
You choose the **Party Identification** DMO and specify the **Identification Name / Party Identification Type** to match on (e.g., "StudentID"). Two Individuals match if they each have a Party Identification row of that type with the same **Identification Number**. It's the strongest, most deterministic rule. Use it whenever a reliable shared ID exists, such as a student ID, loyalty number or SIS ID.

**Gotcha:** the Identification Name/Type values must be **consistent across sources** (`StudentID` vs `Student_ID` won't match as the same type). Normalize them in formula fields.

---

### Q19. Why is matching on email alone risky? 🟡

**Answer:**
- Shared emails: households, family members, departmental addresses
- Placeholder emails (`test@test.com`, `none@none.com`)
- Parent/guardian emails on student records (very common in education admissions)
Combine email with a **name** criterion, or exclude known placeholder and generic values before mapping.

---

### Q20. Why is phone matching risky in some industries? 🟡

**Answer:**
Same reasons as email: shared landlines, office main numbers, parent phone numbers on student records. In education, a parent's mobile number can appear on several siblings' records. Combine phone with first name (fuzzy) and last name.

---

### Q21. What does "Exact Normalized" do for email and phone? 🟡

**Answer:**
- **Email:** trims whitespace and lowercases, so `" Jane.Doe@UNI.edu "` → `jane.doe@uni.edu` **(verify whether other normalizations like Gmail dot handling apply; don't assume they do)**
- **Phone:** strips formatting characters and standardizes to a canonical format, using country information if available, so `(555) 123-4567` and `+1 555 123 4567` can match. Mapping a country code field improves accuracy.
- **Address:** standardizes components such as street abbreviations and case **(verify)**

---

### Q22. How would you design match rules for students across two orgs? 🔴

**Model answer:**
```
Rule 1 (deterministic):  Party Identification Type = 'StudentID'  [Exact]
Rule 2 (strong):         Normalized Email  AND  Exact Last Name  AND  Fuzzy First Name
Rule 3 (fallback):       Exact Last Name AND Fuzzy First Name AND Exact Birth Date AND Normalized Phone
```
- Rule 1 catches most cases if both orgs store the SIS student ID.
- Rule 2 handles records without the ID (e.g., prospects created before enrollment).
- Rule 3 is deliberately strict, to avoid sibling and parent false merges.
- Before mapping, I'd null out placeholder emails/phones and exclude guardian contact points from the student's Individual (map them as separate Individuals).

---

### Q23. How do you test match rules safely? 🔴

**Answer:**
1. Build the ruleset in a **sandbox** (or a second ruleset in the same data space) with representative data.
2. Check the **consolidation rate** and the **distribution** of links per unified profile.
3. Sample unified profiles in **Profile Explorer / Data Explorer**: look for over-merges (many links) and under-merges (known duplicates not linked).
4. Iterate on rule criteria and fuzzy precision.
5. Only then point production segments and flows at it.

---

### Q24. Can match rules use custom fields? 🟡

**Answer:**
Match criteria are configured on the supported DMOs (Individual, contact points, Party Identification). Custom fields added to these DMOs can be used in some cases **(verify which custom field types are allowed as match criteria)**. The common, robust practice is to put custom identifiers into **Party Identification**, which is designed for this.

---

### Q25. What is "anonymous" vs "known" profile matching? 🔴

**Answer:**
Web/mobile SDK events can create **anonymous** Individuals (cookie or device IDs). When a user logs in or submits a form, an identity event links the device ID to a known identifier (email, customer ID). Identity resolution can then unify anonymous and known profiles. Rulesets have settings for how anonymous data is treated **(verify the current options)**. This mostly matters for web personalization and less for org-to-org sync.

---

### Q26. Is identity resolution real time? 🔴

**Answer:**
Historically **batch**: rulesets processed on a schedule (with incremental processing) and could be run on demand within limits. Salesforce has since introduced **real-time identity resolution** capabilities as part of real-time profiles and data graphs for some use cases **(verify current availability and scope)**. In an interview: "Standard identity resolution is batch/incremental. If I need sub-minute unification, I'd check the current real-time profile capabilities and design around their constraints."

---

## Section D — Reconciliation rules

### Q27. What are reconciliation rules? 🟢

**Answer:**
When several source records with **different values** for the same attribute are unified, reconciliation rules decide which value appears on the **Unified Individual**:

| Rule | Picks |
|---|---|
| **Last Updated** | The value from the most recently updated source record (uses the record's last modified field) |
| **Most Frequent** | The value that occurs most often across the linked records |
| **Source Priority** | The value from the highest-ranked data source in an ordered list you define |

Rules are set as a **default for the object** and can be **overridden per field**.

---

### Q28. Give an example where each reconciliation rule is best. 🟡

**Answer:**
- **Source Priority** for **legal name / birth date**: the Student Information System (or Org A, the registrar org) is authoritative over the marketing org.
- **Last Updated** for **preferred phone / mailing address**: people move, so the latest value is most likely correct.
- **Most Frequent** for **first name** spelling variations: "Jon" in 4 records vs "John" in 1. It works poorly when there are only two sources (ties).

---

### Q29. What does "ignore empty values" mean in reconciliation? 🟡

**Answer:**
An option that makes reconciliation **skip null/blank values**. Without it, a more recent record with a blank phone could win "Last Updated" and wipe out a good value on the unified profile **(verify the exact option label)**.

---

### Q30. How are contact points reconciled? 🔴

**Answer:**
Contact points (emails, phones) are generally **kept as multiple unified contact points**, deduplicated by value, rather than forced to a single winner. For **activation**, you choose which contact point to use, and the activation/contact point selection logic (e.g., source priority or last updated) determines which email is sent to **(verify current behavior for unified contact points and activation contact point selection)**.

---

### Q31. Does reconciliation affect source data? 🟢

**Answer:**
No. It only affects attribute values on the **unified** object.

---

### Q32. A business user says "the unified profile shows the wrong last name". How do you investigate? 🟡

**Answer:**
1. Open the unified profile and list its **linked source records** (via the link object).
2. Compare the last name on each source and its last modified date and source.
3. Check the **reconciliation rule** for Last Name (default vs field override).
4. If Last Updated: a recent marketing form with a typo may be winning. Switch to Source Priority with the SIS/registrar first, or enable "ignore empty values".
5. If the profile includes a **different person** entirely (a sibling), it's an over-match. Fix the match rules instead.

---

### Q33. Can you reconcile using a calculated value (e.g., "best email by engagement")? 🔴

**Answer:**
Not directly with reconciliation rules. They are limited to the three methods. For more complex logic, compute it in a **Calculated Insight** (e.g., the email with the most opens per Unified Individual) and use that insight in segments, activations or Copy Fields.

---

## Section E — Unified objects, link objects, key rings

### Q34. What objects are created by identity resolution? 🟡

**Answer:**
For an Individual ruleset:
- **Unified Individual** (`UnifiedIndividual__dlm` for the default ruleset; ruleset-specific names otherwise)
- **Unified Contact Point** objects (Unified Contact Point Email/Phone/Address, etc.)
- **Unified Party Identification**
- **Unified Link** objects, e.g. a "Unified Link Individual" that maps source Individual IDs → Unified Individual ID, and similar link objects for contact points
**(Exact API names include the ruleset ID suffix and vary by release. Check Data Explorer.)**

---

### Q35. What does a unified link object contain? 🟡

**Answer:**
Conceptually, each row links one **source record** to one **unified record**:

| Field (conceptual) | Meaning |
|---|---|
| Source Record Id | e.g., the source Individual Id (Org A Contact 003...) |
| Unified Record Id | the Unified Individual Id |
| Data Source / Data Source Object | where the source record came from |
| Key qualifier fields | if configured |

**Uses:**
- Segmentation paths from Unified Individual to source DMOs and engagement data
- Finding all source records for a person (e.g., "which Org B contact belongs to this unified profile?")
- Data graphs and related lists

```sql
-- All source records for a given unified individual (Query Editor; verify API names)
SELECT l.SourceRecordId__c, l.ssot__DataSourceId__c
FROM UnifiedLinkssotIndividualXXXX__dlm l
WHERE l.UnifiedRecordId__c = 'UI-ID-HERE'
```

---

### Q36. Are Unified Individual IDs stable? 🔴

**Answer:**
**Don't treat them as permanent identifiers.** When rules change or new data causes clusters to merge or split, the composition of a unified profile changes, and its ID may change too **(verify current documentation on unified ID persistence)**. For integrations, store **source IDs** (and resolve unified IDs at runtime via the link object), not unified IDs in external systems as a long-term foreign key.

**In your project:** "I never used Unified Individual IDs as keys in the target org. External ID fields stored source record IDs, which are stable."

---

### Q37. What is a "key ring"? 🔴

**Answer:**
"Key ring" describes the **set of all identifiers linked to a single unified profile**: source record IDs, emails, phones, party identifiers, device IDs. It works like a ring of keys where any one key opens the same profile. When a new record arrives with any identifier already on the ring (and it satisfies a match rule), it joins that profile. When two rings share a matching key, they **merge** (transitivity).

```
        ┌──────── Unified Individual UI-001 ────────┐
        │  Key ring:                                │
        │   • OrgA Contact 003A...                  │
        │   • OrgB Contact 003B...                  │
        │   • StudentID 12345                       │
        │   • jane.doe@uni.edu                      │
        │   • +15551234567                          │
        │   • LMS user 9981                         │
        └───────────────────────────────────────────┘
```
**(The term is used in Salesforce identity/real-time profile materials. Make sure your description stays conceptual and verify current terminology.)**

---

### Q38. How do segments use unified profiles? 🟡

**Answer:**
Segments typically target **Unified Individual**. Attributes from source DMOs and engagement DMOs are reached through link objects and relationships. That means a person with records in both orgs is counted **once**, and engagement from any of their source records counts toward them.

---

### Q39. Can you query Unified Individual from Apex? 🟡

**Answer:**
Yes, through `ConnectApi.CdpQuery.queryAnsiSqlV2` (SQL), or SOQL on the `__dlm` object where supported **(verify SOQL support for unified objects)**. Example in file 05.

---

### Q40. What's the Profile Explorer? 🟢

**Answer:**
A UI to search and view a unified profile: its attributes, linked source records, contact points, related engagement and calculated insights. It's useful for business validation and debugging.

---

### Q41. What's the difference between Unified Individual and "Individual"? 🟢

**Answer:**
- **Individual:** one row per **source** person record (Org A contact, Org B contact, LMS user)
- **Unified Individual:** one row per **resolved person**, linked to one or more Individuals

---

## Section F — Party identification patterns

### Q42. How do you populate Party Identification from a CRM Contact stream? 🟡

**Answer:**
On the Contact data stream:
- Formula field `PartyIdType = "StudentID"` (constant)
- Formula field `PartyIdPK = CONCAT(Id, "_StudentID")` for a unique PK
- Map: `PartyIdPK` → Party Identification Id (PK), `Id` → Party, `Student_Id__c` → Identification Number, `PartyIdType` → Party Identification Type / Identification Name
**(Verify the formula syntax.)** Filter out rows where `Student_Id__c` is null. A transform is useful if the stream can't filter rows for one mapping only.

---

### Q43. Can you use the source org's record ID as a Party Identification to link across orgs? 🔴

**Answer:**
Yes, and it's useful when Org B stores the Org A ID (e.g., an `OrgA_Contact_Id__c` field from an earlier migration). Map Org B's `OrgA_Contact_Id__c` as a Party Identification of type `OrgAContactId`. Map Org A's own `Id` as the same type, and the exact match links them deterministically.

---

### Q44. What's the difference between Party Identification Type and Identification Name? 🟡

**Answer:**
Both describe the kind of identifier. **Party Identification Type** is a categorization (e.g., "Person Identifier", "Loyalty") and **Identification Name** is the specific identifier name (e.g., "StudentID"). Match rules on Party Identification let you specify which to use **(verify the exact semantics in current docs; they are sometimes confused)**. Be consistent across all sources.

---

### Q45. How would you handle a person who has two different student IDs (re-enrolled under a new ID)? 🔴

**Answer:**
If a crosswalk exists (old ID → new ID), ingest it and map **both** IDs as Party Identification rows for the same Individual. The ring then contains both IDs and links all related records. Without a crosswalk, rely on email/name/birthdate rules and accept some under-matching. Don't loosen rules globally for an edge case.

---

## Section G — Run frequency, processing, consumption

### Q46. How often does identity resolution run? 🟡

**Answer:**
Rulesets run **automatically** on a Salesforce-managed schedule (historically about daily, with incremental processing of changed data) and can be **run manually** a limited number of times **(verify the current cadence and manual run limits)**. Downstream calculated insights and segments that depend on unified objects pick up results on their own next run.

**Design implication:** if a business process needs "the new student's unified profile within minutes", standard batch identity resolution may not be enough. Use source-level DMOs for the immediate flow, or the real-time capabilities (verify).

---

### Q47. What is incremental identity resolution? 🔴

**Answer:**
Instead of reprocessing all profiles each run, identity resolution processes **only changed or new source records** and the clusters they affect. This reduces processing time and credit consumption. Rule changes, however, may trigger broader reprocessing **(verify current behavior)**.

---

### Q48. How does identity resolution consume credits? 🟡

**Answer:**
Under a **unification** usage type, based on the number of source profiles/rows processed. Full reruns after rule changes on large datasets can be expensive. Plan rule changes and avoid unnecessary manual runs. **(Verify the rate card.)**

---

### Q49. In which order do jobs run: ingestion → IR → CI → segments? 🟡

**Answer:**
Conceptually: **ingestion → mapping → (transforms) → identity resolution → calculated insights → segments/activations**. They are separately scheduled, so there's no strict orchestration guarantee unless the platform chains them. A calculated insight scheduled before identity resolution finishes will use the **previous** unified state. Schedule with buffers, and use streaming/flow approaches for latency-sensitive steps **(verify whether your release supports chained/dependent scheduling)**.

---

### Q50. Can you trigger identity resolution via API? 🔴

**Answer:**
Manual runs are available in the UI. Programmatic triggering via Connect API endpoints exists for some Data Cloud operations **(verify if a supported "run identity resolution" endpoint exists in the current Connect REST API)**. Don't build designs that rely on frequent manual triggering. Use the automatic processing.

---

## Section H — Troubleshooting and design scenarios

### Q51. Consolidation rate is 0%. What could be wrong? 🟡

**Answer:**
1. Contact point **Party** field not mapped (or mapped to a value that doesn't match the Individual Id), so contact points don't link to Individuals
2. Match fields not populated or not mapped (e.g., Email mapped to the wrong field)
3. Rules too strict (exact on a field that has formatting variation)
4. Ruleset hasn't run successfully yet
5. Sources use different Party Identification types for the same ID
6. Only one source with genuinely unique people (0% may be correct!)

---

### Q52. Consolidation rate is suspiciously high. What could be wrong? 🟡

**Answer:**
- Placeholder or shared values in emails/phones
- Matching on a single weak attribute (email only, phone only)
- A guardian's contact points mapped onto student Individuals
- Test data with a shared email
**Find mega-profiles:** query the link object grouped by unified ID with high counts.

---

### Q53. How do you find mega-profiles? 🟡

**Answer:**
```sql
-- Query Editor (verify API names for your ruleset)
SELECT UnifiedRecordId__c, COUNT(*) AS link_count
FROM UnifiedLinkssotIndividualXXXX__dlm
GROUP BY UnifiedRecordId__c
HAVING COUNT(*) > 20
ORDER BY link_count DESC
LIMIT 50
```
Then inspect the shared identifiers on those profiles and fix them at the source or in formula fields/transforms.

---

### Q54. Two records for the same person aren't unifying. Debug steps? 🟡

**Answer:**
1. Confirm both rows exist in **Individual** and their contact points exist and link via **Party**.
2. Compare the actual values (whitespace, case, phone formats, nicknames).
3. Check which rules **should** match and whether **every** criterion in that rule is satisfied (AND logic).
4. Check that the ruleset has run since the data arrived.
5. Check that both records are in the **same data space**.
6. Check for different Party Identification type names.

---

### Q55. How do you prevent siblings from being merged? 🔴

**Answer:**
Siblings often share last name, address, home phone and sometimes a parent email. Prevent it by:
- Always including **first name** (fuzzy or exact) in rules using shared attributes
- Adding **birth date** to address/phone rules
- Keeping **guardian contact points** off the student Individual
- Preferring Party Identification (student ID) as the primary rule

---

### Q56. A segment's count dropped by 20% after a ruleset change. Explain. 🟡

**Answer:**
The new rules likely **merged** more profiles (higher consolidation): fewer unified people, same underlying records. Or the segment now references a different ruleset's unified object. Validate by comparing unified counts before and after, and by checking whether the merges are legitimate.

---

### Q57. Should identity resolution be used to decide whether to create or update a contact in the target org? 🔴

**Answer:**
It can **inform** the decision, but be careful:
- Identity resolution is batch/latent. A just-ingested record may not be unified yet.
- Unified IDs can change.
**Robust pattern:** use **deterministic keys first** (external ID on the target object = source record ID; or a shared Student ID) for upsert. Use identity resolution as a **secondary** signal, e.g. a nightly job that flags probable duplicates in the target org for review, rather than auto-merging in real time.

---

### Q58. How would you expose unified profile data inside CRM for users? 🟡

**Answer:**
- **Data Cloud related lists / Profile components** on Contact/Account pages **(verify the current Lightning components available)**
- **Copy Fields** to write selected unified or insight values onto Contact/Lead/Account fields
- A **custom LWC** calling Apex that queries via `ConnectApi.CdpQuery` (Unified Link → Unified Individual)
- **Data graphs** for fast lookups in agents and custom UIs

---

### Q59. Can you exclude certain sources from identity resolution? 🔴

**Answer:**
The ruleset uses all data mapped to the Individual DMO in its data space. To exclude a source: don't map it to Individual in that data space, use **data space filters**, or map it to a custom DMO instead **(verify whether newer releases support source-level inclusion settings)**.

---

### Q60. How do you explain identity resolution to an interviewer in 30 seconds? 🟢

**Model answer:**
"Identity resolution takes all the source person records mapped to Individual and their contact points, applies match rules (rules are OR'ed, criteria inside a rule are AND'ed, using exact, normalized or fuzzy methods), and links matching records into a Unified Individual. Reconciliation rules (last updated, most frequent, source priority) pick the winning attribute values. Source data isn't changed. The output is unified objects plus link objects that segments, insights and activations use."

---

### Q61. What metrics would you monitor for identity resolution health? 🔴

**Answer:**
- Consolidation rate trend (sudden jumps mean over-matching)
- Distribution of links per unified profile (mega-profile detection)
- Count of unified profiles with no contact points
- Run status and duration
- Credit consumption for unification

---

### Q62. If you could redo identity resolution design for your project, what would you change? 🔴

**Model answer (adapt):**
"I'd standardize a **cross-org Party Identification** strategy from day one: make sure both orgs store the SIS student ID consistently and normalize the type names in formula fields. I'd also add a **data-quality gate** before mapping that nulls out placeholder emails and phones, and build a **mega-profile monitor** as a scheduled query. Early on we spent time diagnosing a handful of over-merged profiles that came down to shared test emails in the sandbox data."

---

*Next: [04 — Transforms, Insights, Segments](./04-Transforms-Insights-Segments.md)*
