# 02 - Component Communication

> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

## Table of Contents

1. [Overview & Choosing a Pattern](#1-overview--choosing-a-pattern) - Q1-Q3
2. [Parent to Child](#2-parent-to-child) - Q4-Q11
3. [Child to Parent (CustomEvent)](#3-child-to-parent-customevent) - Q12-Q22
4. [Events Across Shadow Boundaries](#4-events-across-shadow-boundaries) - Q23-Q29
5. [Lightning Message Service (LMS)](#5-lightning-message-service-lms) - Q30-Q41
6. [Pub-Sub (Legacy)](#6-pub-sub-legacy) - Q42-Q44
7. [Communicating with Aura & Visualforce](#7-communicating-with-aura--visualforce) - Q45-Q50
8. [Other Channels & Design Questions](#8-other-channels--design-questions) - Q51-Q58

---

## 1. Overview & Choosing a Pattern

### Q1. What are the ways LWC components communicate? [Basic]

| Relationship | Mechanism |
|---|---|
| Parent to child | `@api` properties, `@api` methods, slots |
| Child to parent | `CustomEvent` (`dispatchEvent`) |
| Grandchild to ancestor | `CustomEvent` with `bubbles: true` (plus `composed: true` if crossing shadow roots), or relay events at each level |
| Siblings (same parent) | Child A sends an event to the parent, and the parent passes `@api` to child B |
| Unrelated components on the same page / across DOM (LWC, Aura, VF) | Lightning Message Service |
| Across browser tabs / users / server-driven | Platform Events / CDC via `empApi` |
| Record data changes | LDS cache (components wired to the same record auto-refresh) |

### Q2. How do you decide which pattern to use? [Intermediate]

- **Do they share a parent?** Use events up and props down. This is the most explicit and testable option.
- **Are they in different regions of a Lightning page, utility bar, Aura, or VF?** Use LMS.
- **Should the change propagate across users or sessions?** Use Platform Events / CDC.
- **Is it record-level data?** Rely on LDS: when one component updates a record via LDS, every `getRecord` wire for that record refreshes automatically.

**Interview tip:** Avoid "LMS for everything". It creates hidden coupling. Prefer explicit parent mediation when there is a common parent.

### Q3. What is the data flow philosophy in LWC? [Basic]

"Props down, events up." Data is owned by one component and flows down as read-only. Children request changes through events. This one-way data flow avoids the two-way-binding bugs common in Aura.

---

## 2. Parent to Child

### Q4. How does a parent pass data to a child? [Basic]

```html
<!-- parent.html -->
<c-contact-list account-id={recordId} page-size="20"></c-contact-list>
```
```javascript
// contactList.js
import { LightningElement, api } from 'lwc';
export default class ContactList extends LightningElement {
    @api accountId;
    @api pageSize = 10;   // default
}
```

- camelCase in JS maps to kebab-case in HTML (`accountId` becomes `account-id`).
- Literal attribute values are **strings** (`page-size="20"` arrives as `'20'`). Bind to a numeric field `{size}` or parse the value.

### Q5. Boolean `@api` properties - what's the gotcha? [Intermediate]

The presence of a boolean attribute means `true`. So `<c-x disabled="false">` gives the **string** `'false'`, which is truthy. Rules:
- Default boolean `@api` properties to `false`.
- Let the parent add the attribute (`<c-x disabled>`) or bind it (`disabled={isDisabled}`).
- Never initialize a public boolean property to `true`, because the parent can't turn it off with markup.

### Q6. How does a parent call a child method? [Basic]

```javascript
// child
@api
resetFilters() {
    this.filters = {};
    this.dispatchEvent(new CustomEvent('filterchange', { detail: { filters: {} } }));
}
```
```html
<!-- parent -->
<c-filter-panel lwc:ref="filters"></c-filter-panel>
<lightning-button label="Reset" onclick={handleReset}></lightning-button>
```
```javascript
handleReset() { this.refs.filters.resetFilters(); }
```

`@api` methods can return values or promises (for example, `@api async validate()`).

### Q7. How does the child react when a parent changes an `@api` value? [Intermediate]

There are two ways:
1. **Template reactivity:** `@api` is reactive, so the template re-renders automatically.
2. **Setter:** Use it when you need to run logic, such as refetching or rebuilding columns:

```javascript
_accountId;
@api get accountId() { return this._accountId; }
set accountId(v) {
    this._accountId = v;
    if (v) this.loadContacts();
}
```

Alternatively, a `@wire` with `'$accountId'` re-runs automatically.

### Q8. Can you pass functions to a child via `@api`? [Advanced]

Technically yes: you can pass a function reference (for example, a formatter callback). It's discouraged for state changes, because events are the idiomatic, decoupled way. A function prop can be acceptable for pure helpers (formatters, comparators) in a reusable table. Bind it in the parent (`this.formatFn = this.format.bind(this)`).

### Q9. Why does mutating an object received via `@api` throw an error? [Intermediate]

The object is a read-only proxy owned by the parent. Clone it (`{...obj}` or a deep clone) before changing it, or send an event so the parent updates it.

### Q10. What is the difference between passing data via attribute and via slot? [Intermediate]

An attribute passes **data** that the child renders. A slot passes **markup** that the parent renders and owns, while the child decides where it goes. Use slots for layout shells (cards, modals) and attributes for data-driven components.

### Q11. How would you pass a large dataset to many children efficiently? [Advanced]

- Pass only what each child needs (an ID or a slice), not the whole dataset.
- Use stable `key`s in loops.
- Avoid recreating arrays every render (a getter that maps 5,000 rows on each render is expensive). Memoize in a setter or the wire handler.
- Consider having children wire their own data by ID when LDS can cache it.

---

## 3. Child to Parent (CustomEvent)

### Q12. How does a child send data to the parent? [Basic]

```javascript
// child
handleSelect(event) {
    const accountId = event.currentTarget.dataset.id;
    this.dispatchEvent(new CustomEvent('accountselect', {
        detail: { accountId }
    }));
}
```
```html
<!-- parent -->
<c-account-tile onaccountselect={handleAccountSelect}></c-account-tile>
```
```javascript
handleAccountSelect(event) {
    this.selectedId = event.detail.accountId;
}
```

### Q13. What are event naming rules? [Basic]

- Use lowercase, with no spaces and no uppercase letters.
- Avoid hyphens: the handler would be `onmy-event`, which you can't declare cleanly. Underscores are allowed but discouraged.
- Don't prefix the name with `on`. The parent markup adds `on`, so `onselect` handles `select`.
- Avoid colliding with standard DOM event names (`click`, `change`) unless that's intended.

### Q14. What should go in `detail`? [Intermediate]

Primitives, or **new** objects (copies). Don't pass internal mutable state or live references, because the receiver might mutate your internal state. Under LWS/Locker, objects crossing namespaces are also wrapped. Keep `detail` serializable-friendly.

```javascript
this.dispatchEvent(new CustomEvent('rowsave', {
    detail: { id: row.Id, fields: { ...this.draft } }
}));
```

### Q15. Explain `bubbles` and `composed`. [Intermediate]

| Config | Behavior |
|---|---|
| `bubbles: false, composed: false` (default) | Only the host of the dispatching component can listen. **Recommended default.** |
| `bubbles: true, composed: false` | Bubbles up within the *same* shadow tree (the parent's template), but doesn't leave the owner's shadow root. Useful when a component dispatches from an inner element and the parent listens on a container. |
| `bubbles: true, composed: true` | Bubbles up through all shadow boundaries to the document. This becomes part of every ancestor's API, so **use it sparingly** with clearly namespaced names. |
| `bubbles: false, composed: true` | Unusual. The event reaches each shadow host but doesn't bubble inside templates. Avoid it. |

### Q16. Why should you avoid `bubbles: true, composed: true` by default? [Advanced]

- It leaks implementation details: every ancestor up to the document can see the event.
- Name collisions: any ancestor listening for a common name can react unexpectedly.
- Retargeting means listeners can't see the internal source.
- It makes components harder to reason about and test.

Prefer relaying explicitly: the child dispatches to the parent, and the parent re-dispatches with a new, intentional event.

### Q17. How does a parent listen to events declaratively vs programmatically? [Basic]

Declaratively: `<c-child onnotify={handleNotify}>`.

Programmatically (for example, on the host itself or on a dynamic element):

```javascript
connectedCallback() {
    this.template.addEventListener('notify', this.handleNotify);
}
handleNotify = (e) => { /* arrow function keeps `this` */ };
disconnectedCallback() {
    this.template.removeEventListener('notify', this.handleNotify);
}
```

Declarative handlers are automatically bound and cleaned up.

### Q18. How do you stop an event from propagating? [Basic]

Call `event.stopPropagation()` in the handler. Call `event.preventDefault()` to cancel default behavior, for events created with `cancelable: true`. A child can check `if (!this.dispatchEvent(evt))` to see whether a listener cancelled it. This is useful for "before" events, such as `beforeclose`.

```javascript
const evt = new CustomEvent('beforedelete', { cancelable: true, detail: { id } });
if (this.dispatchEvent(evt)) {   // false if a listener called preventDefault()
    this.deleteRow(id);
}
```

### Q19. How do siblings communicate? [Basic]

Through the common parent:

```html
<!-- parent.html -->
<c-term-filter ontermchange={handleTermChange}></c-term-filter>
<c-enrollment-chart term-id={selectedTermId}></c-enrollment-chart>
```
```javascript
handleTermChange(e) { this.selectedTermId = e.detail.termId; }
```

**Tie to your experience (Education Cloud):** A term filter drives the enrollment chart, and the parent mediates.

### Q20. How do you pass data from a deeply nested grandchild to the top? [Intermediate]

Options:
1. Relay at each level (explicit, verbose).
2. `bubbles: true, composed: true`, with a unique namespaced event name (for example, `kpidrilldown`).
3. LMS, if the components are logically unrelated.

Choose based on coupling. Relaying is the most maintainable for 2 or 3 levels.

### Q21. Can you dispatch an event from `connectedCallback`? [Intermediate]

Yes. The component is in the DOM, so the parent's declarative listener is attached and the event is delivered. Avoid dispatching from the constructor. Patterns like "child registers itself with the parent" (`registerchild` with a callback in `detail`) are used in complex base-component-like designs.

### Q22. How do you test that a child fires an event? [Intermediate]

```javascript
const handler = jest.fn();
element.addEventListener('accountselect', handler);
element.shadowRoot.querySelector('button').click();
expect(handler).toHaveBeenCalled();
expect(handler.mock.calls[0][0].detail.accountId).toBe('001xx');
```

See file 05 for Jest setup.

---

## 4. Events Across Shadow Boundaries

### Q23. What is event retargeting? [Intermediate]

When an event crosses a shadow boundary, `event.target` is changed to the **host** element of the shadow tree it is leaving. Listeners outside a component see `target` as `<c-child>`, not the internal `<button>`. This preserves encapsulation.

### Q24. Example: event dispatched from inside the grandchild with composed true - what does each level see? [Advanced]

```
c-app (listens 'tilechange')
  └─ shadow: c-dashboard
        └─ shadow: c-kpi-tile (dispatches from internal button: bubbles+composed)
```
- Listener in `c-kpi-tile`'s own template: `target` is the button.
- Listener in `c-dashboard`'s template: `target` is `c-kpi-tile`.
- Listener in `c-app`'s template: `target` is `c-dashboard`.

`event.composedPath()` can give the full path, but it is restricted under closed or synthetic boundaries. Don't rely on it for business logic.

### Q25. If the child dispatches with `bubbles: true, composed: false` from `this` (the host), who can hear it? [Advanced]

The event is dispatched on the host element. It bubbles within the shadow tree that contains the host, which is the parent's template, up to the parent's shadow root. It doesn't escape the parent's shadow root. So the parent's template elements and the parent's `this.template` listener can hear it, but the grandparent cannot.

### Q26. Do standard DOM events like click cross shadow boundaries? [Intermediate]

Most UI events (`click`, `input`, `keydown`, `focusin`) are `composed: true` natively, so they cross and get retargeted. `change` from a native `<input>` is **not** composed, which is why base components re-dispatch their own `change` events from the host.

### Q27. A parent listens to `onchange` on `lightning-input` - where does `event.detail.value` come from? [Basic]

`lightning-input` dispatches a custom `change` event on its host, with `detail: { value }` (and `checked` for checkboxes). That's why you use `event.detail.value` for base components and `event.target.value` for native inputs.

### Q28. How do events behave in light DOM components? [Advanced]

With no shadow root, there is no retargeting at the light DOM component's boundary. Events from its internal elements are visible to ancestors with their real target, unless an enclosing shadow component retargets them. That's a consideration for encapsulation and security.

### Q29. How does event handling differ under Lightning Web Security vs Locker? [Advanced]

Under Locker, objects crossing namespaces (for example, `event.detail` from a managed package component) were wrapped in secure proxies, which sometimes broke code. LWS uses distortions and doesn't wrap objects passed between components in the same way, so cross-namespace detail objects work more naturally. Still pass plain data.

---

## 5. Lightning Message Service (LMS)

### Q30. What is LMS and where does it work? [Basic]

LMS (introduced in Winter '20) is a publish/subscribe service for communication **across the DOM**: between LWC, Aura, and Visualforce components on a Lightning page, including the utility bar, console tabs, and pop-out utilities.

- **Works in:** Lightning Experience, Salesforce mobile app, Lightning console apps, and Aura-based Experience Builder sites.
- **Version-dependent / check docs:** support in **LWR** Experience sites and in certain containers (for example, Lightning Out / some mobile offline contexts). Visualforce must be embedded in Lightning Experience (not Classic).

### Q31. How do you create a Message Channel? [Basic]

`force-app/main/default/messageChannels/RecordSelected.messageChannel-meta.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<LightningMessageChannel xmlns="http://soap.sforce.com/2006/04/metadata">
    <masterLabel>RecordSelected</masterLabel>
    <isExposed>true</isExposed>
    <description>Broadcasts the selected record across components</description>
    <lightningMessageFields>
        <fieldName>recordId</fieldName>
        <description>Selected record Id</description>
    </lightningMessageFields>
    <lightningMessageFields>
        <fieldName>source</fieldName>
        <description>Publisher component name</description>
    </lightningMessageFields>
</LightningMessageChannel>
```

- `isExposed=true` lets components in other namespaces (managed packages) use it.
- The fields are documentation only. The payload is not strictly validated against them.
- Import it as `@salesforce/messageChannel/RecordSelected__c`.

### Q32. Publish from an LWC. [Basic]

```javascript
import { LightningElement, wire } from 'lwc';
import { publish, MessageContext } from 'lightning/messageService';
import RECORD_SELECTED from '@salesforce/messageChannel/RecordSelected__c';

export default class AccountList extends LightningElement {
    @wire(MessageContext) messageContext;

    handleRowClick(event) {
        const payload = { recordId: event.currentTarget.dataset.id, source: 'accountList' };
        publish(this.messageContext, RECORD_SELECTED, payload);
    }
}
```

### Q33. Subscribe and unsubscribe in an LWC. [Basic]

```javascript
import { LightningElement, wire } from 'lwc';
import {
    subscribe, unsubscribe, MessageContext, APPLICATION_SCOPE
} from 'lightning/messageService';
import RECORD_SELECTED from '@salesforce/messageChannel/RecordSelected__c';

export default class AccountDetail extends LightningElement {
    subscription = null;
    recordId;

    @wire(MessageContext) messageContext;

    connectedCallback() {
        this.subscribeToChannel();
    }

    subscribeToChannel() {
        if (this.subscription) return;
        this.subscription = subscribe(
            this.messageContext,
            RECORD_SELECTED,
            (message) => this.handleMessage(message),
            { scope: APPLICATION_SCOPE }   // optional
        );
    }

    handleMessage(message) {
        this.recordId = message.recordId;
    }

    disconnectedCallback() {
        unsubscribe(this.subscription);
        this.subscription = null;
    }
}
```

### Q34. What is `APPLICATION_SCOPE` vs the default scope? [Intermediate]

- **Default (active scope):** The subscriber receives messages only while it is in an **active** area, for example the currently focused console tab. Messages published in other tabs are not delivered.
- **`APPLICATION_SCOPE`:** The subscriber receives messages from anywhere in the application, regardless of the active tab. Use it for the utility bar or background listeners.

Scope is set at **subscribe** time, not at publish time.

### Q35. Is `MessageContext` necessary? What if you're not in a component's wire context? [Advanced]

`@wire(MessageContext)` ties the subscription's lifecycle to the component: subscriptions are cleaned up when the component is destroyed. For a service module that isn't a component, use `createMessageContext()` and `releaseMessageContext(context)` explicitly. Unsubscribing in `disconnectedCallback` is still best practice.

### Q36. Is LMS delivery synchronous, and is it reliable/persistent? [Advanced]

- Messages are delivered in-browser only. They aren't persisted, aren't replayed, and don't cross users or browser tabs.
- If the subscriber isn't loaded when the message is published, it **misses** the message. Handle that by also reading the initial state, for example from `CurrentPageReference` or a shared Apex/LDS source, or have the publisher re-publish on request (a "request current state" message).

### Q37. How does Aura subscribe/publish to LMS? [Intermediate]

```html
<aura:component>
    <lightning:messageChannel type="RecordSelected__c" aura:id="recordSelected"
        onMessage="{!c.handleMessage}" scope="APPLICATION"/>
    <lightning:button label="Publish" onclick="{!c.publish}"/>
</aura:component>
```
```javascript
({
    handleMessage: function (cmp, message) {
        const recordId = message.getParam('recordId');
    },
    publish: function (cmp) {
        cmp.find('recordSelected').publish({ recordId: '001...', source: 'aura' });
    }
})
```

### Q38. How does Visualforce use LMS? [Intermediate]

```html
<apex:page>
    <script>
        const CHANNEL = "{!$MessageChannel.RecordSelected__c}";
        let subscription;
        function subscribeMC() {
            if (!subscription) {
                subscription = sforce.one.subscribe(CHANNEL, onMessage, { scope: "APPLICATION" });
            }
        }
        function onMessage(message) {
            document.getElementById('out').innerText = message.recordId;
        }
        function publishMC() {
            sforce.one.publish(CHANNEL, { recordId: '001...', source: 'vf' });
        }
        function unsubscribeMC() {
            sforce.one.unsubscribe(subscription);
            subscription = null;
        }
    </script>
    <button onclick="publishMC()">Publish</button>
    <div id="out"></div>
</apex:page>
```

This requires the VF page to run inside Lightning Experience (`sforce.one` available).

### Q39. LMS vs pub-sub vs Platform Events. [Intermediate]

| | LMS | pubsub module | Platform Events / CDC |
|---|---|---|---|
| Scope | Across the DOM in one browser tab/app (LWC/Aura/VF) | Same page, LWC only | Server-side, across users/sessions/systems |
| Official | Yes | Sample code, legacy | Yes |
| Persistence | No | No | Yes (replay retention window) |
| Use when | Unrelated components on the same page | Old code; avoid in new code | Real-time server updates, integrations |

### Q40. Design: "a filter in the utility bar updates 3 dashboard components on an App page". [Advanced]

1. Create a channel `DashboardFilter__c` with fields `termId`, `programId`, and `dateRange`.
2. The utility bar LWC publishes on change, debounced at 300 ms.
3. Each dashboard widget subscribes with `APPLICATION_SCOPE` and re-queries (cacheable Apex keyed by the filter params).
4. Handle initial state: the widget publishes a `requestFilterState` message on load, and the utility component re-publishes the current filters. Or persist the filter in URL state (`c__term`), or in a user preference record.
5. Unsubscribe in `disconnectedCallback`.

**Tie to your experience:** This is exactly the analytics dashboard pattern. Mention the debouncing and the "late subscriber" problem, which shows depth.

### Q41. Can LMS payloads carry complex objects? [Intermediate]

Yes. Payloads are plain serializable objects (strings, numbers, arrays, nested objects). Don't send functions, DOM nodes, or class instances. Keep payloads small (IDs and filters), and let subscribers fetch the details.

---

## 6. Pub-Sub (Legacy)

### Q42. What is the pubsub module? [Basic]

It's a utility from early LWC sample apps (`c/pubsub`), with `registerListener`, `unregisterAllListeners`, and `fireEvent`, scoped by `CurrentPageReference`. It's a plain JS event bus that works only between LWCs on the same page. **Salesforce recommends LMS instead.** Know it for legacy codebases.

### Q43. Show a minimal custom pub-sub implementation. [Intermediate]

```javascript
// c/eventBus/eventBus.js
const listeners = {};
export function subscribe(name, cb, thisArg) {
    (listeners[name] ||= []).push({ cb, thisArg });
}
export function unsubscribeAll(thisArg) {
    Object.keys(listeners).forEach(n => {
        listeners[n] = listeners[n].filter(l => l.thisArg !== thisArg);
    });
}
export function publish(name, payload) {
    (listeners[name] || []).forEach(l => {
        try { l.cb.call(l.thisArg, payload); } catch (e) { console.error(e); }
    });
}
```

**Caveats:**
- Module state is shared per namespace/module instance. Under LWS, modules in the same namespace share it.
- It doesn't work across Aura or VF.
- It isn't scoped per page/tab unless you add scoping, which is why the original module used `pageRef`.

### Q44. Why was LMS preferred over pubsub? [Intermediate]

- It's an official, supported API.
- It works across LWC, Aura, and VF.
- It supports scoping (active vs application).
- It's tied to the component lifecycle through `MessageContext`.
- It works across iframes (VF) and in the utility bar and console.

---

## 7. Communicating with Aura & Visualforce

### Q45. How does an LWC inside Aura send data up? [Basic]

It dispatches a `CustomEvent`. The Aura parent handles it with `on<eventname>` and reads the payload with `event.getParam('fieldName')` for detail properties (or `event.getParams()`).

### Q46. How does Aura call an LWC method? [Basic]

```javascript
// Aura controller
cmp.find('chart').refresh();   // LWC has @api refresh()
```

### Q47. How can a Visualforce page and an LWC communicate besides LMS? [Intermediate]

- `window.postMessage` between the VF iframe and an LWC that hosts it with an `<iframe>` (validate `event.origin`; it's error-prone).
- Embedding an LWC in VF with **Lightning Out** (`$Lightning.use`, `$Lightning.createComponent`). The VF page can then listen to events from the component.
- Shared server state (Apex, Platform Events).

LMS is the cleanest choice when VF is inside Lightning Experience.

### Q48. What is Lightning Out, and is LWC supported? [Intermediate]

Lightning Out lets you embed Lightning components in external pages or Visualforce through an Aura dependency app (`ltng:outApp`). LWCs can be used through it. **Version-dependent:** Salesforce introduced **Lightning Out 2.0** (LWR-based, for embedding LWCs in external apps; rolled out in 2025). Check its GA status and capabilities in your org.

### Q49. Can an LWC fire Aura application events? [Intermediate]

Not directly. An Aura wrapper can catch the LWC's `CustomEvent` and fire an application event, or you replace the application event with LMS. Standard `force:*` events have LWC equivalents (see the table in 01, Q71).

### Q50. How do you communicate with an LWC inside a Flow from the Flow? [Intermediate]

Through `@api` input/output properties defined in `js-meta.xml` (`lightning__FlowScreen` `targetConfig`), plus `FlowAttributeChangeEvent` to push output values back to the Flow. See file 04.

---

## 8. Other Channels & Design Questions

### Q51. How do components stay in sync when one updates a record? [Intermediate]

- If you update through **LDS** (`updateRecord` or `lightning-record-edit-form`), every `getRecord` wire for that record across the page updates automatically.
- If you update through **Apex DML**, LDS doesn't know. Call `notifyRecordUpdateAvailable([{recordId}])` (and `refreshApex` for Apex wires), or dispatch `RefreshEvent` from `lightning/refresh` for components that registered refresh handlers (standard components on the record page support it). See file 03.

### Q52. Can I use `window`-level events or `document` events? [Intermediate]

Technically yes (`window.addEventListener`), but avoid it: it's global, it can collide across components, and it needs cleanup. Use it for things like `resize` or `keydown` shortcuts, and remove the listeners in `disconnectedCallback`.

### Q53. How does an LWC communicate with a Lightning page's other standard components? [Advanced]

- **Record data:** LDS sync (Q51).
- **Refreshing standard related lists or the highlights panel after Apex DML:** `RefreshEvent` (`lightning/refresh`, Summer '23+, supported for standard record page components) or `notifyRecordUpdateAvailable`.
- **Navigation/state:** `CurrentPageReference` / `NavigationMixin` with `state`.
- **Console tabs:** the Workspace API (`lightning/platformWorkspaceApi`, newer, check the release; or an Aura wrapper with `lightning:workspaceAPI` in older orgs).

### Q54. How do you share state via URL? [Intermediate]

Navigate with `state: { c__termId: 'a01...' }`, and read it with `@wire(CurrentPageReference)`. State keys must be namespaced (`c__`) for custom params. This is good for deep linking dashboards (bookmarkable filters).

### Q55. How would you build a "selected record" context shared by a list and detail component in an Experience Cloud LWR site? [Advanced]

The options depend on LMS support in your site type:
- A common parent component (the most robust).
- URL state (`CurrentPageReference`).
- A shared module-level store (singleton JS module with subscribers) when the components are in the same namespace. Note that LWS doesn't isolate same-namespace modules.

Check LMS availability for LWR before choosing it.

### Q56. What are anti-patterns in LWC communication? [Intermediate]

- `composed: true` everywhere.
- Mutating `@api` objects.
- Parents querying deep into child internals.
- Passing component references (`this`) in event details.
- LMS for parent/child communication.
- Not unsubscribing (memory leaks, duplicate handlers).
- Heavy payloads on LMS.
- Relying on the order in which subscribers receive messages.

### Q57. How do you implement a "state store" pattern (Redux-like) in LWC? [Advanced]

Use a singleton ES module that holds state, exposes `getState()`, `dispatch(action)`, and `subscribe(cb)`, and notifies subscribers with immutable new state. Components subscribe in `connectedCallback` and unsubscribe on disconnect. Salesforce also explored state-management libraries for LWC (for example, `@lwc/state`, in preview). **Version-dependent:** mention it only as "emerging". For large apps, the module store plus LDS is usually enough.

### Q58. Walk through the communication design of a metadata-driven dashboard. [Advanced]

**Tie to your experience:**
- **Container (`c-dashboard-shell`):** Reads the layout from Custom Metadata through cacheable Apex. Renders each widget with `lwc:is` or an `lwc:if` chain, and passes each widget its config via `@api config` (with `lwc:spread` when convenient).
- **Widgets → container:** `CustomEvent('drilldown', {detail:{filterKey, value}})`. The container updates the shared filter state and passes the new `@api filters` to all widgets.
- **Global filter in utility bar or another region:** LMS `DashboardFilter__c`.
- **Real-time:** The container subscribes to `empApi` (Platform Event `Dashboard_Refresh__e` or CDC), debounces, then calls each widget's `@api refresh()` or bumps a `refreshToken` prop.
- **Errors:** Each widget is wrapped in an `errorCallback` boundary.
