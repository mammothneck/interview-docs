# 07 - LWC Rapid-Fire Q&A

> Target: Salesforce Developer interviews (3+ years). Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**.
> Use this file for last-day revision and for the "quick questions" round. Each answer is 1-3 lines: say it, then stop. Deeper explanations live in files 01-05.

## Table of Contents

1. [Fundamentals & Architecture](#1-fundamentals--architecture) - Q1-Q14
2. [Decorators & Reactivity](#2-decorators--reactivity) - Q15-Q26
3. [Lifecycle Hooks](#3-lifecycle-hooks) - Q27-Q35
4. [Templates & Directives](#4-templates--directives) - Q36-Q48
5. [Component Communication](#5-component-communication) - Q49-Q61
6. [Data: Wire, Apex, LDS](#6-data-wire-apex-lds) - Q62-Q80
7. [Navigation, Toasts, Modals, Utilities](#7-navigation-toasts-modals-utilities) - Q81-Q90
8. [Styling & Slots](#8-styling--slots) - Q91-Q97
9. [Performance & Security](#9-performance--security) - Q98-Q106
10. [Testing & Debugging](#10-testing--debugging) - Q107-Q114
11. [Deployment & Configuration](#11-deployment--configuration) - Q115-Q120

---

## 1. Fundamentals & Architecture

### Q1. What is LWC in one sentence? [Basic]
A Salesforce UI framework built on web standards (Custom Elements, Shadow DOM, templates, ES modules) with a thin Salesforce layer for security, base components, and data access.

### Q2. What files make up an LWC bundle? [Basic]
A folder with `name.js` and `name.js-meta.xml` (required), plus optional `name.html`, `name.css`, `name.svg`, `__tests__/`, and extra `.js` helper modules.

### Q3. Is the HTML file required? [Basic]
No. A service component (shared JS module) has no HTML. A UI component needs a template or a `render()` method.

### Q4. Naming rules for a component folder? [Basic]
Must start with a lowercase letter, only alphanumerics/underscores, no consecutive or trailing underscores, unique in the namespace. `myComponent` is used in markup as `<c-my-component>`.

### Q5. Why kebab-case in markup? [Basic]
HTML attributes and custom element names are case-insensitive, so camelCase names (`recordId`, `myComponent`) map to kebab-case (`record-id`, `c-my-component`).

### Q6. What is the `c` namespace? [Basic]
The default namespace for custom components in an org without a namespace prefix. Base components use `lightning`.

### Q7. Can LWC and Aura coexist? [Basic]
Yes. Aura can contain LWC; LWC cannot contain Aura. They communicate via events/`@api` (Aura → LWC) and LMS.

### Q8. Can you use LWC in Visualforce? [Intermediate]
Yes, through Lightning Out (`$Lightning.use` + `$Lightning.createComponent`) with an Aura dependency app, or by embedding a Lightning page. LMS can also connect VF and LWC on the same Lightning page.

### Q9. What is Shadow DOM in LWC? [Basic]
Encapsulation: a component's internal DOM and CSS are hidden from outside code and styles. Salesforce uses synthetic shadow on most surfaces, with native shadow rolling out.

### Q10. What is Light DOM? [Intermediate]
Opt-out of shadow DOM with `static renderMode = 'light';` and `<template lwc:render-mode="light">`. Global styles and third-party libraries can reach inside, but you lose encapsulation.

### Q11. What is Lightning Web Security (LWS)? [Intermediate]
The current security architecture replacing Lightning Locker. It isolates namespaces in JS sandboxes, distorts unsafe APIs, and allows more standard APIs and libraries than Locker.

### Q12. Can you use `document.querySelector` in LWC? [Basic]
You should not. Use `this.template.querySelector` (shadow DOM) or `this.querySelector` (light DOM/slotted content). Global DOM access breaks encapsulation and may be blocked.

### Q13. Can you use `id` attributes to select elements? [Basic]
No. LWC rewrites `id` values at runtime for uniqueness. Use `data-*` attributes, classes, or `lwc:ref`.

### Q14. What is `this.template`? [Basic]
The component's shadow root. Use it to query elements the component rendered.

---

## 2. Decorators & Reactivity

### Q15. Name the three LWC decorators. [Basic]
`@api` (public property/method), `@track` (deep tracking of object/array mutations), `@wire` (connect to wire adapters / Apex).

### Q16. Are plain class fields reactive? [Basic]
Yes, since Spring '20. Reassigning any field used in the template re-renders it.

### Q17. When do you still need `@track`? [Intermediate]
When you mutate an object's properties or an array's items in place (`this.obj.a = 1`, `this.arr.push(x)`) and want a re-render. Reassigning a new object/array avoids the need.

### Q18. Does `@track` work on Date, Set, or Map? [Advanced]
No. It only observes plain objects and arrays. Reassign a new Date/Set/Map to trigger a render.

### Q19. Can a child modify an `@api` property? [Basic]
It should not. The parent owns it; changes get overwritten, and objects passed in are read-only (mutating throws).

### Q20. Can you put `@api` on a getter and a setter? [Intermediate]
Put `@api` on only one of them (conventionally the getter). The pair together forms one public property.

### Q21. What does `@api` on a method do? [Basic]
Exposes the method on the element so a parent can call it via `lwc:ref` or `querySelector`.

### Q22. Can you combine `@api` and `@track` on one field? [Intermediate]
No. A field can have only one decorator.

### Q23. How do you pass a boolean to a child? [Intermediate]
Boolean `@api` properties should default to `false`. In markup, the presence of the attribute means true: `<c-x is-open>`. To bind dynamically, use `is-open={flag}`.

### Q24. Which public property names are not allowed? [Advanced]
Names starting with `on`, `aria`, or `data` (they clash with event handlers and HTML attributes), and the reserved words `slot`, `part`, and `is`. Be careful with HTML global attribute names like `title` too.

### Q25. What triggers a re-render? [Basic]
A change to a field, `@api` property, or tracked value **that the template uses** (directly or via a getter). Changes to unused fields do not re-render.

### Q26. Are getters cached? [Intermediate]
No. They run every time the template renders. Keep them cheap.

---

## 3. Lifecycle Hooks

### Q27. List the lifecycle hooks in order. [Basic]
`constructor` → `connectedCallback` → `render` (if defined) → `renderedCallback` → `disconnectedCallback`. Plus `errorCallback` for child errors.

### Q28. What can't you do in the constructor? [Basic]
Access `@api` values or child elements, or add attributes to the host. Must call `super()` first. Use it only for initializing private state.

### Q29. What is `connectedCallback` used for? [Basic]
Setup when inserted in the DOM: subscribing to LMS, adding listeners, loading data imperatively. It can run more than once if the component is moved/re-inserted.

### Q30. Is `@api recordId` available in `connectedCallback`? [Intermediate]
Usually yes on a record page, but do not depend on it; it may be set later. Reactive wires (`'$recordId'`) are the safe way to react to it.

### Q31. What is the risk in `renderedCallback`? [Intermediate]
It runs after every render. Changing reactive state there causes infinite loops. Use a guard flag (`if (this.isRendered) return;`).

### Q32. What do you do in `disconnectedCallback`? [Basic]
Clean up: unsubscribe LMS/empApi, remove `window`/`document` listeners, clear timers.

### Q33. What does `errorCallback(error, stack)` catch? [Intermediate]
Errors thrown in descendants' lifecycle hooks or rendering. It acts as an error boundary. It does not catch errors in its own component or in async/event-handler code.

### Q34. Order of hooks between parent and child? [Intermediate]
Parent `constructor`/`connectedCallback` run first, then the child's full cycle, then the parent's `renderedCallback`. Children finish rendering before parents.

### Q35. When would you use `render()`? [Advanced]
To switch between multiple HTML templates conditionally (import them and return one). Rare; `lwc:if` covers most cases.

---

## 4. Templates & Directives

### Q36. Can you write expressions in a template, like `{a + b}`? [Basic]
No. Only property references and dot notation. Use getters for anything computed.

### Q37. `lwc:if` vs `if:true`? [Basic]
`lwc:if`/`lwc:elseif`/`lwc:else` (Spring '23+) can chain and are recommended. `if:true`/`if:false` are legacy.

### Q38. `for:each` vs `iterator`? [Basic]
`for:each` gives item and index. `iterator:it` gives `it.value`, `it.index`, `it.first`, `it.last`.

### Q39. Why is `key` required in loops? [Basic]
So the engine can match items to DOM nodes and update efficiently. Use a stable unique id, not the index.

### Q40. What is `lwc:ref`? [Basic]
Marks an element so JS can get it via `this.refs.name` without query selectors. Not allowed inside loops.

### Q41. What is `lwc:spread`? [Intermediate]
Passes an object of properties to a child in one go: `<c-child lwc:spread={childProps}>`.

### Q42. What is `lwc:dom="manual"`? [Intermediate]
Tells LWC you will insert DOM yourself (for example, from a third-party library) into an empty element, so the engine does not complain or overwrite it.

### Q43. What is `lwc:inner-html`? [Advanced]
A directive that sets an element's inner HTML from a property. Sanitize the content first; it is an XSS risk with untrusted data. Prefer `lightning-formatted-rich-text` for rich text.

### Q44. What are dynamic components? [Advanced]
`<lwc:component lwc:is={ctor}>` renders a component constructor loaded at runtime via `import()`. Requires the `lightning__dynamicComponent` capability in the meta file.

### Q45. How do you bind an event handler? [Basic]
`onclick={handleClick}`, no parentheses and no arguments. Use `data-*` attributes to pass extra info.

### Q46. `event.target` vs `event.currentTarget`? [Intermediate]
`target` is where the event started (could be a nested element). `currentTarget` is the element the listener is attached to.

### Q47. How do you render a template conditionally without a wrapper div? [Basic]
Use `<template lwc:if={...}>`. Nested `<template>` tags render no extra DOM.

### Q48. Can you use `<template>` with attributes like `class`? [Intermediate]
No. Nested templates only accept directives (`lwc:if`, `for:each`, `iterator`, etc.). Put classes on real elements.

---

## 5. Component Communication

### Q49. Parent to child? [Basic]
`@api` properties (data) and `@api` methods (commands).

### Q50. Child to parent? [Basic]
Dispatch a `CustomEvent` with a `detail` payload; the parent listens with `on<eventname>`.

### Q51. Event naming rules? [Basic]
All lowercase, no hyphens/spaces, do not start with `on`. Example: `recordselect`.

### Q52. Default `bubbles` and `composed`? [Intermediate]
Both `false`. The event only reaches the host element's direct listeners (the parent's template).

### Q53. When use `bubbles: true, composed: true`? [Advanced]
Only when an ancestor beyond the parent must hear it. It crosses shadow boundaries and becomes part of your public API, so use sparingly.

### Q54. Sibling communication? [Basic]
Through the common parent (events up, properties down) or LMS for unrelated components.

### Q55. What is Lightning Message Service? [Basic]
A publish/subscribe service (`lightning/messageService`) using a metadata message channel. Works across LWC, Aura, and VF on the same Lightning page.

### Q56. Key LMS functions? [Basic]
`publish`, `subscribe`, `unsubscribe`, `MessageContext` (wire), `APPLICATION_SCOPE`, plus `createMessageContext`/`releaseMessageContext` for services without a component.

### Q57. Where do message channel files live? [Basic]
`force-app/main/default/messageChannels/Name.messageChannel-meta.xml`. Import as `@salesforce/messageChannel/Name__c`.

### Q58. What does `APPLICATION_SCOPE` do? [Intermediate]
Lets a subscriber receive messages even when it is not in the active area (for example, a background console tab or utility bar).

### Q59. Is the old `pubsub` module still recommended? [Basic]
No. It was a sample workaround; use LMS.

### Q60. Should you pass objects in an event `detail`? [Intermediate]
Prefer primitives or copies. Listeners receive the same reference and could mutate your internal state.

### Q61. How does an Aura parent listen to an LWC event? [Intermediate]
`<c:myLwc onrecordselect="{!c.handleSelect}"/>`. In the controller, each property of `detail` is read with `event.getParam('propName')`.

---

## 6. Data: Wire, Apex, LDS

### Q62. What is Lightning Data Service (LDS)? [Basic]
The client-side data layer built on the User Interface API. It caches records, shares them across components, enforces FLS/sharing, and needs no Apex.

### Q63. Name the main `lightning/uiRecordApi` functions. [Basic]
Wire: `getRecord`, `getRecords`, `getRecordCreateDefaults`. Imperative: `createRecord`, `updateRecord`, `deleteRecord`, `notifyRecordUpdateAvailable`. Helpers: `getFieldValue`, `getFieldDisplayValue`.

### Q64. `getFieldValue` vs `getFieldDisplayValue`? [Intermediate]
`getFieldValue` returns the raw value. `getFieldDisplayValue` returns the formatted/translated value (picklist label, formatted currency).

### Q65. Three base record form components? [Basic]
`lightning-record-form` (quickest), `lightning-record-view-form` (custom read-only layout with `lightning-output-field`), `lightning-record-edit-form` (custom edit/create with `lightning-input-field`).

### Q66. Requirements for an Apex method called from LWC? [Basic]
`public` or `global`, `static`, and `@AuraEnabled`. Add `cacheable=true` to use it with `@wire`.

### Q67. Can a `cacheable=true` method do DML? [Basic]
No. It throws an exception. Cacheable methods are read-only.

### Q68. Wire vs imperative Apex? [Basic]
Wire: declarative, reactive to `$params`, cached, read-only. Imperative: you control when it runs (button click), required for DML or non-cacheable methods.

### Q69. What does a wired property contain? [Basic]
An object `{ data, error }`. Both are `undefined` until the first response.

### Q70. How do you make a wire parameter reactive? [Basic]
Prefix with `$` in a string: `{ recordId: '$recordId' }`.

### Q71. Does a wire fire if a reactive parameter is `undefined`? [Intermediate]
No. It waits until all reactive parameters have values. (`null` and empty strings do trigger it.)

### Q72. What is `refreshApex`? [Basic]
From `@salesforce/apex`. Re-fetches a wired Apex result. Pass the exact object the wire provisioned (the whole `{data, error}` result, not `.data`).

### Q73. Why might `refreshApex` do nothing? [Intermediate]
You passed `.data`, or a transformed copy, instead of the provisioned result; or the method is imperative (only wires can be refreshed).

### Q74. What replaced `getRecordNotifyChange`? [Intermediate]
`notifyRecordUpdateAvailable(recordIds)` from `lightning/uiRecordApi`. Use it after Apex DML to refresh LDS-based components.

### Q75. How do you pass parameters to imperative Apex? [Basic]
One object whose keys match the Apex parameter names: `getContacts({ accountId: this.recordId })`.

### Q76. How do you send a clean error message from Apex? [Basic]
Throw `AuraHandledException`. The client reads it from `error.body.message`.

### Q77. Why is wire data read-only? [Intermediate]
LDS/wire data is frozen to protect the shared cache. Copy it (`{...obj}` or `JSON.parse(JSON.stringify(...))`) before changing it.

### Q78. What are `@salesforce/schema` imports for? [Basic]
Referential integrity: `import NAME from '@salesforce/schema/Account.Name'`. Salesforce validates the reference and prevents deleting fields in use.

### Q79. Other useful UI API wire adapters? [Intermediate]
`getObjectInfo` and `getPicklistValues` / `getPicklistValuesByRecordType` (`lightning/uiObjectInfoApi`), `getRelatedListRecords` (`lightning/uiRelatedListApi`), and `getListRecordsByName` / `getListInfoByName` (`lightning/uiListsApi`, replacing the deprecated `getListUi`).

### Q80. Can you use GraphQL in LWC? [Advanced]
Yes. The `graphql` wire adapter and `gql` tag from `lightning/uiGraphQLApi` query UI API data (including related records) in one request, with LDS caching.

---

## 7. Navigation, Toasts, Modals, Utilities

### Q81. How do you navigate in LWC? [Basic]
Extend `NavigationMixin(LightningElement)` from `lightning/navigation` and call `this[NavigationMixin.Navigate](pageRef)`.

### Q82. Navigate vs GenerateUrl? [Basic]
`Navigate` moves the user. `GenerateUrl` returns a Promise with a URL for an `href` or `window.open`.

### Q83. Page reference for a record page? [Basic]
`{ type: 'standard__recordPage', attributes: { recordId, objectApiName, actionName: 'view' } }`.

### Q84. Page reference for a list view? [Basic]
`{ type: 'standard__objectPage', attributes: { objectApiName: 'Account', actionName: 'list' }, state: { filterName: 'Recent' } }`.

### Q85. How do you read URL parameters? [Intermediate]
`@wire(CurrentPageReference) pageRef;` then `pageRef.state`. Custom parameters must use the `c__` prefix.

### Q86. How do you show a toast? [Basic]
`this.dispatchEvent(new ShowToastEvent({ title, message, variant }))` from `lightning/platformShowToastEvent`.

### Q87. Toast variants and modes? [Basic]
Variants: `info`, `success`, `warning`, `error`. Modes: `dismissible`, `sticky`, `pester`.

### Q88. How do you build a modal in LWC? [Intermediate]
Extend `LightningModal` from `lightning/modal`, use `lightning-modal-header/body/footer`, open with `MyModal.open({ size, ...props })`, and close with `this.close(result)`. The `open` Promise resolves with the result.

### Q89. Replacements for `alert` and `confirm`? [Basic]
`LightningAlert` (`lightning/alert`), `LightningConfirm` (`lightning/confirm`), `LightningPrompt` (`lightning/prompt`). Native `alert()` is blocked in cross-origin iframes.

### Q90. How do you close a Quick Action screen? [Intermediate]
Dispatch `new CloseActionScreenEvent()` from `lightning/actions`. For headless actions, expose an `@api invoke()` method.

---

## 8. Styling & Slots

### Q91. Do parent styles reach into a child component? [Basic]
No. Shadow DOM scopes CSS. A parent can only style the child's host element.

### Q92. How do you customize base component styles? [Intermediate]
Use SLDS styling hooks (CSS custom properties like `--slds-c-button-brand-color-background`). Do not target base component internals.

### Q93. What is `:host`? [Basic]
A CSS selector for the component's own host element, for example `:host { display: block; }`.

### Q94. How do you share CSS across components? [Intermediate]
Create a CSS-only module (a component folder with just a `.css` file) and `@import 'c/sharedStyles';` in each component's CSS.

### Q95. How do you load a third-party CSS/JS library? [Intermediate]
Upload as a static resource, then `loadStyle(this, url)` / `loadScript(this, url)` from `lightning/platformResourceLoader` (usually once, in `renderedCallback`).

### Q96. What is a slot? [Basic]
A placeholder `<slot></slot>` where the parent injects markup. Named slots: `<slot name="footer">` filled with `<div slot="footer">`.

### Q97. How do you know if a slot has content? [Intermediate]
Listen to `onslotchange` on the `<slot>` and check `event.target.assignedElements()` (or `assignedNodes()`).

---

## 9. Performance & Security

### Q98. Top 3 ways to make an LWC faster? [Basic]
Use LDS/cacheable Apex to reduce server calls, load less data (pagination/lazy loading), and render less (conditional rendering, avoid huge loops).

### Q99. How do you avoid calling Apex on every keystroke? [Basic]
Debounce: `clearTimeout` + `setTimeout` (about 300 ms) before updating the search term.

### Q100. How do you handle 10,000+ rows in a datatable? [Intermediate]
Do not load them all. Use `enable-infinite-loading` with `onloadmore`, or server pagination with keyset queries (OFFSET max is 2,000).

### Q101. What is lazy loading of components? [Advanced]
Load a component only when needed via dynamic `import()` with `lwc:component` and `lwc:is`, or render it only when a tab/section is opened.

### Q102. How do you enforce security in Apex called from LWC? [Basic]
`with sharing`, `WITH USER_MODE` in SOQL, `as user` in DML (or `Security.stripInaccessible`), and bind variables to prevent SOQL injection.

### Q103. Does `cacheable=true` bypass security? [Intermediate]
No. Security is still enforced by your Apex code. But cached data stays in the browser, so do not cache sensitive data that changes often.

### Q104. How does LWC protect against XSS? [Intermediate]
Template expressions are text-escaped automatically. Risk appears only when you bypass that (`innerHTML`, `lwc:inner-html`, `lwc:dom="manual"`) with untrusted data.

### Q105. Can an LWC call an external API directly? [Intermediate]
Yes with `fetch`, if the endpoint is in CSP Trusted Sites. Usually better through Apex with Named Credentials so secrets stay on the server.

### Q106. What is Locker vs LWS, briefly? [Intermediate]
Locker wrapped DOM objects in secure proxies and blocked many APIs. LWS uses JavaScript sandboxing per namespace and is more compatible with standard code and libraries. LWS is the default for new orgs.

---

## 10. Testing & Debugging

### Q107. What tool do you use to unit test LWC? [Basic]
Jest with `@salesforce/sfdx-lwc-jest`. Tests live in the component's `__tests__` folder.

### Q108. How do you create a component in a Jest test? [Basic]
`const el = createElement('c-my-cmp', { is: MyCmp }); document.body.appendChild(el);`

### Q109. Why `await Promise.resolve()` in tests? [Intermediate]
DOM updates happen asynchronously. Awaiting a resolved promise lets the re-render finish before you assert.

### Q110. How do you mock a wired Apex method? [Intermediate]
`jest.mock` the Apex import (with `{ virtual: true }`), then use `createApexTestWireAdapter` and call `.emit(data)` or `.error()`.

### Q111. How do you mock imperative Apex? [Intermediate]
`jest.mock` the import path and set `myMethod.mockResolvedValue(data)` or `mockRejectedValue(error)`.

### Q112. How do you clean up between tests? [Basic]
In `afterEach`, remove children from `document.body` and call `jest.clearAllMocks()`.

### Q113. How do you debug LWC in the browser? [Basic]
Enable Debug Mode for the user (unminified code), use Chrome DevTools breakpoints and `debugger;`, and the Salesforce Lightning Inspector / LWC dev tools.

### Q114. Why does `console.log(this.data)` show a Proxy? [Intermediate]
Reactive/wired data is wrapped in proxies. Use `JSON.stringify(this.data)` or `JSON.parse(JSON.stringify(...))` to see plain values.

---

## 11. Deployment & Configuration

### Q115. What does `isExposed` do in the meta file? [Basic]
Makes the component available in App Builder, Experience Builder, and other targets. Required for any `targets` to work.

### Q116. Common targets? [Basic]
`lightning__RecordPage`, `lightning__AppPage`, `lightning__HomePage`, `lightning__Tab`, `lightning__UtilityBar`, `lightning__FlowScreen`, `lightning__RecordAction`, `lightningCommunity__Page`.

### Q117. How do admins configure a component property? [Basic]
Declare `<property>` in a `targetConfig` (types like String, Integer, Boolean) and a matching `@api` property in JS.

### Q118. How do you restrict a component to certain objects? [Basic]
Add `<objects><object>Account</object></objects>` inside the `lightning__RecordPage` targetConfig.

### Q119. How does an LWC work in a Flow screen? [Intermediate]
Use target `lightning__FlowScreen`, `@api` properties with `role="inputOnly"`/`outputOnly` in the meta file, and fire `FlowAttributeChangeEvent` (and `FlowNavigationNextEvent` etc.) from `lightning/flowSupport`.

### Q120. How do you deploy an LWC? [Basic]
Salesforce CLI (`sf project deploy start`), VS Code with the Salesforce Extensions, change sets, or a CI/CD pipeline. The component deploys as a `LightningComponentBundle`.
