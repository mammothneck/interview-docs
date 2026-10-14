# 01 - Aura Components

> Target: Salesforce Developer interviews (3+ years), for a developer who mostly writes LWC. Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**.
> Status (October 2026): Aura is **not retired**, but Salesforce puts new UI investment into LWC and recommends LWC for all new work. Expect Aura questions as "can you maintain, debug and migrate legacy code?". Items marked **(Deprecated)** or **(Verify)** need a check against the current release notes before you quote them in an interview.

## Table of Contents

1. [Aura Basics and the Component Bundle](#1-aura-basics-and-the-component-bundle) - Q1-Q8
2. [Attributes and Expressions](#2-attributes-and-expressions) - Q9-Q15
3. [Events: Component, Application, Propagation](#3-events-component-application-propagation) - Q16-Q25
4. [aura:method and Parent-Child Calls](#4-auramethod-and-parent-child-calls) - Q26-Q28
5. [Calling Apex](#5-calling-apex) - Q29-Q35
6. [Conditional Rendering, Init and Lifecycle](#6-conditional-rendering-init-and-lifecycle) - Q36-Q42
7. [Lightning Data Service: force:recordData](#7-lightning-data-service-forcerecorddata) - Q43-Q45
8. [Interfaces and Where Aura Can Run](#8-interfaces-and-where-aura-can-run) - Q46-Q49
9. [Aura and LWC Interop](#9-aura-and-lwc-interop) - Q50-Q53
10. [Security: Locker Service and LWS](#10-security-locker-service-and-lws) - Q54-Q56
11. [When Aura Is Still Needed (2026)](#11-when-aura-is-still-needed-2026) - Q57-Q60

---

## 1. Aura Basics and the Component Bundle

### Q1. What is the Aura framework and how does it relate to LWC? — [Basic]

Aura is Salesforce's original Lightning component framework (released 2014-2015). It has its own component model, its own markup language (`<aura:component>`), its own event system and its own rendering engine, all implemented in JavaScript on top of the browser.

LWC (2019) is built on web standards (Custom Elements, Shadow DOM, ES modules), so the browser does most of the work and the framework layer is thin.

Key points for an interview:
- Aura and LWC **coexist** on the same page and share the same Lightning Data Service cache and base component library.
- An Aura component can **contain** an LWC. An LWC **cannot contain** an Aura component.
- Aura is still supported and still runs a lot of Lightning Experience, but new features (and new base components) target LWC first.

**Follow-up:** *"Is Aura deprecated?"* No official retirement has been announced as of October 2026. Salesforce's position is "LWC for new development; Aura remains supported." Some specific Aura pieces are deprecated (see Q15, Q37, Q60).

### Q2. What files make up an Aura component bundle? — [Basic]

A bundle is a folder named after the component. Only the `.cmp` file is required.

| File | Name pattern | Purpose |
|---|---|---|
| Component | `myCmp.cmp` | Markup: attributes, handlers, child components, HTML |
| Controller | `myCmpController.js` | Client-side action handlers (`{!c.doSomething}`) |
| Helper | `myCmpHelper.js` | Reusable JS functions shared by the controller and renderer |
| Style | `myCmp.css` | Component-scoped CSS (selectors start with `.THIS`) |
| Renderer | `myCmpRenderer.js` | Override `render`, `rerender`, `afterRender`, `unrender` |
| Design | `myCmp.design` | Exposes attributes to Lightning App Builder / Experience Builder |
| SVG | `myCmp.svg` | Custom icon shown in the App Builder palette |
| Documentation | `myCmp.auradoc` | Docs shown in the component reference |

An application bundle uses `.app`, and an event uses `.evt`. Tokens use `.tokens`, interfaces `.intf`.

**Follow-up:** *"What is the LWC equivalent?"* An LWC folder has `.html`, `.js`, `.js-meta.xml` (replaces most of `.design` and the interface list), optional `.css` and `.svg`. There is no helper or renderer: helpers become ordinary methods or imported modules, and the renderer becomes lifecycle hooks (`renderedCallback`).

### Q3. Why does Aura separate controller and helper? — [Intermediate]

- Controller functions are **action handlers** with a fixed signature `(component, event, helper)`. They are called from markup (`{!c.handleClick}`) and are not meant to call each other.
- Helper functions are **plain reusable functions**. The helper is a singleton shared by all instances of the component, so it should not hold instance state; pass `component` in.
- The renderer can only reach shared logic through the helper.

```javascript
// accountListController.js
({
    doInit: function (component, event, helper) {
        helper.loadAccounts(component);
    },
    handleRefresh: function (component, event, helper) {
        helper.loadAccounts(component);
    }
})
```

```javascript
// accountListHelper.js
({
    loadAccounts: function (component) {
        const action = component.get("c.getAccounts");
        action.setCallback(this, function (response) {
            if (response.getState() === "SUCCESS") {
                component.set("v.accounts", response.getReturnValue());
            }
        });
        $A.enqueueAction(action);
    }
})
```

**Follow-up:** *"Can one controller function call another?"* Not cleanly. Move the shared code to the helper.

### Q4. What is a renderer and when should you customise it? — [Advanced]

The renderer controls DOM creation. The four methods are:

| Method | When it runs | Must call |
|---|---|---|
| `render` | First render, returns DOM nodes | `this.superRender()` |
| `afterRender` | After the DOM is inserted | `this.superAfterRender()` |
| `rerender` | When data changes | `this.superRerender()` |
| `unrender` | When the component is destroyed | `this.superUnrender()` |

```javascript
// myCmpRenderer.js
({
    afterRender: function (component, helper) {
        this.superAfterRender();
        helper.initThirdPartyChart(component); // DOM now exists
    },
    unrender: function (component, helper) {
        helper.destroyChart(component);
        this.superUnrender();
    }
})
```

Salesforce recommends **not** customising renderers unless necessary. Most needs are met by the `init`, `render` and `change` events. Forgetting the `super*` call breaks rendering.

**Follow-up:** *"LWC equivalent?"* `renderedCallback()` for afterRender/rerender work and `disconnectedCallback()` for unrender cleanup.

### Q5. What is the design file used for? — [Basic]

It exposes attributes to builders so admins can configure the component.

```xml
<!-- myCmp.design -->
<design:component label="Account List">
    <design:attribute name="title" label="Title" description="Card title" />
    <design:attribute name="maxRows" label="Max rows" min="1" max="50" />
    <design:attribute name="mode" label="Mode" datasource="Compact,Full" />
    <sfdc:objects>
        <sfdc:object>Account</sfdc:object>
    </sfdc:objects>
</design:component>
```

`sfdc:objects` limits which record pages the component is offered on. The attribute must also exist in the `.cmp` with a supported type. In LWC the same thing is done with `<targetConfigs>` / `<property>` in `.js-meta.xml`.

### Q6. How does CSS work in Aura? — [Basic]

Every selector is prefixed with `.THIS`, which the framework replaces with a component-specific class so styles stay scoped (Aura does not use Shadow DOM).

```css
.THIS {                 /* the top-level element */
    padding: 0.5rem;
}
.THIS .title {          /* descendant */
    font-weight: bold;
}
.THIS.highlight {       /* top-level element that also has class "highlight" */
    background: #fef3c7;
}
```

You can also use design tokens (`token(myBrandColor)`) defined in a `.tokens` bundle, and SLDS classes. Because scoping is by class name, not Shadow DOM, styles from a parent can sometimes leak into an Aura child, which is a behavioural difference from LWC.

### Q7. What is the difference between an Aura component and an Aura application? — [Basic]

- A **component** (`.cmp`) is a reusable building block placed on pages, in other components, etc.
- An **application** (`.app`) is a top-level container with its own URL: `/c/myApp.app`. It is used for standalone apps, testing, and as the dependency container for **Lightning Out** (`extends="ltng:outApp"`).

You cannot drop an `.app` onto a Lightning page.

### Q8. What are the standard Aura namespaces you see in legacy code? — [Intermediate]

| Namespace | Examples | Status |
|---|---|---|
| `aura:` | `aura:component`, `aura:attribute`, `aura:if`, `aura:iteration`, `aura:handler`, `aura:method` | Core framework |
| `lightning:` | `lightning:button`, `lightning:datatable`, `lightning:recordEditForm`, `lightning:navigation`, `lightning:workspaceAPI` | Current base components |
| `force:` | `force:recordData`, `force:hasRecordId`, events `e.force:showToast`, `e.force:refreshView` | Platform services, still used |
| `ltng:` | `ltng:require`, `ltng:outApp` | Script loading and Lightning Out |
| `ui:` | `ui:inputText`, `ui:button`, `ui:outputText` | **(Deprecated)** - replace with `lightning:` |
| `forceCommunity:` | `forceCommunity:availableForAllPageTypes`, `forceCommunity:themeLayout` | Aura Experience Cloud sites |

**Interview tip:** If you inherit code with `ui:` components, say you would replace them with `lightning:` (or migrate the whole thing to LWC). The `ui:` namespace was deprecated years ago and is not maintained.

---

## 2. Attributes and Expressions

### Q9. How do you declare attributes and what types are supported? — [Basic]

```xml
<aura:component>
    <aura:attribute name="title"     type="String"    default="Accounts" />
    <aura:attribute name="count"     type="Integer"   default="0" />
    <aura:attribute name="isOpen"    type="Boolean"   default="false" />
    <aura:attribute name="accounts"  type="Account[]" />
    <aura:attribute name="acc"       type="Account"   default="{'sobjectType':'Account'}" />
    <aura:attribute name="config"    type="Map"       default="{}" />
    <aura:attribute name="items"     type="List"      default="[]" />
    <aura:attribute name="data"      type="Object" />
    <aura:attribute name="wrapper"   type="AccountWrapper" />  <!-- Apex class -->
    <aura:attribute name="body2"     type="Aura.Component[]" />
    <aura:attribute name="recordId"  type="Id" access="global" />
</aura:component>
```

Read/write in JS: `component.get("v.title")`, `component.set("v.title", "New")`. `v` is the value provider for attributes, `c` for the controller.

**Follow-up:** *"What does access='global' do?"* Makes the attribute visible outside the namespace (needed for managed packages). Default is `public`. Other values: `private`, `internal`.

### Q10. What is the difference between `{!v.x}` and `{#v.x}`? — [Basic]

| | Bound `{!v.x}` | Unbound `{#v.x}` |
|---|---|---|
| Type | Two-way data binding | One-time evaluation |
| Change tracking | Yes, framework creates change listeners | No |
| Child change flows to parent | Yes (when passed to a child attribute) | No |
| Re-renders on change | Yes | No |
| Performance | More overhead | Lighter |

```xml
<!-- parent.cmp -->
<aura:attribute name="parentName" type="String" default="Acme" />
<c:child childName="{!v.parentName}" />   <!-- child edits update parentName -->
<c:child childName="{#v.parentName}" />   <!-- child gets a copy; no sync either way -->
```

Note: inside a component's own markup, `{#v.x}` simply does not re-render when `x` changes.

**Follow-up:** *"How is this different in LWC?"* LWC is one-way: parent to child via `@api`, child to parent via events. Aura's two-way binding is convenient but makes data flow hard to trace, which is one reason LWC dropped it.

### Q11. Why can two-way binding cause bugs? — [Intermediate]

- A child silently mutates a value the parent owns; the source of a change is hard to find.
- Chains of bindings trigger extra `change` handlers and re-renders (performance).
- Objects and arrays are shared by reference, so `component.set("v.list", list)` on the same array may not fire change handlers as expected unless you set a new reference.

Use `{#...}` when the child should only read the initial value, and use events to report changes.

### Q12. What can you do inside an Aura expression? — [Intermediate]

Expressions support literals, operators and a fixed set of functions, not arbitrary JS.

```xml
<aura:if isTrue="{!and(v.isOpen, v.count > 0)}"> ... </aura:if>
<div class="{!v.isActive ? 'active' : 'inactive'}"></div>
<p>{!v.firstName + ' ' + v.lastName}</p>
<p>{!format($Label.c.Greeting, v.firstName)}</p>
<lightning:button disabled="{!empty(v.selected)}" />
<p>{!v.accounts.length} accounts</p>
```

Functions include `and`, `or`, `not`, `empty`, `equals`, `notequals`, `greaterthan`, `lessthan`, `format`, `join`, `add`, `concat`. You **cannot** call your own JS functions in an expression; compute the value in the controller and store it in an attribute. Global value providers: `$Label`, `$Browser`, `$Locale`, `$Resource`, `$ContentAsset`, `$SObjectType`.

**Follow-up:** *"LWC equivalent?"* LWC templates allow only property references; logic goes into getters (`get isEmpty() {...}`). Newer releases add complex template expressions in LWC (Verify current status).

### Q13. How do you iterate a list in Aura? — [Basic]

```xml
<aura:iteration items="{!v.accounts}" var="acc" indexVar="i">
    <p>{!i + 1}. {!acc.Name} - {!acc.Industry}</p>
</aura:iteration>
```

No `key` attribute is required (unlike LWC's `key` in `for:each`). For large lists use `lightning:datatable`. `aura:iteration` renders all items; performance suffers above a few hundred rows.

### Q14. What is `v.body` and what is a facet? — [Intermediate]

A facet is an attribute of type `Aura.Component[]`. `body` is the default facet: whatever you place between a component's tags.

```xml
<!-- card.cmp -->
<aura:component>
    <aura:attribute name="footer" type="Aura.Component[]" />
    <div class="card">
        {!v.body}
        <footer>{!v.footer}</footer>
    </div>
</aura:component>

<!-- usage -->
<c:card>
    <p>Main content goes into v.body</p>
    <aura:set attribute="footer">
        <lightning:button label="Save" />
    </aura:set>
</c:card>
```

LWC equivalent: default `<slot>` and named slots `<slot name="footer">`.

### Q15. How do you create components dynamically in Aura? — [Advanced]

```javascript
$A.createComponent(
    "lightning:button",
    { label: "Dynamic", onclick: component.getReference("c.handleClick") },
    function (newButton, status, errorMessage) {
        if (status === "SUCCESS") {
            const body = component.get("v.body");
            body.push(newButton);
            component.set("v.body", body);
        } else if (status === "INCOMPLETE") {
            console.error("No response from server or client is offline.");
        } else if (status === "ERROR") {
            console.error("Error: " + errorMessage);
        }
    }
);
```

`$A.createComponents` (plural) creates several at once. If the component definition is not already on the client, a server trip is needed, so declare an `<aura:dependency resource="markup://c:myCmp"/>` to preload it.

LWC equivalent: dynamic components with `<lwc:component lwc:is={ctor}>` and `import()` (GA since Winter '24; requires Lightning Web Security; Verify for your org).

---

## 3. Events: Component, Application, Propagation

### Q16. What are the types of events in Aura? — [Basic]

1. **Component events** - fired by a component, handled by the component itself or components in its **containment hierarchy** (parents/owners). Child-to-parent communication.
2. **Application events** - publish/subscribe; every component with a handler for that event receives it, regardless of position.
3. **System events** - fired by the framework: `init`, `render`, `change`, `destroy`, `aura:locationChange`, `aura:systemError`, etc.
4. **Standard platform events** (`force:`/`lightning:` events) - `force:showToast`, `force:refreshView`, `force:navigateToSObject`, `force:closeQuickAction`, handled by the Lightning Experience container.

### Q17. How do you create, fire and handle a component event? — [Basic]

```xml
<!-- c:SelectEvent.evt -->
<aura:event type="COMPONENT" description="Fired when a row is selected">
    <aura:attribute name="recordId" type="Id" />
</aura:event>
```

```xml
<!-- child.cmp -->
<aura:component>
    <aura:registerEvent name="onselect" type="c:SelectEvent" />
    <lightning:button label="Select" onclick="{!c.handleClick}" />
</aura:component>
```

```javascript
// childController.js
({
    handleClick: function (component, event, helper) {
        const evt = component.getEvent("onselect");   // use the registered name
        evt.setParams({ recordId: component.get("v.recordId") });
        evt.fire();
    }
})
```

```xml
<!-- parent.cmp: option 1 - attribute on the child tag -->
<c:child recordId="{!v.accId}" onselect="{!c.handleSelect}" />

<!-- option 2 - handler; name must match the registerEvent name -->
<aura:handler name="onselect" event="c:SelectEvent" action="{!c.handleSelect}" />
```

```javascript
// parentController.js
({
    handleSelect: function (component, event) {
        const id = event.getParam("recordId");
        component.set("v.selectedId", id);
    }
})
```

### Q18. How do you create, fire and handle an application event? — [Basic]

```xml
<!-- c:CartUpdated.evt -->
<aura:event type="APPLICATION">
    <aura:attribute name="itemCount" type="Integer" />
</aura:event>
```

```xml
<!-- publisher.cmp -->
<aura:registerEvent name="cartUpdated" type="c:CartUpdated" />
```

```javascript
// publisherController.js
const appEvent = $A.get("e.c:CartUpdated");
appEvent.setParams({ itemCount: 3 });
appEvent.fire();
```

```xml
<!-- subscriber.cmp (anywhere on the page) -->
<aura:handler event="c:CartUpdated" action="{!c.handleCart}" />
```

Note the differences: application events use `$A.get("e.namespace:EventName")` (not `component.getEvent`) and the handler has **no `name`** attribute.

### Q19. Component event vs application event: when do you use each? — [Intermediate]

| | Component event | Application event |
|---|---|---|
| Scope | Containment hierarchy | Everyone on the page with a handler |
| Fire | `component.getEvent("name")` | `$A.get("e.c:Evt")` |
| Handler | `<aura:handler name="..." event=...>` or tag attribute | `<aura:handler event=...>` (no name) |
| Phases | Capture, bubble | Capture, bubble, default |
| Coupling | Tight (parent knows child) | Loose |
| Best practice | **Default choice** | Only when components are unrelated |

Salesforce guidance: prefer component events. Application events are easy to overuse; they are global, hard to trace, and every handler on the page runs. For cross-DOM communication today, use **Lightning Message Service** (works across Aura, LWC and Visualforce).

### Q20. Explain event propagation (capture and bubble) in Aura. — [Intermediate]

For **component events**:
1. **Capture phase**: the event travels from the application root **down** to the source component. Handlers with `phase="capture"` run.
2. **Bubble phase**: the event travels from the source **up** to the root. Handlers with no phase or `phase="bubble"` run. This is the default.

For **application events**, there is a third phase:
3. **Default phase**: handlers that did not specify a phase run here, starting from the root. It can be cancelled with `event.preventDefault()`.

```xml
<aura:handler name="onselect" event="c:SelectEvent" action="{!c.captureIt}" phase="capture" />
```

Controls inside a handler:
- `event.stopPropagation()` - stop further propagation.
- `event.preventDefault()` - (application events) cancel the default phase.
- `event.pause()` / `event.resume()` - pause propagation, e.g. to wait for an async check, then resume.
- `event.getPhase()` - which phase is running.

**Follow-up:** *"Who receives a bubbling component event?"* Only components in the containment hierarchy, and only **owners** (the component whose markup created the child) handle it by default, not every DOM ancestor. Set `includeFacets="true"` on the handler to also receive events from components passed in as facets (`v.body`).

### Q21. What is the difference between `event.getSource()` and `event.getParam()`? — [Basic]

- `event.getSource()` returns the component that fired the event, for example the `lightning:button` that was clicked. You can then call `source.get("v.name")` or `source.get("v.value")`.
- `event.getParam("x")` reads a declared event attribute (custom events) or framework-provided params, e.g. `event.getParam("value")` on `lightning:input` change.

```javascript
handleClick: function (component, event) {
    const btn = event.getSource();
    const action = btn.get("v.name");   // e.g. name="approve"
}
```

### Q22. How do you fire standard events like toast, refresh and navigation? — [Basic]

```javascript
// Toast
const toast = $A.get("e.force:showToast");
toast.setParams({ title: "Saved", message: "Record saved.", type: "success" });
toast.fire();

// Refresh the record page (re-fetches standard components)
$A.get("e.force:refreshView").fire();

// Close a quick action modal
$A.get("e.force:closeQuickAction").fire();
```

```xml
<!-- Navigation: preferred over e.force:navigateTo* events -->
<lightning:navigation aura:id="nav" />
```

```javascript
component.find("nav").navigate({
    type: "standard__recordPage",
    attributes: { recordId: id, objectApiName: "Account", actionName: "view" }
});
```

`$A.get("e.force:...")` returns `undefined` outside Lightning Experience / the mobile app (e.g. in a standalone `.app` or Lightning Out). Always null-check.

**Follow-up:** *"Is `force:navigateToComponent` still OK?"* **(Deprecated)** Use `lightning:navigation` with a `standard__component` page reference and implement `lightning:isUrlAddressable` on the target.

### Q23. Can a component handle its own component event? — [Intermediate]

Yes. The source component is part of its containment hierarchy, so a handler in the same component with the matching `name` will run. This is occasionally used for internal decoupling but is uncommon.

### Q24. Why might a component event handler in a parent not fire? — [Intermediate]

Common reasons:
- The handler `name` does not match the `aura:registerEvent` `name` (it is the registered name, not the event file name).
- The event `type` in the handler does not match the `.evt`.
- The `.evt` is `type="APPLICATION"` but the code uses `component.getEvent` (or vice versa).
- The parent is not the **owner** of the child (the child was passed in as `v.body` by another component). Use `includeFacets="true"`.
- A capture-phase handler higher up called `stopPropagation()`.
- The event was fired before the parent's handler was set up (e.g. during child `init`).

### Q25. How do you pass data from an Aura component to an unrelated LWC? — [Advanced]

Use **Lightning Message Service**. Aura uses `<lightning:messageChannel>`; LWC uses `lightning/messageService`. Application events do not reach LWC, and LWC `CustomEvent`s do not reach unrelated Aura components. See `03-Migration-and-Comparison.md` for the full LMS example across Aura, LWC and Visualforce.

---

## 4. aura:method and Parent-Child Calls

### Q26. What is `aura:method` and how do you use it? — [Basic]

`aura:method` exposes a method on a component's public API so a **parent can call the child** directly (parent-to-child communication, the reverse of a component event).

```xml
<!-- child.cmp -->
<aura:component>
    <aura:method name="reset" action="{!c.doReset}" description="Clears the form">
        <aura:attribute name="keepName" type="Boolean" default="false" />
    </aura:method>
</aura:component>
```

```javascript
// childController.js
({
    doReset: function (component, event, helper) {
        const params = event.getParam("arguments");
        if (params && !params.keepName) {
            component.set("v.name", "");
        }
        component.set("v.amount", null);
        return true; // synchronous return value
    }
})
```

```xml
<!-- parent.cmp -->
<c:child aura:id="childForm" />
<lightning:button label="Reset" onclick="{!c.resetChild}" />
```

```javascript
// parentController.js
resetChild: function (component) {
    const ok = component.find("childForm").reset(true);
}
```

LWC equivalent: `@api` method on the child, called via `this.template.querySelector('c-child').reset()` or `lwc:ref`.

### Q27. How do you return a value from an asynchronous `aura:method`? — [Advanced]

Either pass a callback as an argument or return a Promise (Promises are supported).

```xml
<aura:method name="validate" action="{!c.doValidate}">
    <aura:attribute name="callback" type="Function" />
</aura:method>
```

```javascript
// child controller
doValidate: function (component, event, helper) {
    const cb = event.getParam("arguments").callback;
    const action = component.get("c.checkDuplicates");
    action.setParams({ name: component.get("v.name") });
    action.setCallback(this, function (response) {
        cb(response.getState() === "SUCCESS" && !response.getReturnValue());
    });
    $A.enqueueAction(action);
}

// parent controller
component.find("child").validate(function (isValid) {
    if (isValid) { /* proceed */ }
});
```

### Q28. When would you use `aura:method` instead of setting an attribute? — [Intermediate]

- When you need an **imperative action** (reset, validate, focus, refresh) rather than state.
- When you need a **return value**.
- Setting an attribute and reacting via a `change` handler works for state but is indirect and fires every time the value changes.

---

## 5. Calling Apex

### Q29. How do you call an Apex method from an Aura component? — [Basic]

```apex
public with sharing class AccountController {
    @AuraEnabled
    public static List<Account> getAccounts(String industry, Integer limitSize) {
        return [
            SELECT Id, Name, Industry
            FROM Account
            WHERE Industry = :industry
            WITH USER_MODE
            LIMIT :limitSize
        ];
    }
}
```

```xml
<aura:component controller="AccountController">
    <aura:attribute name="accounts" type="Account[]" />
    <aura:handler name="init" value="{!this}" action="{!c.doInit}" />
</aura:component>
```

```javascript
// helper
loadAccounts: function (component) {
    const action = component.get("c.getAccounts");          // c. = server controller here
    action.setParams({ industry: "Technology", limitSize: 20 }); // names must match Apex params
    action.setCallback(this, function (response) {
        const state = response.getState();
        if (state === "SUCCESS") {
            component.set("v.accounts", response.getReturnValue());
        } else if (state === "ERROR") {
            const errors = response.getError();
            const msg = (errors && errors[0] && errors[0].message) || "Unknown error";
            console.error(msg);
        } else if (state === "INCOMPLETE") {
            console.warn("Server unreachable / offline");
        }
    });
    $A.enqueueAction(action);
}
```

Rules: the Apex method must be `static` and `@AuraEnabled`; parameter names in `setParams` must match exactly; the component's `controller` attribute names the Apex class (one Apex controller per component).

**Follow-up:** *"In the same JS file, `c.` means two things?"* In markup, `{!c.doInit}` is the client controller. In JS, `component.get("c.getAccounts")` returns a server action. If a client and server method share a name, the client one wins in markup - avoid duplicate names.

### Q30. What are the possible states in an Apex action callback? — [Basic]

| State | Meaning |
|---|---|
| `SUCCESS` | Apex ran and returned |
| `ERROR` | Apex threw (or a framework error); use `response.getError()` |
| `INCOMPLETE` | No server response (offline, network) |
| `ABORTED` | The action was aborted (abortable actions) |
| `NEW` / `RUNNING` | Created / in flight (not seen in the callback) |

You can pass a third argument to `setCallback` to register for a specific state: `action.setCallback(this, cb, "ERROR")`.

### Q31. What does `$A.enqueueAction` actually do? — [Intermediate]

It **queues** the action; it does not send it immediately. At the end of the current event loop cycle, the framework batches all queued server actions into a **single XHR request** ("boxcarring"). The response is processed and callbacks are invoked asynchronously.

Consequences:
- Calls are asynchronous; never read the result on the next line.
- Multiple actions may share one request; one long Apex method can delay others in the same box. `action.setBackground()` sends it in a separate request so it does not block foreground actions.
- The order of callbacks is not guaranteed across separate requests; chain calls in the callback (or use Promises) if order matters.

### Q32. What is a storable action and what changed with `cacheable=true`? — [Intermediate]

A storable action caches its response in the client-side action cache. If the same action (same method, same params) runs again, the callback fires **immediately with the cached value**, then the framework refreshes from the server in the background and, if the data changed, **fires the callback a second time**.

```apex
@AuraEnabled(cacheable=true)
public static List<Account> getTopAccounts() { ... }
```

```javascript
const action = component.get("c.getTopAccounts");
action.setStorable();   // needed only for components with API version < 44.0
```

- From API version 44.0, marking the Apex method `@AuraEnabled(cacheable=true)` makes the action storable; calling `setStorable()` is no longer required.
- Cacheable methods must **not perform DML** (it throws at runtime).
- Write callbacks to be idempotent because they can run twice.

**Follow-up:** *"LWC?"* `@wire` requires `cacheable=true`. Imperative calls to cacheable methods also hit the cache; use `refreshApex` / `notifyRecordUpdateAvailable` to refresh.

### Q33. What is `$A.getCallback` and when is it required? — [Advanced]

Code that runs **outside the Aura lifecycle** (inside `setTimeout`, `setInterval`, a native Promise from a third-party library, a `window` event listener, a WebSocket handler) must be wrapped in `$A.getCallback()`. The wrapper puts the code back into the framework's lifecycle so that:
- `component.set()` triggers re-rendering properly,
- queued server actions are sent,
- errors are routed to the framework error handling.

```javascript
doInit: function (component) {
    window.setTimeout(
        $A.getCallback(function () {
            if (component.isValid()) {           // component may be destroyed by now
                component.set("v.message", "Loaded after 2s");
            }
        }),
        2000
    );
}
```

Not needed inside `action.setCallback` (the framework already wraps it) or inside controller actions.

**Follow-up:** *"Why check `component.isValid()`?"* The user may have navigated away; setting attributes on a destroyed component throws.

### Q34. How do you call multiple Apex methods in sequence cleanly? — [Advanced]

Wrap actions in Promises in the helper. Use `$A.getCallback` around the `.then` handlers.

```javascript
// helper
callServer: function (component, method, params) {
    return new Promise($A.getCallback(function (resolve, reject) {
        const action = component.get(method);
        if (params) { action.setParams(params); }
        action.setCallback(this, function (response) {
            const state = response.getState();
            if (state === "SUCCESS") { resolve(response.getReturnValue()); }
            else { reject(response.getError()); }
        });
        $A.enqueueAction(action);
    }));
}
```

```javascript
// controller
helper.callServer(component, "c.getAccount", { accId: id })
    .then($A.getCallback(function (acc) {
        component.set("v.account", acc);
        return helper.callServer(component, "c.getContacts", { accId: acc.Id });
    }))
    .then($A.getCallback(function (contacts) {
        component.set("v.contacts", contacts);
    }))
    .catch($A.getCallback(function (errors) {
        helper.showError(errors);
    }));
```

### Q35. How should Apex expose errors to Aura? — [Intermediate]

Throw `AuraHandledException`. Other exceptions reach the client as a generic "internal server error"-style message (details hidden for security).

```apex
@AuraEnabled
public static void closeCase(Id caseId) {
    try {
        update new Case(Id = caseId, Status = 'Closed');
    } catch (DmlException e) {
        AuraHandledException ex = new AuraHandledException(e.getDmlMessage(0));
        ex.setMessage(e.getDmlMessage(0)); // makes the message visible in Apex tests too
        throw ex;
    }
}
```

Client: `response.getError()[0].message`. For DML errors with field details, `getError()[0].pageErrors` / `fieldErrors` may also be populated.

---

## 6. Conditional Rendering, Init and Lifecycle

### Q36. How does `aura:if` work? — [Basic]

```xml
<aura:if isTrue="{!v.isLoading}">
    <lightning:spinner alternativeText="Loading" />
    <aura:set attribute="else">
        <c:accountList accounts="{!v.accounts}" />
    </aura:set>
</aura:if>
```

`aura:if` creates **only** the components in the branch that is currently true. When the condition flips, the old branch's components are **destroyed** and the new branch is created and rendered.

### Q37. `aura:if` vs `aura:renderIf`? — [Intermediate]

| | `aura:if` | `aura:renderIf` |
|---|---|---|
| Creates components for both branches | No, lazily creates the true branch | Yes, creates both, renders one |
| Initial cost | Lower | Higher |
| Toggle cost | Higher (destroy/create) | Lower |
| Status | Recommended | **(Deprecated)** |

Use `aura:if`. For something toggled very frequently (e.g. a details panel), toggling a CSS class (`slds-hide`) with `$A.util.toggleClass` keeps the component alive and avoids re-creation.

```javascript
const panel = component.find("details");
$A.util.toggleClass(panel, "slds-hide");
```

LWC equivalent: `lwc:if` / `lwc:elseif` / `lwc:else` (the older `if:true`/`if:false` are discouraged).

### Q38. How do you run code when a component loads? — [Basic]

Register an `init` handler with `value="{!this}"`.

```xml
<aura:handler name="init" value="{!this}" action="{!c.doInit}" />
```

`init` fires after the component is constructed and its attributes are set, **before** it renders. Use it to call Apex and set initial attributes. Do not touch the DOM here; it does not exist yet.

**Follow-up:** *"What other system handlers are common?"*

```xml
<aura:handler name="change"  value="{!v.recordId}" action="{!c.onRecordChange}" />
<aura:handler name="render"  value="{!this}"       action="{!c.onRender}" />
<aura:handler name="destroy" value="{!this}"       action="{!c.onDestroy}" />
<aura:handler event="aura:locationChange"          action="{!c.onUrlChange}" />
```

`aura:doneRendering`, `aura:waiting` and `aura:doneWaiting` are **(Deprecated)**; use `render` for render work and your own loading attribute for spinners.

### Q39. Describe the Aura component lifecycle. — [Advanced]

1. **Definition load** - the client requests the component definition from the server if it is not cached (this is why the first load is slow).
2. **Instantiation** - the component and its facets/children are instantiated, attribute defaults and passed values are applied.
3. **`init`** - `init` handlers fire. Children are created as part of the parent's markup; do not rely on a specific parent/child `init` order in your code.
4. **Render** - the renderer's `render()` builds DOM; components are inserted into the page.
5. **`afterRender`** - renderer hook after DOM insertion (child before parent); then the `render` event fires.
6. **Rerender** - when attributes change (`component.set`), the framework marks the component dirty and runs `rerender()` at the end of the event loop cycle. `change` handlers fire when the specific attribute changes.
7. **Unrender / destroy** - `unrender()` and the `destroy` event when the component is removed (e.g. an `aura:if` flips or the user navigates).

**LWC mapping:** `init` ~ `constructor` + `connectedCallback`; `afterRender`/`render` event ~ `renderedCallback`; `destroy`/`unrender` ~ `disconnectedCallback`; `change` handler ~ `@api` setter or a getter.

### Q40. What is a `change` handler and what is a common pitfall? — [Intermediate]

It runs when an attribute value changes.

```xml
<aura:handler name="change" value="{!v.searchTerm}" action="{!c.onSearchChange}" />
```

```javascript
onSearchChange: function (component, event) {
    const oldVal = event.getParam("oldValue");
    const newVal = event.getParam("value");
}
```

Pitfalls:
- Setting the same attribute inside its own change handler causes an **infinite loop**.
- Mutating an object/array in place and calling `set` with the same reference may not be detected; set a new copy.
- Fires on every keystroke when bound to an input; debounce with `setTimeout` + `$A.getCallback`.

### Q41. How do you load an external JS library in Aura? — [Intermediate]

Upload it as a static resource and use `ltng:require`. Loading from a CDN is blocked by CSP.

```xml
<ltng:require scripts="{!$Resource.chartjs}"
              styles="{!$Resource.chartcss}"
              afterScriptsLoaded="{!c.onScriptsLoaded}" />
```

`afterScriptsLoaded` fires once scripts are loaded; it may fire before or after `init`/render, so check both conditions before drawing into the DOM. The library must be compatible with Locker/LWS. LWC equivalent: `loadScript`/`loadStyle` from `lightning/platformResourceLoader`.

### Q42. How do you find elements in Aura? — [Basic]

Use `aura:id` and `component.find()`.

```xml
<lightning:input aura:id="field" label="Name" required="true" />
<lightning:input aura:id="field" label="Email" type="email" />
```

```javascript
// find returns one component, an array (duplicate ids), or undefined
const fields = [].concat(component.find("field") || []);
const allValid = fields.reduce(function (valid, f) {
    f.reportValidity();
    return valid && f.checkValidity();
}, true);
```

`component.find` only searches within the component's own markup (not inside child components). For raw DOM you can use `component.find("x").getElement()` on HTML elements, or `component.getElement()`, but direct DOM manipulation is discouraged.

---

## 7. Lightning Data Service: force:recordData

### Q43. What is `force:recordData` and why use it? — [Intermediate]

It is the Aura entry point to **Lightning Data Service (LDS)**: load, create, edit and delete a single record without Apex. Benefits: shared client cache across all Aura and LWC components on the page, FLS and sharing enforced, automatic notification to other components when the record changes, no Apex tests to write.

```xml
<aura:component implements="force:hasRecordId,flexipage:availableForRecordHome">
    <aura:attribute name="record"       type="Object" />
    <aura:attribute name="simpleRecord" type="Object" />
    <aura:attribute name="recordError"  type="String" />

    <force:recordData aura:id="recordLoader"
                      recordId="{!v.recordId}"
                      fields="Name,Industry,AnnualRevenue"
                      targetRecord="{!v.record}"
                      targetFields="{!v.simpleRecord}"
                      targetError="{!v.recordError}"
                      mode="EDIT"
                      recordUpdated="{!c.handleRecordUpdated}" />

    <lightning:input label="Name" value="{!v.simpleRecord.Name}" />
    <lightning:button label="Save" onclick="{!c.save}" />
</aura:component>
```

```javascript
save: function (component) {
    component.find("recordLoader").saveRecord(function (saveResult) {
        if (saveResult.state === "SUCCESS" || saveResult.state === "DRAFT") {
            $A.get("e.force:showToast").setParams({ type: "success", message: "Saved" }).fire();
        } else if (saveResult.state === "ERROR") {
            console.error(JSON.stringify(saveResult.error));
        }
    });
},
handleRecordUpdated: function (component, event) {
    const changeType = event.getParams().changeType; // LOADED, CHANGED, REMOVED, ERROR
}
```

Other methods: `getNewRecord(objectApiName, recordTypeId, skipCache, callback)`, `deleteRecord(callback)`, `reloadRecord(skipCache, callback)`.

### Q44. `fields` vs `layoutType`, `targetRecord` vs `targetFields`? — [Intermediate]

- `fields="Name,Industry"` loads specific fields (preferred; explicit and efficient). `layoutType="FULL"` or `"COMPACT"` loads all fields on the layout.
- `targetFields` is a simplified object (`v.simpleRecord.Name`). `targetRecord` is the full LDS record structure (`v.record.fields.Name.value`). Most code uses `targetFields`.
- `mode="VIEW"` (default) vs `"EDIT"` (required for `saveRecord`).

**Follow-up:** *"Old name?"* `force:recordPreview` was the beta name; it is **(Deprecated)**. Use `force:recordData`.

### Q45. When do you still need Apex instead of LDS? — [Intermediate]

- Lists of records / queries (LDS `force:recordData` handles one record).
- Multiple objects in one transaction, complex validation or business logic.
- Objects LDS does not support (some setup/standard objects).
- Aggregate queries, callouts, sharing/permission-elevated operations.

For forms, `lightning:recordEditForm` / `lightning:recordViewForm` / `lightning:recordForm` are also built on LDS and are often simpler than `force:recordData`.

---

## 8. Interfaces and Where Aura Can Run

### Q46. What are the common Aura interfaces and what do they do? — [Basic]

| Interface | Purpose |
|---|---|
| `flexipage:availableForAllPageTypes` | Available in Lightning App Builder on app, home, record pages and the **utility bar** |
| `flexipage:availableForRecordHome` | Available on record pages only |
| `force:appHostable` | Can be used as a Lightning component **tab** and in the mobile app navigation |
| `force:hasRecordId` | Gets `v.recordId` of the current record (record page, quick action) |
| `force:hasSObjectName` | Gets `v.sObjectName` (object API name) |
| `force:lightningQuickAction` | Usable as a quick action, rendered inside the standard modal with header and Cancel |
| `force:lightningQuickActionWithoutHeader` | Quick action without the standard header/footer (you build your own) |
| `lightning:actionOverride` | Can override standard actions (New, Edit, View, Tab) on an object |
| `lightning:isUrlAddressable` | Can be navigated to by URL (`/lightning/cmp/c__myCmp?c__param=1`) |
| `lightning:availableForFlowScreens` | Usable as a Flow screen component |
| `lightning:availableForFlowActions` | Usable as a Flow local action |
| `forceCommunity:availableForAllPageTypes` | Available in Experience Builder (Aura sites) |
| `lightning:homeTemplate`, `lightning:recordHomeTemplate`, `lightning:appHomeTemplate` | Custom page templates |
| `lightning:backgroundUtilityItem` | Runs in the utility bar with no UI (background) |
| `clients:availableForMailAppAppPage`, `clients:hasItemContext` | Outlook/Gmail integration pages |
| `ltng:allowGuestAccess` | Lightning Out app can be used by unauthenticated users |

You implement several at once:

```xml
<aura:component implements="flexipage:availableForRecordHome,force:hasRecordId,force:lightningQuickAction"
                access="global">
```

LWC equivalent: `<targets>` in `.js-meta.xml` (`lightning__RecordPage`, `lightning__AppPage`, `lightning__HomePage`, `lightning__UtilityBar`, `lightning__Tab`, `lightning__RecordAction`, `lightning__FlowScreen`, `lightningCommunity__Page`, `lightning__UrlAddressable` etc.) and `@api recordId` / `@api objectApiName`.

### Q47. Why might `recordId` be undefined in a component? — [Intermediate]

- The component does not implement `force:hasRecordId` (Aura) / does not declare `@api recordId` (LWC).
- It is placed on an app or home page (no record context).
- It is a **nested** child: only the top-level component placed on the page gets `recordId`; pass it down explicitly.
- It is inside a Lightning Out / VF context where you must pass it yourself.
- Reading it too early in some contexts (in LWC screen quick actions, `recordId` arrives after `connectedCallback`; use a setter).

### Q48. How do you build a quick action in Aura vs LWC today? — [Intermediate]

Aura: implement `force:lightningQuickAction` (or `...WithoutHeader`), create an object-specific action of type "Lightning Component", close with `$A.get("e.force:closeQuickAction").fire()`.

LWC (since Summer '21): target `lightning__RecordAction` with `actionType` `ScreenAction` (modal) or `Action` (headless with `@api invoke()`); close with `CloseActionScreenEvent` from `lightning/actions`.

You still see an **Aura wrapper around an LWC** in older orgs because LWC quick actions arrived late, and for contexts where LWC quick actions were not supported at first (mobile, some Experience/console contexts). Verify current support for your target context.

### Q49. How do you override the standard New button with a custom component? — [Intermediate]

Create an Aura component implementing `lightning:actionOverride` (plus `force:hasRecordId`/`force:hasSObjectName` as needed), and set it in Object Manager > Buttons, Links, and Actions > New > Lightning component override.

```xml
<aura:component implements="lightning:actionOverride,force:hasSObjectName,force:hasRecordId">
    <c:newAccountWizard objectApiName="{!v.sObjectName}" />
</aura:component>
```

As of my latest information, LWC cannot be selected **directly** as a standard action override, so an Aura wrapper hosting the LWC is the usual pattern. **(Verify)** in current release notes, as Salesforce has been closing these gaps.

---

## 9. Aura and LWC Interop

### Q50. How do you embed an LWC inside an Aura component? — [Basic]

Reference the LWC with the `c:` namespace and its **camelCase** name (in LWC markup it would be kebab-case `c-my-lwc`).

```xml
<!-- auraWrapper.cmp -->
<aura:component implements="flexipage:availableForRecordHome,force:hasRecordId">
    <c:accountSummary aura:id="summary"
                      recordId="{!v.recordId}"
                      onrecordselected="{!c.handleSelected}" />
    <lightning:button label="Refresh child" onclick="{!c.refreshChild}" />
</aura:component>
```

```javascript
// LWC accountSummary.js
import { LightningElement, api } from "lwc";
export default class AccountSummary extends LightningElement {
    @api recordId;
    @api refresh() { /* reload data */ }
    handleClick(e) {
        this.dispatchEvent(new CustomEvent("recordselected", {
            detail: { id: e.target.dataset.id }
        }));
    }
}
```

```javascript
// auraWrapperController.js
({
    handleSelected: function (component, event) {
        const id = event.getParam("id");        // detail properties become params
        component.set("v.selectedId", id);
    },
    refreshChild: function (component) {
        component.find("summary").refresh();     // call @api method
    }
})
```

- Aura passes data with attributes (bound to `@api` properties).
- LWC talks back with `CustomEvent`; Aura handles `on<eventname>`; `detail` properties are read with `event.getParam("propName")` (or `event.getParam("detail")` for a non-object detail, depending on shape; test it).
- Aura can call `@api` methods via `component.find()`.

### Q51. Why can't you put an Aura component inside an LWC? — [Intermediate]

- LWC templates are compiled to standard Custom Elements and only understand LWC components (`c-`, `lightning-`) and HTML. There is no Aura runtime inside an LWC to instantiate `<aura:component>` markup, resolve `v.`/`c.` value providers, or run Aura events.
- Aura is effectively a superset container: it knows how to host an LWC (the LWC runtime is a dependency of Aura), but not the reverse.
- Design intent: Salesforce wants migration to move **bottom-up** (leaf components first), so LWC never needs to depend on Aura.

**Follow-up:** *"So how do you migrate a tree?"* Start with leaf components, convert them to LWC, keep the Aura parent as a container, then convert upward until the top-level wrapper is removed (or kept only when Aura is still required, e.g. an action override).

### Q52. Can Aura and LWC share JavaScript code? — [Advanced]

Yes. Put shared logic in an **LWC service module** (an LWC folder with only a `.js` file that exports functions). LWC imports it with `import { fn } from 'c/utils'`. Aura can use it by adding it as a component with `aura:id` and calling exported functions:

```xml
<c:utils aura:id="utils" />
```

```javascript
const result = component.find("utils").formatCurrency(1000);
```

The reverse (LWC importing Aura helper code) is not possible.

### Q53. What should you watch for when an LWC is wrapped in Aura? — [Advanced]

- Aura bound expressions (`{!v.x}`) going into an `@api` property are **one-way** into the LWC; the LWC must not mutate `@api` values (they are read-only proxies) - fire an event instead.
- Events from LWC that should reach the Aura wrapper must be dispatched on the LWC host (default) with `bubbles` only if needed; Aura listens on the tag.
- CSS: the LWC is shadow-DOM encapsulated; Aura `.THIS` styles do not reach inside it.
- Each extra Aura layer adds framework overhead; keep wrappers thin.

---

## 10. Security: Locker Service and LWS

### Q54. What is Lightning Locker (Locker Service)? — [Intermediate]

A security architecture that isolates components by **namespace**:
- Wraps `window`, `document` and DOM elements in "secure" proxies (`SecureWindow`, `SecureDocument`, `SecureElement`).
- A component can access DOM only of components in its own namespace; it cannot reach into `lightning:` base component internals.
- Enforces **strict mode** JavaScript (`"use strict"`).
- Blocks or restricts unsafe APIs (`eval` in some contexts, certain global access).
- Works together with **CSP** (Content Security Policy) which blocks inline scripts and non-allow-listed external resources.

Common breakages it causes: third-party libraries that reach into `document` globally, `querySelector` across namespaces, and `instanceof` checks against unwrapped objects.

### Q55. What is Lightning Web Security (LWS) and how does it relate to Locker? — [Advanced]

LWS is the successor to Locker. Instead of proxy wrappers, it uses **JavaScript sandboxes (virtual environments per namespace)** and API distortions. Benefits: better compatibility with third-party libraries, better performance, and it enables cross-namespace imports and dynamic components.

- **LWC:** LWS is GA (Winter '23) and is the default for new orgs; existing orgs enable it in Session Settings.
- **Aura:** Salesforce extended LWS to Aura components (beta first; the Session Settings checkbox covers "Lightning web components and Aura components" in recent releases). **(Verify)** whether it is GA and on by default in your org/release before stating it as fact.

**Follow-up:** *"How do you test a library before switching?"* Use the LWS Console / Locker Console to evaluate code, then enable LWS in a sandbox and run regression tests.

### Q56. What other security rules apply to Aura? — [Intermediate]

- Apex `@AuraEnabled` methods are callable by **any user with access to the class**, regardless of which component calls them. Treat them like public API endpoints: enforce sharing (`with sharing`), CRUD/FLS (`WITH USER_MODE`, `Security.stripInaccessible`), and validate input.
- Grant Apex class access through profiles/permission sets (enforced since the 2020-2021 critical update).
- Avoid `aura:unescapedHtml` with user data (XSS risk).
- Do not put secrets in attributes or client JS.
- Guest users: Aura components in public Experience Cloud sites expose `@AuraEnabled` methods to guests if the guest profile has class access - lock down.

---

## 11. When Aura Is Still Needed (2026)

### Q57. In which cases do teams still need Aura today? — [Advanced]

Many historic gaps are now closed. Treat this list as "check before you answer"; Salesforce closes gaps every release.

| Use case | Aura needed? (as of my latest information) | Notes |
|---|---|---|
| Quick actions on record pages | **No** | LWC `lightning__RecordAction` since Summer '21 (mobile/Experience support came later; Verify) |
| Modals | **No** | `LightningModal` (Winter '23) replaces `lightning:overlayLibrary` `showCustomModal` |
| Alert/confirm/prompt | **No** | `LightningAlert`/`LightningConfirm`/`LightningPrompt` (Winter '23) |
| Utility bar item with UI | **No** | `lightning__UtilityBar` target |
| Utility bar API (open/minimise/set label) | **Mostly no** | `lightning/platformUtilityBarApi` for LWC added recently (Verify GA); older orgs use `lightning:utilityBarAPI` in Aura |
| Background utility item (no UI) | **Yes, likely** | `lightning:backgroundUtilityItem` is Aura-only as far as I know (Verify) |
| Console Workspace API (tabs/subtabs) | **Mostly no** | `lightning/platformWorkspaceApi` for LWC (beta then GA around 2024; Verify); legacy code uses `lightning:workspaceAPI` |
| Console Omni-Channel / Conversation toolkits | **Often yes** | `lightning:omniToolkitAPI`, `lightning:conversationToolkitAPI` are Aura; check for LWC equivalents in your release |
| Standard action overrides (New/Edit/View) | **Yes** (wrapper) | Aura `lightning:actionOverride` wrapping an LWC (Verify) |
| URL-addressable components | **Mostly no** | LWC `lightning__UrlAddressable` target (added 2024; Verify); legacy uses `lightning:isUrlAddressable` |
| Custom popovers | **Possibly** | `lightning:overlayLibrary` `showCustomPopover` has no direct LWC base equivalent (Verify) |
| Embedding a Flow in a component | **Mostly no** | `lightning-flow` base component for LWC (added around Winter '24; Verify) |
| Aura Experience Cloud site themes/layouts | **Yes** for Aura-based sites | `forceCommunity:themeLayout`; LWR sites use LWC |
| Lightning Out (component in VF/external app) | **Wrapper app** | Classic Lightning Out needs an Aura `.app` extending `ltng:outApp` even to host LWC; **Lightning Out 2.0** removes the Aura app (Verify GA) |
| Dynamic component creation | **No** | LWC `lwc:component lwc:is` |
| Global pub/sub | **No** | Lightning Message Service |
| List view buttons on custom components | **Workarounds** | LWC cannot be used directly as a list view button; teams use VF (`recordSetVar`) or Flow (Verify) |

**Interview answer template:** "For new work I default to LWC. I'd only reach for Aura where the platform still requires it - typically a thin wrapper for action overrides or Lightning Out, or a console API that has no LWC module in our release - and I'd keep the Aura layer thin and put the logic in an LWC."

### Q58. A team says "we have to use Aura because we need application events." Agree? — [Intermediate]

No. Application events are not a reason to use Aura. Use **Lightning Message Service** for cross-DOM communication between LWC, Aura and Visualforce, or a parent-mediated pattern / pub-sub module for components in the same tree.

### Q59. How would you debug an Aura component? — [Intermediate]

- Enable **Debug Mode** for the user (Setup > Debug Mode) so framework JS is unminified and errors are readable. Turn it off afterwards (it slows the page).
- Use the **Salesforce Lightning Inspector** Chrome extension: component tree, attribute values, event log, action (Apex) log, performance.
- `console.log` with `JSON.parse(JSON.stringify(proxyObj))` to read proxied values.
- Check `response.getError()` for Apex issues and debug logs on the server.
- Check browser console for Locker/LWS/CSP errors.

### Q60. Summarise the deprecated or legacy Aura features you should not use in new code. — [Intermediate]

| Item | Replacement |
|---|---|
| `ui:` namespace components | `lightning:` base components or LWC |
| `aura:renderIf` | `aura:if` (LWC: `lwc:if`) |
| `force:recordPreview` | `force:recordData` |
| `force:navigateToComponent` | `lightning:navigation` + `lightning:isUrlAddressable` |
| `aura:doneRendering`, `aura:waiting`, `aura:doneWaiting` | `render` handler, explicit loading attribute |
| `setStorable()` on API 44.0+ | `@AuraEnabled(cacheable=true)` |
| `lightning:notificationsLibrary` notices / `window.alert` | LWC `LightningAlert` / toasts |
| Application events for global messaging | Lightning Message Service |
| Lightning Locker | Lightning Web Security (Verify Aura GA) |
| Aura for new development in general | LWC |
