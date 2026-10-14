# 01 — OmniStudio Fundamentals

> **Audience:** Salesforce developer, ~2 yrs on Education Cloud, targeting 3+ yr roles at Industries-cloud partners.
> **As of:** October 2026. OmniStudio naming, runtime and packaging changed several times between 2020 and 2025. Anything marked **⚠ Verify** is release-dependent or something I'm not fully sure about. Check it against current Salesforce Help / Release Notes before you quote it in an interview.

---

## Table of Contents

**Section A: What OmniStudio is and where it came from**
- Q1. What is OmniStudio? — [Basic]
- Q2. Where did OmniStudio come from (Vlocity history)? — [Basic]
- Q3. Which Salesforce products include OmniStudio? — [Basic]
- Q4. What does "declarative-first, low-code" mean for OmniStudio, and who builds with it? — [Basic]
- Q5. What are the main OmniStudio components and how do they fit together? — [Basic]
- Q6. What were the old names of the components? — [Basic]
- Q7. Explain the "three layers" model: digital interaction, service management, and the data layer. — [Intermediate]

**Section B: Packaging and runtime**
- Q8. What is the "managed package runtime" of OmniStudio? — [Intermediate]
- Q9. What is the "standard runtime" (also called on-platform or native)? — [Intermediate]
- Q10. Which standard objects store OmniStudio components in the standard runtime? — [Intermediate]
- Q11. How does migration from the managed package to standard objects work? — [Advanced]
- Q12. What are the main differences between the managed package and the standard runtime? — [Advanced]
- Q13. What do namespaces such as `vlocity_ins`, `vlocity_cmt`, `vlocity_ps` and `omnistudio` mean? — [Intermediate]
- Q14. What are Angular OmniScripts, and why do they matter now? — [Intermediate]
- Q15. What are OmniStudio Settings / Custom Settings and why do they matter? — [Intermediate]

**Section C: Components in a little more depth**
- Q16. What is an OmniScript? — [Basic]
- Q17. What is a FlexCard? — [Basic]
- Q18. What is a Data Mapper (formerly DataRaptor)? — [Basic]
- Q19. What is an Integration Procedure? — [Basic]
- Q20. What are Expression Sets and Decision Matrices? — [Intermediate]
- Q21. What is the Business Rules Engine (BRE) and how does it relate to OmniStudio? — [Intermediate]
- Q22. What are Document Generation and other adjacent OmniStudio features? — [Intermediate]
- Q23. What is OmniOut? — [Advanced]

**Section D: Choosing a tool — OmniStudio vs Flow vs LWC vs Apex**
- Q24. When should you use OmniStudio instead of Screen Flow? — [Intermediate]
- Q25. When should you use LWC instead of OmniStudio? — [Intermediate]
- Q26. When should you use Apex instead of an Integration Procedure? — [Intermediate]
- Q27. Integration Procedure vs Autolaunched Flow for back-end orchestration? — [Advanced]
- Q28. Can OmniStudio and Flow work together? — [Intermediate]
- Q29. What licensing points should you know? — [Intermediate]

**Section E: Designers and tooling**
- Q30. What designers does OmniStudio provide? — [Basic]
- Q31. Walk through the OmniScript Designer. — [Intermediate]
- Q32. Walk through the FlexCard Designer. — [Intermediate]
- Q33. Walk through the Data Mapper and Integration Procedure designers. — [Intermediate]
- Q34. What is the OmniStudio app and how do admins reach the designers? — [Basic]

**Section F: Education Cloud and Industries context**
- Q35. How is OmniStudio used in Education Cloud? — [Intermediate]
- Q36. How is OmniStudio used in other Industries clouds? — [Intermediate]
- Q37. What does a typical OmniStudio project team and delivery look like at an Indian SI partner? — [Basic]
- Q38. What are the most common OmniStudio anti-patterns? — [Advanced]
- Q39. How do OmniStudio components handle security (CRUD/FLS, sharing)? — [Advanced]
- Q40. Where is OmniStudio heading (Agentforce, standard runtime, etc.)? — [Advanced]

---

## Section A: What OmniStudio is and where it came from

### Q1. What is OmniStudio? — [Basic]

**Answer:**
OmniStudio is a set of declarative, low-code tools on Salesforce for building guided, industry-specific digital experiences and the data and integration layer behind them. You use it to build:

- **Guided UI processes** (multi-step forms and wizards): **OmniScripts**
- **Contextual, at-a-glance UI cards** (e.g. a "customer 360" view): **FlexCards**
- **Declarative data read/write/transform**: **Data Mappers** (formerly **DataRaptors**)
- **Server-side orchestration** of multiple data and API calls in one round-trip: **Integration Procedures (IPs)**
- **Rules, calculations and lookup tables**: **Expression Sets** and **Decision Matrices** (formerly Calculation Procedures and Calculation Matrices)

Its main value is that complex, repeatable industry processes (applying for a loan, enrolling a student, filing a claim, onboarding a patient) can be built by configuration, with JSON as the common data format, and reused across channels (Lightning, Experience Cloud, and off-platform via OmniOut).

**Interview framing:** "OmniStudio is to Industries clouds what Flow is to core Salesforce. It's the declarative layer, but it's built around a JSON data model and server-side orchestration, so it suits complex guided processes and integrations that would turn into large Flows or lots of custom Apex and LWC."

