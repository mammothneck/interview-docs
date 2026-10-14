# 02 — OmniScripts

> **As of:** October 2026. Element names changed with the DataRaptor → Data Mapper rename (e.g. "DataRaptor Extract Action" → "Data Mapper Extract Action"). Older orgs and DataPacks still use the old labels. **⚠ Verify** marks release- or runtime-dependent details.

---

## Table of Contents

**Section A: Basics and structure**
- Q1. What is an OmniScript and how is it identified? — [Basic]
- Q2. What are the main categories of OmniScript elements? — [Basic]
- Q3. What is a Step and what properties matter? — [Basic]
- Q4. What is a Block, and how are Edit Block, Type Ahead Block and repeatable blocks different? — [Intermediate]
- Q5. What input and display elements are commonly used? — [Basic]
- Q6. What is the Data JSON and how is it structured? — [Intermediate]
- Q7. How do element names map to JSON nodes, and what goes wrong with them? — [Intermediate]

**Section B: Actions**
- Q8. What action elements are available? — [Basic]
- Q9. Explain Set Values. — [Intermediate]
- Q10. Explain the Data Mapper (DataRaptor) Extract / Turbo / Transform / Post actions. — [Intermediate]
- Q11. Explain the Integration Procedure Action and its key properties. — [Intermediate]
- Q12. Explain the Remote Action. — [Intermediate]
- Q13. Explain Send/Response JSON Path, Send/Response JSON Node and Extra Payload. — [Intermediate]
- Q14. Explain the Navigate Action. — [Intermediate]
- Q15. What do Set Errors, Messaging, and Validation do? — [Intermediate]
- Q16. What is the HTTP Action in an OmniScript and should you use it? — [Intermediate]
- Q17. What are Done Action, Email Action, DocuSign, and PDF actions? — [Basic]

**Section C: Merge fields, formulas, conditions**
- Q18. How do merge fields work? — [Intermediate]
- Q19. How do you reference repeat-block (array) values? — [Advanced]
- Q20. What are Formula and Aggregate elements? — [Intermediate]
- Q21. What is Conditional View and what kinds of conditions exist? — [Intermediate]
- Q22. Conditional View vs Set Values vs Formula for dynamic behaviour? — [Advanced]

**Section D: Prefill, save for later, versioning**
- Q23. How do you prefill an OmniScript? — [Intermediate]
- Q24. What is ContextId and how do you pass parameters into an OmniScript? — [Intermediate]
- Q25. How does Save for Later work? — [Intermediate]
- Q26. How do versioning and activation work? — [Basic]
- Q27. How do you support multiple languages? — [Intermediate]

**Section E: LWC OmniScripts and custom LWCs**
- Q28. What changed with LWC OmniScripts compared with Angular? — [Intermediate]
- Q29. How do you build a custom LWC that works inside an OmniScript? — [Advanced]
- Q30. What are the key `OmniscriptBaseMixin` methods/properties? — [Advanced]
- Q31. How do you override a standard element with a custom LWC? — [Advanced]
- Q32. How do you call an IP or Apex from a custom LWC inside an OmniScript? — [Advanced]
- Q33. How does a custom LWC communicate with other elements or the parent page? — [Advanced]

**Section F: Embedding and reuse**
- Q34. Where and how can you embed an OmniScript? — [Intermediate]
- Q35. What is a reusable OmniScript and what are the pitfalls? — [Intermediate]
- Q36. How do you launch an OmniScript from a FlexCard or LWC? — [Intermediate]
- Q37. How do you run an OmniScript on Experience Cloud for guest/authenticated users? — [Advanced]

**Section G: Styling, performance, debugging**
- Q38. How do you style OmniScripts (Lightning vs Newport)? — [Basic]
- Q39. What are OmniScript performance best practices? — [Advanced]
- Q40. How do you debug OmniScripts? — [Intermediate]
- Q41. How do you handle errors from actions gracefully? — [Intermediate]
- Q42. How do you secure an OmniScript? — [Advanced]
- Q43. Common OmniScript interview "gotchas". — [Advanced]

---

## Section A: Basics and structure

### Q1. What is an OmniScript and how is it identified? — [Basic]

**Answer:**
An OmniScript is a declarative, guided UI process made of steps, elements and actions, with all its data held in one JSON object (the Data JSON).

It is uniquely identified by **Type + SubType + Language**:
- **Type:** a grouping, e.g. `Education`
- **SubType:** a specific process, e.g. `StudentEnrollment`
- **Language:** e.g. `English` (one OmniScript per language. Labels can also be translated with custom labels. See Q27.)

In standard runtime, the activated OmniScript compiles to an LWC whose name is derived from Type/SubType/Language (e.g. something like `educationStudentEnrollmentEnglish`). **⚠ Verify** the naming convention. Do not hand-edit compiled components.

**Follow-ups:**
- *Can two active versions exist?* No. Exactly one active version per Type/SubType/Language.
- *Naming constraints?* Avoid spaces and special characters in Type/SubType. Standard runtime enforces stricter naming.

---

