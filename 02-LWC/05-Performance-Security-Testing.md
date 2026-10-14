# 05 - Performance, Security, Testing, Debugging & Accessibility

> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

## Table of Contents

1. [Performance Fundamentals](#1-performance-fundamentals) - Q1-Q8
2. [Data Volume: Pagination, Infinite Loading, Virtualization](#2-data-volume-pagination-infinite-loading-virtualization) - Q9-Q16
3. [Debouncing, Throttling, Lazy Loading](#3-debouncing-throttling-lazy-loading) - Q17-Q22
4. [Security: LWS, CSP, XSS, Apex](#4-security-lws-csp-xss-apex) - Q23-Q31
5. [Jest Testing](#5-jest-testing) - Q32-Q50
6. [Debugging](#6-debugging) - Q51-Q57
7. [Accessibility](#7-accessibility) - Q58-Q65

---

## 1. Performance Fundamentals

### Q1. What are the main causes of slow LWC pages? [Intermediate]

- Too many server round trips (N components each calling Apex separately with no caching).
- Large payloads: too many fields or rows, or a heavy DTO.
- Expensive getters recomputed on every render (mapping thousands of rows).
- Unguarded `renderedCallback` logic that re-renders in a loop.
- Rendering huge lists (DOM size).
- Loading large third-party libraries eagerly.
- Too many components on one Lightning page, all loading at once.
- Non-selective SOQL in Apex: slow queries on large data volumes.

### Q2. How do you reduce server calls? [Intermediate]

- Prefer LDS/GraphQL, which share a cache across components.
- Use `cacheable=true` for reads.
- Aggregate data into one Apex call returning a combined DTO (a "BFF" endpoint for a dashboard), instead of 10 widget calls.
- Avoid repeated calls with the same params.
- Debounce user input.
- Store configuration (Custom Metadata) in a cacheable call. On the Apex side, use Platform Cache for expensive config.

**Tie to your experience:** "For our metadata-driven dashboard, one cacheable call returned the layout configuration for all tiles. Then each tile requested only its own metric, and tiles below the fold loaded lazily."

### Q3. How does LDS caching help performance? [Basic]

Multiple components requesting the same record or fields get the data from one cached request. Updates through LDS propagate without refetching. The cache also deduplicates in-flight requests.

### Q4. How do you avoid expensive recomputation in getters? [Intermediate]

Compute the derived arrays once when the inputs change (in the wire handler or setter), and store them in a field. Keep getters cheap (boolean checks, string concatenation).

```javascript
// Bad: maps 5,000 rows on every render
get rowsView() { return this.rows.map(r => ({ ...r, css: r.Late ? 'late' : '' })); }

// Better: compute once
set rows(value) { this._rows = value; this.rowsView = value.map(r => ({ ...r, css: r.Late ? 'late' : '' })); }
```

### Q5. How do you defer rendering of non-critical components? [Intermediate]

- Render them conditionally with `lwc:if` after the user clicks a tab or accordion. `lightning-tabset` only renders the active tab's content by default.
- Lazy load with `IntersectionObserver` when the component scrolls into view.
- Load heavy libraries only when needed.
- Use dynamic `import()` with `lwc:is` for rarely used widgets.

### Q6. What Lightning page-level settings affect performance? [Intermediate]

- The number of components on the page. Use tabs or accordions.
- Component visibility rules: hidden components aren't rendered.
- Dynamic forms and actions (efficient).
- Use the **Lightning Page performance analysis** (in Lightning App Builder) and the **Salesforce Page Optimizer** / Lightning Usage App. Tool names and availability change. Mention the App Builder "Analyze" button.

### Q7. What is the cost of `@track` on large objects? [Advanced]

`@track` deeply proxies objects, so every property access goes through the proxy, and large nested structures add overhead. Prefer immutable reassignment on non-tracked fields for big data.

### Q8. How do you measure LWC performance? [Intermediate]

- The Chrome DevTools Performance tab (record, look at scripting time and long tasks).
- The `performance.mark` / `performance.measure` APIs.
- The Network tab: the `aura` XHR requests, payload sizes, and how calls are batched.
- Debug mode off vs on: debug mode is slower, so measure with it off.
- Apex: debug logs and the Developer Console timeline to profile server time.

---

## 2. Data Volume: Pagination, Infinite Loading, Virtualization

### Q9. Client-side vs server-side pagination? [Intermediate]

| | Client-side | Server-side |
|---|---|---|
| Data load | All at once | One page at a time |
| Good for | Fewer than ~2,000 rows; instant sort/filter | Large data volumes |
| SOQL | One query | Per page (`LIMIT`/`OFFSET`, or keyset) |
| Limits | Heap, payload, DOM | `OFFSET` max 2,000; use keyset pagination beyond that |

### Q10. Implement keyset (cursor) pagination in Apex. [Advanced]

```apex
@AuraEnabled(cacheable=true)
public static List<Account> getAccountsPage(String lastName, Id lastId, Integer pageSize) {
    Integer lim = Math.min(pageSize, 200);
    if (lastName == null) {
        return [SELECT Id, Name, Industry FROM Account WITH USER_MODE ORDER BY Name, Id LIMIT :lim];
    }
    return [
        SELECT Id, Name, Industry FROM Account
        WHERE Name > :lastName OR (Name = :lastName AND Id > :lastId)
        WITH USER_MODE
        ORDER BY Name, Id
        LIMIT :lim
    ];
}
```

Keyset pagination scales beyond the `OFFSET` 2,000 limit and stays performant with selective, indexed sort fields.

### Q11. How does infinite loading work in `lightning-datatable`? [Intermediate]

```html
<div style="height: 400px;">
    <lightning-datatable
        key-field="Id"
        data={rows}
        columns={columns}
        enable-infinite-loading
        load-more-offset="20"
        onloadmore={handleLoadMore}
        hide-checkbox-column>
    </lightning-datatable>
</div>
```
```javascript
async handleLoadMore(event) {
    const table = event.target;
    if (this.allLoaded) { table.enableInfiniteLoading = false; return; }
    table.isLoading = true;
    try {
        const last = this.rows[this.rows.length - 1];
        const more = await getAccountsPage({ lastName: last?.Name, lastId: last?.Id, pageSize: 50 });
        this.rows = [...this.rows, ...more];
        if (more.length < 50) { this.allLoaded = true; table.enableInfiniteLoading = false; }
    } finally {
        table.isLoading = false;
    }
}
```

**Key points:**
- The datatable needs a **fixed-height container**.
- Set `isLoading` to show the spinner.
- Disable infinite loading at the end of the data.
- Guard against concurrent loads.

### Q12. Does `lightning-datatable` virtualize rows? [Advanced]

Recent releases of `lightning-datatable` have used virtualization or optimized rendering for large data sets in some configurations. Don't depend on specifics. The officially recommended approach for big data is to page or infinite-load, and to limit the columns. Check the current component docs, which have notes on row limits and performance.

### Q13. How would you implement a virtualized list yourself? [Advanced]

Render only the visible window of rows plus a buffer:

```javascript
// fixed row height windowing
ROW_HEIGHT = 32; VISIBLE = 20; BUFFER = 10;
scrollTop = 0;

handleScroll(e) { this.scrollTop = e.target.scrollTop; }

get startIndex() { return Math.max(0, Math.floor(this.scrollTop / this.ROW_HEIGHT) - this.BUFFER); }
get visibleRows() {
    return this.allRows.slice(this.startIndex, this.startIndex + this.VISIBLE + 2 * this.BUFFER);
}
get topPad()    { return `height:${this.startIndex * this.ROW_HEIGHT}px`; }
get bottomPad() {
    const rendered = this.startIndex + this.VISIBLE + 2 * this.BUFFER;
    return `height:${Math.max(0, this.allRows.length - rendered) * this.ROW_HEIGHT}px`;
}
```
```html
<div class="viewport" style="height:640px;overflow-y:auto" onscroll={handleScroll}>
    <div style={topPad}></div>
    <template for:each={visibleRows} for:item="r">
        <div key={r.Id} class="row">{r.Name}</div>
    </template>
    <div style={bottomPad}></div>
</div>
```

Throttle the scroll handler with `requestAnimationFrame` for smoothness.

### Q14. How do you sort large data in a datatable efficiently? [Intermediate]

Handle `onsort`. For client data, sort a copy (`[...rows].sort(...)`) and reassign it. For server-paged data, re-query with `ORDER BY` (validate the sort field against an allowlist).

### Q15. What are `lightning-datatable` limitations to mention? [Intermediate]

- No built-in grouping or pivot. Inline editing doesn't support all types (for example, lookups or picklists need custom types).
- Custom cell types require extending `LightningDatatable` with custom type templates.
- Performance degrades with many columns or rows.
- Custom type cells for lookups or picklists are a common interview topic. Mention that you extend `LightningDatatable` with `static customTypes`.

### Q16. How do you build a custom datatable type (e.g., picklist cell)? [Advanced]

```javascript
// customDatatable.js
import LightningDatatable from 'lightning/datatable';
import picklistTemplate from './picklistCell.html';
import picklistEditTemplate from './picklistEdit.html';

export default class CustomDatatable extends LightningDatatable {
    static customTypes = {
        picklist: {
            template: picklistTemplate,
            editTemplate: picklistEditTemplate,
            standardCellLayout: true,
            typeAttributes: ['options', 'value', 'placeholder']
        }
    };
}
```
```html
<!-- picklistEdit.html -->
<template>
    <lightning-combobox
        name="picklist"
        label="Value"
        variant="label-hidden"
        value={editedValue}
        options={typeAttributes.options}
        data-inputable="true">
    </lightning-combobox>
</template>
```

`editTemplate` with `data-inputable="true"` lets the datatable read the edited value. This support was added in later releases, so check the docs. Use `<c-custom-datatable>` in place of `<lightning-datatable>`.

---

## 3. Debouncing, Throttling, Lazy Loading

### Q17. What is debouncing and how do you implement it in LWC? [Basic]

Debouncing delays an action until the input stops changing for N ms. It cuts server calls for search-as-you-type.

```javascript
DELAY = 300;
searchKey = '';
_timer;

handleSearchChange(event) {
    const value = event.detail.value;
    window.clearTimeout(this._timer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this._timer = setTimeout(() => {
        this.searchKey = value;   // a @wire with '$searchKey' re-runs
    }, this.DELAY);
}

disconnectedCallback() { window.clearTimeout(this._timer); }
```

The `@lwc/lwc/no-async-operation` lint rule flags `setTimeout`, so justify it with the disable comment.

### Q18. Debounce vs throttle? [Intermediate]

- **Debounce:** Runs once after activity stops (search input, resize end).
- **Throttle:** Runs at most once per interval during continuous activity (scroll, mousemove, real-time event bursts).

### Q19. How do you handle out-of-order responses in search? [Advanced]

Keep a request counter. Ignore stale responses:

```javascript
_reqId = 0;
async runSearch(term) {
    const id = ++this._reqId;
    const results = await search({ term });
    if (id !== this._reqId) return;   // a newer request superseded this one
    this.results = results;
}
```

With `@wire`, the framework handles this for you by provisioning the latest params' result.

### Q20. How do you debounce real-time event bursts (empApi)? [Advanced]

Batch the record IDs from incoming events into a `Set`, and flush every N ms (a throttle):

```javascript
pendingIds = new Set();
handleEvent(msg) {
    this.pendingIds.add(msg.data.payload.ChangeEventHeader.recordIds[0]);
    if (!this._flushTimer) {
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._flushTimer = setTimeout(() => {
            const ids = [...this.pendingIds];
            this.pendingIds.clear();
            this._flushTimer = null;
            notifyRecordUpdateAvailable(ids.map(recordId => ({ recordId })));
            refreshApex(this.wiredResult);
        }, 1000);
    }
}
```

**Tie to your experience:** This is the "real-time data handling" story: CDC bursts after a bulk data load shouldn't trigger 500 refreshes.

### Q21. Lazy loading with IntersectionObserver - show it. [Advanced]

```javascript
renderedCallback() {
    if (this._observer) return;
    this._observer = new IntersectionObserver((entries) => {
        if (entries.some(e => e.isIntersecting)) {
            this.isVisible = true;   // lwc:if renders the heavy widget
            this._observer.disconnect();
        }
    });
    this._observer.observe(this.refs.sentinel);
}
disconnectedCallback() { this._observer?.disconnect(); }
```

### Q22. What else can you lazy load? [Intermediate]

- Third-party libraries (only when a chart tab opens).
- Rarely used child components (dynamic `import()`).
- Related data (load on expand).
- Images (`loading="lazy"`).

---

## 4. Security: LWS, CSP, XSS, Apex

### Q23. What are the main security layers for LWC? [Intermediate]

1. **Client sandboxing:** LWS (or Locker) isolates namespaces.
2. **Shadow DOM encapsulation:** this isn't a security boundary by itself under synthetic shadow.
3. **CSP / Trusted URLs:** restrict network and resource origins.
4. **Server:** Apex sharing, CRUD/FLS (`USER_MODE`), Apex class access, input validation.
5. **Platform:** session security, clickjack protection, and so on.

### Q24. How do you prevent XSS in LWC? [Intermediate]

- Template expressions `{value}` are **auto-escaped**. That's safe.
- Avoid `innerHTML` with user data. If you must render HTML, use `lightning-formatted-rich-text`, which sanitizes it.
- Never build `javascript:` URLs from input. Validate URLs (allow only `https:`).
- Don't use `eval` or `new Function`. LWS restricts them anyway.

### Q25. What is Lightning Web Security's sandbox in practice? [Advanced]

Each namespace gets its own virtual global object. Code in namespace `c` can't tamper with the globals or DOM of namespace `acme` (a managed package). Distortions block or alter dangerous APIs, for example access to `document.cookie`, certain `window` properties, and DOM nodes from other namespaces.

### Q26. Are `@api` properties a security concern? [Advanced]

Yes. App Builder admins or parent components can set them, so don't use `@api` values to make authorization decisions. For example, `@api isAdmin` must not unlock delete actions that Apex doesn't re-check.

### Q27. How do you secure external API calls from LWC? [Intermediate]

Route them through Apex with **Named Credentials** / External Credentials, which keep secrets server-side and handle auth. If a direct browser `fetch` is unavoidable (public APIs), add the domain to Trusted URLs (`connect-src`) and ensure the API's CORS allows the Salesforce origin. Never ship tokens in JS or static resources.

### Q28. What does the Salesforce Code Analyzer / ESLint do for LWC security? [Intermediate]

- `@salesforce/eslint-config-lwc` (base, recommended, extended) and `@lwc/eslint-plugin-lwc` catch unsafe patterns (for example, `innerHTML` or async operations).
- **Salesforce Code Analyzer** (`sf code-analyzer` in recent versions; formerly the `sf scanner` plugin) runs PMD for Apex, ESLint for LWC, and the Graph Engine (SFGE) for CRUD/FLS path analysis. AppExchange security review relies on these.

### Q29. How do you protect sensitive data displayed in LWC? [Intermediate]

- Rely on FLS (LDS respects it, and Apex should use `USER_MODE` / `stripInaccessible`).
- Don't return fields the UI doesn't need.
- Mask data in the UI only as defense in depth, never as the control.
- Avoid console logging sensitive data.
- Consider Shield Platform Encryption and field audit for regulated data (for example, FERPA-type student data in Education Cloud).

### Q30. What are the security considerations for metadata-driven components? [Advanced]

- Config-provided object and field names must be allowlisted against Schema describe.
- Dynamic SOQL needs bind variables and `USER_MODE`.
- Config records (Custom Metadata) are readable by any user with access to Apex that queries them, so don't store secrets there.
- Validate the config's operator values (`=`, `LIKE`) against an enum.

### Q31. How do CSP Trusted URLs affect images or iframes in LWC? [Basic]

External images need an `img-src` Trusted URL. iframes to external sites need `frame-src`, and the external site must allow framing (`X-Frame-Options` / `frame-ancestors`).

---

## 5. Jest Testing

### Q32. How do you set up Jest for LWC? [Basic]

```bash
sf project generate --name myproj   # includes jest config in recent templates
npm install --save-dev @salesforce/sfdx-lwc-jest
npm run test:unit                   # "sfdx-lwc-jest"
npm run test:unit:watch             # "sfdx-lwc-jest --watch"
npm run test:unit:coverage          # "sfdx-lwc-jest --coverage"
```

- Tests live in `lwc/<component>/__tests__/<component>.test.js`.
- Jest runs **locally in Node (jsdom)**, not in the org.
- Jest tests don't count toward Apex code coverage and aren't required for deployment, but they're best practice and are needed for CI quality gates.

### Q33. Show a basic LWC Jest test structure. [Basic]

```javascript
import { createElement } from 'lwc';
import Greeting from 'c/greeting';

describe('c-greeting', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders the name passed via @api', async () => {
        const element = createElement('c-greeting', { is: Greeting });
        element.name = 'Sakshi';
        document.body.appendChild(element);

        await Promise.resolve();   // wait for render

        const p = element.shadowRoot.querySelector('p');
        expect(p.textContent).toBe('Hello, Sakshi!');
    });
});
```

### Q34. Why do we `await Promise.resolve()` (or `flushPromises`)? [Intermediate]

LWC re-renders asynchronously (in a microtask). After changing a property or emitting wire data, you must yield before asserting on the DOM. For several chained promises (for example, imperative Apex plus a re-render), use:

```javascript
const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));
// or: () => new Promise(process.nextTick)
await flushPromises();
```

### Q35. How do you mock a wired LDS adapter like `getRecord`? [Intermediate]

In sfdx-lwc-jest, the `lightning/uiRecordApi` stubs are **test wire adapters**. You call `.emit()` and `.error()` on them directly:

```javascript
import { createElement } from 'lwc';
import AccountHeader from 'c/accountHeader';
import { getRecord } from 'lightning/uiRecordApi';
const mockRecord = require('./data/getRecord.json');

it('displays account name', async () => {
    const el = createElement('c-account-header', { is: AccountHeader });
    el.recordId = '001000000000001AAA';
    document.body.appendChild(el);

    getRecord.emit(mockRecord);   // provision data
    await Promise.resolve();

    expect(el.shadowRoot.querySelector('.name').textContent).toBe('Acme');
});

it('shows error', async () => {
    const el = createElement('c-account-header', { is: AccountHeader });
    document.body.appendChild(el);
    getRecord.error();   // provisions a default error object
    await Promise.resolve();
    expect(el.shadowRoot.querySelector('c-error-panel')).not.toBeNull();
});
```

**History:** Older code used `registerLdsTestWireAdapter` / `registerApexTestWireAdapter` from `@salesforce/sfdx-lwc-jest`. Those are **deprecated** in favor of the emit-capable stubs and `createApexTestWireAdapter`.

Use `getRecord.getLastConfig()` to assert the config the component passed.

### Q36. How do you mock a wired Apex method? [Intermediate]

```javascript
import getContacts from '@salesforce/apex/ContactController.getContacts';

jest.mock(
    '@salesforce/apex/ContactController.getContacts',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

it('renders contacts', async () => {
    const el = createElement('c-contact-list', { is: ContactList });
    document.body.appendChild(el);
    getContacts.emit([{ Id: '003A', Name: 'Ann' }, { Id: '003B', Name: 'Bob' }]);
    await Promise.resolve();
    expect(el.shadowRoot.querySelectorAll('li').length).toBe(2);
});
```

`{ virtual: true }` is needed because `@salesforce/apex/...` modules don't exist on disk.

### Q37. How do you mock imperative Apex? [Intermediate]

```javascript
import saveScores from '@salesforce/apex/AssessmentController.saveScores';

jest.mock(
    '@salesforce/apex/AssessmentController.saveScores',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

it('calls Apex with draft values and shows success toast', async () => {
    saveScores.mockResolvedValue([{ Id: 'a01' }]);
    const el = createElement('c-score-editor', { is: ScoreEditor });
    document.body.appendChild(el);

    const toastHandler = jest.fn();
    el.addEventListener('lightning__showtoast', toastHandler);   // ShowToastEvent name

    el.shadowRoot.querySelector('lightning-button.save').click();
    await flushPromises();

    expect(saveScores).toHaveBeenCalledWith({ scores: expect.any(Array) });
    expect(toastHandler).toHaveBeenCalled();
    expect(toastHandler.mock.calls[0][0].detail.variant).toBe('success');
});

it('handles Apex error', async () => {
    saveScores.mockRejectedValue({ body: { message: 'Validation failed' } });
    // ... assert error UI
});
```

### Q38. How do you test events a component dispatches? [Basic]

Add a listener with `jest.fn()` on the element, trigger the action, and assert the handler was called and the `detail` is correct (see file 02, Q22).

### Q39. How do you test a component that handles events from a child? [Intermediate]

Find the child in the shadow root and dispatch the event on it:

```javascript
const child = el.shadowRoot.querySelector('c-term-filter');
child.dispatchEvent(new CustomEvent('termchange', { detail: { termId: 'T1' } }));
await Promise.resolve();
expect(el.shadowRoot.querySelector('c-enrollment-chart').termId).toBe('T1');
```

Child components are rendered too, unless you mock them. Base `lightning-*` components are stubs in Jest.

### Q40. How do you interact with base component stubs (e.g., `lightning-input`)? [Intermediate]

The stubs don't render internal DOM. Set `value` and dispatch `change`:

```javascript
const input = el.shadowRoot.querySelector('lightning-input');
input.value = 'Acme';
input.dispatchEvent(new CustomEvent('change', { detail: { value: 'Acme' } }));
```

### Q41. How do you test debounced code? [Intermediate]

Use fake timers:

```javascript
jest.useFakeTimers();
input.dispatchEvent(new CustomEvent('change', { detail: { value: 'Ac' } }));
jest.runAllTimers();   // or jest.advanceTimersByTime(300)
await Promise.resolve();
expect(searchAccounts.getLastConfig()).toEqual({ searchKey: 'Ac' });   // for a wire
jest.useRealTimers();
```

### Q42. How do you test LMS publish/subscribe? [Intermediate]

The `lightning/messageService` stub exports `jest.fn()` versions of `publish`/`subscribe`:

```javascript
import { publish, subscribe, MESSAGE_CONTEXT } from 'lightning/messageService';  // stub
import RECORD_SELECTED from '@salesforce/messageChannel/RecordSelected__c';

it('publishes on click', async () => {
    // ... render, click row
    expect(publish).toHaveBeenCalledWith(undefined, RECORD_SELECTED, { recordId: '001A', source: 'accountList' });
});
```

(`messageContext` is `undefined` in Jest unless you emit it.) For the subscriber side, capture the callback from `subscribe.mock.calls[0][2]` and invoke it with a payload. The exports of the stub can vary by sfdx-lwc-jest version. Check `node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/messageService`.

### Q43. How do you test NavigationMixin? [Intermediate]

The lwc-recipes project provides a custom mock of `lightning/navigation` (`jest-mocks/lightning/navigation.js`) exposing `getNavigateCalledWith()`, mapped through `moduleNameMapper` in `jest.config.js`.

```javascript
import { getNavigateCalledWith } from 'lightning/navigation';
// click the button
const pageRef = getNavigateCalledWith();
expect(pageRef.type).toBe('standard__recordPage');
expect(pageRef.attributes.recordId).toBe('001A');
```

For `CurrentPageReference`, emit it with `CurrentPageReference.emit({ state: { c__termId: 'T1' } })`.

### Q44. How do you override/mock base components or custom children? [Advanced]

Use `jest.config.js` `moduleNameMapper` to map modules to custom mocks:

```javascript
const { jestConfig } = require('@salesforce/sfdx-lwc-jest/config');
module.exports = {
    ...jestConfig,
    moduleNameMapper: {
        '^lightning/navigation$': '<rootDir>/force-app/test/jest-mocks/lightning/navigation',
        '^c/heavyChart$': '<rootDir>/force-app/test/jest-mocks/c/heavyChart'
    },
    modulePathIgnorePatterns: ['<rootDir>/.localdevserver']
};
```

Or `jest.mock('c/heavyChart')` inside a test.

### Q45. How do you mock `loadScript` for Chart.js components? [Advanced]

```javascript
import { loadScript } from 'lightning/platformResourceLoader';
jest.mock('lightning/platformResourceLoader', () => ({
    loadScript: jest.fn(() => Promise.resolve()),
    loadStyle: jest.fn(() => Promise.resolve())
}), { virtual: true });

beforeEach(() => {
    global.Chart = jest.fn(() => ({ update: jest.fn(), destroy: jest.fn(), data: { datasets: [{}] } }));
    window.Chart = global.Chart;
});
```

jsdom doesn't implement canvas `getContext` by default (it returns null unless the `canvas` package is installed). Mock `HTMLCanvasElement.prototype.getContext = jest.fn()` if needed.

### Q46. How do you test `@api` methods? [Basic]

```javascript
el.refresh();   // call the public method directly
await flushPromises();
```

### Q47. How do you test conditional rendering? [Basic]

Set the property or emit data, `await Promise.resolve()`, and then assert `querySelector(...)` is null or not null.

### Q48. What is snapshot testing, and should you use it for LWC? [Intermediate]

`expect(el).toMatchSnapshot()` compares the serialized DOM. It's useful for catching unintended markup changes, but it's brittle and easy to rubber-stamp. Prefer explicit assertions, with snapshots kept small.

### Q49. How do you test accessibility in Jest? [Intermediate]

Use `@sa11y/jest`:

```javascript
import { setup } from '@sa11y/jest';
beforeAll(() => setup());
it('is accessible', async () => {
    document.body.appendChild(el);
    await expect(el).toBeAccessible();
});
```

### Q50. What's your Jest testing strategy for a 3+ years role? [Intermediate]

- Test behavior, not implementation: rendering given data, user interactions, events emitted, and Apex called with the right params.
- Cover errors and empty states.
- Use mock data JSON in `__tests__/data/`.
- Reset the DOM and mocks in `afterEach`.
- Run Jest in CI (GitHub Actions, or a Salesforce DevOps tool) with coverage thresholds.
- Lint with `eslint-plugin-lwc`.
- Use Jest for logic and UTAM / browser tools for end-to-end. **UTAM** is Salesforce's UI Test Automation Model for end-to-end tests.

---

## 6. Debugging

### Q51. How do you debug LWC in the browser? [Basic]

1. Enable **Debug Mode** for your user (Setup → Debug Mode). This gives unminified framework code and better error messages. Disable it in performance testing.
2. Open Chrome DevTools → Sources. Your components are under `lightning/n/modules/c/...` (paths vary). Search with Cmd+P for the component name.
3. Set breakpoints, or use the `debugger;` statement.
4. Use `console.log` (remove it before committing; ESLint `no-console`).

### Q52. Why do `console.log` outputs show `Proxy {}`? [Intermediate]

Reactive or `@api` objects are proxies. Use `JSON.parse(JSON.stringify(obj))` to log a snapshot, or enable Chrome's **custom formatters** (DevTools Settings → Console → "Enable custom formatters"), which LWC supports in debug mode to show proxy contents.

### Q53. How do you debug Apex called from LWC? [Basic]

- Set debug logs (Setup → Debug Logs, or `sf apex tail log`) for the user, and reproduce.
- Use the Apex Replay Debugger in VS Code.
- Check `error.body.stackTrace` in the client (in debug-friendly situations).

### Q54. What tools help with local development? [Intermediate]

- VS Code Salesforce Extension Pack (with Agentforce for Developers in recent versions).
- Jest, ESLint, Prettier.
- **Local Dev** (`sf lightning dev app` / `sf lightning dev site`), which replaced the older LWC Local Development Server plugin, with live preview against the org. Its status (beta/GA) has changed across 2024-2025 releases, so check it.
- Scratch orgs and sandboxes for real testing.

### Q55. Component isn't showing in App Builder - checklist. [Basic]

- `isExposed` is `true`.
- The correct `targets` are listed.
- The deploy succeeded.
- The page is for an object listed in `<objects>` (if specified).
- Refresh App Builder or clear the cache.
- The API version is valid.
- There are no compile errors.

### Q56. Common runtime errors and causes. [Intermediate]

| Error | Likely cause |
|---|---|
| "Cannot read properties of undefined" | Accessing wire `data` before it arrives. Use optional chaining or a guard. |
| "Invalid mutation: Cannot set X on [object Object]" | Mutating an `@api` or wire-provisioned (read-only) object. Clone it first. |
| Wire never fires | A `$` param is undefined, or a misspelled property |
| "Maximum call stack" / infinite rerender | Setting state in `renderedCallback` or a getter |
| "You do not have access to the Apex class" | Missing class access in profile or permission set |
| "An internal server error has occurred" | Unhandled Apex exception. Use `AuraHandledException` and check the logs. |
| Event handler not firing | Wrong event name (case or hyphen), wrong `bubbles`/`composed`, or a listener on the wrong element |

### Q57. Why is wire data read-only and how to edit it? [Intermediate]

Wire-provisioned data is frozen so the cache isn't corrupted. Clone it: `this.rows = data.map(r => ({ ...r }))` (shallow), or deep clone nested data with `JSON.parse(JSON.stringify(data))`.

---

## 7. Accessibility

### Q58. Why does accessibility matter in LWC interviews? [Basic]

Salesforce products target WCAG 2.1 AA. Public sector and Education customers often have legal accessibility requirements (Section 508, ADA). Base components are accessible by default, but custom markup must be made accessible by you.

### Q59. Key accessibility practices in LWC. [Intermediate]

- Always provide a `label` for inputs. Use `variant="label-hidden"` to hide it visually and keep it for screen readers.
- Use `alternative-text` on `lightning-icon`, `lightning-spinner`, and `lightning-button-icon`.
- Use semantic HTML (`button` rather than a clickable `div`, plus headings and lists).
- Support keyboard navigation (Tab, Enter, Space, Esc). Manage focus after modals or actions.
- Use ARIA attributes when needed: `aria-label`, `aria-describedby`, `aria-expanded`, `aria-live` for dynamic updates.
- Meet color contrast (4.5:1 for text). Don't convey info by color alone.
- For charts, add `role="img"` with `aria-label`, and provide a data table alternative.

### Q60. How do you announce dynamic updates (e.g., search results count)? [Intermediate]

```html
<div aria-live="polite" class="slds-assistive-text">{resultsMessage}</div>
```

`slds-assistive-text` hides content visually, and screen readers still read it.

### Q61. How do you make a custom clickable tile keyboard accessible? [Intermediate]

Prefer a `<button>`. If you must use a `div`:

```html
<div class="tile" role="button" tabindex="0" onclick={handleOpen} onkeydown={handleKey} aria-label={tileAriaLabel}></div>
```
```javascript
handleKey(e) { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); this.handleOpen(); } }
```

### Q62. How do ARIA ID references work across shadow boundaries? [Advanced]

ID references (`aria-labelledby`, `aria-describedby`) can't cross shadow roots, and LWC also mangles IDs in templates at runtime. So the referencing element and the referenced element must be in the same template. For cross-component references, use light DOM, or pass label text through `@api` and use `aria-label`. Salesforce has documented work on cross-root ARIA (a standards effort).

### Q63. How do you manage focus when opening/closing custom panels? [Intermediate]

Move focus to the panel's first focusable element or heading on open (`this.refs.heading.focus()` with `tabindex="-1"`), and return focus to the trigger element on close. LightningModal does this automatically.

### Q64. How do you test accessibility beyond Jest? [Intermediate]

- Browser extensions (axe DevTools, WAVE).
- Keyboard-only walkthroughs.
- Screen readers (NVDA, JAWS, VoiceOver).
- Chrome Lighthouse.
- `@sa11y` in Jest and in WebdriverIO/UTAM.

### Q65. What does `lightning-datatable` provide for accessibility, and what must you add? [Advanced]

It supports keyboard navigation (action mode vs navigation mode) and ARIA grid roles. You must still provide:
- Meaningful column labels
- `aria-label` for icon-only row actions (via `typeAttributes`)
- An accessible title for the table (for example, `aria-label` on a wrapper region, or a visible heading)