**Follow-ups:**
- *Is OmniStudio free with every org?* No. It comes with specific Industries licenses (see Q3 and Q29).
- *What's the common data format?* JSON. Every component reads and writes JSON. This is why JSON paths and merge fields come up so much in interviews.

---

### Q2. Where did OmniStudio come from (Vlocity history)? — [Basic]

**Answer:**
- **Vlocity, Inc.** was an ISV founded in 2014 by former Salesforce and Siebel people. It built industry-specific apps on Salesforce as **managed packages** for Communications, Media & Energy, Insurance, Health, and Public Sector.
- Vlocity's core tooling was OmniScripts, DataRaptors, Integration Procedures, Cards (later FlexCards), and Calculation Procedures/Matrices. These are the "Vlocity tools".
- **Salesforce acquired Vlocity in 2020.** The deal was announced in February 2020 and closed mid-2020, for about $1.33B.
- After the acquisition Salesforce rebranded the Vlocity verticals as **Industries** clouds (Communications Cloud, Insurance, Health Cloud integration, Public Sector Solutions, Energy & Utilities Cloud, Media Cloud, etc.), and rebranded the tooling as **OmniStudio**.
- The tooling was then decoupled from vertical packages into a standalone **OmniStudio managed package** (namespace `omnistudio`). Later Salesforce began moving it into the **core platform (standard objects/standard runtime)**. See Section B.

**Why it matters in interviews:** many existing implementations, especially at older Comms/Insurance customers, still run on the Vlocity managed packages. Partner interviewers expect you to recognise terms like "Vlocity", "DataPacks", "IDX Workbench", "vlocity_cmt" and "VlocityOpenInterface".

**Follow-ups:**
- *What was "Vlocity Cards"?* The original card framework, built on Angular. **FlexCards** are its LWC-based successor.
- *Why does the Apex interface still say "Vlocity"?* Backward compatibility. `VlocityOpenInterface` kept its name in the managed package. Standard runtime uses `System.Callable` (see file 04).

---

### Q3. Which Salesforce products include OmniStudio? — [Basic]

