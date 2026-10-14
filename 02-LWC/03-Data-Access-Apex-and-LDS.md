# 03 - Data Access: LDS, UI API Wire Adapters & Apex

> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

## Table of Contents

1. [Choosing a Data Strategy](#1-choosing-a-data-strategy) - Q1-Q4
2. [Lightning Data Service & Record Form Components](#2-lightning-data-service--record-form-components) - Q5-Q14
3. [UI API Wire Adapters](#3-ui-api-wire-adapters) - Q15-Q28
4. [GraphQL Wire Adapter](#4-graphql-wire-adapter) - Q29-Q33
5. [Calling Apex: @wire vs Imperative](#5-calling-apex-wire-vs-imperative) - Q34-Q44
6. [Refreshing Data & Cache](#6-refreshing-data--cache) - Q45-Q51
7. [Error Handling](#7-error-handling) - Q52-Q56
8. [Passing Complex Parameters](#8-passing-complex-parameters) - Q57-Q60
9. [Security in @AuraEnabled Apex](#9-security-in-auraenabled-apex) - Q61-Q68

---

## 1. Choosing a Data Strategy

### Q1. What options do you have to read/write data in LWC? [Basic]

From least to most code:
1. **Base record form components:** `lightning-record-form`, `lightning-record-view-form`, `lightning-record-edit-form` (built on LDS).
2. **LDS wire adapters / functions (UI API):** `getRecord`, `getRecords`, `createRecord`, `updateRecord`, `deleteRecord`, `getObjectInfo`, `getPicklistValues`, `getRelatedListRecords`, and others.
3. **GraphQL wire adapter:** queries across objects with filters, ordering, and pagination, all through UI API and the LDS cache.
4. **Apex:** `@AuraEnabled` methods via `@wire` (cacheable) or imperative calls.

**Rule of thumb:** Use LDS or GraphQL when they can do the job. They give you caching, cross-component sync, FLS/sharing enforcement, and no Apex to maintain or test. Use Apex for complex queries, aggregates, bulk DML, callouts, transactions spanning objects, or objects not supported by UI API.

### Q2. What are the benefits of Lightning Data Service? [Basic]

- A **shared client cache**: one request serves many components.
- **Automatic sync**: a record updated through LDS refreshes every component wired to it.
- It **respects CRUD, FLS, and sharing** automatically.
- No Apex code and no Apex test coverage needed.
- Optimistic and offline-friendly behavior in the mobile app.

### Q3. Limitations of LDS? [Intermediate]

- It works with objects supported by **UI API** only. Some objects aren't supported, so check the UI API "Supported Objects" list.
- Single-record CRUD. No bulk DML, and no transactions across multiple records.
- No complex SOQL (aggregates, subqueries) with the record adapters. GraphQL covers filtering, sorting, and pagination, and aggregates in newer versions (check the docs).
- Error messages can be generic. Use `reduceErrors`.

### Q4. When must you use Apex? [Intermediate]

- Aggregations (`GROUP BY`, `SUM`) for dashboards, unless GraphQL aggregate support fits your release.
- Multi-object transactions (all-or-nothing).
- Callouts and integrations.
- Unsupported objects (for example, some setup objects or Big Objects).
- Data Cloud queries (`ConnectApi.CdpQuery`, SOQL on DMOs where supported).
- Complex business logic or validation.
- Bulk operations.

**Tie to your experience:** "Our analytics tiles needed aggregates across Education Cloud objects (for example, enrollments by term/program), so we used cacheable Apex returning wrapper DTOs. Simple record headers used `getRecord`."

---

## 2. Lightning Data Service & Record Form Components

### Q5. Compare `lightning-record-form`, `lightning-record-view-form`, and `lightning-record-edit-form`. [Basic]

| | record-form | record-view-form | record-edit-form |
|---|---|---|---|
| Modes | view / edit / readonly, with a built-in toggle | View only | Create / edit |
| Layout control | Minimal: `fields` or `layout-type` (Full/Compact), `columns` | Full: you place `lightning-output-field` | Full: you place `lightning-input-field` |
| Custom validation/pre-processing | Limited (you can handle `onsubmit`) | N/A | Yes (`onsubmit`, `preventDefault`, modify fields, `submit()`) |
| Best for | Quick standard forms | Custom read-only layouts | Custom forms with logic |

### Q6. Show `lightning-record-form` usage. [Basic]

```html
<lightning-record-form
    record-id={recordId}
    object-api-name="Contact"
    fields={fields}
    columns="2"
    mode="view"
    onsuccess={handleSuccess}>
</lightning-record-form>
```
```javascript
import NAME from '@salesforce/schema/Contact.Name';
import EMAIL from '@salesforce/schema/Contact.Email';
fields = [NAME, EMAIL];
```

To create a record, omit `record-id` (the mode defaults to edit). `layout-type="Full"` uses the page layout fields.

### Q7. How do you add custom validation or default values with `lightning-record-edit-form`? [Intermediate]

```html
<lightning-record-edit-form object-api-name="Case" record-id={recordId}
    onsubmit={handleSubmit} onsuccess={handleSuccess} onerror={handleError}>
    <lightning-messages></lightning-messages>
    <lightning-input-field field-name="Subject"></lightning-input-field>
    <lightning-input-field field-name="Priority"></lightning-input-field>
    <lightning-input-field field-name="Origin" value="Web"></lightning-input-field>
    <lightning-button type="submit" label="Save" variant="brand"></lightning-button>
</lightning-record-edit-form>
```
```javascript
handleSubmit(event) {
    event.preventDefault();                  // stop the default submit
    const fields = { ...event.detail.fields };
    if (fields.Priority === 'High' && !fields.Subject?.includes('URGENT')) {
        fields.Subject = `URGENT: ${fields.Subject || ''}`;
    }
    this.template.querySelector('lightning-record-edit-form').submit(fields);
}
handleSuccess(event) {
    const newId = event.detail.id;
}
```

**Note:** `lightning-messages` shows server errors. For field-level custom errors, use `lightning-input-field.setErrors()` in newer releases (check the docs), or show your own message.

### Q8. How do you build a metadata-driven form with record-edit-form? [Intermediate]

Loop over the field API names coming from config (Custom Metadata or field set via Apex):

```html
<lightning-record-edit-form object-api-name={objectApiName} record-id={recordId}>
    <template for:each={fieldList} for:item="f">
        <lightning-input-field key={f.apiName} field-name={f.apiName} required={f.required}></lightning-input-field>
    </template>
    <lightning-button type="submit" label="Save"></lightning-button>
</lightning-record-edit-form>
```

`lightning-input-field` automatically renders the right widget (picklist, lookup, date, and so on), respects FLS, and handles dependent picklists, all with **no** per-type code. That's why it's ideal for dynamic forms.

**Tie to your experience:** This is the strongest answer for "how did your metadata-driven form render different field types?"

### Q9. How do you reset a record-edit-form? [Basic]

```javascript
this.template.querySelectorAll('lightning-input-field').forEach(f => f.reset());
```

### Q10. Does `lightning-record-edit-form` support record types? [Intermediate]

Yes. Set `record-type-id={rtId}`. Picklist values are then filtered for that record type.

### Q11. Can you use `lightning-input-field` outside a record-edit-form? [Basic]

No. It must be inside `lightning-record-edit-form`. Similarly, `lightning-output-field` must be inside `lightning-record-view-form`.

### Q12. How do you handle errors in record forms? [Intermediate]

Use `onerror`: `event.detail` contains `message`, `detail`, and `output.errors` / `output.fieldErrors`. `lightning-messages` displays them automatically.

### Q13. Do record forms respect FLS and sharing? [Basic]

Yes. Fields the user can't see aren't rendered. Read-only fields render as read-only. Sharing is enforced by UI API.

### Q14. Can LDS-based forms work for multiple records at once (bulk edit)? [Intermediate]

Not as one transaction. Each form saves its own record. For bulk edit, use `lightning-datatable` with draft values and either:
- `updateRecord` per row (`Promise.all`), which isn't atomic, or
- one Apex call with `Database.update(records, false)` for partial success, or with all-or-none.

See file 06.

---

## 3. UI API Wire Adapters

### Q15. `getRecord` - show both `fields` and `optionalFields`. [Basic]

```javascript
import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue, getFieldDisplayValue } from 'lightning/uiRecordApi';
import NAME from '@salesforce/schema/Account.Name';
import REVENUE from '@salesforce/schema/Account.AnnualRevenue';

export default class AccountHeader extends LightningElement {
    @api recordId;

    @wire(getRecord, { recordId: '$recordId', fields: [NAME], optionalFields: [REVENUE] })
    account;

    get name() { return getFieldValue(this.account.data, NAME); }
    get revenue() { return getFieldDisplayValue(this.account.data, REVENUE); } // formatted
}
```

- `fields`: if the user lacks access to any of them, the **whole wire errors**.
- `optionalFields`: inaccessible fields are just omitted. Use them for metadata-driven field lists coming from config.
- `layoutTypes: ['Full']` / `modes: ['View']` load page layout fields.

### Q16. What does `getRecord` data look like? [Intermediate]

```json
{
  "apiName": "Account",
  "id": "001...",
  "fields": {
    "Name": { "value": "Acme", "displayValue": null },
    "Owner": { "value": { "fields": { "Name": { "value": "Sakshi" } } } }
  },
  "recordTypeId": "012..."
}
```

You access values with `data.fields.Name.value`, or with `getFieldValue(data, FIELD)` (which handles relationship paths such as `Account.Owner.Name`).

### Q17. What's the difference between `getFieldValue` and `getFieldDisplayValue`? [Basic]

`getFieldValue` returns the raw value. `getFieldDisplayValue` returns the formatted or translated display value (currency, picklist labels, dates in the user's locale). The display value can be `null` for fields that don't have one.

### Q18. `getRecords` (plural) - when? [Intermediate]

It loads several records (even across objects) in one wire:

```javascript
@wire(getRecords, { records: [{ recordIds: ['001A', '001B'], fields: [NAME] }] })
```

The result is `data.results[]`, each with `statusCode` and `result`.

### Q19. How do you create, update, and delete with `uiRecordApi`? [Basic]

```javascript
import { createRecord, updateRecord, deleteRecord } from 'lightning/uiRecordApi';
import CONTACT from '@salesforce/schema/Contact';
import LASTNAME from '@salesforce/schema/Contact.LastName';
import ACCOUNTID from '@salesforce/schema/Contact.AccountId';
import ID from '@salesforce/schema/Contact.Id';

async create() {
    const rec = await createRecord({
        apiName: CONTACT.objectApiName,
        fields: { [LASTNAME.fieldApiName]: 'Saini', [ACCOUNTID.fieldApiName]: this.recordId }
    });
    return rec.id;
}
async update(id) {
    await updateRecord({ fields: { [ID.fieldApiName]: id, [LASTNAME.fieldApiName]: 'Updated' } });
}
async remove(id) {
    await deleteRecord(id);
}
```

All three return promises and update the LDS cache. Components wired to those records refresh.

### Q20. `getObjectInfo` - what is it used for? [Intermediate]

It returns object metadata: field labels, data types, `updateable`/`createable` flags, record type infos, `defaultRecordTypeId`, child relationships, theme/icon, and key prefix.

```javascript
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import ACCOUNT from '@salesforce/schema/Account';

@wire(getObjectInfo, { objectApiName: ACCOUNT })
objectInfo;

get industryLabel() {
    return this.objectInfo.data?.fields?.Industry?.label;
}
```

**Tie to your experience:** "In our metadata-driven table, we used `getObjectInfo` to get the field labels and data types to map to `lightning-datatable` column types (`currency`, `date`, `percent`) dynamically, instead of hardcoding them."

`getObjectInfos` (plural) handles multiple objects.

### Q21. `getPicklistValues` - show usage. Why is recordTypeId required? [Basic]

Picklist values can vary by record type, so the adapter needs one. Use the object's `defaultRecordTypeId` (or the master record type `012000000000000AAA`).

```javascript
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import LEAD from '@salesforce/schema/Lead';
import LEAD_SOURCE from '@salesforce/schema/Lead.LeadSource';

@wire(getObjectInfo, { objectApiName: LEAD }) leadInfo;

@wire(getPicklistValues, {
    recordTypeId: '$leadInfo.data.defaultRecordTypeId',
    fieldApiName: LEAD_SOURCE
})
leadSourceValues;   // data.values -> [{label, value, validFor, attributes}]
```

### Q22. How do you implement dependent picklists with UI API? [Advanced]

Use `getPicklistValuesByRecordType`. It returns all picklists for the record type, including `controllerValues` (a map from controlling value to index) and `validFor` (an array of controller indexes) on each dependent value.

```javascript
@wire(getPicklistValuesByRecordType, { objectApiName: ACCOUNT, recordTypeId: '$rtId' })
handlePicklists({ data, error }) {
    if (data) {
        this.countryField = data.picklistFieldValues.Country__c;
        this.stateField   = data.picklistFieldValues.State__c;
        this.countryOptions = this.countryField.values;
    }
}
handleCountry(e) {
    this.country = e.detail.value;
    const key = this.stateField.controllerValues[this.country];
    this.stateOptions = this.stateField.values.filter(v => v.validFor.includes(key));
}
```

(Full scenario in file 06.) Alternatively, `lightning-input-field` handles dependencies automatically inside `lightning-record-edit-form`.

### Q23. `getRelatedListRecords` - usage and paging. [Intermediate]

```javascript
import { getRelatedListRecords } from 'lightning/uiRelatedListApi';

@wire(getRelatedListRecords, {
    parentRecordId: '$recordId',
    relatedListId: 'Contacts',
    fields: ['Contact.Id', 'Contact.Name', 'Contact.Email'],
    sortBy: ['Contact.Name'],
    pageSize: 10
})
contacts;   // data.records, data.count, data.nextPageToken
```

- The `relatedListId` is the relationship name (for example, `Contacts`, or `Enrollments__r` for custom relationships).
- Use `pageToken` for subsequent pages.
- Related adapters: `getRelatedListInfo`, `getRelatedListsInfo`, `getRelatedListCount`, `getRelatedListRecordsBatch`.
- `where` filtering on related list records was added in later releases. Check the docs before using it.

### Q24. Why do UI API field arrays use strings like `'Contact.Name'` in `getRelatedListRecords`? [Intermediate]

That adapter accepts qualified field name strings. You can still build them from schema imports (`` `${OBJ.objectApiName}.${FIELD.fieldApiName}` ``). Strings lose the deploy-time dependency check.

### Q25. What about `getListUi`? [Intermediate]

`getListUi` (`lightning/uiListApi`) is **deprecated**. Use the `lightning/uiListsApi` adapters (for example, `getListInfoByName`, and list-records adapters per the current docs) or GraphQL.

### Q26. What is `getRecordCreateDefaults` / `generateRecordInputForCreate`? [Advanced]

`getRecordCreateDefaults` returns default values and layout info for creating a record. `generateRecordInputForCreate(record, objectInfo)` builds a `recordInput` that contains only createable fields. `generateRecordInputForUpdate` does the same for update. These help avoid "field not updateable" errors when cloning records.

### Q27. What happens if a `$` parameter is undefined? [Basic]

The wire **doesn't call** the adapter until all reactive params are defined. That's useful: chained wires (`objectInfo` then `defaultRecordTypeId` then `getPicklistValues`) naturally wait.

### Q28. Do UI API adapters work in Experience Cloud and for guest users? [Advanced]

They work in Experience Cloud for authenticated users. Guest user support is limited and object-dependent, and guest sharing rules apply. Check the docs per adapter. Many guest-facing components use Apex with careful security instead.

---

## 4. GraphQL Wire Adapter

### Q29. What is the LWC GraphQL wire adapter? [Intermediate]

It queries Salesforce data through the UI API GraphQL endpoint. It can fetch multiple objects, related records, filters, ordering, and cursor pagination in one request. Results are cached through LDS. It went **GA in Winter '24**, using `lightning/uiGraphQLApi`.

**Version note:** Salesforce later introduced a newer module, `lightning/graphql`, with additional capabilities, such as optional fields and dynamic query construction. Check the current docs for which module and features are GA in your org. In interviews, say "the GraphQL wire adapter" and mention `lightning/uiGraphQLApi`.

### Q30. Show a GraphQL wire query with variables and pagination. [Advanced]

```javascript
import { LightningElement, wire } from 'lwc';
import { gql, graphql, refreshGraphQL } from 'lightning/uiGraphQLApi';

export default class OpenCases extends LightningElement {
    priority = 'High';
    after = null;
    wiredResult;

    @wire(graphql, {
        query: gql`
            query openCases($priority: Picklist, $after: String) {
                uiapi {
                    query {
                        Case(
                            where: { and: [ { IsClosed: { eq: false } }, { Priority: { eq: $priority } } ] }
                            orderBy: { CreatedDate: { order: DESC } }
                            first: 20
                            after: $after
                        ) {
                            edges { node { Id CaseNumber { value } Subject { value } Account { Name { value } } } }
                            pageInfo { hasNextPage endCursor }
                            totalCount
                        }
                    }
                }
            }`,
        variables: '$variables'
    })
    handleResult(result) {
        this.wiredResult = result;
        const { data, errors } = result;
        if (data) {
            const conn = data.uiapi.query.Case;
            this.rows = conn.edges.map(e => ({
                Id: e.node.Id,
                CaseNumber: e.node.CaseNumber.value,
                Subject: e.node.Subject.value,
                AccountName: e.node.Account?.Name?.value
            }));
            this.pageInfo = conn.pageInfo;
        }
        if (errors) { this.errors = errors; }
    }

    get variables() {   // getter: the wire re-runs when the values change
        return { priority: this.priority, after: this.after };
    }

    handleNext() { this.after = this.pageInfo.endCursor; }

    async handleRefresh() { await refreshGraphQL(this.wiredResult); }
}
```

**Key points:**
- Use `variables` through a **getter** so they stay reactive.
- The result has `errors` (an array), not `error`.
- Field values are wrapped in `{ value, displayValue }`.

### Q31. GraphQL vs Apex for list queries - trade-offs? [Intermediate]

**GraphQL:**
- No Apex and no test classes.
- LDS caching.
- FLS and sharing enforced automatically.
- Multiple objects in one call.

**Apex:**
- Complex logic, aggregates (depending on the GraphQL version), DML, callouts, transactions.
- Unsupported objects.
- Data Cloud APIs.

GraphQL queries are static strings (the `gql` template literal must be statically analyzable in `lightning/uiGraphQLApi`), so fully dynamic field lists (metadata-driven) are harder. Check the newer module's dynamic support.

### Q32. Can the GraphQL wire adapter perform mutations? [Advanced]

Originally, the LWC GraphQL wire adapter was **read-only** (queries only); use `uiRecordApi` or Apex for writes. Salesforce has since added GraphQL **mutation** support in newer releases and modules (preview/GA timing varies). Verify in the current docs before claiming it. A safe answer: "Wire adapters are for reads. For writes I use `updateRecord`/`createRecord` or Apex, and check whether GraphQL mutations are available in our release."

### Q33. How does GraphQL handle FLS and inaccessible fields? [Intermediate]

Fields the user can't access cause errors for that field, depending on the query. Newer versions support `@optional` directives. Check your release. Records the user can't see aren't returned (sharing applies).

---

## 5. Calling Apex: @wire vs Imperative

### Q34. How do you call Apex with `@wire`? [Basic]

```apex
public with sharing class ContactController {
    @AuraEnabled(cacheable=true)
    public static List<Contact> getContacts(Id accountId) {
        return [
            SELECT Id, Name, Email
            FROM Contact
            WHERE AccountId = :accountId
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
    }
}
```
```javascript
import getContacts from '@salesforce/apex/ContactController.getContacts';

@wire(getContacts, { accountId: '$recordId' })
contacts;   // contacts.data / contacts.error
```

The parameter names in the JS object must match the Apex parameter names.

### Q35. How do you call Apex imperatively? [Basic]

```javascript
import saveScores from '@salesforce/apex/AssessmentController.saveScores';

async handleSave() {
    this.isLoading = true;
    try {
        const result = await saveScores({ scores: this.draftScores });
        this.showToast('Success', `${result.length} records saved`, 'success');
    } catch (error) {
        this.showToast('Error', reduceErrors(error).join(', '), 'error');
    } finally {
        this.isLoading = false;
    }
}
```

### Q36. `@wire` vs imperative Apex - when to use which? [Intermediate]

| | `@wire` | Imperative |
|---|---|---|
| Requires `cacheable=true` | Yes | No (but can call cacheable methods) |
| DML allowed | No | Yes (if not cacheable) |
| Trigger | Automatic on load and when `$` params change | You decide (click, save, conditional) |
| Caching | Client cache, `refreshApex` | Cacheable methods cached; non-cacheable not |
| Control | Less (can't control timing) | Full (await, sequencing, conditional) |
| Typical | Read data for display | Save, on-demand, chained calls, search after debounce |

**Interview tip:** "I default to `@wire` for read-only data bound to reactive params, and use imperative for DML, user-triggered actions, or when I need to control when and whether it runs (for example, only after the user enters 3+ characters)."

### Q37. What does `cacheable=true` do and what are its restrictions? [Intermediate]

- The result is stored in the client-side LDS cache, so repeated identical calls (same params) can be served from cache. This is required for `@wire`.
- The method **can't perform DML** (it throws an error) and shouldn't have side effects.
- The data can be stale. Refresh it with `refreshApex` (wired) or by changing the params.
- Cacheable methods can be called imperatively too. The result is cached, but `refreshApex` doesn't work on imperative results.

**`@AuraEnabled(cacheable=true scope='global')`:** Allows caching responses at a global level (CDN/shared) for Experience Cloud and guest scenarios (introduced in later releases). Use it only for non-user-specific data. Check the docs.

### Q38. Can a `@wire` Apex method be called with no params or static params? [Basic]

Yes. `@wire(getConfig)` is called once on component creation. With static params, `@wire(getConfig, { key: 'Default' })`.

### Q39. Why might my wired Apex not re-run when I expect? [Intermediate]

- The params didn't actually change. The same values hit the cache, and the wire doesn't re-provision.
- You mutated an object param instead of reassigning it. Wires watch the reference or values of `$` properties.
- A `$` param is undefined.
- You need fresh server data after DML: call `refreshApex`.

### Q40. How do you chain dependent Apex calls? [Intermediate]

Imperatively with `await`:

```javascript
async connectedCallback() {
    try {
        const config = await getDashboardConfig({ key: this.configKey });
        const data = await getMetrics({ metricKeys: config.metricKeys });
        this.tiles = this.buildTiles(config, data);
    } catch (e) {
        this.error = reduceErrors(e);
    }
}
```

Use `Promise.all` for independent calls in parallel. Each imperative call is a separate server round trip, unless the framework boxcars them. Aura/LWC may batch concurrent requests into one XHR, but don't depend on it.

### Q41. What types can `@AuraEnabled` methods return? [Intermediate]

- Primitives, sObjects, lists, maps, and sets (serialized as arrays).
- Custom Apex classes with `@AuraEnabled` properties.
- `Object`, with care.

Wrapper class properties must be `@AuraEnabled` to be serialized. Getter/setter properties work.

```apex
public class TileDTO {
    @AuraEnabled public String label;
    @AuraEnabled public Decimal value;
    @AuraEnabled public String trend;
}
```

### Q42. Should `@AuraEnabled` methods be static? [Basic]

Yes. They must be `public` or `global` and `static`. Instance methods aren't callable from LWC.

### Q43. What is Continuation in LWC? [Advanced]

It handles long-running callouts asynchronously without holding an Apex thread (the "long-running request" limit). You import it with `@salesforce/apexContinuation/Class.method`. The Apex method returns a `Continuation` object and has a callback method. Annotate it with `@AuraEnabled(continuation=true)`, and optionally `cacheable=true`.

### Q44. What's the response size or governor limit concern for Apex in LWC? [Intermediate]

Normal Apex governor limits apply per call (SOQL 100, rows 50k, CPU 10s sync, heap 6MB). Returning huge payloads slows rendering. Paginate server-side (`LIMIT`/`OFFSET`, with OFFSET max 2000, or keyset pagination using `WHERE Id > :lastId` / `ORDER BY`), and return only the needed fields.

---

## 6. Refreshing Data & Cache

### Q45. How does `refreshApex` work? [Intermediate]

It re-fetches a **wired** Apex result from the server and updates the cache and provisioned value. You must pass the **exact object provisioned by the wire**:

```javascript
import { refreshApex } from '@salesforce/apex';
wiredContactsResult;

@wire(getContacts, { accountId: '$recordId' })
wiredContacts(result) {
    this.wiredContactsResult = result;   // store the whole result
    const { data, error } = result;
    if (data) this.contacts = data;
    else if (error) this.error = error;
}

async handleSaveComplete() {
    await refreshApex(this.wiredContactsResult);
}
```

**Common mistake:** Destructuring in the parameter (`wiredContacts({data, error})`) and then having nothing to pass to `refreshApex`. Another: calling `refreshApex` on imperative results, which doesn't work.

### Q46. What is `notifyRecordUpdateAvailable`? [Intermediate]

It's in `lightning/uiRecordApi`, available since **Summer '22**. It tells LDS that records changed outside LDS (for example, Apex DML), so LDS refetches them and every wired component, including standard ones, updates.

```javascript
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';

async handleApexUpdate() {
    await updateContactsViaApex({ ids: this.selectedIds });
    await notifyRecordUpdateAvailable(this.selectedIds.map(recordId => ({ recordId })));
}
```

### Q47. What about `getRecordNotifyChange`? [Intermediate]

It's **deprecated**. It was replaced by `notifyRecordUpdateAvailable`, and the signature is the same (an array of `{recordId}`). The new function returns a promise that resolves after the refresh is processed. Mention both in interviews to show you know the history.

### Q48. What is `RefreshEvent` (`lightning/refresh`)? [Advanced]

It's the LWC equivalent of Aura's `force:refreshView`, introduced around **Summer '23**. A component dispatches `new RefreshEvent()`. Containers and components registered with `registerRefreshHandler` (and supported standard components on record pages) refresh their data.

```javascript
import { RefreshEvent } from 'lightning/refresh';
this.dispatchEvent(new RefreshEvent());
```

Your own component can participate:

```javascript
import { registerRefreshHandler, unregisterRefreshHandler } from 'lightning/refresh';
connectedCallback() {
    this.refreshHandlerID = registerRefreshHandler(this, this.refreshHandler);
}
disconnectedCallback() {
    unregisterRefreshHandler(this.refreshHandlerID);
}
refreshHandler() {
    return refreshApex(this.wired).then(() => true);   // resolve true when refreshed
}
```

**Version-dependent:** Check which standard components honor `RefreshEvent` in your release.

### Q49. After saving via Apex, which refresh method do I use? [Advanced]

| Your data source | Refresh using |
|---|---|
| Wired Apex in this component | `refreshApex(wiredResult)` |
| LDS wires (`getRecord`) here or in other components, and standard record page components | `notifyRecordUpdateAvailable([{recordId}])` |
| Standard related lists or the whole page | `RefreshEvent` (Summer '23+) |
| Imperative Apex | Call it again |

You often need two: `refreshApex` for your list plus `notifyRecordUpdateAvailable` for the header.

### Q50. Does LDS ever re-fetch automatically? [Intermediate]

LDS manages cache freshness: records saved through LDS update immediately, and cached data has a time-to-live, after which a new wire subscription may refetch. Server changes made by other users aren't pushed automatically. Use `empApi` (CDC/Platform Events) for push, then `notifyRecordUpdateAvailable`/`refreshApex`.

### Q51. How do you force a fresh imperative call to a cacheable method? [Advanced]

Change a param (for example, a cache-buster timestamp param, which is a hack), or use a non-cacheable method for that action. A cleaner design: wire the cacheable method and use `refreshApex`.

---

## 7. Error Handling

### Q52. What shapes can errors take in LWC? [Intermediate]

- **Apex error (imperative or wired):** `error.body.message`, `error.body.exceptionType`, `error.body.stackTrace`. For DML errors, `error.body.pageErrors[]` and `error.body.fieldErrors{}`.
- **UI API error:** `error.body` can be an array, or contain `output.errors[]` and `output.fieldErrors{}`.
- **JS error:** `error.message`.
- **Network or unknown error:** `error.statusText`.

### Q53. Show the `reduceErrors` utility (from Salesforce's lwc-recipes). [Intermediate]

```javascript
// c/ldsUtils/ldsUtils.js
export function reduceErrors(errors) {
    if (!Array.isArray(errors)) {
        errors = [errors];
    }
    return (
        errors
            .filter((error) => !!error)
            .map((error) => {
                // UI API read errors
                if (Array.isArray(error.body)) {
                    return error.body.map((e) => e.message);
                }
                // Page level errors
                else if (error?.body?.pageErrors && error.body.pageErrors.length > 0) {
                    return error.body.pageErrors.map((e) => e.message);
                }
                // Field level errors
                else if (error?.body?.fieldErrors && Object.keys(error.body.fieldErrors).length > 0) {
                    const fieldErrors = [];
                    Object.values(error.body.fieldErrors).forEach((errorArray) => {
                        fieldErrors.push(...errorArray.map((e) => e.message));
                    });
                    return fieldErrors;
                }
                // UI API DML page level errors
                else if (error?.body?.output?.errors && error.body.output.errors.length > 0) {
                    return error.body.output.errors.map((e) => e.errorCode + ' (' + e.message + ')');
                }
                // UI API DML field level errors
                else if (error?.body?.output?.fieldErrors && Object.keys(error.body.output.fieldErrors).length > 0) {
                    const fieldErrors = [];
                    Object.values(error.body.output.fieldErrors).forEach((errorArray) => {
                        fieldErrors.push(...errorArray.map((e) => e.message));
                    });
                    return fieldErrors;
                }
                // UI API DML, Apex and network errors
                else if (error.body && typeof error.body.message === 'string') {
                    return error.body.message;
                }
                // JS errors
                else if (typeof error.message === 'string') {
                    return error.message;
                }
                // Unknown error shape so try HTTP status text
                return error.statusText;
            })
            // Flatten
            .reduce((prev, curr) => prev.concat(curr), [])
            // Remove empty strings
            .filter((message) => !!message)
    );
}
```

### Q54. How should Apex surface user-friendly errors? [Intermediate]

Throw `AuraHandledException`, so the message reaches the client. For unhandled exceptions, the client often sees a generic "An internal server error has occurred" in production. Log the details server-side.

```apex
@AuraEnabled
public static void saveScores(List<Score__c> scores) {
    try {
        update scores;
    } catch (DmlException e) {
        Logger.error(e);   // your logging framework
        AuraHandledException ex = new AuraHandledException(e.getDmlMessage(0));
        ex.setMessage(e.getDmlMessage(0));   // so getMessage() works in Apex tests
        throw ex;
    }
}
```

**Gotcha:** `AuraHandledException.getMessage()` in Apex tests returns "Script-thrown exception" unless you call `setMessage`.

### Q55. How do you implement partial-success saving and show row-level errors in a datatable? [Advanced]

In Apex, use `Database.update(records, false)`. Collect `SaveResult` errors per ID and return a map. In LWC, set the datatable's `errors` property:

```javascript
this.errors = {
    rows: { 'a01xx': { title: 'Error', messages: ['Score must be <= 100'], fieldNames: ['Score__c'] } },
    table: { title: 'Some rows failed', messages: ['1 of 5 rows failed'] }
};
```

### Q56. How do you display errors consistently across components? [Intermediate]

Create a reusable `c-error-panel` that accepts `@api errors`, runs `reduceErrors`, and shows a friendly message with an expandable details section. Combine it with `errorCallback` boundaries for render errors and toasts for action errors.

---

## 8. Passing Complex Parameters

### Q57. How do you pass an object or list to Apex? [Intermediate]

Pass plain JS objects. The framework deserializes them into Apex types.

```javascript
await searchStudents({
    criteria: { programId: this.programId, minGpa: 3.0, terms: ['Fall 2026'] }
});
```
```apex
public class SearchCriteria {
    @AuraEnabled public Id programId { get; set; }
    @AuraEnabled public Decimal minGpa { get; set; }
    @AuraEnabled public List<String> terms { get; set; }
}

@AuraEnabled(cacheable=true)
public static List<Contact> searchStudents(SearchCriteria criteria) { /* ... */ }
```

**Rules:**
- Apex wrapper properties must be `@AuraEnabled`, and need `{get;set;}` (or be public fields) for deserialization.
- Inner classes work.
- An sObject can be passed as `{ sobjectType: 'Account', Name: 'X' }`, or just matching fields for a typed `Account` param.

### Q58. Alternatives: `Map<String, Object>` or a JSON string? [Intermediate]

- `Map<String,Object>`: flexible for metadata-driven filters, but you must cast and validate values.
- A JSON string param with `JSON.deserialize(json, SearchCriteria.class)`: full control, and robust with nested generics.

Typed wrappers are best for readability and safety.

### Q59. Gotcha: passing a `@wire` param object that is mutated. [Advanced]

Wires compare param values. If you mutate a nested object in place, the wire may not notice. Always reassign: `this.criteria = { ...this.criteria, minGpa: 3.5 }`. Also, cacheable wires use the serialized params as the cache key, so identical params return the cached data.

### Q60. How are dates and numbers passed? [Intermediate]

- `Date` / `Datetime`: pass ISO strings (`'2026-10-12'`, `'2026-10-12T10:00:00.000Z'`), and they deserialize to the Apex type.
- `Decimal`: JS numbers. Be careful with floating point precision for currency.
- `Id`: strings. Invalid IDs throw an error.

---

## 9. Security in @AuraEnabled Apex

### Q61. Is an `@AuraEnabled` method secure by default? [Intermediate]

**No.** Any user whose profile or permission set grants access to the Apex class can call it directly, bypassing your UI (for example, through browser dev tools). Apex runs in **system mode** by default:
- Object and field permissions aren't enforced unless you enforce them.
- Sharing depends on `with sharing` / `without sharing` / `inherited sharing`.

**Interview tip:** Treat every `@AuraEnabled` method as a public API endpoint.

### Q62. How do you enforce sharing? [Basic]

Declare the class `public with sharing`. Use `inherited sharing` for utility classes that should follow the caller. Avoid `without sharing` unless it's justified and documented (for example, a guest-site lookup of a public config). Classes with no sharing declaration that are called from LWC entry points effectively run without sharing in many contexts, so always declare it.

### Q63. How do you enforce CRUD/FLS in SOQL and DML? [Intermediate]

- **`WITH USER_MODE`** (GA Spring '23): `[SELECT ... FROM Account WITH USER_MODE]` enforces object, field, and sharing permissions. It's the recommended approach, and it reports all inaccessible fields.
- **`WITH SECURITY_ENFORCED`:** older. It throws an error on the first inaccessible field and doesn't cover WHERE clauses. Salesforce now recommends `USER_MODE`.
- **DML:** `insert as user acc;` / `Database.insert(recs, AccessLevel.USER_MODE);`.
- **`Security.stripInaccessible(AccessType.READABLE, records)`:** removes inaccessible fields gracefully (no exception). Good for returning partial data.
- **Manual checks:** `Schema.sObjectType.Account.fields.Name.isAccessible()`.

### Q64. How do you secure dynamic SOQL in metadata-driven components? [Advanced]

Metadata-driven components often build SOQL from config (object, fields, filters). Risks: SOQL injection and exposing fields the user can't read.

```apex
public with sharing class DynamicTableController {
    @AuraEnabled(cacheable=true)
    public static List<SObject> getRows(String objectApiName, List<String> fieldApiNames, String searchKey, Integer pageSize) {
        Schema.SObjectType sot = Schema.getGlobalDescribe().get(objectApiName);
        if (sot == null) throw new AuraHandledException('Invalid object');
        Map<String, Schema.SObjectField> fieldMap = sot.getDescribe().fields.getMap();

        List<String> safeFields = new List<String>();
        for (String f : fieldApiNames) {
            Schema.SObjectField sf = fieldMap.get(f.toLowerCase());
            if (sf != null && sf.getDescribe().isAccessible()) safeFields.add(sf.getDescribe().getName());
        }
        if (safeFields.isEmpty()) throw new AuraHandledException('No accessible fields');

        Map<String, Object> binds = new Map<String, Object>{
            'search' => '%' + (searchKey == null ? '' : searchKey) + '%',
            'lim' => Math.min(pageSize == null ? 50 : pageSize, 200)
        };
        String soql = 'SELECT ' + String.join(safeFields, ',') +
                      ' FROM ' + sot.getDescribe().getName() +
                      ' WHERE Name LIKE :search ORDER BY Name LIMIT :lim';
        return Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
    }
}
```

**Key points:**
- Allowlist objects and fields against `Schema` describe. Never concatenate raw user input.
- Use bind variables (`Database.queryWithBinds`, Spring '23+) or `String.escapeSingleQuotes`.
- Use `USER_MODE`.
- Cap the limits.

`getGlobalDescribe` is expensive. `Schema.describeSObjects(new List<String>{objectApiName})` is a lighter alternative.

### Q65. How do you control who can call an Apex class? [Basic]

Grant **Apex Class Access** through a profile or permission set. Since around Winter '21 and later, access for `@AuraEnabled` classes is enforced. Also check custom permissions inside the method for sensitive operations (`FeatureManagement.checkPermission('Manage_Scores')`).

### Q66. Guest users and `@AuraEnabled`? [Advanced]

- Guest users need class access through the guest user profile.
- Guest records must be shared through guest sharing rules. Guest users can't own records in the normal way.
- Use `with sharing` wherever possible.
- Validate all input, and never expose record IDs that allow enumeration.
- Rate-limit or CAPTCHA public actions.
- Use `cacheable=true scope='global'` only for truly public data.

### Q67. Are there client-side security concerns? [Intermediate]

- Never put secrets (API keys) in JS or static resources. Do callouts server-side with Named Credentials.
- Sanitize HTML before `innerHTML`, or use `lightning-formatted-rich-text`.
- Don't trust hidden fields or client-side validation. Always revalidate in Apex.
- LWS/Locker isolate namespaces, but they don't make insecure Apex safe.

### Q68. How would you write Apex tests for `@AuraEnabled` methods with security? [Intermediate]

- Use `System.runAs` with a user who has limited permissions, to verify that USER_MODE enforcement throws or filters.
- Test `AuraHandledException` messages, using `setMessage`.
- Use `Test.startTest`/`stopTest`.
- Assert the returned DTOs.
- For cacheable methods, there's nothing special in tests.

---

**Tie to your experience (Data Cloud):** "For Data Cloud insights shown in LWC, we called Apex that used `ConnectApi` / the Data Cloud query APIs (for example, `ConnectApi.CdpQuery.queryAnsiSqlV2` in versions that support it). We returned lightweight DTOs, cached them (`cacheable=true`) per segment/filter, and handled the latency with spinners and skeleton tiles." Verify the exact ConnectApi method names for your API version before quoting them.
