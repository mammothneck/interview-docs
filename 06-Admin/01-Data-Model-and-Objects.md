# 01 – Data Model & Objects (Admin / Declarative for Developers)

> Audience: Salesforce Developer (~2 yrs) preparing for 3+ yr roles. Interviewers use data-model questions to check whether you can *design* — not just code against — a schema.
> Difficulty tags: **[Basic]** **[Intermediate]** **[Advanced]**. Limits quoted are typical defaults for Enterprise/Unlimited editions as of the Winter '27 timeframe (Oct 2026). Limits change — always say "around / by default" in interviews and mention you'd verify in *Setup → Object Manager → Object Limits* or the *Salesforce Limits Quick Reference*.

---

## Table of Contents

1. [Objects: Standard vs Custom](#1-objects-standard-vs-custom) – Q1–Q6
2. [Relationship Types](#2-relationship-types) – Q7–Q20
3. [Roll-Up Summaries & Formula Fields](#3-roll-up-summaries--formula-fields) – Q21–Q30
4. [Validation Rules](#4-validation-rules) – Q31–Q35
5. [Record Types, Page Layouts, Dynamic Forms](#5-record-types-page-layouts-dynamic-forms) – Q36–Q43
6. [Field Types & External IDs](#6-field-types--external-ids) – Q44–Q51
7. [Big Objects](#7-big-objects) – Q52–Q54
8. [Custom Metadata vs Custom Settings vs Custom Labels](#8-custom-metadata-vs-custom-settings-vs-custom-labels) – Q55–Q61
9. [Schema Builder & Data Import Tools](#9-schema-builder--data-import-tools) – Q62–Q68
10. [Design Exercises](#10-design-exercises) – Q69–Q72

---

## 1. Objects: Standard vs Custom

### Q1. What is the difference between a standard object and a custom object? [Basic]

| Aspect | Standard Object | Custom Object |
|---|---|---|
| Created by | Salesforce (ships with org/cloud license) | Admin/Developer |
| API name | `Account`, `Contact`, `Case` | Ends in `__c` (e.g., `Invoice__c`) |
| Can delete? | No | Yes (soft-deleted for 15 days, then hard-deleted) |
| Standard fields | Many built-in, some with special behavior (e.g., `Lead.Status` drives conversion) | Only system fields: `Id`, `Name`, `OwnerId`, `CreatedById`, `CreatedDate`, `LastModifiedById`, `LastModifiedDate`, `SystemModstamp`, `IsDeleted`, `RecordTypeId` (if RTs exist) |
| Special features | Lead conversion, Case escalation, Opportunity forecasting, Activities, etc. | Whatever you configure (Allow Reports, Activities, Track Field History, Chatter, Search, Bulk API/Streaming API access, Sharing) |
| Name field | Fixed per object (some are auto-number e.g. `CaseNumber`) | Text or Auto Number — chosen at creation |

Other suffixes worth knowing:

| Suffix | Meaning |
|---|---|
| `__c` | Custom object / field |
| `__r` | Custom relationship name (used in SOQL traversal) |
| `__mdt` | Custom metadata type |
| `__e` | Platform event |
| `__b` | Big object |
| `__x` | External object (Salesforce Connect) |
| `__Share` | Share object of a custom object (`Invoice__Share`) |
| `__History` | Field history of a custom object |
| `__dlm` / `__dll` | Data Cloud data model object / data lake object |
| `__kav` | Knowledge article version |
| `__chn` | Custom channel for Change Data Capture |

**Follow-up:** *Can you rename a standard object?* — You can rename the *label* (Setup → Rename Tabs and Labels), never the API name.

---

### Q2. When should you use a standard object instead of creating a custom one? [Intermediate]

Use a standard object when its semantics match the business concept — you inherit built-in features for free:

- **Account/Contact** → sharing model, Account Teams, contact roles, Person Accounts, Experience Cloud users.
- **Case** → assignment/escalation rules, Email-to-Case, entitlements, Omni-Channel.
- **Opportunity** → forecasting, products/price books, stages & probability, Opportunity Teams.
- **Lead** → lead conversion, web-to-lead, assignment rules.
- Industry clouds (Education Cloud, Health Cloud, Financial Services Cloud) ship *standard* industry objects (e.g., `LearningProgram`, `AcademicTerm` in Education Cloud). Prefer those over building your own — you get future roadmap features, Agentforce/Data Cloud mappings and partner ecosystem support.

Create a custom object when the concept is genuinely new (e.g., `Scholarship_Disbursement__c`), or when bending a standard object would break its built-in behavior (e.g., storing "Invoices" as Opportunities pollutes forecasting).

**Anti-pattern to mention:** "Hijacking" standard objects (using `Case` for HR requests, `Contract` for something unrelated) — it complicates reports, sharing and licensing.

---

### Q3. What object-level settings do you choose when creating a custom object, and which can't be undone? [Intermediate]

- Label / Plural label / Object Name (API name — renaming later breaks code references unless changed carefully).
- Record Name: Text or Auto Number (can switch later; switching Auto Number → Text keeps values).
- **Allow Reports, Allow Activities, Track Field History, Allow in Chatter Groups**.
- **Enable Sharing / Bulk API Access / Streaming API Access** — these three are grouped as "Enterprise Application" features. Once you **disable** them together, the object becomes a "Lightweight application object" and can't be shared via sharing rules.
- **Allow Search**.
- Deployment Status (In Development vs Deployed).
- Launch New Custom Tab wizard.

Notes:
- **Allow Activities** and similar feature switches are hard (or impossible) to reverse once data and dependencies exist. Interview answer: "I decide Activities, History, Sharing/Bulk/Streaming settings up front during design, because some can't be cleanly turned off later."
- **Master-detail child objects** have no Owner field and no independent sharing; their OWD is "Controlled by Parent".

---

### Q4. What are the limits on custom objects and fields you should know? [Intermediate]

Typical defaults (Enterprise/Unlimited; verify for the org's edition):

| Item | Approx. Limit |
|---|---|
| Custom objects per org | 200 (EE) / 2,000 (UE/PE) — license dependent |
| Custom fields per object | 500 (EE) / 800 (UE) |
| Relationship fields (lookup + MD) per object | 40 |
| Master-detail relationships per object | 2 |
| Roll-up summary fields per object | 25 by default (can be raised by Support, max 40) |
| Unique cross-object references (spanning relationships) per object | 15 by default |
| Formula: characters / saved size / compile size | 3,900 characters / 4,000 bytes saved / 15,000 bytes compiled |
| External ID fields per object | 25 |
| Picklist values (unrestricted) | 1,000 total values |
| Long text / rich text max length | 131,072 characters |

Interview tip: don't over-commit to exact numbers; quote "approximately" and show you know where to look (Object Manager → object → *Object Limits* shows usage vs limit live).

---

### Q5. What are Person Accounts and what are their implications? [Intermediate]

A **Person Account** is a B2C record that merges an Account and a Contact into one record (`IsPersonAccount = true`). Behind the scenes it's an Account plus a hidden Contact (`PersonContactId`).

Implications:
- **Irreversible** once enabled (Support used to enable; now self-enabled in Setup in many orgs, still irreversible).
- Requires at least one Account record type and Contact OWD "Controlled by Parent".
- Contact fields appear on Account with `__pc` suffix for custom fields (e.g., `Student_Id__pc`) and `Person*` for standard fields (`PersonEmail`, `PersonBirthdate`).
- In Apex/SOQL, query via `Account` with `IsPersonAccount`; a Person Account can't be directly inserted as a Contact.
- **Education Cloud** (the newer core-platform version) is built on Person Accounts for learners — relevant to your experience.
- Reporting: Person Accounts appear in Account and Contact report types.

**Follow-up:** *Can a Person Account be related to a Business Account?* — Yes, via **Contacts to Multiple Accounts** (`AccountContactRelation`), since the person's contact can be an *indirect* contact on a business account.

---

### Q6. What happens when you delete a custom object or field? [Basic]

- Object/field goes to **Deleted Objects/Fields** list for **15 days**; can be undeleted (with data) during that time. After 15 days it's hard deleted (or you can Erase it manually).
- Deleted fields still count against field limits until erased.
- You can't delete a field referenced in Apex, formulas, flows, validation rules, layouts as required, etc. — Salesforce shows "where is this used" and blocks deletion.
- Deleting a master record **cascade-deletes** detail records. Deleting a lookup parent: depends on lookup option — *Clear the value of this field* (default), *Don't allow deletion of the lookup record that's part of a lookup relationship*, or *Delete this record also* (cascade; only available for custom objects and requires Support/has restrictions).

---

## 2. Relationship Types

### Q7. List all relationship types in Salesforce. [Basic]

| Type | Description | Key Behavior |
|---|---|---|
| **Lookup** | Loose coupling between two objects | Optional (can be required), child has own owner & sharing, no roll-up summary (natively) |
| **Master-Detail** | Tight coupling, parent owns child | Required, cascade delete, child inherits sharing/ownership, roll-up summaries |
| **Many-to-Many** | Via a **junction object** with two master-detail fields | Either side can see related list of the other |
| **Hierarchical** | Special lookup on **User** only (e.g., `Manager`) | Self-relationship on User, can't create to other users that create loops |
| **Self-relationship** | Lookup from an object to itself (`Account.ParentId`) | Not a separate type, just a lookup to same object |
| **External Lookup** | Child (standard/custom/external) → **External object** parent | Matches on parent's **External ID** (the `ExternalId` standard field of the external object) |
| **Indirect Lookup** | **External object** child → standard/custom parent | Matches on a **unique + External ID** custom field on the parent |
| **Metadata relationship** | Between custom metadata types (or CMT → EntityDefinition/FieldDefinition) | Used in `__mdt` records |

---

### Q8. Compare Lookup and Master-Detail in detail. [Intermediate]

| Feature | Lookup | Master-Detail |
|---|---|---|
| Required? | Optional by default; can mark required | Always required |
| Delete parent | Clear value (default) / restrict / cascade (custom only, with constraints) | Cascade delete of all details |
| Ownership of child | Child has its own Owner | No Owner field; owner = master's owner |
| Sharing of child | Own OWD & sharing | **Controlled by Parent** |
| Roll-up summary fields | Not native (use Flow/Apex/DLRS) | Yes on master |
| Max per object | 40 total relationships | 2 MD (included in the 40) |
| Reparenting | Always allowed | Only if "Allow reparenting" is checked |
| Standard object as detail | Yes | **No** — standard objects can't be the detail side (except some special cases) |
| Multi-level | n/a | Up to 3 levels of MD (master → detail → subdetail) |
| Security on child creation | Need Read on parent to *see* the lookup value | Need **Read/Write** sharing access on master to create/edit detail (configurable: "Read Only" or "Read/Write" sharing setting) |

**Follow-up:** *Why can't Account be the detail side?* — Standard objects have their own ownership/sharing semantics that can't be overridden by "Controlled by Parent".

---

### Q9. What is a junction object? How do you build many-to-many? [Intermediate]

A junction object is a custom object with **two master-detail fields** to two different (or same) objects.

Example – Students and Courses (custom model):
```
Student__c  <-- MD --  Enrollment__c  -- MD -->  Course__c
```

Key rules:
- The **first MD field created** is the **primary** master. It drives:
  - Look-and-feel (junction's tab icon/colour) and
  - **Ownership** – the junction record's owner comes from the primary master.
- If the primary master relationship is deleted/converted to lookup, the secondary becomes primary.
- Sharing: user needs at least **Read** on **both** masters to see the junction record (when both are MD).
- Deleting either master deletes junction records.
- Roll-ups can be built on **both** masters.
- A junction object **can't be the master** side of another master-detail relationship (it already is a detail twice).

**Real-world alternative in Education Cloud:** `CourseOfferingParticipant` effectively links a learner (Contact) to a `CourseOffering` — the platform models the many-to-many for you.

---

### Q10. When would you use two lookups instead of two master-details on a junction object? [Advanced]

Use lookups when:
- The junction record needs **its own owner and sharing** (e.g., "Mentorship" records owned by the mentor manager).
- One parent is a standard object that you don't want to cascade-delete from.
- You don't want users needing access to *both* parents to see the record.
- You need the record to survive if one parent is deleted.

Trade-off: you lose native roll-up summaries and cascade delete, so you'd use Flow/Apex for counts/cleanup.

---

### Q11. What is a hierarchical relationship? [Basic]

A special lookup **only available on the User object** that relates a user to another user (e.g., standard `ManagerId` field or a custom "Mentor" field). It prevents circular references (a user can't directly/indirectly be their own manager). Used in approval processes ("Manager" / "Related User" approvers) and Flow.

---

### Q12. Explain external lookup vs indirect lookup. [Advanced]

Both are used with **Salesforce Connect / External Objects** (`__x`).

| | External Lookup | Indirect Lookup |
|---|---|---|
| Parent | External object | Standard or custom object |
| Child | Standard, custom, or external object | External object |
| Matching key | Parent's `ExternalId` standard field | A **custom unique External ID field** on the Salesforce parent |
| Example | `Order_Line__x` (child) → `Order__x` (parent), or a custom object `Shipment__c` → `Order__x` | `SAP_Invoice__x.Customer_Number__c` matches `Account.SAP_Customer_Number__c` |

Use case: show ERP invoices (external, not stored in Salesforce) on an Account's related list without copying data → **Indirect lookup** from `Invoice__x` to `Account` via `Account.ERP_Id__c`.

---

### Q13. How do you convert a lookup to master-detail? [Intermediate]

Preconditions:
1. **Every** existing child record must have a value in the lookup field (no nulls). Backfill first via Data Loader/Flow.
2. Child object must not already have 2 MD relationships.
3. The child object must be a **custom** object.
4. Child OWD will change to **Controlled by Parent** — existing sharing rules / manual shares on the child are removed, and the Owner field disappears from the child. Communicate this.
5. No conflicting things like the field being used in a way not allowed (e.g., certain rollup/criteria).

Steps: Object Manager → Field → Edit → Change Field Type → Master-Detail Relationship.

### Q14. How do you convert master-detail to lookup? [Intermediate]

- Not allowed while **roll-up summary fields** exist on the master that reference this relationship — delete them first (and update anything referencing them).
- After conversion, the child gets its own **Owner** field again and its OWD becomes independently configurable (it typically defaults to Public Read/Write — review and set it appropriately!).
- Cascade delete stops.

**Follow-up question:** *What's the risk after converting MD → lookup?* — The child OWD may be more open than intended (Public Read/Write), exposing data. Immediately set OWD and sharing.

---

### Q15. Can a master-detail field be optional? [Basic]

No. MD is always required on the detail. If you need optional, use a lookup (you can still enforce "required" via the lookup's *Required* setting or a validation rule when needed).

---

### Q16. What does "Allow reparenting" do? [Basic]

On a master-detail field, it lets users change the master of an existing detail record. Default is off – once created, the detail's master is fixed. Turn it on for cases like moving an Enrollment to a different Course.

---

### Q17. What's the "Sharing Setting" on a master-detail field (Read Only vs Read/Write)? [Intermediate]

Determines what access a user needs on the **master** record to **create, edit, or delete** detail records:
- **Read/Write** (default): user needs Read/Write on the master.
- **Read Only**: Read access on the master suffices.

Lets you allow e.g. instructors who can only *read* a Course to still add Enrollment records.

---

### Q18. How many levels of master-detail can you have? [Basic]

Three levels: Master → Detail → Sub-detail. Roll-up summary fields work on direct children only, but a roll-up on the middle level can itself be rolled up (roll-up of roll-up is allowed in many cases, with restrictions — e.g., can't roll up a formula that references another roll-up in some cases).

---

### Q19. What is the "Clear the value of this field" vs "Don't allow deletion" option on a lookup? [Intermediate]

When creating a lookup, "What to do if the lookup record is deleted?":
- **Clear the value of this field** — default; child keeps existing with blank lookup. Not available if the lookup is *Required*.
- **Don't allow deletion of the lookup record that's part of a lookup relationship** — parent can't be deleted while children reference it.
- **Delete this record also** — cascade delete (custom objects only; not available on many standard-object lookups; Salesforce warns it bypasses security — user can delete child records they don't have access to).

---

### Q20. What is a lookup filter? [Intermediate]

A filter on a lookup/MD field that restricts which records users can select (e.g., Account lookup on Case only shows `Type = 'Customer'`).
- **Required** filter: blocks saving invalid values (enforced on API too).
- **Optional** filter: users can click "Show all results".
- Can reference fields on the source record, the target record, the current user, profile, role.
- Limit: ~5 active required lookup filters per object.
- Developer gotcha: required lookup filters are enforced in Apex DML too, so test data must satisfy them.

---

## 3. Roll-Up Summaries & Formula Fields

### Q21. What is a roll-up summary field? What functions are supported? [Basic]

A read-only field on the **master** in a master-detail relationship (plus some standard relationships, e.g., Account ← Opportunity, Opportunity ← OpportunityLineItem, Campaign ← CampaignMember… check docs) that aggregates detail records:
- **COUNT**, **SUM**, **MIN**, **MAX**.
- Optional filter criteria (e.g., SUM of Amount where `Status__c = 'Paid'`).

Recalculation is automatic and part of the save transaction (step in order of execution: roll-ups → parent goes through save → grandparent).

---

### Q22. What can't roll-up summaries do, and what are the alternatives? [Intermediate]

Limitations:
- Only on **master-detail** (and specific standard relationships). Not on lookups.
- Can't roll up **non-deterministic formulas** (e.g., formula using `TODAY()`, `NOW()`, or cross-object references).
- Limited filter criteria (can't filter on some field types / formulas with cross-object refs).
- No AVERAGE directly (compute SUM/COUNT with a formula).
- Max per object (~25 default, up to 40).

Alternatives for lookups or complex logic:
| Option | Notes |
|---|---|
| **Record-triggered Flow** | Count/sum via Get Records + loop or aggregate collection; must handle insert/update/delete/undelete & reparenting |
| **Apex trigger** with `AggregateResult` | Most control; bulk-safe; handle reparenting (old parent and new parent) |
| **DLRS (Declarative Lookup Rollup Summaries)** | Open-source managed package |
| **Scheduled/Batch recalculation** | For huge volumes to avoid lock contention |

Developer follow-up: *What edge cases must a custom roll-up trigger handle?* — insert, update (amount changes + **parent changes**: recalc old & new parent), delete, **undelete**, bulk 200 records across many parents, and row-locking on hot parents (data skew).

---

### Q23. What is a formula field? Are formula values stored? [Basic]

A read-only field calculated **at read time** (not stored), using fields on the same record or parent records (cross-object, up to 10 relationships away). Return types: Checkbox, Currency, Date, Date/Time, Number, Percent, Text, Time.

Because they're calculated on read:
- They don't fire triggers/flows when the "value changes" (nothing actually changes in the DB).
- Formula fields **can** be used in SOQL `WHERE`, but are typically **non-selective** unless the formula is deterministic and Salesforce has a custom index on it (Support can index certain deterministic formulas).
- They don't take storage.

---

### Q24. What are formula limits? [Intermediate]

- **3,900 characters** of formula text.
- **Compile size**: 15,000 bytes (compiled; includes referenced formulas). Error "Compiled formula is too big to execute" — fix by simplifying, using `CASE` instead of nested `IF`, moving logic into a helper field updated by Flow, or splitting.
- **Spanning relationships**: references across objects count toward the ~15 unique relationship limit per object.
- Max 10 relationships deep (`Opportunity.Account.Owner.Manager...`).

---

### Q25. Common formula functions you'd use? Give examples. [Basic]

```text
/* Days open on a Case */
IF(IsClosed, ClosedDate - CreatedDate, NOW() - CreatedDate)

/* Text from picklist */
TEXT(StageName)

/* Picklist comparison */
ISPICKVAL(Status__c, 'Approved')

/* Hyperlink to record */
HYPERLINK('/' & Id, Name, '_self')

/* Image formula (traffic light) */
IMAGE(CASE(Priority__c, 'High', '/img/samples/light_red.gif',
                       'Medium', '/img/samples/light_yellow.gif',
                       '/img/samples/light_green.gif'), 'Priority')

/* Null-safe numeric */
BLANKVALUE(Discount__c, 0)

/* Cross-object */
Account.Owner.Email
```

Useful: `ISBLANK` (preferred over `ISNULL` – works for text), `ISCHANGED`/`PRIORVALUE`/`ISNEW` (validation rules/workflow contexts only — **not** formula fields), `CASE`, `REGEX` (validation rules), `VLOOKUP` (validation rules, custom objects), `ADDMONTHS`, `WEEKDAY`, `TODAY()`, `$User`, `$Profile`, `$Setup` (hierarchy custom settings), `$CustomMetadata`, `$Label`, `$Permission` (custom permissions).

---

### Q26. `ISBLANK` vs `ISNULL`? [Basic]

`ISBLANK` works on text and number fields; for text, empty string counts as blank. `ISNULL` treats empty text as *not null* (text fields are never null in formulas), so it's unreliable for text. Salesforce recommends `ISBLANK` for new formulas. Also check the "Treat blank fields as zeroes / blanks" option on number formulas.

---

### Q27. Can a formula field reference a long text area field? A roll-up summary? [Intermediate]

- **Long Text Area / Rich Text**: can't be referenced in most formula functions (limited support).
- **Roll-up summary**: yes, a formula can reference a roll-up summary on the same object (common: `Total_Paid__c / Total_Due__c`).
- **Formula referencing a formula**: yes, but compile size accumulates.

---

### Q28. Why can't I use a formula field in a roll-up summary? [Intermediate]

You can — **only if it's deterministic and doesn't reference cross-object fields or `NOW()/TODAY()`** and certain other functions. The roll-up must be recalculable when the detail is saved; non-deterministic values change without a save.

---

### Q29. How do you make a formula field "real-time" vs storing values? When would you store instead? [Advanced]

Use a **stored field updated by a before-save flow / trigger** instead of a formula when:
- You need to **filter/index** on it for performance (formula non-selective).
- You need history tracking on the value.
- You need to use it in roll-ups when it's non-deterministic.
- You need it in **Data Cloud** / external syncs where formulas may not stream as change events (formula changes don't fire CDC).
- Compile size is exceeded.

Trade-off: stored values can go stale if source fields change on other records (cross-object) — need automation on the parent too.

---

### Q30. What is a cross-object formula and what's its sharing behavior? [Intermediate]

A formula referencing parent fields (`Account.Industry` on Contact). It displays the value **even if the user doesn't have access to the parent record** (formula fields bypass record-level sharing on the referenced parent but still respect FLS of the formula field itself). This is a classic interview gotcha — be careful exposing sensitive parent data through formulas.

---

## 4. Validation Rules

### Q31. What is a validation rule and when does it run? [Basic]

A formula that returns `TRUE` when data is **invalid**, blocking save with an error message (on the top of page or next to a field).

In the order of execution it runs **after before-save flows and before triggers** (system validation + custom validation step), and before duplicate rules & the actual save. It runs for UI, API, Data Loader, Apex DML, and Flows.

Example – Close date can't be in the past for open opps:
```text
AND(
  NOT(IsClosed),
  CloseDate < TODAY()
)
```

---

### Q32. How do you bypass validation rules for integrations/data loads? [Intermediate]

Best practice: **Custom Permission** + permission set.
```text
AND(
  NOT($Permission.Bypass_Validation),
  ISBLANK(Phone)
)
```
Assign "Bypass Validation" permission set to the integration user (or temporarily to a data-migration user).

Alternatives (less ideal): hierarchy custom setting checkbox (`$Setup.Bypass__c.Validation__c`), or checking `$Profile.Name` (brittle; hardcoded names).

Don't: deactivate rules in production during loads (risky, forgettable).

---

### Q33. Can validation rules reference parent/related fields, prior values, or other records? [Intermediate]

- **Parent fields**: yes (`Account.Type`).
- **Prior values**: `PRIORVALUE(Field)`, `ISCHANGED(Field)`, `ISNEW()`.
- **Child records**: no — use a roll-up summary on the parent and validate against it, or Apex.
- **Unrelated records**: `VLOOKUP` (custom objects only, limited) or Apex.
- Example: Prevent stage moving backwards:
```text
AND(
  ISCHANGED(StageName),
  CASE(StageName, 'Prospecting',1,'Qualification',2,'Proposal',3,'Closed Won',4,0)
  <
  CASE(TEXT(PRIORVALUE(StageName)), 'Prospecting',1,'Qualification',2,'Proposal',3,'Closed Won',4,0)
)
```
*(Note: `PRIORVALUE` on a picklist returns a value you wrap in `TEXT()`.)*

---

### Q34. Validation rule vs Apex `addError()` vs Flow custom error — when to use which? [Advanced]

| Need | Choice |
|---|---|
| Single-record, field-based check | **Validation rule** (declarative, easy to maintain) |
| Check depends on child/unrelated records, aggregated queries, callout-free complex logic | Apex trigger `addError()` |
| Admin-maintained, record-triggered, needs related data | Record-triggered Flow with **Custom Error** element (available in before- and after-save record-triggered flows) |

Order-of-execution nuances:
- A **before-save flow** runs *before* validation rules, so validation rules evaluate the values the flow set.
- After a (legacy) **workflow field update**, before/after update triggers re-run once and system validation re-runs, but **custom validation rules do not re-run**.

---

### Q35. Validation rule errors appear during a data load of 10k records — how do you handle? [Intermediate]

- Data Loader writes `error.csv` per failed row; fix and reload only failures.
- Consider the bypass permission for migration users.
- If loading via Apex/`Database.insert(records, false)` you get partial success and per-row errors.
- Communicate with business — validation failures often reveal genuine data quality issues worth fixing in source.

---

## 5. Record Types, Page Layouts, Dynamic Forms

### Q36. What are record types and what do they control? [Basic]

Record types let one object support multiple business processes. They control:
- **Picklist values** available (per record type).
- **Page layout** assignment (profile × record type matrix) — or Lightning Record Page activation by app/record type/profile.
- **Business processes** for Lead (Lead Process), Opportunity (Sales Process), Case (Support Process), Solution — which status/stage values are available.
- Can be used in validation rules, flows, sharing rules (criteria-based on `RecordTypeId`? → Record type can be a criteria field), reports.

They do **not** control record-level security. A user's access to *create* records of a record type comes from **profile or permission set** record type assignments. Permission sets can grant additional record types, but the user's **default** record type is set on the profile.

---

### Q37. How do you get a record type Id in Apex without hardcoding? [Basic]

```apex
Id rtId = Schema.SObjectType.Account
    .getRecordTypeInfosByDeveloperName()
    .get('Business_Account')
    .getRecordTypeId();
```
Use **DeveloperName**, not label (labels can be translated/changed). No SOQL needed.

---

### Q38. Page Layout vs Lightning Record Page vs Compact Layout vs Dynamic Forms. [Intermediate]

| Component | Controls |
|---|---|
| **Page Layout** | Fields, sections, related lists, buttons/actions on the record detail; field read-only/required *on the layout* (UI only) |
| **Lightning Record Page** (Lightning App Builder) | Overall page composition: components, tabs, regions; activation per org/app/record type/profile/form factor |
| **Compact Layout** | Highlights panel fields & mobile card (first 4–10 fields) |
| **Dynamic Forms** | Fields & sections placed directly on the Lightning page as components, each with **visibility rules** — replaces "Record Detail" component's dependency on page layouts |
| **Dynamic Actions** | Visibility rules for actions/buttons in the highlights panel |
| **Path** | Guidance for picklist stages |

Important: layout-level "Required/Read-only" is **UI only** — the API/Data Loader ignores it. For real enforcement use field-level required (universally required), validation rules, or FLS.

---

### Q39. What are Dynamic Forms and their benefits/limitations? [Intermediate]

Dynamic Forms lets you migrate fields/sections from the page layout onto the Lightning record page as individual components with **component visibility filters** (e.g., show "Scholarship Details" section only when `Type__c = 'Scholarship'`, user has permission X, or on desktop vs phone).

Benefits:
- Fewer page layouts & record types needed just for showing/hiding fields.
- Faster page loads (only renders visible fields).
- Granular, rule-based UI.

Status (2026): Available for custom objects and **most standard objects** (expanded across releases), supported on **mobile**. Check the "Dynamic Forms supported objects" doc for exceptions.

Limitations / notes:
- Visibility is **UX only, not security** — hidden fields are still reachable via API/reports if FLS allows.
- Page layouts are still used for related lists (unless you use Related List components), Salesforce Classic, and some features (e.g., mobile in older orgs, quick action layouts).

---

### Q40. How many page layouts does a user see for a given record? [Basic]

Exactly one: determined by **Profile + Record Type** in Page Layout Assignment (Classic/Lightning when the Lightning page uses the "Record Detail" component). With Dynamic Forms, the Lightning page's field components drive what's shown instead.

---

### Q41. A user can't see a picklist value on a record. Why? [Intermediate]

Checklist:
1. Value is **not assigned to the record type** (Record Type → Picklist values).
2. For Opportunity/Case/Lead stage/status: not in the **Business/Sales/Support Process** for that record type.
3. Value is **inactive** or the picklist is a restricted global value set without it.
4. **Dependent picklist** – controlling field value doesn't include it.
5. User is creating with a different record type than expected.
6. Translation workbench label confusion.

---

### Q42. What are field-level "Required" options and where do they apply? [Intermediate]

| Where set | Enforced in UI | Enforced in API/Apex |
|---|---|---|
| Field definition "Required" (universally required) | ✅ | ✅ |
| Page layout required | ✅ (that layout only) | ❌ |
| Dynamic Forms field "Required" | ✅ UI | ❌ |
| Validation rule `ISBLANK` | ✅ | ✅ (can be bypassed via custom permission logic) |

Universally required fields **can't** be removed from page layouts and aren't allowed on some field types.

---

### Q43. What are Lightning Record Page activation levels and precedence? [Intermediate]

Activation can be **Org Default**, **App Default**, or **App + Record Type + Profile** (and form factor). Most specific wins: App+RT+Profile > App Default > Org Default. A common bug: "I changed the page but the user doesn't see it" — there's a more specific assignment overriding.

---

## 6. Field Types & External IDs

### Q44. List Salesforce field data types and gotchas. [Basic]

| Type | Notes |
|---|---|
| Auto Number | System-generated, read-only; can be External ID |
| Checkbox | Defaults false; never null |
| Currency | Multi-currency adds `CurrencyIsoCode`; precision 18 total |
| Date / Date/Time / Time | Date/Time stored in UTC, displayed in user TZ |
| Email / Phone / URL | Format validation (email) |
| Number / Percent | Specify length & decimals |
| Geolocation | Compound field (lat/long), used with `DISTANCE()` |
| Picklist | Single select; restricted/unrestricted; global value sets; dependent picklists |
| Multi-select Picklist | Stored `;`-delimited; hard to report/filter (`INCLUDES` in SOQL) – avoid when possible |
| Text (255), Text Area (255), Long Text Area (up to 131,072), Rich Text Area | Long/Rich text can't be filtered in SOQL `WHERE` |
| Text (Encrypted) | Classic encryption, 175 chars, masked; consider Shield Platform Encryption instead |
| Lookup / Master-Detail / External Lookup / Indirect Lookup / Hierarchy | Relationships |
| Formula / Roll-Up Summary | Calculated |

**Developer gotcha:** Changing a field's data type can cause data loss (e.g., text → number truncates non-numeric values), and is blocked if referenced in Apex.

---

### Q45. What is an External ID and why is it important? [Basic]

A field flagged **External ID** (Text, Number, Email, Auto Number) that stores a record's identifier in an external system.

Benefits:
1. **Upsert** – match on external ID instead of Salesforce Id (Data Loader, Bulk API, Apex `Database.upsert(records, Account.ERP_Id__c)`).
2. **Relationship mapping** during loads – set a parent by its external ID (no lookup of Salesforce IDs needed). In Apex: `opp.Account = new Account(ERP_Id__c='A-100');`
3. **Indexed** automatically → selective queries.
4. Searchable in global search.
5. Used for **indirect lookup** relationships.

Limit: 25 external ID fields per object. Mark also **Unique** when the source guarantees uniqueness (and case-sensitive or not).

**Follow-up:** *Upsert with external ID matches multiple records?* → Error (`DUPLICATE_EXTERNAL_ID`), nothing written for that row.

---

### Q46. What is a global value set? [Basic]

A reusable, restricted picklist value list shared across multiple picklist fields/objects (e.g., "Countries" or "Academic Level"). Changes propagate to all fields using it. Global value sets are always **restricted**.

---

### Q47. What's a restricted picklist? [Basic]

A picklist that only accepts values in its defined list — **enforced via API too**. Unrestricted picklists accept any value via API (adds "inactive"/unknown value silently), which causes data-quality drift. Prefer restricted.

---

### Q48. What are dependent picklists? [Basic]

A picklist whose available values depend on a **controlling field** (picklist or checkbox). E.g., `Country` → `State`. A dependent picklist can itself be controlling for another (chain), with limits on total values. Multi-select picklists can be dependent but **can't** be controlling. Built-in State & Country Picklists are a special standard feature for addresses.

---

### Q49. When should you avoid multi-select picklists? [Intermediate]

When you need:
- Reporting by individual value (grouping is by the whole combination).
- Filtering/indexing performance.
- Integration simplicity.
- Roll-ups or flows that branch on values.

Alternative: a child junction object (e.g., `Student_Interest__c`) or a checkbox per option if the list is small and stable.

---

### Q50. What is field history tracking and its limits? [Intermediate]

- Tracks old/new values for up to **20 fields per object** (more with **Field Audit Trail**, part of Shield – up to 60 fields, retention up to 10 years).
- Standard retention: **18 months** in the org, 24 months via API.
- Long text area changes are tracked as "changed" without values.
- History is queryable: `AccountHistory`, `Invoice__History`.

---

### Q51. What is the difference between "Unique" and "External ID"? [Basic]

- **Unique** – enforces no duplicate values (case-sensitive option for text).
- **External ID** – indexed and usable for upsert/relationship matching.
They're independent; commonly both are checked for integration keys.

---

## 7. Big Objects

### Q52. What are Big Objects? [Intermediate]

Objects designed to store **billions of records** with consistent performance (e.g., audit logs, historical transactions, IoT data, archived enrollments).

- **Standard big objects**: e.g., `FieldHistoryArchive` (Field Audit Trail).
- **Custom big objects**: API name ends `__b`; defined via **Metadata API** (or Setup UI for basic creation), fields + an **index** (up to 5 fields; composite primary key; defines both uniqueness and query paths). Index cannot be changed after deployment.

---

### Q53. What are big object limitations? [Advanced]

- SOQL must filter on index fields **in order** (leading fields first; only the last field filtered can use a range); no arbitrary `WHERE`.
- No triggers, flows, validation rules, workflows, or sharing (no record-level security — only object/field permissions).
- No standard UI (build an LWC to display).
- Inserting a record with the same index values **overwrites** (idempotent upsert-like behavior).
- DML via `Database.insertImmediate()` in Apex (not standard `insert`), deletes via `Database.deleteImmediate()`.
- Not transactional with standard DML in same way — mixing has restrictions; can't roll back.
- Supported field types are limited (Text, Number, DateTime, Lookup, Long Text Area, Email, Phone, URL).
- **Async SOQL** was the original way to query/aggregate big objects at scale but **has been retired** — use standard SOQL on the index, Batch Apex, or Bulk API for extraction.

---

### Q54. Big Objects vs Data Cloud vs external archive? [Advanced]

| Need | Choice |
|---|---|
| Keep archived records inside the platform, queryable by key, cheap storage | Big objects |
| Unify data from many sources, segmentation, calculated insights, AI grounding | Data Cloud (rebranded *Data 360* in late 2025) |
| Long-term compliance archive, analytics in warehouse | External (Snowflake/S3) + Salesforce Connect if needed in UI |
| Salesforce-managed archiving | Salesforce **Archive** product (paid) |

Connect to your experience: in your Data Cloud multi-org project, you'd note that Data Cloud ingests from multiple orgs via CRM connectors — a better fit than big objects for cross-org unification.

---

## 8. Custom Metadata vs Custom Settings vs Custom Labels

### Q55. Compare Custom Metadata Types, Custom Settings and Custom Labels. [Intermediate]

| Feature | Custom Metadata Type (`__mdt`) | Hierarchy Custom Setting | List Custom Setting | Custom Label |
|---|---|---|---|---|
| Records are metadata? | **Yes** – deployable via change sets/packages/SFDX | No (data) | No (data) | Yes (metadata) |
| Per user/profile values | No (unless you model it) | **Yes** (org → profile → user override) | No | No (but translatable per language) |
| Access in Apex | `My_Config__mdt.getInstance('Dev')`, `getAll()`, or SOQL (doesn't count toward SOQL query limits, except for long text area fields) | `My_Setting__c.getInstance()` / `getOrgDefaults()` – cached, no SOQL | `getAll()`, `getInstance(name)` – cached | `System.Label.My_Label` |
| Access in formulas/validation | `$CustomMetadata.Type.Record.Field` | `$Setup.Setting.Field` | ❌ | `$Label.Name` |
| Access in Flow | Get Records | Yes (`$Setup` global variable) | Get Records | `$Label` |
| Relationships | Metadata relationships (to other CMT, entity, field) | None | None | None |
| Editable in prod without deploy | Yes via Setup, but meant to be deployed; protected in packages | Yes | Yes | Yes |
| DML in Apex | Not via normal DML — use `Metadata.Operations.enqueueDeployment()` (async metadata deploy) | Yes | Yes | No |
| Packaging protection | Protected records hidden from subscribers | Protected setting | Protected | Protected labels |
| Typical use | Config mappings, feature toggles, routing tables, integration endpoints, trigger handler switches | User/profile-specific switches (e.g., bypass automation for integration user) | Legacy static lookup lists | UI text, error messages, translations |

Note: **List custom settings** — Salesforce recommends Custom Metadata instead; creating new list custom settings is disabled by default (Schema Settings → "Manage list custom settings type" must be enabled).

---

### Q56. Why are custom metadata types preferred for configuration? [Intermediate]

- **Deployable with records** – config moves through sandboxes → prod with the code (no manual post-deploy data steps).
- **Cached**, and `getInstance`/`getAll` don't consume SOQL limits.
- Testable – records visible in tests without `SeeAllData`.
- Packagable/upgradable.
- Can be referenced in formula fields, validation rules, flows, and default values.
- Supports metadata relationships (e.g., point to a field: `EntityDefinition` + `FieldDefinition`) — great for generic frameworks.

---

### Q57. When would you still use a hierarchy custom setting? [Intermediate]

When the value must differ **per user or per profile** at runtime with org default fallback — e.g., `Automation_Bypass__c.getInstance().Disable_Triggers__c` set for the Integration user only, or a temporary user-specific override during a data migration. Also when admins need quick in-prod data edits that shouldn't require a deployment.

Modern alternative: **Custom Permissions** assigned via permission sets (`FeatureManagement.checkPermission('Bypass_Triggers')`), which are also deployable and more auditable.

---

### Q58. Can you write custom metadata records from Apex? [Advanced]

Not via normal DML. Use the **Metadata API in Apex**: build `Metadata.CustomMetadata` objects and call `Metadata.Operations.enqueueDeployment(container, callback)` — async, requires a `Metadata.DeployCallback`. In tests you can't actually deploy; you'd mock it. For test isolation of CMT-driven logic, wrap reads in a selector class you can stub.

---

### Q59. Custom label limits and uses? [Basic]

- Up to **5,000** custom labels per org, each up to **1,000 characters**.
- Translatable via Translation Workbench.
- Used in Apex (`System.Label.X`), LWC (`import lbl from '@salesforce/label/c.X';`), Aura, Visualforce (`$Label.X`), Flows, formulas.
- Dynamic label access in Apex: `System.Label.get('namespace', 'LabelName', 'language')` (newer API).

---

### Q60. How do you handle environment-specific values (endpoints, keys)? [Advanced]

- **Named Credentials + External Credentials** for endpoints & auth (secrets never in code/CMT). This is the current model (the newer External Credential framework introduced in Winter '23 replaced legacy named credentials for new builds).
- **Custom Metadata** for non-secret per-environment config (records can be different per sandbox; protect them or use post-refresh scripts / `SandboxPostCopy` Apex interface to adjust).
- Avoid storing secrets in custom settings/labels.

---

### Q61. What is the `SandboxPostCopy` interface? [Intermediate]

An Apex interface whose `runApexClass(SandboxContext ctx)` method executes automatically after a sandbox is created/refreshed (you specify the class at sandbox creation). Use it to mask emails, update endpoints, create test users, or reset custom settings.

---

## 9. Schema Builder & Data Import Tools

### Q62. What is Schema Builder? [Basic]

A drag-and-drop visual tool (Setup → Schema Builder) to view objects, fields and relationships, and to create objects/fields. Notes: fields created there are **not added to page layouts** automatically, FLS must be reviewed afterwards, and large schemas get crowded (filter objects). Good for ERDs during design discussions; many teams also use external ERD tools for documentation.

---

### Q63. Data Import Wizard vs Data Loader. [Basic]

| Feature | Data Import Wizard | Data Loader |
|---|---|---|
| Where | Browser, in Setup | Desktop app (Win/Mac) + CLI (Windows/Linux for batch mode) |
| Max records | **50,000** per import | **5 million** (recommended upper bound; for bigger use Bulk API directly) |
| Objects | Accounts, Contacts, Leads, Solutions, Campaign Members, Person Accounts, **custom objects** | **All** objects supported by API |
| Operations | Insert, Update, Upsert ("Add new and update existing") | Insert, Update, Upsert, **Delete**, **Hard Delete** (Bulk API), **Export**, **Export All** (includes deleted/archived) |
| Duplicate handling | Built-in matching on name/email/external ID for some objects | You use external IDs/upsert |
| Workflow/automation triggering | Option to **not** trigger workflow/process (for some objects) | Always triggers automation (bypass via custom permission) |
| Scheduling | No | Yes (CLI / command line) |
| Bulk API | No choice | Option to use Bulk API (v1 or Bulk API 2.0 depending on version) |

Other tools: **Dataloader.io** (MuleSoft, web), **Workbench** (community tool; not officially supported), **sf CLI** (`sf data import tree`, `sf data upsert bulk`), ETL tools (Informatica, Jitterbit, MuleSoft).

---

### Q64. Best practices for a large data migration (e.g., 2M student records)? [Advanced]

1. **Load order** by dependency: Users → Accounts → Contacts → Programs/Terms → Enrollments → Activities/files.
2. Use **External IDs** on every object for upsert & relationship mapping (re-runnable, idempotent loads).
3. **Bulk API 2.0** (parallel; switch to serial if lock errors on parent records).
4. **Bypass/disable automation** via custom permissions; defer heavy flows/triggers; disable non-essential validation for the migration user only.
5. **Defer sharing calculations** (Support-enabled feature) and consider setting records to a single owner temporarily… beware **ownership skew** (>10k records owned by one user) — assign a non-role or top-of-hierarchy integration user.
6. **Sort child records by parent ID** to reduce lock contention.
7. Validate in a **Full sandbox** with production-like volumes; record timing.
8. Post-load: recalc sharing, rebuild roll-ups if bypassed, reconcile record counts and checksums.
9. Turn off email deliverability during loads in sandboxes to avoid spamming.

---

### Q65. What is "Export" vs "Export All" in Data Loader? [Basic]

- **Export**: active records only.
- **Export All**: includes soft-deleted (Recycle Bin) and **archived** activities (SOQL `ALL ROWS` equivalent / `queryAll`).

---

### Q66. What is Hard Delete? [Intermediate]

Deletes records **permanently**, bypassing the Recycle Bin. Only via Data Loader with Bulk API enabled and requires the **Bulk API Hard Delete** permission. Use for large clean-ups where Recycle Bin capacity is a concern.

---

### Q67. How does Data Loader handle relationships during insert? [Intermediate]

Two options:
1. Supply the Salesforce **Id** of the parent in the lookup column (requires pre-extraction & VLOOKUP).
2. Map via the parent's **External ID** in the mapping step (e.g., `Account:ERP_Id__c`), so Data Loader resolves the parent automatically.

---

### Q68. What's the difference between Bulk API 1.0 and 2.0 from an admin perspective? [Intermediate]

- **Bulk API 2.0** – simplified; Salesforce handles batching automatically (records split into internal chunks of 10k), single job per operation, CSV only, daily limits measured in records (e.g., ~150 million records/24h for ingest — verify), easier error retrieval.
- **Bulk API 1.0** – you manage batches (max 10,000 records per batch), supports serial/parallel concurrency mode explicitly, XML/JSON/CSV.
- Data Loader recent versions support Bulk API 2.0 as an option.

---

## 10. Design Exercises

### Q69. Design a data model for a university's admissions and enrollment (custom vs Education Cloud). [Advanced]

**Option A – Education Cloud (preferred if licensed):**
- Learners: **Person Accounts**.
- Programs & courses: `LearningProgram`, `LearningCourse`, `CourseOffering`, `AcademicTerm`.
- Enrollments: `LearnerProgram` (learner in a program), `CourseOfferingParticipant` (learner in a course offering), `AcademicTermEnrollment`.
- Admissions: `IndividualApplication` with application timelines / review.
- Extend with custom fields; add custom objects only for gaps (e.g., `Scholarship_Award__c` MD to `IndividualApplication` or Person Account).
- *(Verify object API names in your Education Cloud org — the model has evolved over releases.)*

**Option B – Pure custom model:**
```
Account (Person Account: Student)
   └─< Application__c (Lookup: Student, Lookup: Program__c, Status)
Program__c
   └─< Course__c (MD)
Term__c
Course_Offering__c (MD Course__c, Lookup Term__c, Lookup Instructor User)
Enrollment__c (junction: MD Course_Offering__c, Lookup Student Account)
```
Discussion points interviewers love:
- Why Enrollment uses MD to Course Offering (roll-up "Enrolled Count", cascade) but a **lookup to Student**. Account *can* be a master (standard objects can be masters, just not details), but a lookup keeps enrollment sharing independent of the student's ownership and avoids cascade-deleting academic history.
- Capacity enforcement: roll-up count + validation rule `Enrolled_Count__c > Capacity__c` (note roll-up evaluated after save — use Apex/Flow before-save check for race conditions).
- Sharing: advisors see only their students (criteria/owner sharing, teams, or Apex managed sharing).

---

### Q70. How would you model "Contacts can belong to multiple Accounts"? [Intermediate]

Enable **Contacts to Multiple Accounts** (`AccountContactRelation`). Each contact has one primary (direct) account (`AccountId`) and multiple indirect relationships with roles, start/end dates. Avoid building a custom junction unless you need features not supported.

---

### Q71. Model "an Opportunity can have multiple Partner companies with commission %". [Intermediate]

Options: standard `Partner`/`OpportunityPartner` (limited, no custom fields) — so build a custom junction `Opportunity_Partner__c` with MD to Opportunity and lookup to Account (Partner), with `Commission_Percent__c`. Roll-up total commission on Opportunity; validation that total ≤ 100%.

---

### Q72. How do you decide between storing data in Salesforce vs accessing it externally (Salesforce Connect)? [Advanced]

| Factor | Store in Salesforce | Salesforce Connect (External Objects) |
|---|---|---|
| Data volume | Moderate; storage costs | Huge; no storage cost |
| Need automation (triggers/flows) on it | Yes | Very limited (no Apex triggers on external objects) |
| Real-time accuracy from source | Needs sync | Always live |
| Reporting | Full | Limited |
| Offline/availability | Available even if source down | Depends on source availability |
| Writes | Native | Writable external objects possible (OData) |

Mention Data Cloud **zero-copy** federation as another modern option for analytics/AI use cases.

---

### Quick Revision Table

| Concept | One-liner |
|---|---|
| MD | Required, cascade delete, Controlled by Parent, roll-ups, max 2 per object |
| Lookup | Optional, independent owner/sharing, 40 relationships max total |
| Junction | Two MDs; first = primary (owner/look) |
| Formula | Calculated on read, cross-object, bypasses parent record sharing |
| Validation rule | TRUE = error; runs after before-save flow/before triggers |
| Record Type | Picklists + layouts + processes, not security |
| CMT | Deployable config, cached, no SOQL limit (except long text) |
| Hierarchy setting | Per user/profile override |
| Import Wizard | 50k, limited objects |
| Data Loader | 5M, all objects, delete/hard delete/export |