**Answer:**
OmniStudio is included with, or available as an add-on to, the **Industries** clouds, including:
- Communications Cloud, Media Cloud, Energy & Utilities Cloud
- Financial Services Cloud (FSC), Insurance (FSC Insurance / Insurance for FSC)
- Health Cloud and Life Sciences Cloud
- Public Sector Solutions
- Manufacturing Cloud, Automotive Cloud, Consumer Goods Cloud, Nonprofit/Net Zero (in some editions)
- **Education Cloud** (inclusion and edition details vary; **⚠ Verify** your org's licence)

Exactly which edition includes it, and whether it is a separate SKU, changes over time. **⚠ Verify in the current Salesforce pricing and licensing docs.** The safe interview answer: "OmniStudio comes with Industries cloud licences. A plain Sales/Service Cloud org doesn't get it by default."

**Follow-up:** *How do you check if an org has OmniStudio?* Look for the **OmniStudio** app in the App Launcher, the OmniStudio permission set licences (e.g. "OmniStudio User"/"OmniStudio Admin"), installed packages (Setup → Installed Packages → OmniStudio / Vlocity), or **OmniStudio Settings** in Setup.

---

### Q4. What does "declarative-first, low-code" mean for OmniStudio, and who builds with it? — [Basic]

**Answer:**
- **Declarative-first:** most work is done in drag-and-drop designers and property panels, not code. You configure JSON paths, mappings, conditions and actions.
- **Low-code, not no-code:** developers still write:
  - Custom LWCs embedded in OmniScripts and FlexCards
  - Apex classes invoked via Remote Actions (`VlocityOpenInterface` / `Callable`)
  - Formulas and JSON transformations
  - CSS and styling, and custom templates
- **Who builds:** "OmniStudio Developers/Consultants". In Indian SI teams this is usually a developer role, not an admin role, because debugging JSON, IPs and Apex is technical work.

**Certification:** Salesforce offers the **OmniStudio Developer** and **OmniStudio Consultant** certifications. **⚠ Verify** current names and status, since Salesforce has been reorganising certifications.

---

### Q5. What are the main OmniStudio components and how do they fit together? — [Basic]

**Answer:**

| Layer | Component | Purpose |
|---|---|---|
| Digital interaction (UI) | **OmniScript** | Guided, multi-step UI process |
| Digital interaction (UI) | **FlexCard** | Contextual card UI showing data and actions |
| Service management (orchestration) | **Integration Procedure** | Server-side, multi-step data/API orchestration |
| Data | **Data Mapper** (Extract, Turbo Extract, Transform, Load) | Declarative read, write and transform of Salesforce data and JSON |
| Rules | **Expression Set / Decision Matrix** | Calculations and lookup-table rules |
| Extension | **Apex (Remote Action)**, **custom LWC** | When declarative isn't enough |

**Typical flow:**
```
FlexCard (Student 360) --action--> OmniScript (Enrollment wizard)
     |                                    |
     | data source                        | Integration Procedure Action
     v                                    v
Integration Procedure  <-------------  Integration Procedure
     |-- Data Mapper Extract (Contact, Program Enrollment)
     |-- HTTP Action (external SIS/payment API, via Named Credential)
     |-- Expression Set / Decision Matrix (fee calculation)
     |-- Data Mapper Load (create records)
     |-- Remote Action -> Apex (complex logic)
```

**Key principle:** the UI layer (OmniScript/FlexCard) should call **one IP** that does all server work in one round-trip. That beats calling many Data Mappers from the browser.

---

### Q6. What were the old names of the components? — [Basic]

**Answer:**

| Current name | Former / legacy name | Notes |
|---|---|---|
| **Data Mapper** (Extract, Turbo Extract, Transform, Load) | **DataRaptor** | Renamed in the standard designers around 2023–2024. The managed package UI and many docs and DataPacks still say DataRaptor. **⚠ Verify** the exact release. |
| **FlexCard** | **Vlocity Cards** / "Cards" (Angular) | FlexCards are LWC-based. |
| **OmniScript (LWC)** | OmniScript (Angular) | Angular OmniScripts are legacy. The standard runtime is LWC-only. |
| **Expression Set** | **Calculation Procedure** | Expression Sets belong to the Business Rules Engine. |
| **Decision Matrix** | **Calculation Matrix** | Also part of BRE. |
| **Integration Procedure** | (same) | Unchanged name. Uses `Type_SubType` as its key. |
| **Omnistudio Action** element names | e.g. "DataRaptor Extract Action" → "Data Mapper Extract Action" | Element labels changed with the rename. |
| Standard objects | `OmniProcess`, `OmniDataTransform`, `OmniUiCard` | See Q10. Note the API names did not become "DataMapper". |

**Interview tip:** use both names: "Data Mapper, formerly DataRaptor". Interviewers at partners still say "DR" and "IP" all the time. Note that the standard object for Data Mappers is `OmniDataTransform`, so the API name never said DataRaptor or Data Mapper.

**On Calculation Procedures vs Expression Sets:** be precise. Expression Sets are the BRE successor and are not a one-to-one rename in every respect. Some orgs on the managed package still use Calculation Procedures/Matrices, and a migration path exists. **⚠ Verify** the current migration guidance.

---

### Q7. Explain the "three layers" model: digital interaction, service management, and the data layer. — [Intermediate]

**Answer:**
Salesforce Trailhead describes OmniStudio in layers:
1. **Digital Interaction Layer:** what the user sees. OmniScripts, FlexCards (and the Console/Experience pages that host them).
2. **Service Management Layer:** server-side orchestration. Integration Procedures, plus Expression Sets/Decision Matrices for rules.
3. **Data / Integration Layer:** Data Mappers for Salesforce data, and HTTP Actions/Remote Actions for external systems and Apex.

**Why it matters:** in design discussions, interviewers want to see that you keep **UI dumb** and **logic server-side**. For example: "The OmniScript only collects inputs and displays results; all reads and writes go through one IP; the IP uses Data Mappers and HTTP actions; heavy logic sits in an Apex Remote Action."

---

## Section B: Packaging and runtime

### Q8. What is the "managed package runtime" of OmniStudio? — [Intermediate]

**Answer:**
- The original delivery model. OmniStudio components are stored as records in **custom objects inside a managed package** (e.g. `vlocity_ins__OmniScript__c`, `vlocity_ins__Element__c`, `vlocity_ins__DRMapItem__c`, `vlocity_ins__VlocityCard__c`. Names vary by namespace).
- The runtime engine (Apex classes, LWCs, static resources) also lives in the package, under namespaces like `vlocity_cmt`, `vlocity_ins`, `vlocity_ps`, or `omnistudio` (the standalone OmniStudio package).
- **Consequences:**
  - Components are **data (records), not metadata**, so standard change sets and Metadata API don't move them. You use **DataPacks** via **IDX Workbench** or the **Vlocity Build Tool**.
  - Package upgrades are needed to get new features.
  - Apex Remote Actions implement the namespaced interface, e.g. `vlocity_ins.VlocityOpenInterface`.

---

### Q9. What is the "standard runtime" (also called on-platform or native)? — [Intermediate]

**Answer:**
Salesforce has been moving OmniStudio into the core platform:
- Components are stored in **standard objects** (see Q10), and they are exposed as **Metadata API types** (e.g. `OmniScript`, `OmniIntegrationProcedure`, `OmniDataTransform`, `OmniUiCard`). This means they can be deployed with SFDX/`sf` CLI, metadata deploys and DevOps Center-style pipelines. **⚠ Verify** exact type names and DevOps Center support for your release.
- The runtime is part of core, so no managed package is needed for the engine, and features ship with the three annual releases rather than package versions.
- Salesforce calls this "**OmniStudio Standard**" / "**standard designers and standard runtime**" / "OmniStudio on core". Terminology varies in docs.
- Standard runtime OmniScripts are **LWC only**.
- Apex Remote Actions should implement **`System.Callable`**. The managed-package `VlocityOpenInterface` is tied to the package namespace.

**What I'm confident about:**
- New Industries orgs provisioned in the last couple of years generally get OmniStudio on standard objects/standard runtime.
- Salesforce provides an **OmniStudio Migration Tool** to move managed-package components to standard objects.
- Salesforce's direction is standard runtime; the managed package is the legacy path.

**⚠ Verify in current docs:**
- The exact release in which the standard runtime became default for new orgs.
- Whether, and when, Salesforce has announced end of support or end of sale for the managed package.
- Feature parity gaps that remain (historically some features lagged in standard runtime).
- Whether a given org uses a "standard designers + managed package runtime" hybrid. There was a transitional setting that let orgs use standard designers while the runtime setting differed.

---

### Q10. Which standard objects store OmniStudio components in the standard runtime? — [Intermediate]

**Answer (to the best of my knowledge. **⚠ Verify** in the Object Reference for your API version):**

| Component | Standard object(s) |
|---|---|
| OmniScript and Integration Procedure | `OmniProcess` (with a flag/field distinguishing IPs, e.g. `IsIntegrationProcedure`), `OmniProcessElement` (child elements), `OmniProcessCompilation` (compiled definitions) |
| Data Mapper | `OmniDataTransform`, `OmniDataTransformItem` |
| FlexCard | `OmniUiCard` |
| Saved OmniScript sessions | `OmniScriptSavedSession` |
| Decision Matrix | `CalculationMatrix`, `CalculationMatrixVersion`, `CalculationMatrixRow`, `CalculationMatrixColumn` |
| Expression Set | `ExpressionSet`, `ExpressionSetVersion` (+ definition objects) |

**Metadata API types (standard runtime):** `OmniScript`, `OmniIntegrationProcedure`, `OmniDataTransform`, `OmniUiCard`, plus BRE types like `ExpressionSetDefinition`, `DecisionMatrixDefinition`. **⚠ Verify** names.

**Follow-up:** *Why both an object and a metadata type?* The designer stores records. The Metadata API type lets you retrieve and deploy those records as source files.

---

### Q11. How does migration from the managed package to standard objects work? — [Advanced]

**Answer (general shape; ⚠ Verify the current tool and steps in Salesforce Help):**

1. **Assess:** inventory components, custom LWCs referencing the package namespace (e.g. `vlocity_ins/omniscriptBaseMixin`), Apex using `VlocityOpenInterface`, Angular OmniScripts/Vlocity Cards (these must be converted to LWC first), and Calculation Procedures.
2. **Prepare:** convert Angular OmniScripts to LWC OmniScripts and Vlocity Cards to FlexCards. Clean up unused or old versions.
3. **Run the OmniStudio Migration Tool** (a Salesforce-provided CLI plugin/tool). It reads managed-package records and creates the standard-object equivalents, reporting failures (e.g. names with unsupported characters, name collisions, duplicate keys).
4. **Fix references:**
   - Custom LWCs: change imports from `vlocity_xxx/...` or `omnistudio/...` paths as required by the target runtime. **⚠ Verify** the exact module namespace in standard runtime. Generally `omnistudio/omniscriptBaseMixin`.
   - Apex: move from `VlocityOpenInterface` to `System.Callable` (or a wrapper that supports both).
   - Hard-coded references in FlexCards, Lightning pages and Experience pages that point to the managed-package components.
5. **Switch runtime setting:** OmniStudio Settings → enable standard runtime (a toggle, historically named something like "Use Standard OmniStudio Runtime"). **⚠ Verify.**
6. **Regression test everything,** especially JSON node names, custom LWCs, and Remote Actions.
7. **Update the DevOps pipeline** from DataPacks to metadata deploys.

**Gotchas often raised in interviews:**
- Names: standard runtime enforces naming rules (e.g. alphanumeric, no spaces in some name fields), so the tool may rename components, which breaks references.
- Name length limits and Type/SubType/Language uniqueness.
- Custom LWCs that import package-namespace modules break.
- Calculation Procedures/Matrices may need separate handling (BRE Expression Sets/Decision Matrices).

---

### Q12. What are the main differences between the managed package and the standard runtime? — [Advanced]

**Answer:**

| Aspect | Managed package | Standard runtime |
|---|---|---|
| Storage | Custom objects in namespace (`vlocity_xxx__OmniScript__c` etc.) | Standard objects (`OmniProcess`, `OmniDataTransform`, `OmniUiCard`) |
| Deployment | DataPacks (IDX Workbench, Vlocity Build Tool) | Metadata API / `sf` CLI (DataPack tools may also support it. ⚠ Verify) |
| Upgrades | Package version upgrades | Salesforce seasonal releases |
| OmniScript UI | Angular (legacy) and LWC | LWC only |
| Apex hook | `<ns>.VlocityOpenInterface` / `VlocityOpenInterface2` | `System.Callable` (recommended) |
| Custom LWC import | `<ns>/omniscriptBaseMixin` (e.g. `vlocity_ins/...`) | `omnistudio/omniscriptBaseMixin` ⚠ Verify |
| Data Mapper name in UI | DataRaptor | Data Mapper |
| Rules | Calculation Procedures/Matrices | Expression Sets/Decision Matrices (BRE) |
| Platform Cache partitions | Package-defined (e.g. `VlocityAPIResponse`, `VlocityMetadata`) | Standard equivalents. ⚠ Verify names |

---

### Q13. What do namespaces such as `vlocity_ins`, `vlocity_cmt`, `vlocity_ps` and `omnistudio` mean? — [Intermediate]

**Answer:**
- `vlocity_cmt`: Communications, Media & Technology (Energy & Utilities also used it historically).
- `vlocity_ins`: Insurance, and also used by Health and some other verticals.
- `vlocity_ps`: Public Sector.
- `omnistudio`: the **standalone OmniStudio managed package**, used by FSC, Health Cloud, Manufacturing and others after Salesforce separated the tools from the vertical packages. In the standard runtime, `omnistudio` is also used as the module namespace for some core LWC modules (e.g. `omnistudio/omniscriptBaseMixin`, `omnistudio/pubsub`). **⚠ Verify.**

**Why it matters:** the namespace appears in object names, Apex interfaces (`vlocity_cmt.VlocityOpenInterface`), LWC imports, and DataPack JSON. Code copied from blog posts often has the wrong namespace for your org.

---

### Q14. What are Angular OmniScripts, and why do they matter now? — [Intermediate]

**Answer:**
- The original OmniScripts rendered with **AngularJS** templates. The newer ones render as **LWC**.
- LWC OmniScripts are faster, support custom LWC overrides via `OmniscriptBaseMixin`, and are the only type supported in the standard runtime.
- Salesforce offers a conversion path ("Convert to LWC" / activating as LWC). Some Angular-specific features such as custom Angular templates don't carry over and must be rebuilt as LWCs.
- **Interview line:** "I'd treat any Angular OmniScript as tech debt and plan its conversion before a standard runtime migration."

---

### Q15. What are OmniStudio Settings / Custom Settings and why do they matter? — [Intermediate]

**Answer:**
- **Setup → OmniStudio Settings** (standard): controls things like standard runtime enablement, and (historically) toggles for managed package runtime and standard designers. **⚠ Verify** the exact toggles in your release.
- **Managed package custom settings** (examples): settings controlling DataPack behaviour, the "Vlocity General Settings", and cache settings. Names vary.
- **Platform Cache partitions** must exist and be allocated if you use IP/Data Mapper caching (see file 04).
- **Permission set licences:** OmniStudio User / OmniStudio Admin (and runtime-only licences for Experience Cloud users). **⚠ Verify** current names.

---

## Section C: Components in a little more depth

### Q16. What is an OmniScript? — [Basic]

**Answer:**
A declarative **guided interaction** built from **Steps** (pages) containing **elements** (inputs, display, blocks) and **actions** (Data Mapper, IP, Remote, Navigate, Set Values, etc.). It holds all of its data in a single **Data JSON** that grows as the user moves through steps.

- **Identified by:** **Type / SubType / Language** (e.g. `Education / StudentEnrollment / English`).
- **Versioned:** only one active version per Type/SubType/Language.
- **Runs in:** Lightning pages, Experience Cloud, utility bar, FlexCard actions, other OmniScripts (reusable), and off-platform via OmniOut.
- **Typical use cases:** application intake, enrollment, claims FNOL, quote, onboarding, change of address, case creation wizards.

Details in file 02.

---

### Q17. What is a FlexCard? — [Basic]

**Answer:**
An LWC-based **card UI** that shows contextual data from a **data source** (IP, Data Mapper, SOQL, Apex, REST, Streaming, custom JSON), with **states** (conditional layouts), **actions** (launch an OmniScript, navigate, update data, fire events), and **child cards**. It's used for "360 views", account/student summaries, console sidebars, and lists of related records with actions.

Details in file 03.

---

### Q18. What is a Data Mapper (formerly DataRaptor)? — [Basic]

**Answer:**
A declarative tool to **read, write and transform** data without code:
- **Extract:** read from one or more Salesforce objects (with filters and relationships) into a JSON shape you define.
- **Turbo Extract:** a fast, single-object read with simple filters. No formulas or complex mapping.
- **Transform:** reshape JSON to JSON (or XML). No database access.
- **Load:** write JSON into one or more Salesforce objects (insert/update/upsert), linking parent/child records.

Details in file 04.

---

### Q19. What is an Integration Procedure? — [Basic]

**Answer:**
A **server-side**, declarative orchestration that runs several actions (Data Mappers, HTTP calls, Apex, other IPs, Expression Sets, conditional/loop/try-catch blocks) in **one call**, and returns a **response JSON**. IPs have **no UI**. They're called from OmniScripts, FlexCards, LWCs, Apex, the REST API, and other IPs.

Benefits: fewer client round-trips, caching, error handling, chaining (to avoid governor limits), reuse across UI channels.

Details in file 04.

---

### Q20. What are Expression Sets and Decision Matrices? — [Intermediate]

**Answer:**
Both are part of the **Business Rules Engine (BRE)**:
- **Decision Matrix:** a **lookup table**. Inputs (e.g. Program, Residency, Credits) → outputs (e.g. TuitionPerCredit). Versioned with effective dates. Supports grouped/range lookups. **⚠ Verify** range and wildcard behaviours for your release.
- **Expression Set:** a **calculation/rule flow** made of steps such as *Calculation* (formula), *Condition*, *Decision Matrix lookup*, *Sub-expression*, and *Aggregation*. It takes inputs and produces outputs. Versioned with effective dates and priority.

**How OmniStudio uses them:** an IP calls them via an **Expression Set Action** / **Decision Matrix Action** (element names vary by release. **⚠ Verify**). They can also be called from Flow and Apex (BRE has invocable actions and Connect APIs).

**Legacy:** Calculation Procedures (multi-step calculation) and Calculation Matrices (lookups) in the managed package.

**Education example:** fee calculation, scholarship eligibility scoring, credit-hour based tuition, application fee waiver rules.

---

### Q21. What is the Business Rules Engine (BRE) and how does it relate to OmniStudio? — [Intermediate]

**Answer:**
BRE is a core Industries feature (not strictly OmniStudio) that provides Expression Sets and Decision Matrices. It's used by OmniStudio IPs, Flows, and Industries processes (e.g. eligibility in Public Sector, benefit verification in Health, and in Education Cloud **⚠ Verify** specific features). It also offers lookup tables that can be updated by business users without deployments, which is often a selling point.

---

### Q22. What are Document Generation and other adjacent OmniStudio features? — [Intermediate]

**Answer:**
- **Document Generation (DocGen):** generates DOCX/PPTX/PDF documents from templates using data from a Data Mapper/IP. Server-side or client-side generation. Often used for offer letters, admission letters, policy documents. **⚠ Verify** licence/inclusion.
- **OmniStudio Action Launcher / Console**: Industries Console experiences that host FlexCards. **⚠ Verify** current naming.
- **Interaction Launcher**, **Interaction Summary** (Industries features that often wrap OmniScripts).
- **Event Orchestration / Orchestration (Industries Order Management)**: CMT-specific, not core OmniStudio.

---

### Q23. What is OmniOut? — [Advanced]

**Answer:**
OmniOut lets you run OmniScripts (and FlexCards. **⚠ Verify**) **outside Salesforce**, e.g. on a company's own website, by exporting the LWC and running it with LWC OSS. Calls to the server go through an authenticated API (Connected App + OAuth). Use it when the public site isn't on Experience Cloud. It's rarely used compared with Experience Cloud and is release-sensitive. **⚠ Verify** support in standard runtime.

---

## Section D: Choosing a tool — OmniStudio vs Flow vs LWC vs Apex

### Q24. When should you use OmniStudio instead of Screen Flow? — [Intermediate]

**Answer:**

| Choose OmniScript when… | Choose Screen Flow when… |
|---|---|
| The org has Industries/OmniStudio licences and the team knows it | No OmniStudio licence, or a core-cloud org |
| Process is long, multi-step, branded, and must run on Experience Cloud and internal pages | Simple internal wizard (few screens) |
| Data comes from many sources / external APIs (IP does it in one call) | Data mostly Salesforce records via Get/Update Records |
| You need save-for-later/resume, prefill from JSON, and a consistent JSON model | Native Salesforce automation (record-triggered, scheduled) is involved |
| Reuse with FlexCards / Industries data model and accelerators | Admin team maintains it and doesn't know OmniStudio |
| You want industry templates/accelerators (Education Cloud ships some. ⚠ Verify) | You need tight integration with Flow-based features (e.g. approvals, Flow Orchestration) |

**Balanced answer:** "In an Industries org I default to OmniStudio for customer-facing, multi-source guided processes, because IPs give one server round-trip and caching. I'd still use Flow for record-triggered automation and simple internal screens. Flow is free, widely known and part of core. And Salesforce keeps adding Flow features, so the gap narrows each release."

**Follow-up:** *Can an OmniScript replace a record-triggered flow?* No. OmniScripts are UI-driven. Record-triggered logic belongs in Flow or Apex triggers.

---

### Q25. When should you use LWC instead of OmniStudio? — [Intermediate]

**Answer:**
- Highly custom, interactive UI (drag-drop, charts, complex grids, real-time updates) that OmniScript elements can't express.
- Performance-critical pages where the OmniScript framework overhead matters.
- Reusable UI components shared beyond OmniStudio.
- Often the answer is **both**: an OmniScript with a **custom LWC element** (extending `OmniscriptBaseMixin`), or a FlexCard with a custom LWC element. You keep the OmniStudio data flow and use custom UI only where needed.

---

### Q26. When should you use Apex instead of an Integration Procedure? — [Intermediate]

**Answer:**
Use Apex (usually called from the IP via a **Remote Action**) when you need:
- Complex logic: recursion, heavy loops over large collections, complex algorithms, string parsing
- Transaction control: savepoints/rollback across multiple DML operations, `Database.insert(list, false)` with partial success handling
- Callouts needing custom auth/signing (e.g. HMAC), multipart, binary, or certificate handling beyond the HTTP Action
- Platform features not exposed declaratively: Platform Events publish with custom handling, async (Queueable/Batch), `Schema` describes, sharing-mode control
- Better unit-testability for complex rules (Apex tests vs IP previews)

Keep the **IP as the orchestrator** and Apex for discrete logic. That keeps the contract (JSON in/out) consistent.

---

### Q27. Integration Procedure vs Autolaunched Flow for back-end orchestration? — [Advanced]

**Answer:**
- **IP strengths:** JSON-native, rich mapping via Data Mappers, HTTP Action, built-in caching (session/org Platform Cache), chaining to break limits, response shaping, called easily from OmniScripts/FlexCards and via REST (`/services/apexrest/...` for managed package, or standard Connect endpoints. **⚠ Verify**).
- **Flow strengths:** record-triggered/scheduled/platform-event triggers, native in core, broad admin skill base, Flow Orchestration, invocable actions, HTTP Callout action (Flow now has it too), Fault paths, Flow tests.
- **Rule of thumb:** UI-facing data orchestration in an Industries org → IP. Event-driven automation → Flow. Both can call each other: Flow can invoke an IP via an invocable action (**⚠ Verify** availability and name in your release); an IP can call Apex that launches a Flow (`Flow.Interview`).

---

### Q28. Can OmniStudio and Flow work together? — [Intermediate]

**Answer:**
Yes:
- A **Lightning page** can host both a Flow and an OmniScript.
- **Flow → IP:** Industries provides invocable action support for IPs in Flow (**⚠ Verify** name/availability). Otherwise use an Apex invocable that calls the IP via the OmniStudio Apex API (e.g. `IntegrationProcedureService.runIntegrationService(...)` in the managed package. **⚠ Verify** the class/namespace for standard runtime).
- **IP → Flow:** via Remote Action Apex that starts `Flow.Interview.createInterview(...)`.
- **Record-triggered Flow** reacts to records created by an OmniScript's Data Mapper Load.
- **Expression Sets** can be invoked from both.

---

### Q29. What licensing points should you know? — [Intermediate]

**Answer:**
- OmniStudio is licensed with Industries clouds. Users need the right **permission set licence** (e.g. OmniStudio User for running, OmniStudio Admin for designing). **⚠ Verify** current names.
- Experience Cloud users need runtime access. Some licences include it, some need add-ons.
- **DocGen** and some BRE capabilities may be separately licensed. **⚠ Verify.**
- **Interview tip:** you won't be asked for prices, but you may be asked "how do you give a community user access to run an OmniScript?" Answer: assign the OmniStudio runtime permission set licence/permission set, grant access to Apex classes used by Remote Actions, object/field permissions for Data Mappers, and expose the OmniScript component on the Experience page.

---

## Section E: Designers and tooling

### Q30. What designers does OmniStudio provide? — [Basic]

**Answer:**
- **OmniScript Designer**
- **Integration Procedure Designer** (similar canvas to OmniScript, no UI elements)
- **FlexCard Designer**
- **Data Mapper Designer** (tabs differ by type: Extract, Transform, Load)
- **Expression Set Builder** and **Decision Matrix** (BRE, usually under Setup or the Business Rules Engine app)
- **Document Template Designer** (DocGen)
- Legacy: **Calculation Procedure / Calculation Matrix** designers, **Vlocity Cards Designer**.

All are reached from the **OmniStudio app** (App Launcher) or OmniStudio tabs.

---

### Q31. Walk through the OmniScript Designer. — [Intermediate]

**Answer:**
- **Left panel:** element palette (Steps, Inputs, Display, Groups/Blocks, Actions, Functions such as Formula, Set Values, Navigate).
- **Canvas:** drag elements into Steps. Actions sit between steps (or inside them).
- **Right panel:** properties of the selected element (name, label, required, conditional view, data JSON paths, messaging).
- **Setup panel (script-level):** Type/SubType/Language, Persistent Component, Save for Later options, Seed Data, `Element Type to LWC Component Mapping` (custom LWC overrides), styling/theme (Lightning or Newport), Messaging Framework, track/debug settings.
- **Preview:** runs the OmniScript in the designer, with a **Data JSON** viewer and **Action Debugger** to inspect requests/responses of each action.
- **Version / Activate:** create new version, activate (compiles LWC).

---

### Q32. Walk through the FlexCard Designer. — [Intermediate]

**Answer:**
- **Setup tab:** data source (type, IP/Data Mapper/Apex/SOQL/REST/Streaming/Custom), input map, test parameters (e.g. a sample `recordId`), session variables, events listeners, child card config, repeat options.
- **Build canvas:** card **states** stacked vertically. Each state contains elements (Field, Text, Block, Image, Icon, Action, Menu, Chart, Custom LWC, Child FlexCard, Datatable). **⚠ Verify** the element list in your release.
- **Properties:** per-element styling, conditional visibility, field formats.
- **Preview** with test data, **Data** tab to view the source response.
- **Publish/Activate** to generate the LWC so it can be placed on Lightning pages (needs "Publish" target settings, e.g. Lightning Record Page / Community).

---

### Q33. Walk through the Data Mapper and Integration Procedure designers. — [Intermediate]

**Answer:**
- **Data Mapper (Extract):** tabs for *Extract* (objects, aliases, filters, relationships), *Formulas*, *Output* (map `Contact:FirstName` → `Student:FirstName`), *Options* (e.g. FLS checking, null handling), and *Preview* (supply input JSON, see output and SOQL).
- **Transform:** *Formulas*, *Transforms* (input path → output path), *Preview*.
- **Load:** *Objects* (order, link fields between objects), *Fields* (input JSON path → object field, upsert keys), *Formulas*, *Preview* (creates real records. Careful in shared sandboxes).
- **IP designer:** palette of actions/blocks. Properties per element (Send JSON Path, Additional Input, Response JSON Path/Node, Execution Conditional Formula, Fail on Step Error, Chain on Step). **Preview** tab with input JSON, response, and per-step debug output.

---

### Q34. What is the OmniStudio app and how do admins reach the designers? — [Basic]

**Answer:**
App Launcher → **OmniStudio** (tabs: OmniScripts, Integration Procedures, FlexCards, Data Mappers (or DataRaptors), Decision Matrices/Expression Sets, Omni Interaction Configuration, etc.). In managed-package orgs, the app may be named "Vlocity" or the vertical app name. **⚠ Verify.**

---

## Section F: Education Cloud and Industries context

### Q35. How is OmniStudio used in Education Cloud? — [Intermediate]

**Answer:**
Salesforce rebuilt **Education Cloud** on core (the Education Data Architecture, EDA, was the earlier package-based model). The newer Education Cloud uses standard objects (e.g. `LearnerProfile`, `AcademicTermEnrollment`, `ProgramEnrollment`, `CourseOfferingParticipant`, `IndividualApplication`/`Application`-related objects. **⚠ Verify** exact names), and Industries capabilities such as BRE, Action Plans, and OmniStudio for admissions/application and student-success experiences.

**Typical OmniStudio uses in Education:**
- Admissions application (multi-step OmniScript on Experience Cloud, save-for-later, document upload)
- Student enrollment / course registration wizards
- Advisor console with a **Student 360 FlexCard** (profile, holds, enrollments, cases, alerts)
- Fee/scholarship calculation via Expression Sets/Decision Matrices
- Integration with an external **Student Information System (SIS)**, e.g. Banner, PeopleSoft Campus Solutions, Workday Student, via IP HTTP Actions/Named Credentials

**If you haven't used OmniStudio on your project:** say so honestly, explain how your Education Cloud experience (data model, Experience Cloud, LWC, Flow, integrations) transfers, and describe the demo you built (see README).

---

### Q36. How is OmniStudio used in other Industries clouds? — [Intermediate]

**Answer (examples):**
- **Communications (CMT):** quote and order capture, Enterprise Product Catalog, customer care console FlexCards, "move/add/change" OmniScripts.
- **Insurance:** FNOL (first notice of loss) claims intake, quote/rate via Expression Sets, policy servicing.
- **Health:** patient intake, benefits verification, care program enrollment, prior authorisation.
- **FSC:** account opening, loan origination, KYC.
- **Public Sector:** licence/permit applications, benefit eligibility, inspections.

---

### Q37. What does a typical OmniStudio project team and delivery look like at an Indian SI partner? — [Basic]

**Answer:**
- Roles: Solution architect, OmniStudio developers (OmniScripts/IPs/DRs), LWC/Apex developers, integration developer (MuleSoft/APIs), QA, BA.
- Work items arrive as user stories: "As an applicant I can save my application and resume later". You'll estimate OmniScript steps, IPs, DRs, and custom LWCs.
- DevOps: managed package → IDX Workbench/Vlocity Build Tool, DataPacks in Git, CI with `vlocity packDeploy`. Standard runtime → `sf project deploy`, often Copado/Gearset/DevOps Center (check tool support for OmniStudio metadata).
- Common interview topics: debugging a broken IP, JSON path mistakes, deployment failures due to missing dependencies, performance tuning.

---

### Q38. What are the most common OmniStudio anti-patterns? — [Advanced]

**Answer:**
1. Calling multiple Data Mappers directly from an OmniScript instead of one IP. This means many client round-trips.
2. Huge single OmniScripts. Better to split into reusable OmniScripts or LWC-embedded pieces.
3. Putting business rules in OmniScript formulas instead of server-side (IP/Expression Set). Client-side rules are bypassable and hard to reuse.
4. Not using **Response Actions/Response JSON Path** to trim responses. Large Data JSON slows the UI.
5. Extract Data Mappers without filters, or pulling unnecessary fields.
6. Ignoring FLS. Not enabling "Check Field Level Security" (or equivalent) where required.
7. Hard-coded record IDs or URLs instead of Named Credentials/custom metadata.
8. Not versioning properly and editing active versions in production.
9. Using Apex Remote Actions for things a Data Mapper can do, or the reverse (giant IPs simulating code).
10. No caching for reference data such as picklists or program catalogs.

---

### Q39. How do OmniStudio components handle security (CRUD/FLS, sharing)? — [Advanced]

**Answer (⚠ Verify defaults for your runtime/release):**
- **Data Mappers:** there is an option to **check field-level security** (and CRUD) for the running user. Without it, Data Mappers historically ran in a system-like context in the managed package. Many security reviews require enabling it, especially for Experience Cloud users.
- **Sharing:** Data Mapper Extract respects sharing of the running user in most configurations. **⚠ Verify**, because behaviour differed between packages/runtime and settings.
- **Apex Remote Actions:** your class controls it. Declare `with sharing` and use `WITH USER_MODE`/`Security.stripInaccessible` as needed.
- **IPs via REST:** require authentication. Guest-user access on Experience Cloud needs careful configuration (guest profile permissions, Apex class access) and is a common security-review finding.
- **Client side:** never trust OmniScript-side validation alone. Re-validate in the IP/Apex.

---

### Q40. Where is OmniStudio heading (Agentforce, standard runtime, etc.)? — [Advanced]

**Answer (directional; ⚠ Verify everything here against 2026 release notes):**
- Continued consolidation on **standard runtime and metadata-based deployment**.
- Rename to standard Salesforce terminology (Data Mapper, Expression Set, Decision Matrix) is done in the standard UI. Older terms persist in docs and legacy orgs.
- **Agentforce:** Salesforce has been positioning Industries building blocks (IPs, Flows, Apex, prompt templates) as **agent actions**. An IP that wraps a data lookup is a natural candidate for an agent action. **⚠ Verify** whether IPs can be added directly as Agentforce actions in your release, or only via Flow/Apex.
- Possible feature overlap with Flow (Flow keeps gaining OmniStudio-like capabilities). Expect questions like "Would you still pick OmniStudio in 2026?" Answer with trade-offs, not loyalty.

**Good closing line in an interview:** "Because the platform changed so much in the last few years, I always check which runtime an org is on before designing. Managed package vs standard affects the Apex interface, LWC imports, and how we deploy."
