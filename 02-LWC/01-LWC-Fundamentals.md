# 01 - LWC Fundamentals

> Target: Salesforce Developer interviews (3+ years). Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**.
> Release notes are cited where a feature depends on the release. Check the current LWC Developer Guide before quoting exact release names in an interview.

## Table of Contents

1. [Web Standards & Architecture](#1-web-standards--architecture) - Q1-Q6
2. [Shadow DOM: Synthetic, Native, Light DOM](#2-shadow-dom-synthetic-native-light-dom) - Q7-Q13
3. [Component Bundle & Configuration](#3-component-bundle--configuration) - Q14-Q18
4. [Decorators & Reactivity](#4-decorators--reactivity) - Q19-Q28
5. [Lifecycle Hooks](#5-lifecycle-hooks) - Q29-Q37
6. [Templates & Directives](#6-templates--directives) - Q38-Q47
7. [Getters/Setters, lwc:ref, lwc:spread, Dynamic Components](#7-getterssetters-lwcref-lwcspread-dynamic-components) - Q48-Q55
8. [Slots & Composition](#8-slots--composition) - Q56-Q59
9. [Styling, SLDS & Styling Hooks](#9-styling-slds--styling-hooks) - Q60-Q66
10. [Aura vs LWC](#10-aura-vs-lwc) - Q67-Q72

---

## 1. Web Standards & Architecture

### Q1. What is Lightning Web Components (LWC) and why did Salesforce introduce it? [Basic]

LWC is Salesforce's UI framework built on **web standards**: Custom Elements, Shadow DOM, HTML Templates, ES Modules, and modern ECMAScript. The browser runs most of the component model natively. Salesforce adds a thin layer for:
- Security (Lightning Web Security / Locker)
- Base Lightning Components (`lightning-*`)
- Lightning Data Service and the wire service
- Salesforce-specific modules (`@salesforce/*`, `lightning/*`)

**Why it was introduced:** Aura (2014) was built before browsers supported a component model, so it shipped its own proprietary component model, event system, and rendering. Once browsers caught up (around 2019), Salesforce moved to a standards-based model. The result is faster rendering, a smaller framework, transferable skills, and better tooling.

**Interview tip:** Say "LWC is a thin layer on top of web standards." Then name 2 or 3 of the standards.

### Q2. Which web standards does LWC use? [Basic]

| Standard | Use in LWC |
|---|---|
| Custom Elements | Each component is a custom element (`<c-my-cmp>`) |
| Shadow DOM | Encapsulates the component's DOM and CSS |
| HTML `<template>` | The component markup |
| ES Modules | `import`/`export` between components and libraries |
| ES6+ classes | The component class extends `LightningElement` |
| Events (`CustomEvent`) | Communication from child to parent |
| Proxies | Used for reactivity tracking and for read-only `@api` values |

### Q3. What is the open-source LWC framework (lwc.dev), and how is it different from LWC on the platform? [Intermediate]

The LWC engine is open source (`lwc` on npm). You can build apps outside Salesforce with Lightning Web Runtime (LWR). On the platform you also get base components, LDS, wire adapters, `@salesforce/*` modules, and LWS. Some features (for example, light DOM and some directives) arrived in OSS before the platform.

### Q4. What is `LightningElement`? [Basic]

`LightningElement` is the base class imported from `lwc`. It extends `HTMLElement`, so your component *is* a custom element. It gives you:
- `this.template` (the shadow root, or the element itself in light DOM)
- `this.refs`
- `this.dispatchEvent`
- Lifecycle hooks
- Template rendering

```javascript
import { LightningElement } from 'lwc';
export default class HelloWorld extends LightningElement {}
```

### Q5. How does LWC rendering work at a high level? [Intermediate]

1. The template compiles to a render function at build or deploy time.
2. The engine creates the element, runs `constructor`, inserts it into the DOM, and runs `connectedCallback`.
3. The engine renders a virtual DOM (snabbdom-based diffing) and patches the real DOM.
4. When a reactive field used in the template changes, the component is re-rendered **asynchronously** in a microtask. Several changes in one tick are batched into one re-render.

**Follow-up:** "If I set a property and then query the DOM on the next line, will I see the change?" No. Rendering is async. Use `renderedCallback`, or `await Promise.resolve()` (as in Jest).

### Q6. What are the module namespaces you commonly import from? [Basic]

- `lwc`: `LightningElement`, `api`, `track`, `wire`, `createElement` (tests)
- `lightning/*`: `lightning/navigation`, `lightning/uiRecordApi`, `lightning/messageService`, `lightning/platformShowToastEvent`, `lightning/modal`, `lightning/empApi`, `lightning/flowSupport`, `lightning/actions`, `lightning/platformResourceLoader`
- `@salesforce/apex/Class.method`
- `@salesforce/schema/Object.Field`
- `@salesforce/label/c.Label`
- `@salesforce/resourceUrl/name`
- `@salesforce/user/Id`, `@salesforce/user/isGuest`
- `@salesforce/messageChannel/Name__c`
- `@salesforce/customPermission/Name`, `@salesforce/userPermission/Name`
- `@salesforce/client/formFactor`, `@salesforce/i18n/*`
- `@salesforce/community/Id`, `@salesforce/community/basePath`

---

## 2. Shadow DOM: Synthetic, Native, Light DOM

### Q7. What is Shadow DOM and what does it encapsulate? [Basic]

Shadow DOM attaches a hidden, scoped DOM tree (the *shadow root*) to an element. It gives you:
- **DOM encapsulation:** `document.querySelector` from outside cannot reach inside. Inside a component, `this.template.querySelector` only sees its own shadow tree, not the internals of child components.
- **Style encapsulation:** CSS in a component does not leak out. Parent CSS does not leak in, except inherited properties and CSS custom properties.
- **Event retargeting:** Events that cross the boundary appear to come from the host element.

### Q8. Synthetic shadow vs native shadow - what is the difference? [Intermediate]

- **Synthetic shadow:** A polyfill Salesforce uses in Lightning Experience. It patches DOM APIs to *emulate* shadow DOM. It was needed for older browsers and for compatibility with Aura and global SLDS CSS. Lightning Experience still runs mostly on synthetic shadow.
- **Native shadow:** The browser's real shadow DOM. It is stricter: global stylesheets (including SLDS loaded on the page) do not pierce it. LWR sites on Experience Cloud use native shadow.

**Version-dependent:** Salesforce has been moving toward native shadow (for example, "mixed shadow mode" in preview releases). Don't claim a specific GA date unless you have checked the current release notes.

**Practical impact:** Code that "worked" in synthetic shadow can break in native shadow if it relies on leaky behavior:
- Global CSS styling a component's internals
- `querySelector` reaching into child components
- Assumptions about `event.target`

### Q9. What is Light DOM in LWC and when would you use it? [Intermediate]

A light DOM component renders its markup directly into the parent's DOM, with no shadow root.

```javascript
import { LightningElement } from 'lwc';
export default class LightCmp extends LightningElement {
    static renderMode = 'light';
}
```
```html
<template lwc:render-mode="light">
    <p class="title">I am in light DOM</p>
</template>
```

**Use cases:**
- Experience Cloud / LWR sites where global themes or branding CSS must style the component
- Third-party libraries that need global DOM access
- SEO and analytics tools that scan the DOM
- Deep accessibility linking across components (`aria-*` IDs)

**Trade-offs:**
- No encapsulation, so styles leak both ways.
- Use `this.querySelector` instead of `this.template.querySelector`.
- `<slot>` behaves differently: slotted content isn't moved, and `slotchange` doesn't fire.
- Scoped styles are written in `*.scoped.css`.
- Not recommended when a component handles sensitive data, since any script on the page can access its DOM.

**Interview tip:** Light DOM is supported in Lightning Experience as well as Experience Cloud. Its biggest value is in LWR sites, where you want global branding.

### Q10. In a light DOM component, how do you query elements and scope styles? [Advanced]

- Query with `this.querySelector('.title')`. `this.template` returns `undefined` for light DOM, or warns in some releases, so don't use it.
- `myCmp.css` is **global** (unscoped) in light DOM. `myCmp.scoped.css` scopes styles to the component.
- `lwc:ref` works in light DOM too.

### Q11. Can a parent component style elements inside a child component? [Intermediate]

Not directly, because shadow DOM blocks it. Options:
1. The child exposes **CSS custom properties** (styling hooks), for example `--c-card-header-color`. The parent sets them on `c-child`.
2. The parent styles the host: `c-child { display: block; margin: 1rem; }`.
3. The child uses `:host` and attributes or classes passed through `@api`.
4. The child uses light DOM.
5. For base components, use the SLDS styling hooks (`--slds-c-*`). Never override internal `.slds-*` classes, which is unsupported and breaks with native shadow.

### Q12. What is `:host` in LWC CSS? [Basic]

`:host` targets the component's own custom element. `:host(.active)` targets the host when it has the `active` class.

```css
:host { display: block; }
:host(.compact) .row { padding: 0.25rem; }
```

LWC doesn't support `::part` or `::slotted` under synthetic shadow in the same way as native. Rely on custom properties instead.

### Q13. Why does `this.template.querySelector('c-child .inner')` return null? [Intermediate]

`.inner` lives inside the child's shadow tree, and a parent cannot query into it. To interact with a child:
- Call a public `@api` method on it.
- Pass data through `@api` properties.
- Have the child expose what you need.

---

## 3. Component Bundle & Configuration

### Q14. What files make up an LWC bundle? [Basic]

```
myComponent/
├── myComponent.html          (template, optional for service components)
├── myComponent.js            (required)
├── myComponent.js-meta.xml   (required, configuration)
├── myComponent.css           (optional)
├── myComponent.svg           (optional icon for App Builder)
├── __tests__/myComponent.test.js
└── utils.js                  (optional extra modules)
```

**Rules:**
- Folder names use camelCase (`myComponent`). Markup uses kebab-case (`<c-my-component>`).
- A component with no HTML file is a **service component** (a library), for example `ldsUtils`.
- Names must start with a lowercase letter, contain only alphanumerics or underscores, must not contain two consecutive underscores, and must not end with an underscore.

### Q15. What goes in `js-meta.xml`? [Basic]

```xml
<?xml version="1.0" encoding="UTF-8"?>
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>62.0</apiVersion>
    <isExposed>true</isExposed>
    <masterLabel>Account KPI Card</masterLabel>
    <description>Metadata-driven KPI tile</description>
    <targets>
        <target>lightning__RecordPage</target>
        <target>lightning__AppPage</target>
        <target>lightning__HomePage</target>
        <target>lightningCommunity__Page</target>
        <target>lightningCommunity__Default</target>
    </targets>
    <targetConfigs>
        <targetConfig targets="lightning__RecordPage,lightning__AppPage">
            <property name="configKey" type="String" label="Config Metadata DeveloperName" default="Default"/>
            <property name="pageSize" type="Integer" label="Page Size" default="10" min="5" max="200"/>
            <objects>
                <object>Account</object>
            </objects>
        </targetConfig>
    </targetConfigs>
</LightningComponentBundle>
```

Each `property` must map to an `@api` property in JS.

**Tie to your experience:** In your metadata-driven components, App Builder properties such as `configKey` probably pointed to a Custom Metadata record. That is a good example of "admin-configurable without code changes."

### Q16. Name common targets. [Basic]

- `lightning__AppPage`, `lightning__RecordPage`, `lightning__HomePage`
- `lightning__RecordAction` (quick actions), `lightning__GlobalAction`
- `lightning__FlowScreen`, `lightning__FlowAction` (newer; check your release)
- `lightning__Tab`, `lightning__UtilityBar`, `lightning__Inbox`
- `lightning__UrlAddressable` (to navigate to a component with `standard__component`)
- `lightningCommunity__Page`, `lightningCommunity__Default` (Experience Builder)
- `lightningSnapin__ChatMessage` and other Embedded Service targets
- `lightning__Dashboard` (LWC in CRM Analytics dashboards)

### Q17. How do you pass record context to a component on a record page? [Basic]

Declare `@api recordId` and `@api objectApiName`. The record page populates them automatically.

```javascript
import { LightningElement, api } from 'lwc';
export default class Ctx extends LightningElement {
    @api recordId;
    @api objectApiName;
}
```

**Gotcha:** For quick actions (`lightning__RecordAction`), `recordId` is **not** available in `constructor` or `connectedCallback` in some contexts. Use a setter or `@wire` with `$recordId`, or read it in `renderedCallback` on the first run.

### Q18. What is a service component (module without template), and how do you share code? [Intermediate]

Create a component folder with only a `.js` file (plus meta). Export functions from it:

```javascript
// force-app/main/default/lwc/ldsUtils/ldsUtils.js
export function reduceErrors(errors) { /* ... */ }
export const DEBOUNCE_MS = 300;
```
```javascript
import { reduceErrors, DEBOUNCE_MS } from 'c/ldsUtils';
```

You can also have extra `.js` files inside a bundle and import them relatively (`import { x } from './helper';`).

---

## 4. Decorators & Reactivity

### Q19. Explain the three decorators: `@api`, `@track`, `@wire`. [Basic]

| Decorator | Purpose |
|---|---|
| `@api` | Public, reactive property or method. Set by the parent or App Builder. Read-only from the child's perspective. |
| `@track` | Deep observation of a plain object's or array's internal mutations. Rarely needed since Spring '20. |
| `@wire` | Reactive data provisioning from a wire adapter (LDS, Apex cacheable, LMS context, page reference). |

### Q20. Are all fields reactive? Then why does `@track` still exist? [Intermediate]

Since Spring '20, **all class fields are reactive**. If you **reassign** a field (`this.items = [...]`) and the template uses it, the component re-renders.

What is *not* observed without `@track` is **mutating the inside** of an object or array:

```javascript
// Not tracked (plain field)
this.filters.status = 'Open';   // no re-render
this.items.push(newItem);       // no re-render

// Fix 1 (preferred): reassign immutably
this.filters = { ...this.filters, status: 'Open' };
this.items = [...this.items, newItem];

// Fix 2: decorate with @track
@track filters = { status: 'All' };
this.filters.status = 'Open';   // re-renders
```

**Limits of `@track`:** It observes plain objects and arrays only. It does not observe `Date`, `Set`, `Map`, or class instances.

**Interview tip:** Say "I prefer immutable updates over `@track`. They are predictable, work with getters, and make change detection explicit."

### Q21. What makes a field reactive in practice - does it need to be in the template? [Intermediate]

A re-render happens when a field that was **accessed during the last render** changes, either in the template directly or through a getter used by the template. If a field is never read during render, changing it does not re-render. That is a performance benefit.

### Q22. Can a child modify an `@api` property it received? [Intermediate]

No. `@api` values passed by a parent are owned by the parent. Objects passed through `@api` are **read-only proxies**, so mutating them throws an error ("Invalid mutation: Cannot set ... on [object]"). The child should:
- Clone the value: `this._local = { ...value }` or `JSON.parse(JSON.stringify(value))` / `structuredClone` where allowed.
- Dispatch an event so the parent changes the source.

Reassigning a primitive `@api` field from inside the child technically works, but it is an anti-pattern: the parent overwrites it on its next render. Use a private field instead.

### Q23. How do you expose a public method? [Basic]

```javascript
import { LightningElement, api } from 'lwc';
export default class DataTableWrapper extends LightningElement {
    @api
    refresh() {
        return this.loadData();
    }
}
```
```javascript
// parent
this.template.querySelector('c-data-table-wrapper').refresh();
// or with lwc:ref
this.refs.table.refresh();
```

### Q24. What does `@wire` do and when does it re-run? [Intermediate]

`@wire(adapter, config)` subscribes to an adapter. Config values prefixed with `$` are **reactive**: when `this.recordId` changes, the adapter is re-invoked. The wire provisions `{ data, error }` to a property, or calls a function.

```javascript
@wire(getRecord, { recordId: '$recordId', fields: FIELDS })
record;   // record.data / record.error

@wire(getRecord, { recordId: '$recordId', fields: FIELDS })
wiredRecord({ data, error }) { /* ... */ }
```

**Rules:**
- A wire does **not** fire while any `$` param is `undefined`.
- The function form is called with `{data: undefined, error: undefined}` initially in some cases. Guard against that.
- Wires run after the component is created, and the first value usually arrives after `connectedCallback`. The order isn't guaranteed relative to rendering.
- `$` only works on top-level fields, or dot paths such as `'$config.objectApiName'`.

### Q25. Can you use `@wire` with a non-`$` (static) value? [Basic]

Yes. A static value is evaluated once. For example, `fields: [NAME_FIELD]` is static, and `recordId: '$recordId'` is reactive.

### Q26. Why import field references with `@salesforce/schema` instead of strings? [Intermediate]

```javascript
import NAME_FIELD from '@salesforce/schema/Account.Name';
```
- Salesforce verifies that the field exists at deploy time.
- It creates a **dependency**, so admins cannot delete the field while the component references it.
- Renames are handled.

Strings (`'Account.Name'`) aren't validated, but they are required for **metadata-driven** components, where field names come from config at runtime.

**Tie to your experience:** In your metadata-driven LWCs, field API names came from Custom Metadata, so you used string field names (for example, `optionalFields` in `getRecord`). Mention the trade-off: you lose the dependency check, so validate the config in Apex or handle the missing-field error gracefully.

### Q27. What is the difference between a getter and a field for derived values? [Basic]

A getter recomputes on every render and never goes stale. A field must be kept in sync manually. Use getters for cheap derived values (`get isEmpty() { return !this.rows?.length; }`). For expensive computations, compute once when the inputs change (in a setter or the wire handler) and store the result in a field.

### Q28. Can you use `@api` and `@track` on the same field? [Intermediate]

No. A field can have only one decorator. `@api` fields are already reactive (on reassignment by the parent).

---

## 5. Lifecycle Hooks

### Q29. List the LWC lifecycle hooks and their purpose. [Basic]

| Hook | When | Use it for | Avoid |
|---|---|---|---|
| `constructor()` | Instance created | Initialize private state. Must call `super()` first. | Accessing `@api` props (not yet set), child elements, or attributes on the host |
| `connectedCallback()` | Inserted into DOM | Fetch data imperatively, subscribe (LMS, empApi), add window listeners, read `@api` values | Querying child DOM (not rendered yet) |
| `renderedCallback()` | After every render | DOM work, third-party library init (guard with a flag) | Updating reactive state unconditionally (infinite loop) |
| `disconnectedCallback()` | Removed from DOM | Unsubscribe, remove listeners, clear timers | |
| `errorCallback(error, stack)` | A descendant throws in a lifecycle hook or during render | Error boundary UI and logging | Catching its own errors (it doesn't) |
| `render()` | Not a hook in the strict sense. Override it to pick a template. | Switching between multiple templates | |

### Q30. What is the order of lifecycle hooks for parent and child? [Intermediate]

On creation and insertion:
```
Parent constructor
Parent connectedCallback
  Child constructor
  Child connectedCallback
  Child renderedCallback
Parent renderedCallback
```
- Creation flows **parent to child** (top-down).
- `renderedCallback` flows **child to parent** (bottom-up): the parent is "rendered" only after its children have rendered.
- On removal, `disconnectedCallback` runs for the parent and then the child.

**Follow-up:** "Where do `@api` values become available?" In `connectedCallback` (and in setters, which run before `connectedCallback` when the parent passes values at creation).

### Q31. Why must you guard `renderedCallback`? [Intermediate]

It runs after **every** render. Setting reactive state in it triggers another render, which can cause an infinite loop. Library initialization should also run once.

```javascript
isRendered = false;
renderedCallback() {
    if (this.isRendered) return;
    this.isRendered = true;
    this.initChart();
}
```

### Q32. What can't you do in the constructor? [Intermediate]

- Inspect element attributes or `@api` values (they aren't set yet).
- Add attributes to the host (`this.setAttribute` throws an error).
- Access child elements or `this.template.querySelector` results.
- `return` a different object.

You **must** call `super()` first. Use `connectedCallback` for most initialization.

### Q33. How does `errorCallback` work? Give an error boundary example. [Advanced]

It catches errors thrown by **descendant** components in their lifecycle hooks, render, or `@wire` handlers. It does **not** catch errors in the boundary's own code, in async callbacks (promises), or in event handlers.

```javascript
// errorBoundary.js
import { LightningElement } from 'lwc';
export default class ErrorBoundary extends LightningElement {
    error;
    stack;
    errorCallback(error, stack) {
        this.error = error;
        this.stack = stack;
        // optional: log to a custom object via Apex
    }
}
```
```html
<template>
    <template lwc:if={error}>
        <div class="slds-text-color_error">Something went wrong: {error.message}</div>
    </template>
    <template lwc:else>
        <slot></slot>
    </template>
</template>
```

**Tie to your experience:** Wrap each dashboard widget in a boundary. One failing KPI tile shouldn't blank the whole analytics page.

### Q34. Where should you subscribe/unsubscribe to LMS or empApi? [Basic]

Subscribe in `connectedCallback` and unsubscribe in `disconnectedCallback`. Components can be disconnected and reconnected (tabs, conditional rendering), so make subscription idempotent (`if (!this.subscription)`).

### Q35. Does `connectedCallback` run more than once? [Intermediate]

It can. It runs every time the element is inserted, for example when moved, or removed and re-added (a component inside `lwc:if` that toggles). Make it idempotent.

### Q36. How do you render different templates conditionally using `render()`? [Intermediate]

```javascript
import { LightningElement, api } from 'lwc';
import compactTpl from './compact.html';
import fullTpl from './full.html';
export default class Tile extends LightningElement {
    @api variant = 'full';
    render() {
        return this.variant === 'compact' ? compactTpl : fullTpl;
    }
}
```

Use this when layouts are very different. For small differences, prefer `lwc:if`.

### Q37. When do wire results arrive relative to lifecycle hooks? [Advanced]

The wire's config is evaluated after the constructor and before or around `connectedCallback`. Data arrives asynchronously, usually after the first render, which then triggers a re-render and `renderedCallback` again. Never assume wire data exists in `connectedCallback`.

---

## 6. Templates & Directives

### Q38. `if:true`/`if:false` vs `lwc:if`/`lwc:elseif`/`lwc:else` - what's the difference? [Basic]

- `lwc:if`, `lwc:elseif`, `lwc:else` were introduced in **Spring '23**. They are the recommended syntax.
- `if:true` and `if:false` are **legacy**. Salesforce says they may be deprecated or removed in the future, so don't use them in new code.

**Why the new directives are better:**
- They support chaining (`elseif`/`else`).
- The expression is evaluated once per chain. With `if:true` and `if:false` on the same property, the getter is evaluated twice.
- The `lwc:` prefix makes the directives clearer.

```html
<template lwc:if={isLoading}>
    <lightning-spinner alternative-text="Loading"></lightning-spinner>
</template>
<template lwc:elseif={error}>
    <c-error-panel errors={error}></c-error-panel>
</template>
<template lwc:else>
    <c-results rows={rows}></c-results>
</template>
```

**Rules:**
- `lwc:elseif` and `lwc:else` must immediately follow an `lwc:if` or `lwc:elseif` sibling.
- You can't combine `lwc:if` with `if:true` on the same element.
- Expressions can't contain operators. `{a && b}` is not allowed, so use a getter. Newer releases are adding complex template expressions as a preview. **Don't rely on them** unless the current docs list them as GA.

### Q39. Why can't I write `{count > 0}` in a template? [Basic]

LWC templates allow only property references (and dot notation), not expressions. Use a getter: `get hasItems() { return this.count > 0; }`.

### Q40. How does `for:each` work, and why is `key` required? [Basic]

```html
<template for:each={contacts} for:item="contact" for:index="idx">
    <li key={contact.Id}>{idx}. {contact.Name}</li>
</template>
```

`key` lets the diffing engine identify items across re-renders and only update changed rows. It must be **unique and stable**. Use an ID, not the index. With the index as key, reordering or inserting rows can cause wrong DOM reuse, for example input values staying on the wrong row.

### Q41. What is the `iterator` directive and when do you use it? [Intermediate]

Use it when you need first/last detection:

```html
<template iterator:it={steps}>
    <li key={it.value.id} class={it.value.cssClass}>
        <template lwc:if={it.first}><span>Start: </span></template>
        {it.value.label}
        <template lwc:if={it.last}><span> (End)</span></template>
    </li>
</template>
```

Properties: `it.value`, `it.index`, `it.first`, `it.last`.

### Q42. How do you apply a dynamic CSS class or style in a loop where it depends on each item? [Intermediate]

You can't call functions in templates, so precompute the value in JS:

```javascript
get decoratedRows() {
    return this.rows.map(r => ({
        ...r,
        rowClass: r.Amount > 100000 ? 'slds-text-color_success' : '',
        badgeLabel: r.IsClosed ? 'Closed' : 'Open'
    }));
}
```

This is also how you prepare metadata-driven columns. Map the config to view-models in JS, and keep the template simple.

### Q43. How do you bind events in templates? [Basic]

`onclick={handleClick}`, with no parentheses and no arguments. Pass data through `data-*` attributes:

```html
<template for:each={rows} for:item="row">
    <lightning-button key={row.Id} label="Edit" data-id={row.Id} onclick={handleEdit}></lightning-button>
</template>
```
```javascript
handleEdit(event) {
    const id = event.currentTarget.dataset.id;   // use currentTarget, not target
}
```

**Why `currentTarget`:** `target` might be an inner element (an icon inside the button). `currentTarget` is the element the listener is attached to.

### Q44. What is `lwc:dom="manual"`? [Intermediate]

It marks an element whose children you'll add manually (for example, with a third-party library or `innerHTML`). LWC won't manage its children and won't warn when you append to it.

```html
<div class="chart-container" lwc:dom="manual"></div>
```

For `innerHTML`, sanitize the content first or use `lightning-formatted-rich-text` to avoid XSS.

### Q45. Can you use `<template>` attributes like `class` on the root template? [Basic]

No. The root `<template>` cannot carry attributes such as `class` (except `lwc:render-mode` / `lwc:preserve-comments`). Style the host with `:host` or wrap content in a `<div>`.

### Q46. How do you handle two-way binding for inputs? [Basic]

LWC has one-way data binding. Handle `onchange` (or `oninput`) and update the field:

```html
<lightning-input label="Search" value={searchKey} onchange={handleSearch}></lightning-input>
```
```javascript
handleSearch(e) { this.searchKey = e.detail.value; }   // base components use detail.value
```

Native `<input>` elements use `e.target.value`.

### Q47. How do you handle a generic change handler for many fields? [Intermediate]

```html
<lightning-input data-field="FirstName" label="First Name" onchange={handleChange}></lightning-input>
<lightning-input data-field="LastName"  label="Last Name"  onchange={handleChange}></lightning-input>
```
```javascript
record = {};
handleChange(e) {
    const field = e.target.dataset.field;
    this.record = { ...this.record, [field]: e.detail.value };
}
```

This is the core of metadata-driven forms: one handler, with the field names coming from config.

---

## 7. Getters/Setters, lwc:ref, lwc:spread, Dynamic Components

### Q48. When would you use a setter on an `@api` property? [Intermediate]

When you need to react to a parent's change: transform it, validate it, or trigger a fetch.

```javascript
_config;
@api
get config() { return this._config; }
set config(value) {
    this._config = value;
    this.columns = this.buildColumns(value);   // derived state
}
```

**Rules:**
- Put `@api` on the getter **or** the setter, not both. The getter is the convention.
- Store the value in a private field (`_config`).
- Setters run before `connectedCallback` for values set at creation, so don't touch the DOM in them.

### Q49. What is `lwc:ref` and how is it better than `querySelector`? [Intermediate]

`lwc:ref` was introduced in **Spring '23**:

```html
<lightning-input lwc:ref="emailInput" label="Email"></lightning-input>
```
```javascript
handleValidate() {
    const input = this.refs.emailInput;
    input.reportValidity();
}
```

**Benefits:**
- No selector strings.
- Faster.
- Readable.

**Limitations:**
- `this.refs` is only populated after render.
- You can't use `lwc:ref` inside `for:each` or `iterator` loops. Use `querySelectorAll` with `data-*` attributes there.
- Ref names must be unique per template.
- It's available in both shadow and light DOM.

### Q50. What is `lwc:spread`? [Intermediate]

It spreads an object's properties onto a child component as properties (introduced in the **Spring '23 / Summer '23** timeframe; check your org's release):

```html
<c-kpi-tile lwc:spread={tileProps}></c-kpi-tile>
```
```javascript
tileProps = { label: 'Revenue', value: 120000, trend: 'up' };
```

**Notes:**
- It sets **properties**, not HTML attributes. Event handlers can be passed as `onclick` keys in the object.
- Only one `lwc:spread` is allowed per element. Explicit attributes on the same element take precedence.
- It's useful in metadata-driven rendering, where props come from config.

### Q51. What are dynamic components (`lwc:is`), and how do you enable them? [Advanced]

Dynamic component creation lets you import and render a component whose constructor is decided at runtime. It went **GA in Winter '24** for Lightning Experience (initially Lightning Experience only; check the docs for Experience Cloud/LWR support).

```xml
<!-- js-meta.xml -->
<capabilities>
    <capability>lightning__dynamicComponent</capability>
</capabilities>
```
```html
<lwc:component lwc:is={componentConstructor} lwc:spread={childProps}></lwc:component>
```
```javascript
import { LightningElement } from 'lwc';
export default class WidgetHost extends LightningElement {
    componentConstructor;
    childProps;
    async connectedCallback() {
        // the module name can come from Custom Metadata, but statically analyzable imports are preferred
        const { default: ctor } = await import('c/revenueWidget');
        this.componentConstructor = ctor;
        this.childProps = { recordId: this.recordId };
    }
}
```

**Considerations:**
- Dynamic `import()` with a variable string prevents static analysis. The framework can't preload the module and can't create dependency tracking, so performance is worse and you get no deploy-time validation. Prefer a known set of static `import('c/x')` calls inside a switch.
- `lwc:is` must point to a constructor. Changing it destroys the old instance and creates a new one.
- Use it for plugin-style dashboards and config-driven layouts. **Tie to your experience:** "the dashboard config record said which widget to render in each slot."

### Q52. What alternatives existed before `lwc:is` for dynamic rendering? [Intermediate]

- An `lwc:if` chain over a finite set of child components (still often the simplest choice).
- Multiple templates with `render()`.
- Aura `$A.createComponent`, which is Aura only.

### Q53. Can a getter have side effects? [Intermediate]

It shouldn't. Getters run during render, possibly many times. Side effects (such as assigning reactive fields) can cause loops or errors: "a template getter must not mutate state."

### Q54. How do you call a child's method after it renders? [Intermediate]

Use `renderedCallback` in the parent, which runs after the children have rendered, or call it in response to a user event. If the child is conditionally rendered, check that `this.refs.child` exists.

### Q55. How do you use `@api` on getters to expose computed read-only values? [Advanced]

```javascript
@api
get isValid() { return this.validateAll(); }
```

A parent can read `this.refs.form.isValid`. This is common for wizard steps or Flow screens (`@api validate()` is the Flow pattern).

---

## 8. Slots & Composition

### Q56. What are slots? Explain default and named slots. [Basic]

Slots let a parent inject markup into a child's template.

```html
<!-- c-card-shell -->
<template>
    <article class="slds-card">
        <header><slot name="title">Default Title</slot></header>
        <div class="slds-card__body"><slot></slot></div>
        <footer><slot name="footer"></slot></footer>
    </article>
</template>
```
```html
<!-- parent -->
<c-card-shell>
    <span slot="title">Revenue by Term</span>
    <c-revenue-chart></c-revenue-chart>
    <div slot="footer">Updated just now</div>
</c-card-shell>
```

### Q57. How do you detect if a slot has content? [Intermediate]

Listen for `slotchange` on the slot and check `assignedElements()`, or `assignedNodes()`:

```html
<slot name="footer" onslotchange={handleFooterChange}></slot>
```
```javascript
handleFooterChange(e) {
    this.hasFooter = e.target.assignedElements().length > 0;
}
```

`slotchange` doesn't fire in light DOM.

### Q58. Who owns slotted content - its styles and events? [Advanced]

The **parent** (the content's owner) owns slotted content:
- The parent's CSS styles it. The child's CSS does not, except through `::slotted` under native shadow.
- Event handlers are bound in the parent's context.
- The child cannot `this.template.querySelector` slotted elements. It can use `this.querySelector` from the host for slotted light-DOM children.

### Q59. What are scoped slots? [Advanced]

Scoped slots are a **light DOM only** feature, using `lwc:slot-bind` and `lwc:slot-data`. The child passes data back to the slotted template, which is useful for list or datatable "render props".

```html
<!-- child (light DOM) -->
<template lwc:render-mode="light">
    <template for:each={items} for:item="item">
        <slot key={item.id} lwc:slot-bind={item}></slot>
    </template>
</template>
```
```html
<!-- parent -->
<c-item-list>
    <template lwc:slot-data="item">
        <p>{item.name}</p>
    </template>
</c-item-list>
```

**Version-dependent:** Verify GA status in your org's release before using scoped slots in production.

---

## 9. Styling, SLDS & Styling Hooks

### Q60. How is CSS scoped in LWC? [Basic]

The component's `.css` file applies only to its template, enforced by shadow DOM or by synthetic attribute scoping. Name the file the same as the component. You can import shared CSS from a CSS-only module with `@import 'c/sharedStyles';`.

### Q61. How do you share CSS across components? [Intermediate]

Create a CSS-only component bundle (`sharedStyles/sharedStyles.css` with a `js-meta.xml`) and import it:

```css
@import 'c/sharedStyles';
```

You can also use static-resource CSS with `loadStyle` (global; synthetic shadow lets it leak in). Or use CSS custom properties defined at `:host` or the page level.

### Q62. What is SLDS and how do you use it in LWC? [Basic]

The Salesforce Lightning Design System provides CSS classes, blueprints, design tokens, and icons.
- In Lightning Experience, SLDS is loaded globally, so you can use `slds-*` utility classes (`slds-p-around_medium`, `slds-grid`, `slds-col`, `slds-text-heading_small`) in your markup.
- Base components already implement SLDS.
- In LWR sites with native shadow, global SLDS doesn't pierce shadow DOM. Base components carry their own styles, but your custom markup using `slds-*` classes may not be styled unless SLDS is loaded in that context (for example, light DOM, or importing styles). Check the site's configuration.

### Q63. What are styling hooks? [Intermediate]

Styling hooks are CSS custom properties exposed by base components and SLDS, used to customize styles without breaking encapsulation.

```css
/* make brand buttons inside this component use a custom color */
:host {
    --slds-c-button-brand-color-background: #0b5cab;
    --slds-c-button-brand-color-border: #0b5cab;
    --slds-c-button-brand-text-color: #ffffff;
}
```

- **Component-level hooks:** `--slds-c-<component>-<property>`
- **Global hooks:** `--slds-g-*` (colors, spacing, fonts; part of the newer SLDS global styling hooks and **SLDS 2**)

**Version-dependent:** SLDS 2 and the "Cosmos" theme rolled out with recent releases (2025 onward). Check what your org uses. Overriding internal classes like `.slds-button_brand` inside a base component is unsupported.

### Q64. Define your own styling hooks for a reusable component. [Intermediate]

```css
/* kpiTile.css */
.tile {
    background: var(--c-kpi-tile-background, var(--slds-g-color-neutral-base-100, #fff));
    border-left: 4px solid var(--c-kpi-tile-accent, #0176d3);
}
```
```css
/* consumer.css */
c-kpi-tile.revenue { --c-kpi-tile-accent: #2e844a; }
```

**Tie to your experience:** "Our dashboard tiles exposed `--c-kpi-*` hooks so different apps could theme them without forking the component."

### Q65. How do you use SLDS icons and design tokens? [Basic]

Use `<lightning-icon icon-name="standard:account" size="small" alternative-text="Account">`. Design tokens (`--lwc-*` / `--slds-g-*`) can be referenced in CSS with `var()`. For custom SVG icons, use a static resource, or `lightning-icon src=...`.

### Q66. How do you make a component responsive? [Intermediate]

- Use the SLDS grid (`slds-grid slds-wrap`, `slds-size_1-of-1 slds-medium-size_1-of-2 slds-large-size_1-of-4`).
- Use `lightning-layout` / `lightning-layout-item` with `size`, `medium-device-size`, `large-device-size`.
- Use `@salesforce/client/formFactor` (`Large`, `Medium`, `Small`) for logic-level differences.
- Use CSS media queries and container-aware flex layouts.
- In App Builder, the region width differs (`flexipageRegionWidth` with `@api flexipageRegionWidth` gives `SMALL`/`MEDIUM`/`LARGE`).

---

## 10. Aura vs LWC

### Q67. Compare Aura and LWC. [Basic]

| Aspect | Aura | LWC |
|---|---|---|
| Model | Proprietary framework | Web standards |
| Performance | Heavier, more framework code | Lighter and faster |
| Files | .cmp, controller.js, helper.js, renderer, .design, .auradoc, ... | .html, .js, .js-meta.xml, .css |
| Data binding | Two-way (`{!v.attr}`) and one-way (`{#v.attr}`) | One-way. Changes go back through events. |
| Events | Component and application events | DOM `CustomEvent`. LMS for cross-DOM communication. |
| Encapsulation | Locker namespaces | Shadow DOM plus LWS |
| Testing | Limited (Lightning Testing Service) | Jest (fast, local) |
| Composition | Can contain LWC | **Cannot** contain Aura |
| Server calls | `$A.enqueueAction` | `@wire` / imperative promise |
| Learning curve | Salesforce-specific | Transferable JS skills |

### Q68. When would you still use Aura? [Intermediate]

Use Aura only for gaps, which keep shrinking:
- Some legacy features where LWC support is missing in your org's release. Historically this included certain lightning:overlayLibrary features before LightningModal, URL-addressable before `lightning__UrlAddressable`, and some utility bar or console APIs before `lightning/platformWorkspaceApi`.
- Wrapping LWC for legacy Aura-only contexts.
- Maintaining existing Aura apps.

**Version-dependent:** Many gaps closed (LightningModal in Winter '23, Workspace API for LWC, quick actions in LWC in Summer '21). Check before saying "LWC can't do X."

### Q69. Can Aura and LWC coexist? How do they interact? [Intermediate]

Yes. Aura can contain LWC:
- Aura passes attributes to `@api` properties.
- Aura handles LWC `CustomEvent`s with `on<eventname>`.
- Aura calls `@api` methods with `cmp.find('lwcId').methodName()`.

LWC cannot contain Aura. To share state between sibling Aura and LWC components, use LMS.

```html
<!-- Aura wrapper -->
<aura:component implements="flexipage:availableForAllPageTypes">
    <c:myLwc recordId="{!v.recordId}" onselected="{!c.handleSelected}" aura:id="child"/>
</aura:component>
```
```javascript
// Aura controller
handleSelected: function (cmp, event) {
    const id = event.getParam('recordId');   // detail properties via getParam
}
```

### Q70. What are your migration steps from Aura to LWC? [Advanced]

1. Inventory the Aura components and their dependencies (events, Apex, `force:*` events).
2. Migrate leaf components first. Wrap the new LWCs inside existing Aura parents.
3. Replace application events with LMS, `force:navigateToSObject` with NavigationMixin, `force:showToast` with ShowToastEvent, `force:refreshView` with `RefreshEvent` / `notifyRecordUpdateAvailable`, and helper patterns with ES modules.
4. Replace two-way binding with events plus one-way flow.
5. Write Jest tests and run performance checks.
6. Remove the Aura wrappers when the parents are migrated.

### Q71. What Aura features map to which LWC equivalents? [Intermediate]

| Aura | LWC |
|---|---|
| `force:recordData` | `getRecord` / LDS wires, `lightning-record-*-form` |
| `force:navigateToSObject` | `NavigationMixin` `standard__recordPage` |
| `force:showToast` | `ShowToastEvent` |
| `force:refreshView` | `RefreshEvent` (`lightning/refresh`, Summer '23+) / `notifyRecordUpdateAvailable` |
| `lightning:overlayLibrary` | `LightningModal` (`lightning/modal`) |
| `lightning:workspaceAPI` | `lightning/platformWorkspaceApi` (newer; check release) |
| Application events | LMS |
| `aura:if` | `lwc:if` |
| `aura:iteration` | `for:each` / `iterator` |
| `$A.getCallback` | Not needed |
| `lightning:empApi` | `lightning/empApi` |
| `lightning:flow` | `lightning-flow` |

### Q72. What is Lightning Locker vs Lightning Web Security in one line? [Basic]

Locker isolates namespaces by wrapping DOM and global objects in secure wrappers (heavy, compatibility issues). LWS (the newer approach, default in new orgs) uses JavaScript sandboxing with **distortions** per namespace. It's faster and compatible with more third-party libraries. See file 04/05 for details.

---

### Tie it all together (story for "Tell me about an LWC you built")

> "I built a reusable, metadata-driven table/dashboard component. Admins configured columns, filters, and KPI definitions in Custom Metadata. The LWC read the configuration through a cacheable Apex method, built `lightning-datatable` columns dynamically, used string-based field paths with `getRecord` `optionalFields`, and used immutable state updates rather than `@track`. Child tiles were rendered via `lwc:if` (or `lwc:is` for plugin widgets), each wrapped in an error boundary. Styling hooks let each app theme the tiles. Updates came in via empApi (CDC/Platform Events) and were debounced into one refresh."