### Q2. What are the main categories of OmniScript elements? — [Basic]

**Answer:**

| Category | Examples |
|---|---|
| **Structure / Groups** | Step, Block, Edit Block, Type Ahead Block, Radio Group, Input Block. **⚠ Verify** list per release |
| **Inputs** | Text, Text Area, Number, Currency, Date, Date/Time, Time, Email, Telephone, URL, Password, Checkbox, Radio, Select, Multi-select, Lookup, Range, File, Image, Signature, Disclosure, Geolocation |
| **Display** | Text Block, Headline, Line Break, Messaging |
| **Functions** | Formula, Aggregate, (Validation) |
| **Actions** | Set Values, Set Errors, Data Mapper Extract / Turbo / Transform / Post (Load) Action, Integration Procedure Action, Remote Action, HTTP Action, Navigate Action, Done Action, Email Action, DocuSign Envelope/Signature Action, PDF Action, Matrix/Calculation Action (legacy), Delete Action |
| **Custom** | Custom Lightning Web Component |
| **Reusable OmniScript** | Another OmniScript embedded as an element |

---

### Q3. What is a Step and what properties matter? — [Basic]

**Answer:**
A **Step** is one page/screen of the OmniScript. Elements placed inside a Step become nested under the Step's name in the Data JSON.

Key properties:
- **Name** (the JSON node, so choose carefully) and **Label**
- **Conditional View** (skip/show the whole step)
- **Next/Previous/Cancel button labels and visibility**
- **Instructions**, **Knowledge** options
- **Remote Properties** (Remote Class/Method on step, e.g. validation on Next. **⚠ Verify** availability in LWC)
- **Validation:** required fields block Next unless "allow Next without validation" options are set
- **Chart label** for the step chart/progress indicator

**Follow-up:** *What happens to Actions placed between Steps?* They run when the user moves Next from the preceding step (or on load if they're first). Actions placed inside a step run when the step loads, depending on placement. Many teams keep actions **between** steps for clarity.

---

### Q4. What is a Block, and how are Edit Block, Type Ahead Block and repeatable blocks different? — [Intermediate]

**Answer:**
- **Block:** groups elements visually and in JSON (creates a nested node). Supports **Repeat** (users add multiple instances, which creates an **array** in JSON), conditional view, collapsible layout.
- **Edit Block:** displays a list (array) of records as a table/cards with add/edit/delete per row. Often prefilled from an Extract and paired with **remote actions on New/Edit/Delete**. Modes include table, inline, cards, long-cards, fs-row. **⚠ Verify**.
- **Type Ahead Block:** a type-ahead search input that calls a Data Mapper/IP/Remote action as the user types and lets them choose a result, populating related fields (e.g. address lookup, school/institution search).
- **Radio Group:** a matrix of radio questions with the same options (survey-like).

**JSON example (repeat block):**
```json
{
  "Education": {
    "PreviousSchools": [
      { "SchoolName": "DPS Delhi", "YearCompleted": 2020 },
      { "SchoolName": "St. Xavier's", "YearCompleted": 2023 }
    ]
  }
}
```

**Follow-up:** *A repeat block with one entry: is it an object or an array?* Historically a frequent bug: some versions return an **object** for a single item and an **array** for multiple. Downstream Data Mappers and IPs must handle both. Use list-handling options or formulas such as `LIST()`, or test both shapes. **⚠ Verify** current behaviour.

---

### Q5. What input and display elements are commonly used? — [Basic]

**Answer:**
- **Select / Radio / Multi-select:** options can be manual, from a **picklist (SObject.Field)**, or **custom (Apex)** via an option source.
- **Lookup:** queries Salesforce records (with configured object/fields/filters) for selection.
- **Date/Date-Time:** date format and min/max validation.
- **File:** uploads ContentDocument (Lightning file upload). In Experience Cloud, guest upload needs extra config.
- **Disclosure:** a checkbox with terms text (consent).
- **Signature:** captures a drawn signature (base64).
- **Text Block:** rich text with merge fields, e.g. `Hello %StudentInfo:FirstName%`.
- **Messaging:** contextual info/warning/error/success messages driven by conditions.

Input properties to know: Required, Read Only, Pattern (regex), Min/Max, Help Text, Default Value (can use merge fields), Placeholder, Conditional View.

---

### Q6. What is the Data JSON and how is it structured? — [Intermediate]

**Answer:**
The **Data JSON** is the single JSON object that holds the OmniScript's state. It includes:
- **Seed data / prefill** (from Seed Data JSON, URL params, prefill actions)
- **Step nodes:** each step's elements nested under the step name
- **Action responses** merged in at the root (or at the configured Response JSON Node)
- Reserved/system nodes (e.g. `ContextId`, `timeStamp`, `userId`, `userProfile`, `userTimeZone`. **⚠ Verify** exact names), and `vlcPersistentComponent` in some setups

**Example:**
```json
{
  "ContextId": "003XX0000012345",
  "userId": "005XX000001AbCd",
  "StudentInfo": {
    "FirstName": "Asha",
    "LastName": "Rao",
    "Email": "asha.rao@example.com",
    "AddressBlock": { "City": "Pune", "PostalCode": "411001" }
  },
  "ProgramSelection": {
    "Program": "BSc Computer Science",
    "Term": "Fall 2026",
    "Courses": ["CS101", "MA101"]
  },
  "FeeQuote": { "Tuition": 120000, "Currency": "INR" }
}
```
Here `FeeQuote` came from an IP action response.

**Follow-up:** *How do you view it?* In Preview, the Data JSON panel (with the Action Debugger) shows it live.

---

### Q7. How do element names map to JSON nodes, and what goes wrong with them? — [Intermediate]

**Answer:**
- The element **Name** (not the Label) becomes the JSON key.
- Nested elements create nested keys: `Step > Block > Input` gives `{Step: {Block: {Input: value}}}`.
- **Pitfalls:**
  1. **Duplicate names** across the OmniScript can cause unexpected overwrites. Names should be unique across the script, and the designer warns about duplicates.
  2. **Renaming** an element breaks merge fields, Data Mapper input paths and IP input maps that referenced the old path.
  3. **Action response collisions:** an action response node named the same as a step overwrites user data. Use **Response JSON Node** to place responses under a dedicated node.
  4. **Reusable OmniScripts:** child element names merge into parent JSON and may collide.
  5. Data Mappers expect a particular path (e.g. `StudentInfo:FirstName`). If you move the element into a Block, the path becomes `StudentInfo:AddressBlock:...` and the mapping breaks.

---

## Section B: Actions

### Q8. What action elements are available? — [Basic]

**Answer:** Set Values, Set Errors, Data Mapper Extract Action, Data Mapper Turbo Action, Data Mapper Transform Action, Data Mapper Post Action (Load), Integration Procedure Action, Remote Action (Apex), HTTP Action, Navigate Action, Done Action, Email Action, DocuSign Envelope / Signature Action, PDF Action, Delete Action, and (legacy/package) Matrix Action and Calculation Action. Names may differ by runtime/release. **⚠ Verify.**

**Best practice:** for anything server-side, prefer **one IP Action** over multiple Data Mapper/Remote actions.

---

### Q9. Explain Set Values. — [Intermediate]

**Answer:**
**Set Values** writes values into the Data JSON without user input. Each row has an **Element Name** (target path) and **Value** (literal, merge field, or formula).

Uses:
- Create derived values: full name, flags
- Build request payloads for later actions
- Reset/clear fields when the user changes a choice
- Set defaults after a prefill

**Example:**
| Element Name | Value |
|---|---|
| `FullName` | `=CONCAT(%StudentInfo:FirstName%, " ", %StudentInfo:LastName%)` |
| `EnrollmentStatus` | `Submitted` |
| `ProgramSelection:TermCode` | `%TermLookup:Code%` |

A leading `=` marks a formula in many configurations. **⚠ Verify** syntax in your release; the designer's formula editor helps.

**Follow-up:** *Set Values inside a Step vs between Steps?* Inside a step it runs on render (and can be re-triggered with conditional view); between steps it runs on Next. Placement controls when it fires.

---

### Q10. Explain the Data Mapper (DataRaptor) Extract / Turbo / Transform / Post actions. — [Intermediate]

**Answer:**
- **Extract Action:** calls a Data Mapper Extract with an input map (e.g. `Id` = `%ContextId%`) and merges its output into Data JSON. Typical use: prefill.
- **Turbo Action:** calls a Turbo Extract (single object, fast).
- **Transform Action:** reshapes current JSON (no DB) before a Post or display.
- **Post Action:** calls a Data Mapper Load to save data (insert/update/upsert).

Key properties: **Data Mapper Interface** (name), **Input Parameters** (key → value/merge field), **Send/Response JSON Path & Node**, **Fail On Step Error**, **Show Spinner**, conditional execution, and messaging (success/failure messages).

**Best practice:** in production designs, wrap these in an **IP**. One call, transaction-like orchestration, caching, and cleaner error handling.

---

### Q11. Explain the Integration Procedure Action and its key properties. — [Intermediate]

**Answer:**
Calls an IP by its **Type_SubType** key.

Properties:
- **Integration Procedure:** e.g. `Education_EnrollStudent`
- **Send JSON Path / Send JSON Node:** what part of Data JSON to send (default sends the whole Data JSON, which is wasteful)
- **Extra Payload:** additional key/values (merge fields allowed)
- **Response JSON Path / Response JSON Node:** what to take from the response and where to put it
- **Remote Options:** e.g. `useQueueable`, `chainable` settings **⚠ Verify** exact keys
- **Invoke Mode:** Default (synchronous), **Non-Blocking** (UI continues; response merged later), **Fire and Forget** (no response). Earlier releases used `Use Future`. **⚠ Verify** naming
- **Fail On Step Error**, error/success messages, **Show Spinner**
- **Post Message / Pre-transform/Post-transform Data Mapper** (transform before sending or after receiving)

**Example input/response:**
```json
// Sent (Send JSON Node = "StudentInfo")
{ "StudentInfo": { "FirstName": "Asha", "Email": "asha.rao@example.com" }, "ProgramId": "a0BXX..." }
// Received (Response JSON Node = "EnrollmentResult")
{ "EnrollmentResult": { "ProgramEnrollmentId": "a0CXX...", "Status": "Pending" } }
```

---

### Q12. Explain the Remote Action. — [Intermediate]

**Answer:**
A Remote Action calls an **Apex class/method** directly from the OmniScript:
- **Remote Class**, **Remote Method**, Remote Options, Send/Response JSON paths, Extra Payload.
- The Apex class implements `VlocityOpenInterface`/`VlocityOpenInterface2` (managed package) or `System.Callable` (standard runtime recommended. **⚠ Verify** whether your runtime also accepts the open interface).

```apex
global with sharing class StudentEligibilityService implements System.Callable {
    public Object call(String action, Map<String, Object> args) {
        Map<String, Object> input   = (Map<String, Object>) args.get('input');
        Map<String, Object> output  = (Map<String, Object>) args.get('output');
        Map<String, Object> options = (Map<String, Object>) args.get('options');
        if (action == 'checkEligibility') {
            Decimal gpa = Decimal.valueOf(String.valueOf(input.get('GPA')));
            output.put('isEligible', gpa >= 7.0);
            output.put('reason', gpa >= 7.0 ? 'Meets cutoff' : 'GPA below 7.0');
            return true;
        }
        return false;
    }
}
```

**Best practice:** call Apex via an IP Remote Action rather than from the OmniScript directly, unless the call is truly UI-specific. This keeps one orchestration layer and makes the logic reusable from FlexCards and APIs.

---

### Q13. Explain Send/Response JSON Path, Send/Response JSON Node and Extra Payload. — [Intermediate]

**Answer:**
- **Send JSON Path:** a path in the Data JSON whose content becomes the request (e.g. `StudentInfo`). Sends only that sub-tree.
- **Send JSON Node:** the key under which the sent data is wrapped in the request (renames the root).
- **Response JSON Path:** which part of the action's response to keep (e.g. `result:records`).
- **Response JSON Node:** where in Data JSON to put it (e.g. `Prefill`). Use `VlocityNoRootNode` to merge at root. **⚠ Verify** this reserved keyword in your runtime.
- **Extra Payload:** additional parameters merged into the request (e.g. `Mode = Submit`, `TermId = %ProgramSelection:Term%`).

**Why it matters:** sending the whole Data JSON on every action is a major performance and security issue (it leaks unnecessary data and grows payloads).

---

### Q14. Explain the Navigate Action. — [Intermediate]

**Answer:**
Navigates the user at the end (or middle) of the process. Target types include: **Current Page**, **Named Page**, **Record** (view/edit a record by Id, e.g. `%EnrollmentResult:ProgramEnrollmentId%`), **Object** (list/home), **Web Page (URL)**, **Component**, **App**, **Knowledge Article**, **OmniScript** (launch another script), and **Community Named Page**. **⚠ Verify** list.

Options: open in new tab, replace (history), pass state parameters (e.g. `c__ContextId`). On Experience Cloud, use Community Named Page/URL relative paths.

---

### Q15. What do Set Errors, Messaging, and Validation do? — [Intermediate]

**Answer:**
- **Set Errors:** marks one or more elements invalid with a message, usually based on a server response. Example: the IP returns `EmailExists=true`, then Set Errors on `StudentInfo:Email` with "Email already registered". Execution is controlled by a conditional.
- **Messaging element:** shows info/warning/error/success/requirement messages based on conditions. Can block Next if configured as a validation.
- **Validation element** (where available): a formula-based rule that shows an error when false. **⚠ Verify** availability in LWC/standard.
- Input-level: Required, Pattern (regex), Min/Max length/value.

---

### Q16. What is the HTTP Action in an OmniScript and should you use it? — [Intermediate]

**Answer:**
It calls a REST endpoint from the OmniScript (via Named Credential or URL). It is usually **better to put HTTP calls in an IP**:
- Server-side execution, with no CORS/browser exposure of endpoints and credentials
- Caching, retries, error handling with Try-Catch
- Reuse from other channels

Use the OmniScript HTTP Action only for simple, public, browser-safe endpoints, if at all.

---

### Q17. What are Done Action, Email Action, DocuSign, and PDF actions? — [Basic]

**Answer:**
- **Done Action:** ends the OmniScript and optionally redirects. Can be used as a "Finish".
- **Email Action:** sends an email (template or ad hoc) via Salesforce email. Subject to email limits.
- **DocuSign Envelope / Signature Action:** integrates with DocuSign (requires DocuSign setup).
- **PDF Action:** generates a PDF from a template (legacy). **DocGen** is the modern approach.

---

## Section C: Merge fields, formulas, conditions

### Q18. How do merge fields work? — [Intermediate]

**Answer:**
Merge fields reference Data JSON values using `%...%` with `:` as the path separator:
- `%FirstName%`: a root-level or uniquely named element (OmniScript resolves element names)
- `%StudentInfo:FirstName%`: explicit path
- `%ContextId%`: context record
- `%EnrollmentResult:Status%`: action response data

They're used in Text Blocks, default values, Set Values, action input parameters, Navigate targets, conditional formulas, and messages.

**Note:** FlexCards use a **different** syntax, `{FieldName}` / `{Parent.x}` / `{Session.x}`. Mixing these up is a classic interview trap.

**Follow-up:** *Merge field resolves to blank?* Check the exact path in Data JSON (case-sensitive), whether the action has run yet (timing), and whether the element is inside a block (path changed).

---

### Q19. How do you reference repeat-block (array) values? — [Advanced]

**Answer:**
- Inside a repeat block, elements in the same instance can reference siblings, and the framework resolves the current index.
- Explicit indexing uses a pipe notation such as `%PreviousSchools|1:SchoolName%` (1-based) or `|n` for the current index. **⚠ Verify** the exact syntax and index base in current docs.
- Aggregations: use the **Aggregate** element or formula functions (`SUM`, `COUNT`/`LISTSIZE`, etc.) over the array path.
- In IPs and Data Mappers, arrays are processed with **Loop Blocks** or list-aware mappings.

---

### Q20. What are Formula and Aggregate elements? — [Intermediate]

**Answer:**
- **Formula:** computes a value from other elements (math, string, date, logical functions, e.g. `IF`, `CONCAT`, `ROUND`, `DATEDIFF`, `TODAY`, `AGE`. **⚠ Verify** function list). Hidden by default or shown read-only. Recalculates reactively.
- **Aggregate:** sum/avg/min/max/count over a repeat block field.

**Example:** `IF(%Applicant:Age% < 18, "Guardian consent required", "")`

**Caution:** client-side formulas are for UX only. Re-validate critical calculations (fees, eligibility) server-side in an IP or Expression Set.

---

### Q21. What is Conditional View and what kinds of conditions exist? — [Intermediate]

**Answer:**
Conditional View controls an element's or step's behaviour based on Data JSON values:
- **Show element if true** (hide otherwise)
- **Disable / Read-only if true**
- **Set Required if true**
- Groups of conditions combined with **AND/OR**, nested groups
- Operators: `=`, `<>`, `>`, `<`, `>=`, `<=`, `Is Blank`, `Is Not Blank`, etc.

Actions also have an **Execution Conditional Formula** (run only if true).

**Pitfall:** hidden fields may still hold values that get submitted. Clear them with Set Values or exclude them in the IP. **⚠ Verify** whether "hidden values are excluded" options exist in your release.

---

### Q22. Conditional View vs Set Values vs Formula for dynamic behaviour? — [Advanced]

**Answer:**
- **Conditional View:** visibility, required and read-only changes, no data change.
- **Formula:** a reactive computed value displayed or used later.
- **Set Values:** a one-time write at a point in the process (e.g. after a prefill or on Next).
- **Execution Conditional (actions):** whether a server call happens.

A good design avoids firing actions on every keystroke. It uses conditional actions between steps and formulas only for lightweight UI logic.

---

## Section D: Prefill, save for later, versioning

### Q23. How do you prefill an OmniScript? — [Intermediate]

**Answer:**
1. **Seed Data JSON** (script-level static defaults, e.g. country = India).
2. **Prefill action** at the beginning (before Step 1): an IP Action or Data Mapper Extract Action with input `Id = %ContextId%`. Output keys must **match element names/paths** to populate inputs.
3. **URL parameters / component attributes:** `c__ContextId`, `c__` params, or attributes passed by the parent FlexCard/LWC.
4. **Default Value** on elements (static or merge fields).
5. **Set Values** after the prefill to shape data.

**Example:** IP returns
```json
{ "StudentInfo": { "FirstName": "Asha", "LastName": "Rao", "Email": "asha.rao@example.com" } }
```
→ With Response JSON Node `VlocityNoRootNode` (or no node), these populate the `StudentInfo` step inputs.

**Follow-up:** *Prefill not appearing?* Path mismatch, Response JSON Node nesting it under another key, case sensitivity, action not executed (conditional), or FLS blocking fields in the Extract.

---

### Q24. What is ContextId and how do you pass parameters into an OmniScript? — [Intermediate]

**Answer:**
- `ContextId` is the reserved key for the record context (e.g. the record page's `recordId` or the URL param `c__ContextId`). When placed on a record page, the OmniScript component receives the record Id as ContextId. **⚠ Verify** standard component behaviour.
- Other params: URL `c__paramName` values become available in Data JSON; a FlexCard OmniScript action can pass key/values; LWC parents pass `prefill` attributes. **⚠ Verify** attribute names for the compiled component.

---

### Q25. How does Save for Later work? — [Intermediate]

**Answer:**
- Enable **Allow Save For Later** (script setup). Options include auto-save on Next, save name/expiry (e.g. "Saved Session Expires in N days"), save buttons, save content (e.g. "Save For Later Redirect Page Name/Template"). **⚠ Verify** names.
- When saved, the Data JSON and current position are stored as a **saved session/instance** record (`OmniScriptSavedSession` in standard runtime; `OmniScriptInstance__c` in the managed package. **⚠ Verify**).
- Users resume via a URL/link containing the instance Id, or via a "Resume" list (e.g. a FlexCard listing saved applications).
- On resume, the script loads that JSON and returns to the saved step. If the script version changed, the resume may behave unexpectedly. Test resume across versions.

**Education example:** a long admissions application where applicants upload documents over days.

**Follow-up:** *Security?* Saved JSON may contain PII. Restrict access to the saved session object, set expiry, and don't put sensitive tokens in the JSON.

---

### Q26. How do versioning and activation work? — [Basic]

**Answer:**
- Each edit cycle: **create a new version** of an active OmniScript (active versions are locked/read-only in the designer).
- **Activate** a version: it compiles (LWC) and becomes the one used at runtime for that Type/SubType/Language. The previous active version is deactivated.
- **Rollback:** reactivate an older version.
- **Deployments:** carry the version. The target org's activation state must be handled (DataPacks can auto-activate. In standard runtime, deployment of an active version should activate/compile. **⚠ Verify** behaviour and whether a post-deploy activation step is needed.)

---

### Q27. How do you support multiple languages? — [Intermediate]

**Answer:**
- Option 1: **separate OmniScripts per Language** (same Type/SubType, different Language). Heavy to maintain.
- Option 2: **Multi-language support** property with **Custom Labels** for element labels, so one OmniScript translates based on user locale. **⚠ Verify** setup steps.
- Picklists from SObject fields use Translation Workbench values.
- Experience Cloud: language picker affects the user locale.

---

## Section E: LWC OmniScripts and custom LWCs

### Q28. What changed with LWC OmniScripts compared with Angular? — [Intermediate]

**Answer:**
- Rendering via **Lightning Web Components** (faster, standards-based, better Experience Cloud support).
- Custom templates are now **custom LWCs** (Angular HTML templates don't carry over).
- Activation compiles the script to LWC.
- Standard runtime supports **only LWC**.
- Styling uses SLDS (Lightning) or Newport design system.

---

### Q29. How do you build a custom LWC that works inside an OmniScript? — [Advanced]

**Answer:**
1. Create an LWC that **extends `OmniscriptBaseMixin(LightningElement)`**.
2. Import the mixin from the right namespace:
   - Standard runtime / OmniStudio package: `omnistudio/omniscriptBaseMixin` **⚠ Verify**
   - Vertical managed packages: e.g. `vlocity_ins/omniscriptBaseMixin`, `vlocity_cmt/omniscriptBaseMixin`
3. In the managed package, the component's `js-meta.xml` needs `<runtimeNamespace>` set to the package namespace so it can use package modules. **⚠ Verify** whether this is required in standard runtime (generally not).
4. Add it to the OmniScript with the **Custom Lightning Web Component** element (specify the LWC name), or use it as an **element override** (Q31).
5. Read data via `this.omniJsonData`; write via `this.omniUpdateDataJson(...)`.

```js
// studentCourseSelector.js
import { LightningElement, api, track } from 'lwc';
import { OmniscriptBaseMixin } from 'omnistudio/omniscriptBaseMixin'; // ⚠ verify namespace for your org

export default class StudentCourseSelector extends OmniscriptBaseMixin(LightningElement) {
    @track selected = [];

    get availableCourses() {
        // read from Data JSON populated by an earlier IP action
        return this.omniJsonData?.CourseCatalog?.Courses || [];
    }

    handleToggle(event) {
        const code = event.target.dataset.code;
        this.selected = this.selected.includes(code)
            ? this.selected.filter(c => c !== code)
            : [...this.selected, code];
        // write back into OmniScript Data JSON (merges under this element's name)
        this.omniUpdateDataJson({ SelectedCourses: this.selected });
    }

    handleNext() {
        if (this.selected.length === 0) {
            // simple custom validation before moving on
            return;
        }
        this.omniNextStep();
    }
}
```

```xml
<!-- studentCourseSelector.js-meta.xml (managed package example) -->
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>62.0</apiVersion>
    <isExposed>true</isExposed>
    <runtimeNamespace>vlocity_ins</runtimeNamespace> <!-- package orgs only; ⚠ verify -->
</LightningComponentBundle>
```

---

### Q30. What are the key `OmniscriptBaseMixin` methods/properties? — [Advanced]

**Answer (commonly documented. **⚠ Verify** names/signatures for your runtime):**

| Member | Purpose |
|---|---|
| `omniJsonData` | Read-only snapshot of the full Data JSON |
| `omniJsonDef` | The OmniScript definition |
| `omniUpdateDataJson(data, aggregateOverride)` | Writes data under this element's node (or merges) |
| `omniApplyCallResp(resp)` | Merges a response into Data JSON (as if from an action) |
| `omniNextStep()` / `omniPrevStep()` | Navigate steps |
| `omniNavigateTo(stepName or index)` | Jump to a step |
| `omniValidate()` | Trigger validation (custom element can implement `checkValidity`) |
| `omniSaveState(data, key, usePubsub)` / `omniGetSaveState(key)` | Persist component state across step navigation |
| `omniRemoteCall(params, enableSpinner)` | Call an IP/Apex/Data Mapper from the LWC (returns a Promise) |
| `omniSeedJson` | Seed data |

**Follow-up:** *Why use `omniSaveState`?* LWCs get destroyed and re-created when steps change. Saving state keeps the user's selection when navigating back.

---

### Q31. How do you override a standard element with a custom LWC? — [Advanced]

**Answer:**
- OmniScript Setup → **Element Type To LWC Component Mapping**: map a standard element type (e.g. `Text`) to your LWC, which must extend the corresponding base element class (e.g. `OmniscriptText` from the package namespace). This overrides **all** elements of that type in the script.
- Or set an **LWC Component Override** on a specific element. **⚠ Verify** property name.
- Use cases: custom masking (Aadhaar/PAN), custom date pickers, branded inputs.

```js
import OmniscriptText from 'omnistudio/omniscriptText'; // ⚠ verify module path
export default class MaskedPanInput extends OmniscriptText {
    // override handlers / template while keeping base behaviours
}
```

---

### Q32. How do you call an IP or Apex from a custom LWC inside an OmniScript? — [Advanced]

**Answer:**
Use `omniRemoteCall`:
```js
callFeeQuote() {
    const params = {
        input: JSON.stringify({ ProgramId: this.omniJsonData.ProgramSelection.ProgramId }),
        sClassName: 'omnistudio.IntegrationProcedureService', // ⚠ verify class/namespace per runtime
        sMethodName: 'Education_GetFeeQuote',                 // IP Type_SubType
        options: JSON.stringify({})
    };
    this.omniRemoteCall(params, true)
        .then(resp => {
            const result = resp?.result?.IPResult; // ⚠ verify response shape
            this.omniApplyCallResp({ FeeQuote: result });
        })
        .catch(err => {
            console.error(err);
        });
}
```
For Apex: `sClassName` = your class (implementing the open interface/Callable), `sMethodName` = action name.

**Alternative:** a standard `@AuraEnabled` Apex method imported directly into the LWC. This is fine for UI-specific needs, but it bypasses the OmniStudio orchestration conventions.

---

### Q33. How does a custom LWC communicate with other elements or the parent page? — [Advanced]

**Answer:**
- Within the OmniScript: write to Data JSON (`omniUpdateDataJson`). Other elements react via merge fields and conditional views.
- **pubsub** (OmniStudio pubsub module, e.g. `omnistudio/pubsub`. **⚠ Verify**) to talk to FlexCards or other components on the page: `pubsub.fire('channel','event', payload)` and `pubsub.register(...)`.
- **Lightning Message Service** for cross-DOM communication with non-OmniStudio components.
- OmniScripts also fire window/custom events on step change/completion (e.g. `omniscript_step`? **⚠ Verify** event names) that parent pages can listen for.

---

## Section F: Embedding and reuse

### Q34. Where and how can you embed an OmniScript? — [Intermediate]

**Answer:**
- **Lightning App Builder:** record/app/home pages via the OmniScript component (choose Type/SubType/Language), or the compiled LWC directly in standard runtime.
- **Experience Cloud** pages (LWR or Aura sites. **⚠ Verify** LWR support and limitations).
- **Utility bar**, **Quick Actions** (via a wrapper LWC/Aura).
- **FlexCard actions** (OmniScript action opens it in a flyout/modal/new tab).
- **Inside another OmniScript** as a reusable OmniScript.
- **Custom LWC** parent: embed `<c-education-student-enrollment-english>` (compiled name) or the generic OmniScript component with attributes. **⚠ Verify**.
- **Off-platform** via OmniOut.
- **Visualforce/Console** (legacy Angular).

---

### Q35. What is a reusable OmniScript and what are the pitfalls? — [Intermediate]

**Answer:**
Mark an OmniScript **Reusable**, then drag it into another OmniScript as an element. Its steps become part of the parent. Use it for common modules like Address capture, Consent, Payment, or Document Upload.

**Pitfalls:**
- **JSON merging/collisions:** child element names appear in parent JSON. Duplicate names collide.
- **Version coupling:** the parent uses the active child version at runtime (or embeds a copy when activated. **⚠ Verify** whether a parent needs re-activation after child changes). Test both.
- **Prefill:** child's prefill actions rely on parent data paths.
- Setup-level properties of the child (e.g. Save for Later) are generally governed by the parent.

---

### Q36. How do you launch an OmniScript from a FlexCard or LWC? — [Intermediate]

**Answer:**
- **FlexCard Action** → type **OmniScript** → choose Type/SubType/Language, set **input parameters** (e.g. `c__ContextId: {recordId}`), and choose the target: flyout/modal/new tab. **⚠ Verify** options.
- **LWC:** use `NavigationMixin` to a page hosting the OmniScript with `c__` state params, or render the compiled OmniScript component inline.

---

### Q37. How do you run an OmniScript on Experience Cloud for guest/authenticated users? — [Advanced]

**Answer:**
- Place the OmniScript component on the Experience page. Set the **layout/theme** (Newport or Lightning).
- **Authenticated users:** licence permission (OmniStudio runtime for community users), access to Apex classes used by remote actions, object/field permissions for Data Mappers, sharing.
- **Guest users:** guest profile needs Apex class access (IP service classes, your Remote Action classes), object/field permissions (guest users are restricted, e.g. cannot own records, limited sharing), and you need careful design for record creation (typically via an IP that runs a Data Mapper Load or Apex `without sharing` with validation). **⚠ Verify** guest-specific settings in OmniStudio Settings.
- **Security:** never expose sensitive IPs to guests. Validate everything server-side. Consider reCAPTCHA (custom LWC) for public forms.

---

## Section G: Styling, performance, debugging

### Q38. How do you style OmniScripts (Lightning vs Newport)? — [Basic]

**Answer:**
- **Lightning** theme: SLDS look (internal users).
- **Newport** theme: a Vlocity design system often used on Experience sites; it can be customised (fork the Newport design system and host a custom stylesheet). **⚠ Verify** current support.
- Element-level CSS classes, custom LWC overrides, and Experience Cloud branding sets.

---

### Q39. What are OmniScript performance best practices? — [Advanced]

**Answer:**
1. **One IP per server interaction**, rather than many Data Mapper/Remote actions.
2. **Trim payloads:** Send JSON Path/Node, Response JSON Path, and in the IP a Response Action with only needed fields.
3. **Cache reference data** in IPs (Platform Cache): picklists, catalogs, program lists.
4. **Use Turbo Extract** for simple single-object reads.
5. **Lazy-load / defer:** run actions only when needed (conditional), not all on load.
6. **Non-Blocking / Fire-and-forget** for non-critical calls (e.g. audit logging).
7. **Split large OmniScripts** into reusable pieces. Avoid hundreds of elements and deep conditional views.
8. **Avoid heavy formulas** that recalc on every change across big repeat blocks.
9. **Limit repeat/Edit Block sizes**. Paginate with a custom LWC if needed.
10. Convert Angular to LWC. Keep the browser console free of errors.
11. Measure with browser dev tools (network timings) and the Action Debugger.

---

### Q40. How do you debug OmniScripts? — [Intermediate]

**Answer:**
- **Preview** in the designer: Data JSON panel, **Action Debugger** (request/response of each action, timing).
- **Browser DevTools:** network calls (look for the Apex/IP request), console errors from LWCs.
- **IP Preview** separately with the same input JSON to isolate server issues.
- **Debug logs** (set a trace flag on the user) for Remote Action Apex.
- Check the **active version** really is the one you edited, and re-activate after changes.
- Clear caches (Platform Cache or OmniScript definition cache) if changes don't appear. **⚠ Verify** the cache-clear mechanism for your runtime.

---

### Q41. How do you handle errors from actions gracefully? — [Intermediate]

**Answer:**
- Action properties: **Fail On Step Error** (stop and show error vs continue), custom **error messages**, **Show Spinner**.
- IP returns a structured error (e.g. `{ "success": false, "errorMessage": "..." }`) via Response Action/Try-Catch. The OmniScript uses a **Messaging** element or **Set Errors** conditioned on `%Result:success% = false`.
- For Remote Apex, populate `output.put('error', ...)` instead of throwing raw exceptions, and handle it in the script.
- Log errors server-side (custom log object or Platform Event) for support.

---

### Q42. How do you secure an OmniScript? — [Advanced]

**Answer:**
- Server-side validation of all inputs (IP/Apex). Client-side formulas aren't security.
- Least-privilege Data Mappers (FLS checks enabled), `with sharing` Apex, user-mode queries.
- Minimal payloads. Don't send the whole Data JSON. Don't return unnecessary PII.
- Guest access reviewed carefully. No IDs or secrets in URLs.
- Saved sessions with expiry and restricted access.
- Named Credentials for callouts (in IPs), never secrets in JSON or custom settings readable by users.

---

### Q43. Common OmniScript interview "gotchas". — [Advanced]

**Answer:**
1. "The prefill didn't work": the path is wrong or Response JSON Node is nested.
2. "Changes didn't show": you edited an inactive version or didn't re-activate, or a cache issue.
3. "A Data Mapper Load creates duplicates": missing upsert key / Id mapping, or a repeat block shape mismatch.
4. "Repeat block with one item breaks the IP loop": object vs array.
5. "Custom LWC loses state on Back": use `omniSaveState`.
6. "Community users get an Apex access error": missing Apex class access for the OmniStudio service classes or the Remote Action class.
7. "Merge field shows literal `%...%`": the path doesn't exist at render time.
8. "Works in preview, fails in Lightning page": different context (ContextId missing), different user permissions.
9. "LWC import fails after migration": namespace change (`vlocity_ins/...` → `omnistudio/...`).
