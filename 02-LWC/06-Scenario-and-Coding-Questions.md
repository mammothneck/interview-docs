# 06 - LWC Scenario and Coding Questions (Live-Coding Practice Set)

> Target: Salesforce Developer interviews (3+ years). These are the **basic, hands-on** problems that show up in live-coding rounds: "build a component that does X in 15 minutes."
> Difficulty tags: **🟢 Easy**, **🟡 Medium**, **🔴 Hard**.
> How to practice: read the **Problem**, close the answer, write the code in a scratch org or VS Code, then compare. Say your reasoning out loud while you type; interviewers grade the narration as much as the code.
> Object, field, and class names (`AccountController`, `Account.Industry`, etc.) are examples. Swap in your own.

## Table of Contents

1. [Component Communication](#1-component-communication) - Q1-Q6
2. [Calling Apex](#2-calling-apex) - Q7-Q10
3. [Datatable and refreshApex](#3-datatable-and-refreshapex) - Q11-Q13
4. [Lightning Data Service (Forms and getRecord)](#4-lightning-data-service-forms-and-getrecord) - Q14-Q17
5. [Template Basics: State, Lists, Conditions, Getters](#5-template-basics-state-lists-conditions-getters) - Q18-Q24
6. [Toasts and Navigation](#6-toasts-and-navigation) - Q25-Q28
7. [Advanced (optional)](#7-advanced-optional) - A1-A3

**Quick reference: the imports you will type most**

```javascript
import { LightningElement, api, wire, track } from 'lwc';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';
import { refreshApex } from '@salesforce/apex';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/Account.Name';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { publish, subscribe, unsubscribe, MessageContext } from 'lightning/messageService';
import RECORD_SELECTED from '@salesforce/messageChannel/Record_Selected__c';
```

---

## 1. Component Communication

### Q1. Pass data from a parent to a child using an `@api` property. — 🟢 Easy

**Problem:** A parent component holds a greeting and a user name. Show them inside a child component. When the parent changes the name, the child must update.

```html
<!-- parentGreeting.html -->
<template>
    <lightning-card title="Parent">
        <div class="slds-p-around_medium">
            <lightning-input label="Name" value={userName} onchange={handleNameChange}></lightning-input>
            <c-child-greeting greeting="Hello" user-name={userName}></c-child-greeting>
        </div>
    </lightning-card>
</template>
```

```javascript
// parentGreeting.js
import { LightningElement } from 'lwc';

export default class ParentGreeting extends LightningElement {
    userName = 'Sakshi';

    handleNameChange(event) {
        this.userName = event.target.value;
    }
}
```

```html
<!-- childGreeting.html -->
<template>
    <p class="slds-text-heading_small">{greeting}, {userName}!</p>
</template>
```

```javascript
// childGreeting.js
import { LightningElement, api } from 'lwc';

export default class ChildGreeting extends LightningElement {
    @api greeting;
    @api userName;
}
```

**Explanation:**
- `@api` makes a property public, so the parent can set it as an attribute.
- In JS the property is camelCase (`userName`); in the parent's HTML it is kebab-case (`user-name`).
- `@api` properties are reactive: when the parent reassigns `userName`, the child re-renders.
- Data flows one way. The child should treat `@api` values as read-only.

**Follow-ups:**
1. *Can the child modify `this.userName`?* It should not. Reassigning an `@api` property inside the child is an anti-pattern (the parent owns it and will overwrite it on the next render). If the value is an object passed from the parent, it is read-only and mutating it throws an error. To "change" it, fire an event to the parent, or copy it into a private field.
2. *How do you run logic every time the parent sets the value?* Use a getter/setter pair: put `@api` on the getter, and in the setter store the value in a private field and run your logic (for example, uppercase it or recalculate something).

### Q2. Call a method on a child component from the parent (`@api` method). — 🟢 Easy

**Problem:** The child shows a counter. The parent has a "Reset child" button that resets the child's counter. Show both `lwc:ref` and `querySelector`.

```html
<!-- childCounter.html -->
<template>
    <p>Child count: {count}</p>
    <lightning-button label="+1" onclick={increment}></lightning-button>
</template>
```

```javascript
// childCounter.js
import { LightningElement, api } from 'lwc';

export default class ChildCounter extends LightningElement {
    count = 0;

    increment() {
        this.count++;
    }

    @api
    reset(startValue = 0) {
        this.count = startValue;
    }
}
```

```html
<!-- parentReset.html -->
<template>
    <lightning-card title="Parent">
        <div class="slds-p-around_medium">
            <c-child-counter lwc:ref="counter"></c-child-counter>
            <lightning-button label="Reset (lwc:ref)" onclick={handleResetRef}></lightning-button>
            <lightning-button label="Reset to 10 (querySelector)" onclick={handleResetQuery}></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// parentReset.js
import { LightningElement } from 'lwc';

export default class ParentReset extends LightningElement {
    handleResetRef() {
        // Option 1: lwc:ref (Spring '23+). No selector strings.
        this.refs.counter.reset();
    }

    handleResetQuery() {
        // Option 2: querySelector on the parent's own template
        const child = this.template.querySelector('c-child-counter');
        if (child) {
            child.reset(10);
        }
    }
}
```

**Explanation:**
- Decorating a method with `@api` exposes it on the child's element, so the parent can call it like `element.reset()`.
- `this.refs.counter` returns the element marked `lwc:ref="counter"`. `this.template.querySelector` finds it by tag name, class, or `data-*` attribute.
- Both only work after the child has rendered: in event handlers or `renderedCallback`, not in `constructor` or `connectedCallback`.

**Follow-ups:**
1. *Can you use `lwc:ref` inside `for:each`?* No. `lwc:ref` is not allowed inside `for:each` or `iterator`. For a list of children, use `this.template.querySelectorAll('c-child-counter')` and loop, or tag each with a `data-id`.
2. *When would you choose an `@api` method over an `@api` property?* Use a property for state the child should render (data). Use a method for one-time commands (reset, focus, validate, refresh) where there is no lasting state to pass.

### Q3. Send data from a child to its parent with a `CustomEvent`. — 🟢 Easy

**Problem:** The child has a list of fruit buttons. When a user clicks one, the parent must display the selected fruit.

```html
<!-- fruitPicker.html (child) -->
<template>
    <template for:each={fruits} for:item="fruit">
        <lightning-button key={fruit} label={fruit} data-name={fruit} onclick={handleClick}
            class="slds-m-right_x-small"></lightning-button>
    </template>
</template>
```

```javascript
// fruitPicker.js
import { LightningElement } from 'lwc';

export default class FruitPicker extends LightningElement {
    fruits = ['Apple', 'Mango', 'Banana'];

    handleClick(event) {
        const name = event.target.dataset.name;
        // Event names: lowercase, no hyphens, no "on" prefix
        this.dispatchEvent(new CustomEvent('fruitselect', {
            detail: { name, selectedAt: new Date().toISOString() }
        }));
    }
}
```

```html
<!-- fruitParent.html -->
<template>
    <lightning-card title="Pick a fruit">
        <div class="slds-p-around_medium">
            <c-fruit-picker onfruitselect={handleFruitSelect}></c-fruit-picker>
            <p class="slds-m-top_small">Selected: {selectedFruit}</p>
        </div>
    </lightning-card>
</template>
```

```javascript
// fruitParent.js
import { LightningElement } from 'lwc';

export default class FruitParent extends LightningElement {
    selectedFruit = 'None';

    handleFruitSelect(event) {
        this.selectedFruit = event.detail.name;
    }
}
```

**Explanation:**
- The child creates a `CustomEvent` and puts its payload in `detail`. The parent listens with `on` + event name (`onfruitselect`).
- Event names must be lowercase with no spaces or hyphens. Do not start them with `on`.
- By default the event does not bubble and is not composed, so only the direct parent can listen. That is the safest default.
- `data-name` plus `event.target.dataset.name` is the standard way to know which item was clicked.

**Follow-ups:**
1. *How do you listen to the event in JS instead of HTML?* In the parent: `this.template.querySelector('c-fruit-picker').addEventListener('fruitselect', this.handler)` in `renderedCallback` (guard so you only add it once). In the child itself: `this.addEventListener(...)`. The HTML `on...` attribute is simpler and cleans itself up.
2. *What do `bubbles: true` and `composed: true` do?* `bubbles` lets the event travel up the DOM. `composed` lets it cross shadow boundaries. With both `true` it can reach any ancestor, which leaks your component's internals, so use it only when you really need a grandparent to hear it. Also, pass primitives or a copied object in `detail`, because listeners can mutate objects you send.

### Q4. Two sibling components need to talk. Do it through the parent. — 🟡 Medium

**Problem:** `c-account-list` shows account names. When the user clicks one, `c-account-detail` (a sibling) shows the selected Id. Both live in one parent.

```html
<!-- accountWorkspace.html (parent) -->
<template>
    <div class="slds-grid slds-gutters">
        <div class="slds-col">
            <c-account-list onaccountselect={handleSelect}></c-account-list>
        </div>
        <div class="slds-col">
            <c-account-detail account-id={selectedId}></c-account-detail>
        </div>
    </div>
</template>
```

```javascript
// accountWorkspace.js
import { LightningElement } from 'lwc';

export default class AccountWorkspace extends LightningElement {
    selectedId;

    handleSelect(event) {
        this.selectedId = event.detail.accountId;
    }
}
```

```html
<!-- accountList.html (sibling 1) -->
<template>
    <ul class="slds-list_dotted">
        <template for:each={accounts} for:item="acc">
            <li key={acc.id}>
                <a data-id={acc.id} onclick={handleClick}>{acc.name}</a>
            </li>
        </template>
    </ul>
</template>
```

```javascript
// accountList.js
import { LightningElement } from 'lwc';

export default class AccountList extends LightningElement {
    accounts = [
        { id: '001A', name: 'Acme' },
        { id: '001B', name: 'Globex' }
    ];

    handleClick(event) {
        event.preventDefault();
        this.dispatchEvent(new CustomEvent('accountselect', {
            detail: { accountId: event.currentTarget.dataset.id }
        }));
    }
}
```

```html
<!-- accountDetail.html (sibling 2) -->
<template>
    <template lwc:if={accountId}>
        <p>Selected account Id: {accountId}</p>
    </template>
    <template lwc:else>
        <p>Select an account.</p>
    </template>
</template>
```

```javascript
// accountDetail.js
import { LightningElement, api } from 'lwc';

export default class AccountDetail extends LightningElement {
    @api accountId;
}
```

**Explanation:**
- Siblings cannot reach each other directly. The pattern is "events up, properties down": sibling 1 fires an event, the parent stores the value, and the parent passes it down to sibling 2 via `@api`.
- The parent is the single source of truth for `selectedId`.
- `event.currentTarget` is the element the handler is attached to, which is safer than `event.target` if the anchor ever has child elements.

**Follow-ups:**
1. *When does this pattern stop working?* When the components do not share a parent you control. For example, two separate components dropped on a Lightning page in App Builder, or an LWC and an Aura component/Visualforce page. Then use Lightning Message Service (Q5).
2. *How would sibling 2 react to every change, for example to load data?* Make `accountId` a getter/setter and trigger the load in the setter, or (better) use it as a reactive wire parameter: `@wire(getRecord, { recordId: '$accountId', fields })`.

### Q5. Sibling communication with Lightning Message Service (LMS). — 🟡 Medium

**Problem:** Two independent components on the same Lightning record page: a publisher with a button, and a subscriber that shows the last selected record Id. They do not share a parent. Include the message channel.

**Step 1: The message channel** (`force-app/main/default/messageChannels/Record_Selected.messageChannel-meta.xml`)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<LightningMessageChannel xmlns="http://soap.sforce.com/2006/04/metadata">
    <masterLabel>Record Selected</masterLabel>
    <isExposed>true</isExposed>
    <description>Published when a user selects a record.</description>
    <lightningMessageFields>
        <fieldName>recordId</fieldName>
        <description>Id of the selected record</description>
    </lightningMessageFields>
    <lightningMessageFields>
        <fieldName>source</fieldName>
        <description>Name of the publishing component</description>
    </lightningMessageFields>
</LightningMessageChannel>
```

**Step 2: Publisher**

```html
<!-- recordPublisher.html -->
<template>
    <lightning-card title="Publisher">
        <div class="slds-p-around_medium">
            <lightning-button label="Send this record" onclick={handlePublish}></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// recordPublisher.js
import { LightningElement, api, wire } from 'lwc';
import { publish, MessageContext } from 'lightning/messageService';
import RECORD_SELECTED from '@salesforce/messageChannel/Record_Selected__c';

export default class RecordPublisher extends LightningElement {
    @api recordId;

    @wire(MessageContext)
    messageContext;

    handlePublish() {
        const payload = { recordId: this.recordId, source: 'recordPublisher' };
        publish(this.messageContext, RECORD_SELECTED, payload);
    }
}
```

**Step 3: Subscriber**

```html
<!-- recordSubscriber.html -->
<template>
    <lightning-card title="Subscriber">
        <p class="slds-p-around_medium">Last received: {receivedId}</p>
    </lightning-card>
</template>
```

```javascript
// recordSubscriber.js
import { LightningElement, wire } from 'lwc';
import { subscribe, unsubscribe, MessageContext } from 'lightning/messageService';
import RECORD_SELECTED from '@salesforce/messageChannel/Record_Selected__c';

export default class RecordSubscriber extends LightningElement {
    receivedId = 'nothing yet';
    subscription = null;

    @wire(MessageContext)
    messageContext;

    connectedCallback() {
        if (!this.subscription) {
            this.subscription = subscribe(
                this.messageContext,
                RECORD_SELECTED,
                (message) => this.handleMessage(message)
            );
        }
    }

    disconnectedCallback() {
        unsubscribe(this.subscription);
        this.subscription = null;
    }

    handleMessage(message) {
        this.receivedId = message.recordId;
    }
}
```

**Step 4: Meta file** (same pattern for both components)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>62.0</apiVersion>
    <isExposed>true</isExposed>
    <targets>
        <target>lightning__RecordPage</target>
        <target>lightning__AppPage</target>
    </targets>
</LightningComponentBundle>
```

**Explanation:**
- The channel is metadata. You import it as `@salesforce/messageChannel/<DeveloperName>__c`.
- `@wire(MessageContext)` gives the context tied to this component's lifecycle. `publish` sends; `subscribe` returns a subscription you must keep and `unsubscribe` in `disconnectedCallback`.
- LMS works across the DOM tree: LWC, Aura, and Visualforce on the same Lightning page/app (including utility bar and console tabs).
- Use whatever `apiVersion` your org supports; the value above is an example.

**Follow-ups:**
1. *What is `APPLICATION_SCOPE`?* By default a subscriber only receives messages while it is in an active area (for example, the focused console tab). Pass `{ scope: APPLICATION_SCOPE }` as the 4th argument to `subscribe` to receive messages from anywhere in the app. Import it from `lightning/messageService`.
2. *LMS vs pub-sub module vs events?* Use events for parent/child. Use LMS for unrelated components on the same page. The old `pubsub` module was a sample workaround that only worked inside one page and is not supported; LMS replaced it. LMS is not for cross-tab or cross-user messaging (use Platform Events / `lightning/empApi` for server-driven updates).

### Q6. Render a list of child components from a parent's `for:each`. — 🟢 Easy

**Problem:** The parent has an array of contacts. Render one `c-contact-tile` per contact. When a tile's "Select" button is clicked, the parent shows which contact was selected.

```html
<!-- contactGallery.html (parent) -->
<template>
    <lightning-card title="Contacts">
        <div class="slds-p-around_medium">
            <template for:each={contacts} for:item="con">
                <c-contact-tile key={con.Id} contact={con} onselect={handleSelect}></c-contact-tile>
            </template>
            <p class="slds-m-top_small">Selected: {selectedName}</p>
        </div>
    </lightning-card>
</template>
```

```javascript
// contactGallery.js
import { LightningElement } from 'lwc';

export default class ContactGallery extends LightningElement {
    selectedName = 'None';
    contacts = [
        { Id: '003A', Name: 'Asha Rao', Email: 'asha@example.com' },
        { Id: '003B', Name: 'Ravi Kumar', Email: 'ravi@example.com' }
    ];

    handleSelect(event) {
        const con = this.contacts.find((c) => c.Id === event.detail);
        this.selectedName = con ? con.Name : 'None';
    }
}
```

```html
<!-- contactTile.html (child) -->
<template>
    <div class="slds-box slds-m-bottom_x-small">
        <p class="slds-text-title_bold">{contact.Name}</p>
        <p>{contact.Email}</p>
        <lightning-button label="Select" onclick={handleClick}></lightning-button>
    </div>
</template>
```

```javascript
// contactTile.js
import { LightningElement, api } from 'lwc';

export default class ContactTile extends LightningElement {
    @api contact;

    handleClick() {
        this.dispatchEvent(new CustomEvent('select', { detail: this.contact.Id }));
    }
}
```

**Explanation:**
- `key` goes on the element directly inside the `for:each` template (here the child tag) and must be unique and stable, such as a record Id. Never use the array index if the list can be reordered or filtered.
- Each child gets its own object via `contact={con}`. The child sends back just the Id; the parent looks up the full record. This keeps the parent as the owner of the data.
- The same handler serves every child because `event.detail` says which one fired.

**Follow-ups:**
1. *Why send the Id instead of the whole object?* Smaller payload, and the parent keeps one source of truth. If you pass objects in `detail`, the receiver might mutate them by accident.
2. *What if there are 2,000 contacts?* Do not render 2,000 child components. Paginate or use infinite loading (Apex `LIMIT`/`OFFSET` or a cursor), or use `lightning-datatable` with `enable-infinite-loading`.

---

## 2. Calling Apex

### Q7. Display a list of accounts using `@wire` with a cacheable Apex method. — 🟢 Easy

**Problem:** Show the 10 most recently created accounts. Handle loading and error states.

```apex
// AccountController.cls
public with sharing class AccountController {
    @AuraEnabled(cacheable=true)
    public static List<Account> getAccounts() {
        return [
            SELECT Id, Name, Industry
            FROM Account
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 10
        ];
    }
}
```

```html
<!-- accountListWire.html -->
<template>
    <lightning-card title="Recent Accounts" icon-name="standard:account">
        <div class="slds-p-around_medium">
            <template lwc:if={accounts.data}>
                <template for:each={accounts.data} for:item="acc">
                    <p key={acc.Id}>{acc.Name} - {acc.Industry}</p>
                </template>
            </template>
            <template lwc:elseif={accounts.error}>
                <p class="slds-text-color_error">{errorMessage}</p>
            </template>
            <template lwc:else>
                <lightning-spinner alternative-text="Loading" size="small"></lightning-spinner>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountListWire.js
import { LightningElement, wire } from 'lwc';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';

export default class AccountListWire extends LightningElement {
    @wire(getAccounts)
    accounts; // { data, error }

    get errorMessage() {
        const err = this.accounts.error;
        return err?.body?.message || 'Unknown error';
    }
}
```

**Explanation:**
- A wired Apex method must be `@AuraEnabled(cacheable=true)`. Cacheable methods are read-only: no DML.
- Wiring to a property gives `{ data, error }`. Before the response arrives, both are `undefined`, which is why the `lwc:else` shows the spinner.
- Results are cached on the client, so repeated loads are fast. To force a reload, use `refreshApex` (Q12).
- `with sharing` and `WITH USER_MODE` enforce record sharing, object, and field security for the current user.

**Follow-ups:**
1. *Wire to a property or a function?* A property is simplest. Wire to a function, `@wire(getAccounts) wiredAccounts({ data, error }) { ... }`, when you need to transform the data (for example, flatten `Owner.Name`) or set several fields.
2. *Can you call this method imperatively too?* Yes. A cacheable method can be called both ways. A non-cacheable method (for example, one that does DML) can only be called imperatively.

### Q8. Call Apex imperatively on a button click, with a spinner and error handling. — 🟢 Easy

**Problem:** A "Load Contacts" button fetches contacts for a given last name. Show a spinner during the call and an error message if it fails.

```apex
// ContactController.cls
public with sharing class ContactController {
    @AuraEnabled
    public static List<Contact> findByLastName(String lastName) {
        if (String.isBlank(lastName)) {
            throw new AuraHandledException('Last name is required.');
        }
        return [
            SELECT Id, FirstName, LastName, Email
            FROM Contact
            WHERE LastName = :lastName
            WITH USER_MODE
            LIMIT 50
        ];
    }
}
```

```html
<!-- contactLoader.html -->
<template>
    <lightning-card title="Contact Loader">
        <div class="slds-p-around_medium">
            <lightning-input label="Last name" value={lastName} onchange={handleChange}></lightning-input>
            <lightning-button label="Load Contacts" variant="brand" onclick={handleLoad}
                disabled={isLoading} class="slds-m-top_small"></lightning-button>

            <div class="slds-is-relative slds-m-top_small">
                <template lwc:if={isLoading}>
                    <lightning-spinner alternative-text="Loading"></lightning-spinner>
                </template>
                <template lwc:if={error}>
                    <p class="slds-text-color_error">{error}</p>
                </template>
                <template for:each={contacts} for:item="c">
                    <p key={c.Id}>{c.FirstName} {c.LastName} ({c.Email})</p>
                </template>
            </div>
        </div>
    </lightning-card>
</template>
```

```javascript
// contactLoader.js
import { LightningElement } from 'lwc';
import findByLastName from '@salesforce/apex/ContactController.findByLastName';

export default class ContactLoader extends LightningElement {
    lastName = '';
    contacts = [];
    isLoading = false;
    error;

    handleChange(event) {
        this.lastName = event.target.value;
    }

    async handleLoad() {
        this.isLoading = true;
        this.error = undefined;
        try {
            // Parameter names must match the Apex parameter names
            this.contacts = await findByLastName({ lastName: this.lastName });
        } catch (e) {
            this.contacts = [];
            this.error = e?.body?.message || 'Something went wrong.';
        } finally {
            this.isLoading = false;
        }
    }
}
```

**Explanation:**
- An imported Apex method returns a Promise. Pass parameters as one object whose keys match the Apex parameter names.
- The `try / catch / finally` pattern guarantees the spinner turns off whether the call succeeds or fails. The button is disabled while loading to block double clicks.
- `AuraHandledException` sends a clean message to the client in `error.body.message`. Other unhandled exceptions may show a generic message.
- `slds-is-relative` on the wrapper keeps the spinner inside that box instead of covering the whole page.

**Follow-ups:**
1. *Same thing with `.then()`?* `findByLastName({ lastName: this.lastName }).then((r) => { this.contacts = r; }).catch((e) => { this.error = e.body?.message; }).finally(() => { this.isLoading = false; });` Same behavior.
2. *What does an error object look like?* For Apex errors it is usually `{ body: { message, exceptionType, stackTrace }, status, statusText }`. For UI API (LDS) errors `body` can be an array, or contain `output.fieldErrors`. Many teams write a `reduceErrors(error)` helper that turns any shape into a list of strings.

### Q9. Use `@wire` with a reactive `$recordId` on a record page. — 🟡 Medium

**Problem:** On an Account record page, list the account's contacts. When the user navigates to another account, the list must reload automatically.

```apex
// ContactController.cls (add this method)
@AuraEnabled(cacheable=true)
public static List<Contact> getContactsByAccount(Id accountId) {
    return [
        SELECT Id, Name, Title, Email
        FROM Contact
        WHERE AccountId = :accountId
        WITH USER_MODE
        ORDER BY Name
    ];
}
```

```html
<!-- accountContacts.html -->
<template>
    <lightning-card title={cardTitle} icon-name="standard:contact">
        <div class="slds-p-around_medium">
            <template lwc:if={hasContacts}>
                <template for:each={contacts} for:item="c">
                    <p key={c.Id}>{c.Name} - {c.Title}</p>
                </template>
            </template>
            <template lwc:elseif={error}>
                <p class="slds-text-color_error">{error}</p>
            </template>
            <template lwc:else>
                <p>No contacts found.</p>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountContacts.js
import { LightningElement, api, wire } from 'lwc';
import getContactsByAccount from '@salesforce/apex/ContactController.getContactsByAccount';

export default class AccountContacts extends LightningElement {
    @api recordId; // set automatically on a record page
    contacts = [];
    error;

    @wire(getContactsByAccount, { accountId: '$recordId' })
    wiredContacts({ data, error }) {
        if (data) {
            this.contacts = data;
            this.error = undefined;
        } else if (error) {
            this.contacts = [];
            this.error = error.body?.message;
        }
    }

    get hasContacts() {
        return this.contacts.length > 0;
    }

    get cardTitle() {
        return `Contacts (${this.contacts.length})`;
    }
}
```

```xml
<!-- accountContacts.js-meta.xml -->
<?xml version="1.0" encoding="UTF-8"?>
<LightningComponentBundle xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>62.0</apiVersion>
    <isExposed>true</isExposed>
    <targets>
        <target>lightning__RecordPage</target>
    </targets>
    <targetConfigs>
        <targetConfig targets="lightning__RecordPage">
            <objects>
                <object>Account</object>
            </objects>
        </targetConfig>
    </targetConfigs>
</LightningComponentBundle>
```

**Explanation:**
- The `$` prefix makes the parameter reactive: whenever `this.recordId` changes, the wire service calls Apex again.
- The wire waits until all reactive parameters are defined, so it will not call Apex with `undefined` on first load.
- On a record page, the platform sets `@api recordId` (and `@api objectApiName` if declared). The meta file restricts the component to Account pages.

**Follow-ups:**
1. *Why is `'$recordId'` a string?* The wire config is evaluated once when the class is defined, before the property has a value. The string tells the wire service "read `this.recordId` and watch it." Without the `$` you would pass the literal text "recordId".
2. *Will the list refresh when a user adds a contact from the related list?* Not automatically. Apex wire results are cached and not tied to LDS. Call `refreshApex` after your own saves. For saves made elsewhere, consider `getRelatedListRecords` from `lightning/uiRelatedListApi`, which is LDS-managed and stays in sync with other LDS updates on the page.

### Q10. Build a debounced search box that calls Apex through a reactive wire. — 🟡 Medium

**Problem:** As the user types an account name, show matching accounts. Do not call Apex on every keystroke; wait 300 ms after the user stops typing.

```apex
// AccountController.cls (add this method)
@AuraEnabled(cacheable=true)
public static List<Account> searchAccounts(String searchKey) {
    // Bind variables are safe from SOQL injection; no escaping needed
    String likeKey = '%' + (searchKey == null ? '' : searchKey.trim()) + '%';
    return [
        SELECT Id, Name, Industry
        FROM Account
        WHERE Name LIKE :likeKey
        WITH USER_MODE
        ORDER BY Name
        LIMIT 20
    ];
}
```

```html
<!-- accountSearch.html -->
<template>
    <lightning-card title="Account Search" icon-name="standard:search">
        <div class="slds-p-around_medium">
            <lightning-input type="search" label="Search accounts" onchange={handleSearch}></lightning-input>
            <template lwc:if={accounts.data}>
                <template for:each={accounts.data} for:item="acc">
                    <p key={acc.Id}>{acc.Name}</p>
                </template>
            </template>
            <template lwc:if={accounts.error}>
                <p class="slds-text-color_error">Search failed.</p>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountSearch.js
import { LightningElement, wire } from 'lwc';
import searchAccounts from '@salesforce/apex/AccountController.searchAccounts';

const DELAY = 300;

export default class AccountSearch extends LightningElement {
    searchKey = '';
    delayTimeout;

    @wire(searchAccounts, { searchKey: '$searchKey' })
    accounts;

    handleSearch(event) {
        const value = event.target.value;
        clearTimeout(this.delayTimeout);
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this.delayTimeout = setTimeout(() => {
            this.searchKey = value;
        }, DELAY);
    }

    disconnectedCallback() {
        clearTimeout(this.delayTimeout);
    }
}
```

**Explanation:**
- Every keystroke clears the previous timer and starts a new one. Only the last value (after 300 ms of quiet) updates `searchKey`.
- Updating `searchKey` triggers the reactive wire, so there is no manual Apex call.
- Read `event.target.value` *before* `setTimeout`. Inside the callback, the event object is no longer reliable.
- The ESLint comment is needed because the LWC lint rules flag `setTimeout` by default.

**Follow-ups:**
1. *Debounce vs throttle?* Debounce waits until input stops, then runs once (search boxes). Throttle runs at most once per interval while events keep firing (scroll, resize).
2. *With an imperative call instead, how do you stop an older, slower response from overwriting a newer one?* Debouncing reduces calls but does not prevent races. Store the term when you send the request and ignore the response if it no longer matches the current term (or use a request counter). The reactive wire handles this for you because it only provisions the result for the current parameters.

---

## 3. Datatable and refreshApex

### Q11. Show Apex data in a `lightning-datatable`. — 🟡 Medium

**Problem:** Display opportunities in a table with Name, Stage, Amount (currency), Close Date (date), and the Account name. The Account name comes from a relationship field.

```apex
// OpportunityController.cls
public with sharing class OpportunityController {
    @AuraEnabled(cacheable=true)
    public static List<Opportunity> getOpenOpportunities() {
        return [
            SELECT Id, Name, StageName, Amount, CloseDate, Account.Name
            FROM Opportunity
            WHERE IsClosed = false
            WITH USER_MODE
            ORDER BY CloseDate
            LIMIT 100
        ];
    }
}
```

```html
<!-- oppTable.html -->
<template>
    <lightning-card title="Open Opportunities" icon-name="standard:opportunity">
        <template lwc:if={rows}>
            <lightning-datatable
                key-field="Id"
                data={rows}
                columns={columns}
                hide-checkbox-column>
            </lightning-datatable>
        </template>
        <template lwc:if={error}>
            <p class="slds-p-around_medium slds-text-color_error">{error}</p>
        </template>
    </lightning-card>
</template>
```

```javascript
// oppTable.js
import { LightningElement, wire } from 'lwc';
import getOpenOpportunities from '@salesforce/apex/OpportunityController.getOpenOpportunities';

const COLUMNS = [
    { label: 'Name', fieldName: 'Name' },
    { label: 'Account', fieldName: 'AccountName' },
    { label: 'Stage', fieldName: 'StageName' },
    { label: 'Amount', fieldName: 'Amount', type: 'currency' },
    {
        label: 'Close Date', fieldName: 'CloseDate', type: 'date',
        typeAttributes: { year: 'numeric', month: 'short', day: '2-digit' }
    }
];

export default class OppTable extends LightningElement {
    columns = COLUMNS;
    rows;
    error;

    @wire(getOpenOpportunities)
    wiredOpps({ data, error }) {
        if (data) {
            // Flatten relationship fields: the datatable cannot read "Account.Name"
            this.rows = data.map((opp) => ({
                ...opp,
                AccountName: opp.Account ? opp.Account.Name : ''
            }));
            this.error = undefined;
        } else if (error) {
            this.rows = undefined;
            this.error = error.body?.message;
        }
    }
}
```

**Explanation:**
- `key-field` must be a unique field (usually `Id`). `columns` maps labels to `fieldName`s and sets the `type` (`text`, `currency`, `date`, `url`, `email`, `number`, `boolean`, `action`, and so on).
- `fieldName` cannot use dot notation, so relationship fields like `Account.Name` must be flattened into a new property.
- Apex wire data is read-only (frozen). Use `map` with the spread operator to create new objects instead of editing the originals.

**Follow-ups:**
1. *How do you make the Name a clickable link to the record?* Add a computed `RecordLink: '/' + opp.Id` and a column `{ label: 'Name', fieldName: 'RecordLink', type: 'url', typeAttributes: { label: { fieldName: 'Name' }, target: '_self' } }`.
2. *How do you get the selected rows?* Remove `hide-checkbox-column` and handle `onrowselection`: `event.detail.selectedRows` is an array of the selected row objects. Or call `this.template.querySelector('lightning-datatable').getSelectedRows()`.

### Q12. Inline-edit a datatable, save through Apex, then `refreshApex`. — 🟡 Medium

**Problem:** Users edit contact Title and Phone directly in the table. On Save, update the records in Apex, show a toast, and reload the table with fresh data.

```apex
// ContactController.cls (add these methods)
@AuraEnabled(cacheable=true)
public static List<Contact> getContacts() {
    return [SELECT Id, Name, Title, Phone FROM Contact WITH USER_MODE ORDER BY Name LIMIT 50];
}

@AuraEnabled
public static void updateContacts(List<Contact> contacts) {
    try {
        update as user contacts;
    } catch (DmlException e) {
        throw new AuraHandledException(e.getDmlMessage(0));
    }
}
```

```html
<!-- contactEditTable.html -->
<template>
    <lightning-card title="Edit Contacts">
        <template lwc:if={contacts.data}>
            <lightning-datatable
                key-field="Id"
                data={contacts.data}
                columns={columns}
                draft-values={draftValues}
                onsave={handleSave}
                hide-checkbox-column>
            </lightning-datatable>
        </template>
    </lightning-card>
</template>
```

```javascript
// contactEditTable.js
import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getContacts from '@salesforce/apex/ContactController.getContacts';
import updateContacts from '@salesforce/apex/ContactController.updateContacts';

const COLUMNS = [
    { label: 'Name', fieldName: 'Name' },
    { label: 'Title', fieldName: 'Title', editable: true },
    { label: 'Phone', fieldName: 'Phone', type: 'phone', editable: true }
];

export default class ContactEditTable extends LightningElement {
    columns = COLUMNS;
    draftValues = [];

    @wire(getContacts)
    contacts; // keep the WHOLE wired result for refreshApex

    async handleSave(event) {
        // Each draft looks like { Id: '003...', Title: 'New title' }
        const records = event.detail.draftValues;
        try {
            await updateContacts({ contacts: records });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `${records.length} contact(s) updated`,
                variant: 'success'
            }));
            this.draftValues = []; // clears the yellow edited cells
            await refreshApex(this.contacts);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error updating contacts',
                message: error.body?.message,
                variant: 'error'
            }));
        }
    }
}
```

**Explanation:**
- `editable: true` on a column turns on inline edit. The datatable collects changes in `draft-values` and fires `onsave` with `event.detail.draftValues`, which contain the key field plus only the changed fields.
- The draft objects map directly to `List<Contact>` in Apex because they have `Id` and real field API names.
- `refreshApex` needs the exact object the wire provisioned. When wiring to a property, pass that property. When wiring to a function, save the full `result` (`this.wiredResult = result`) and pass that.
- Clearing `draftValues` removes the Save/Cancel bar after a successful save.

**Follow-ups:**
1. *Why doesn't the table update without `refreshApex`?* The wired Apex result is cached on the client. Your DML changed the server, but the wire has no reason to fetch again. `refreshApex` tells it to re-query and re-provision.
2. *Could you avoid Apex for the save?* Yes. Call `updateRecord({ fields })` from `lightning/uiRecordApi` for each draft (`Promise.all`). LDS updates its own cache, but you would still call `refreshApex` because the table's data comes from an Apex wire. Apex is better for many rows because it is a single transaction and a single round trip.

### Q13. Add row actions to a datatable: View (navigate) and Delete. — 🟡 Medium

**Problem:** Each row in an accounts table has a menu with "View" and "Delete". View opens the record page; Delete removes the record and refreshes the table.

```html
<!-- accountActionsTable.html -->
<template>
    <lightning-card title="Accounts">
        <template lwc:if={accounts.data}>
            <lightning-datatable
                key-field="Id"
                data={accounts.data}
                columns={columns}
                onrowaction={handleRowAction}
                hide-checkbox-column>
            </lightning-datatable>
        </template>
    </lightning-card>
</template>
```

```javascript
// accountActionsTable.js
import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { deleteRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';

const ACTIONS = [
    { label: 'View', name: 'view' },
    { label: 'Delete', name: 'delete' }
];

const COLUMNS = [
    { label: 'Name', fieldName: 'Name' },
    { label: 'Industry', fieldName: 'Industry' },
    { type: 'action', typeAttributes: { rowActions: ACTIONS } }
];

export default class AccountActionsTable extends NavigationMixin(LightningElement) {
    columns = COLUMNS;

    @wire(getAccounts)
    accounts;

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Account', actionName: 'view' }
            });
        } else if (actionName === 'delete') {
            this.deleteAccount(row.Id);
        }
    }

    async deleteAccount(recordId) {
        try {
            await deleteRecord(recordId);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Deleted', message: 'Account deleted', variant: 'success'
            }));
            await refreshApex(this.accounts);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Delete failed',
                message: error.body?.message || 'Unknown error',
                variant: 'error'
            }));
        }
    }
}
```

**Explanation:**
- A column with `type: 'action'` renders a dropdown per row. `onrowaction` gives `event.detail.action` (which item) and `event.detail.row` (the row's data).
- `deleteRecord` from `lightning/uiRecordApi` deletes through LDS with no Apex. It respects the user's permissions.
- The component extends `NavigationMixin(LightningElement)` so it can call `this[NavigationMixin.Navigate]`.

**Follow-ups:**
1. *How do you show different actions per row (for example, hide Delete for closed records)?* Set `rowActions` to a function `(row, doneCallback) => { ... doneCallback(actions); }` and build the list based on `row`.
2. *Should you confirm before delete?* Yes in real UIs. Use `LightningConfirm` from `lightning/confirm`: `const ok = await LightningConfirm.open({ message: 'Delete this account?', label: 'Confirm' });` and only delete when `ok` is true.

---

## 4. Lightning Data Service (Forms and getRecord)

### Q14. Show and edit a record with `lightning-record-form`. — 🟢 Easy

**Problem:** On an Account record page, show Name, Industry, and Phone in view mode with an Edit button. On a separate app page, show a form that creates a new Account.

```html
<!-- accountQuickForm.html -->
<template>
    <lightning-card title="Account (record-form)">
        <div class="slds-p-around_medium">
            <template lwc:if={recordId}>
                <!-- Edit existing record: view mode with pencil icons -->
                <lightning-record-form
                    record-id={recordId}
                    object-api-name={objectApiName}
                    fields={fields}
                    columns="2"
                    mode="view">
                </lightning-record-form>
            </template>
            <template lwc:else>
                <!-- No recordId: the form creates a new record -->
                <lightning-record-form
                    object-api-name="Account"
                    fields={fields}
                    onsuccess={handleSuccess}>
                </lightning-record-form>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountQuickForm.js
import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import NAME_FIELD from '@salesforce/schema/Account.Name';
import INDUSTRY_FIELD from '@salesforce/schema/Account.Industry';
import PHONE_FIELD from '@salesforce/schema/Account.Phone';

export default class AccountQuickForm extends LightningElement {
    @api recordId;
    @api objectApiName;
    fields = [NAME_FIELD, INDUSTRY_FIELD, PHONE_FIELD];

    handleSuccess(event) {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Account created',
            message: 'Record Id: ' + event.detail.id,
            variant: 'success'
        }));
    }
}
```

**Explanation:**
- `lightning-record-form` is the fastest way to view, edit, or create a record. It uses LDS: no Apex, field-level security and sharing are enforced, and the cache is shared with other components.
- `mode` can be `view` (with inline edit), `edit`, or `readonly`. Without `record-id`, it creates a record.
- Use `fields` for a specific list, or `layout-type="Full"` / `"Compact"` to use the page layout.
- Importing fields from `@salesforce/schema` makes the reference checked at deploy time, so a renamed field breaks the deploy instead of failing at runtime.

**Follow-ups:**
1. *When is `lightning-record-form` not enough?* When you need custom layout, custom validation before submit, default values, or to hide/show fields dynamically. Use `lightning-record-edit-form` (Q15).
2. *Does it support every object?* No. It only supports objects supported by the User Interface API. For example, Task and Event are not supported.

### Q15. Build a custom create form with `lightning-record-edit-form`. — 🟢 Easy

**Problem:** Create a Contact form with First Name, Last Name, and Email. Pre-fill Lead Source as "Web", force Last Name to be entered, and reset the form after a successful save.

```html
<!-- contactCreateForm.html -->
<template>
    <lightning-card title="New Contact">
        <div class="slds-p-around_medium">
            <lightning-record-edit-form
                object-api-name="Contact"
                onsubmit={handleSubmit}
                onsuccess={handleSuccess}
                onerror={handleError}>
                <lightning-messages></lightning-messages>
                <lightning-input-field field-name="FirstName"></lightning-input-field>
                <lightning-input-field field-name="LastName" required></lightning-input-field>
                <lightning-input-field field-name="Email"></lightning-input-field>
                <lightning-input-field field-name="LeadSource" value="Web"></lightning-input-field>
                <lightning-button type="submit" variant="brand" label="Save" class="slds-m-top_small"></lightning-button>
            </lightning-record-edit-form>
        </div>
    </lightning-card>
</template>
```

```javascript
// contactCreateForm.js
import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ContactCreateForm extends LightningElement {
    handleSubmit(event) {
        event.preventDefault(); // stop the default submit so we can adjust fields
        const fields = event.detail.fields;
        fields.Description = 'Created from LWC form';
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleSuccess(event) {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Contact created',
            message: 'Id: ' + event.detail.id,
            variant: 'success'
        }));
        // Reset every input field back to its initial value
        this.template.querySelectorAll('lightning-input-field').forEach((f) => f.reset());
    }

    handleError(event) {
        // lightning-messages already shows the error; log details for debugging
        console.error(JSON.stringify(event.detail));
    }
}
```

**Explanation:**
- `lightning-record-edit-form` gives you full control of layout. Each `lightning-input-field` renders the right input for the field type (picklist, lookup, date) and honors FLS.
- `onsubmit` with `preventDefault()` + `submit(fields)` is the pattern for changing or adding values before the save.
- `lightning-messages` shows server errors (validation rules, required fields) automatically.
- `value` on an input field sets a default; `reset()` returns each field to that initial value.

**Follow-ups:**
1. *How do you use it to edit an existing record?* Add `record-id={recordId}`. The fields load the current values, and `submit` updates instead of inserts.
2. *Can you use `lightning-input` (not `-field`) inside it?* It renders, but the form will not save its value because it is not bound to a field. Either use `lightning-input-field`, or read the `lightning-input` value in `onsubmit` and add it to `fields` yourself.

### Q16. Read field values with `getRecord` and `getFieldValue`. — 🟢 Easy

**Problem:** On an Account record page, show the account's Name, Annual Revenue, and the Owner's name, without Apex.

```html
<!-- accountSummary.html -->
<template>
    <lightning-card title="Account Summary">
        <div class="slds-p-around_medium">
            <template lwc:if={account.data}>
                <p><b>Name:</b> {name}</p>
                <p><b>Revenue:</b>
                    <lightning-formatted-number value={revenue} format-style="currency"></lightning-formatted-number>
                </p>
                <p><b>Owner:</b> {ownerName}</p>
            </template>
            <template lwc:elseif={account.error}>
                <p class="slds-text-color_error">Could not load the account.</p>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountSummary.js
import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/Account.Name';
import REVENUE_FIELD from '@salesforce/schema/Account.AnnualRevenue';
import OWNER_NAME_FIELD from '@salesforce/schema/Account.Owner.Name';

const FIELDS = [NAME_FIELD, REVENUE_FIELD, OWNER_NAME_FIELD];

export default class AccountSummary extends LightningElement {
    @api recordId;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    account;

    get name() {
        return getFieldValue(this.account.data, NAME_FIELD);
    }

    get revenue() {
        return getFieldValue(this.account.data, REVENUE_FIELD);
    }

    get ownerName() {
        return getFieldValue(this.account.data, OWNER_NAME_FIELD);
    }
}
```

**Explanation:**
- `getRecord` is an LDS wire adapter. It needs a reactive `recordId` and either `fields` or `layoutTypes`.
- The returned record has a nested shape: `data.fields.Name.value`. `getFieldValue(record, FIELD)` reads it safely, including relationship fields like `Owner.Name`.
- LDS caches the record and shares it. If the user edits the record in the standard detail panel, this component updates automatically.
- `getFieldDisplayValue` returns the formatted/translated value (for example, a picklist label or formatted currency).

**Follow-ups:**
1. *`fields` vs `optionalFields`?* If the user cannot see a field in `fields`, the whole wire returns an error. Fields in `optionalFields` are simply left out if inaccessible. Use `optionalFields` for anything that might be hidden by FLS.
2. *Why import fields instead of writing `'Account.Name'` strings?* Strings work but are not validated. Schema imports make Salesforce aware of the dependency, so the field cannot be deleted while the component uses it, and typos fail at deploy time.

### Q17. Insert a record through an Apex method from a custom form. — 🟡 Medium

**Problem:** A simple "Log a Case" form with Subject and Priority. On Submit, validate the inputs, call Apex to insert the Case, show a toast with the new Case Id, and clear the form.

```apex
// CaseController.cls
public with sharing class CaseController {
    @AuraEnabled
    public static Id createCase(String subject, String priority) {
        if (String.isBlank(subject)) {
            throw new AuraHandledException('Subject is required.');
        }
        Case c = new Case(Subject = subject, Priority = priority, Origin = 'Web');
        try {
            insert as user c;
        } catch (DmlException e) {
            throw new AuraHandledException(e.getDmlMessage(0));
        }
        return c.Id;
    }
}
```

```html
<!-- logCase.html -->
<template>
    <lightning-card title="Log a Case" icon-name="standard:case">
        <div class="slds-p-around_medium">
            <lightning-input label="Subject" name="subject" value={subject}
                onchange={handleChange} required></lightning-input>
            <lightning-combobox label="Priority" name="priority" value={priority}
                options={priorityOptions} onchange={handleChange}></lightning-combobox>
            <lightning-button label="Submit" variant="brand" onclick={handleSubmit}
                disabled={isSaving} class="slds-m-top_small"></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// logCase.js
import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createCase from '@salesforce/apex/CaseController.createCase';

export default class LogCase extends LightningElement {
    subject = '';
    priority = 'Medium';
    isSaving = false;

    priorityOptions = [
        { label: 'High', value: 'High' },
        { label: 'Medium', value: 'Medium' },
        { label: 'Low', value: 'Low' }
    ];

    handleChange(event) {
        // One handler for all inputs, using the "name" attribute
        this[event.target.name] = event.target.value;
    }

    async handleSubmit() {
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((valid, input) => input.reportValidity() && valid, true);
        if (!allValid) {
            return;
        }
        this.isSaving = true;
        try {
            const caseId = await createCase({ subject: this.subject, priority: this.priority });
            this.toast('Case created', `Case Id: ${caseId}`, 'success');
            this.subject = '';
            this.priority = 'Medium';
        } catch (error) {
            this.toast('Could not create case', error.body?.message, 'error');
        } finally {
            this.isSaving = false;
        }
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
```

**Explanation:**
- The Apex method is **not** `cacheable` because it does DML, so it must be called imperatively.
- `reportValidity()` shows the red error message on each invalid field and returns `false`. The `reduce` runs it on every input so all errors appear at once.
- The `name` attribute + `this[event.target.name]` trick lets one `onchange` handler update several fields.
- `insert as user` enforces CRUD/FLS for the running user; `AuraHandledException` passes a readable message back.

**Follow-ups:**
1. *Could you pass a whole sObject instead of separate parameters?* Yes: `createCase({ newCase: { sobjectType: 'Case', Subject: this.subject, Priority: this.priority } })` with an Apex parameter `Case newCase`. Separate primitive parameters are easier to validate and read in an interview.
2. *Why not use `lightning-record-edit-form` here?* You could, and for a plain insert it is simpler (no Apex, no test class). Choose Apex when the save needs server logic: creating related records in one transaction, calling out, or complex validation.

---

## 5. Template Basics: State, Lists, Conditions, Getters

### Q18. Build a counter with increment, decrement, and reset. — 🟢 Easy

**Problem:** Show a number with +, -, and Reset buttons. The count cannot go below 0, and the - button is disabled at 0.

```html
<!-- simpleCounter.html -->
<template>
    <lightning-card title="Counter">
        <div class="slds-p-around_medium slds-text-align_center">
            <p class="slds-text-heading_large">{count}</p>
            <lightning-button-group>
                <lightning-button label="-" onclick={decrement} disabled={isMin}></lightning-button>
                <lightning-button label="Reset" onclick={reset}></lightning-button>
                <lightning-button label="+" onclick={increment}></lightning-button>
            </lightning-button-group>
        </div>
    </lightning-card>
</template>
```

```javascript
// simpleCounter.js
import { LightningElement } from 'lwc';

export default class SimpleCounter extends LightningElement {
    count = 0;

    get isMin() {
        return this.count <= 0;
    }

    increment() {
        this.count++;
    }

    decrement() {
        if (this.count > 0) {
            this.count--;
        }
    }

    reset() {
        this.count = 0;
    }
}
```

**Explanation:**
- All class fields are reactive. Changing `count` re-renders the template; no decorator is needed for primitives.
- Templates cannot hold expressions like `{count <= 0}`, so a getter (`isMin`) computes the boolean.
- Handlers are referenced without parentheses: `onclick={increment}`.

**Follow-ups:**
1. *How would you let a parent set the starting value?* Add `@api startValue = 0;` and in `connectedCallback` set `this.count = this.startValue;`. Do not make `count` itself `@api`, because the child changes it.
2. *How do you pass a step size from App Builder?* Add `@api step = 1;` and in the meta file add a `targetConfig` with `<property name="step" type="Integer" default="1" label="Step"/>`.

### Q19. Build a todo list: add, complete, and delete items. — 🟡 Medium

**Problem:** An input and an "Add" button add todos. Each todo has a checkbox to mark it done (strike-through) and a delete icon. Show "x of y done".

```html
<!-- todoList.html -->
<template>
    <lightning-card title="Todo List">
        <div class="slds-p-around_medium">
            <div class="slds-grid slds-grid_vertical-align-end">
                <lightning-input class="slds-col" label="New task" value={newTask}
                    onchange={handleInput}></lightning-input>
                <lightning-button class="slds-m-left_small" label="Add" variant="brand"
                    onclick={addTodo} disabled={isAddDisabled}></lightning-button>
            </div>

            <p class="slds-m-vertical_small">{doneCount} of {todos.length} done</p>

            <template for:each={todos} for:item="todo">
                <div key={todo.id} class="slds-grid slds-grid_vertical-align-center slds-m-bottom_x-small">
                    <lightning-input type="checkbox" label={todo.text} checked={todo.done}
                        data-id={todo.id} onchange={toggleDone} class={todo.cssClass}></lightning-input>
                    <lightning-button-icon icon-name="utility:delete" alternative-text="Delete"
                        data-id={todo.id} onclick={deleteTodo} class="slds-m-left_small"></lightning-button-icon>
                </div>
            </template>
        </div>
    </lightning-card>
</template>
```

```css
/* todoList.css */
.done {
    text-decoration: line-through;
    opacity: 0.6;
}
```

```javascript
// todoList.js
import { LightningElement } from 'lwc';

export default class TodoList extends LightningElement {
    newTask = '';
    todos = [];
    nextId = 1;

    get isAddDisabled() {
        return !this.newTask.trim();
    }

    get doneCount() {
        return this.todos.filter((t) => t.done).length;
    }

    handleInput(event) {
        this.newTask = event.target.value;
    }

    addTodo() {
        const todo = { id: this.nextId++, text: this.newTask.trim(), done: false, cssClass: '' };
        this.todos = [...this.todos, todo]; // new array -> re-render
        this.newTask = '';
    }

    toggleDone(event) {
        const id = Number(event.target.dataset.id);
        const done = event.target.checked;
        this.todos = this.todos.map((t) =>
            t.id === id ? { ...t, done, cssClass: done ? 'done' : '' } : t
        );
    }

    deleteTodo(event) {
        const id = Number(event.currentTarget.dataset.id);
        this.todos = this.todos.filter((t) => t.id !== id);
    }
}
```

**Explanation:**
- The list is updated **immutably**: spread to add, `map` to update, `filter` to delete. Assigning a new array guarantees LWC sees the change. (Mutating with `push` on a plain field is not reliably tracked; you would need `@track`.)
- `data-id` values are strings, so convert with `Number()` before comparing to numeric ids.
- The CSS class is stored per item because templates cannot compute `{todo.done ? 'done' : ''}`.

**Follow-ups:**
1. *How do you keep todos after a page refresh?* For a personal scratch list, `localStorage` (wrapped in try/catch). For real data, save to a custom object via Apex or `createRecord` from `lightning/uiRecordApi`.
2. *Why not use the array index as the `key`?* After a delete, indexes shift, so LWC would match the wrong DOM nodes to items (for example, a checked checkbox jumping to another row). A stable `id` avoids that.

### Q20. Conditional rendering with `lwc:if`, `lwc:elseif`, and `lwc:else`. — 🟢 Easy

**Problem:** Show a status badge for a numeric score: 80+ is "Excellent" (green), 50-79 is "Average" (yellow), below 50 is "Needs work" (red). Also show a "No score yet" message when the score is empty.

```html
<!-- scoreBadge.html -->
<template>
    <lightning-input type="number" label="Score" value={score} onchange={handleChange}></lightning-input>

    <div class="slds-m-top_small">
        <template lwc:if={isEmpty}>
            <p>No score yet.</p>
        </template>
        <template lwc:elseif={isExcellent}>
            <lightning-badge label="Excellent" class="slds-theme_success"></lightning-badge>
        </template>
        <template lwc:elseif={isAverage}>
            <lightning-badge label="Average" class="slds-theme_warning"></lightning-badge>
        </template>
        <template lwc:else>
            <lightning-badge label="Needs work" class="slds-theme_error"></lightning-badge>
        </template>
    </div>
</template>
```

```javascript
// scoreBadge.js
import { LightningElement } from 'lwc';

export default class ScoreBadge extends LightningElement {
    score;

    handleChange(event) {
        this.score = event.target.value;
    }

    get numericScore() {
        return Number(this.score);
    }

    get isEmpty() {
        return this.score === undefined || this.score === null || this.score === '';
    }

    get isExcellent() {
        return this.numericScore >= 80;
    }

    get isAverage() {
        return this.numericScore >= 50;
    }
}
```

**Explanation:**
- `lwc:if`, `lwc:elseif`, and `lwc:else` must be on sibling `<template>` (or element) tags, one right after another. Only the first true branch renders.
- Conditions only accept a property or getter, not expressions, so each branch has a getter.
- Order matters: `isAverage` only checks `>= 50` because the `isExcellent` branch already caught 80+.
- `lightning-input type="number"` returns a string, so `numericScore` converts it once with `Number()`.

**Follow-ups:**
1. *`lwc:if` vs the old `if:true` / `if:false`?* `lwc:if` (Spring '23+) supports else-if/else chains and evaluates the getter once. `if:true`/`if:false` are legacy, cannot be chained, and Salesforce recommends the new directives.
2. *Does a false branch keep its DOM hidden or remove it?* Removed. Child components in the false branch are disconnected (`disconnectedCallback` runs) and re-created when the condition turns true. To keep state while hiding, toggle a CSS class like `slds-hide` instead.

### Q21. Render a list with `for:each` and a `key`, and mark the first and last items. — 🟢 Easy

**Problem:** Show a numbered list of products with prices. Highlight the first item as "Top pick" and put a divider under every item except the last.

```html
<!-- productList.html -->
<template>
    <lightning-card title="Products">
        <ul class="slds-p-around_medium">
            <!-- for:each: simple loop -->
            <template for:each={products} for:item="product" for:index="idx">
                <li key={product.id}>{product.name}: {product.price}</li>
            </template>
        </ul>

        <ul class="slds-p-around_medium">
            <!-- iterator: gives first/last/index -->
            <template iterator:it={products}>
                <li key={it.value.id} class={it.value.rowClass}>
                    <template lwc:if={it.first}>
                        <lightning-badge label="Top pick"></lightning-badge>
                    </template>
                    {it.value.name}
                    <template lwc:if={it.last}>
                        <span class="slds-text-color_weak"> (end of list)</span>
                    </template>
                </li>
            </template>
        </ul>
    </lightning-card>
</template>
```

```javascript
// productList.js
import { LightningElement } from 'lwc';

const RAW = [
    { id: 'p1', name: 'Laptop', price: 1200 },
    { id: 'p2', name: 'Monitor', price: 300 },
    { id: 'p3', name: 'Keyboard', price: 80 }
];

export default class ProductList extends LightningElement {
    products = RAW.map((p, i, arr) => ({
        ...p,
        rowClass: i < arr.length - 1 ? 'slds-border_bottom slds-p-vertical_x-small' : 'slds-p-vertical_x-small'
    }));
}
```

**Explanation:**
- `for:each` needs `for:item`, and optionally `for:index`. The first element inside the loop must have a `key`.
- `iterator:it` exposes `it.value`, `it.index`, `it.first`, and `it.last`, which is handy for "first/last" styling.
- `key` must be a string or number that is unique and stable (a record Id). LWC uses it to reuse DOM nodes efficiently when the list changes.

**Follow-ups:**
1. *What happens if you forget the `key`?* The compiler reports an error ("Elements within iterators must have a unique, computed key value"). It is not optional in LWC.
2. *How do you show the index starting at 1?* Templates cannot do `{idx + 1}`. Add a `position: i + 1` property in JS when you build the array.

### Q22. Use a getter to show a computed value. — 🟢 Easy

**Problem:** A cart has items with quantity and unit price. Show the subtotal, a 10% discount when the subtotal is over 500, and the final total, formatted as currency.

```html
<!-- cartSummary.html -->
<template>
    <lightning-card title="Cart">
        <div class="slds-p-around_medium">
            <template for:each={items} for:item="item">
                <p key={item.id}>{item.name} x {item.qty}</p>
            </template>
            <p>Subtotal: <lightning-formatted-number value={subtotal} format-style="currency" currency-code="USD"></lightning-formatted-number></p>
            <template lwc:if={hasDiscount}>
                <p class="slds-text-color_success">Discount: -<lightning-formatted-number value={discount} format-style="currency" currency-code="USD"></lightning-formatted-number></p>
            </template>
            <p class="slds-text-heading_small">Total: <lightning-formatted-number value={total} format-style="currency" currency-code="USD"></lightning-formatted-number></p>
            <lightning-button label="Add another monitor" onclick={addMonitor}></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// cartSummary.js
import { LightningElement } from 'lwc';

export default class CartSummary extends LightningElement {
    items = [
        { id: 1, name: 'Keyboard', qty: 2, price: 80 },
        { id: 2, name: 'Monitor', qty: 1, price: 300 }
    ];

    get subtotal() {
        return this.items.reduce((sum, i) => sum + i.qty * i.price, 0);
    }

    get hasDiscount() {
        return this.subtotal > 500;
    }

    get discount() {
        return this.hasDiscount ? this.subtotal * 0.1 : 0;
    }

    get total() {
        return this.subtotal - this.discount;
    }

    addMonitor() {
        this.items = this.items.map((i) => (i.id === 2 ? { ...i, qty: i.qty + 1 } : i));
    }
}
```

**Explanation:**
- A getter is recalculated each time the template renders, so `subtotal`, `discount`, and `total` are always in sync with `items`. No need to store them.
- Getters keep logic out of the template, which only supports simple property references.
- Formatting is done by `lightning-formatted-number`, which respects the user's locale.

**Follow-ups:**
1. *Is a getter re-run on every render a performance problem?* Not for cheap logic like this. For heavy work (sorting thousands of rows), compute once when the data changes and store it in a field.
2. *Getter vs setter?* A getter derives a value for display. A setter (usually on an `@api` property) runs code when someone assigns a value. You often pair them: `@api get value() {...} set value(v) {...}`.

### Q23. Two-way-style binding: keep an input and a preview in sync. — 🟢 Easy

**Problem:** A "profile card" with First Name, Last Name, and a "Subscribe" checkbox. A live preview below shows the full name in uppercase and the subscription status as the user types.

```html
<!-- profileBinding.html -->
<template>
    <lightning-card title="Profile">
        <div class="slds-p-around_medium">
            <lightning-input label="First name" name="firstName" value={firstName} onchange={handleChange}></lightning-input>
            <lightning-input label="Last name" name="lastName" value={lastName} onchange={handleChange}></lightning-input>
            <lightning-input type="checkbox" label="Subscribe" name="subscribed" checked={subscribed} onchange={handleChange}></lightning-input>
            <lightning-button label="Clear" onclick={handleClear} class="slds-m-top_small"></lightning-button>

            <div class="slds-box slds-m-top_small">
                <p>Preview: {fullName}</p>
                <p>Subscribed: {subscribedLabel}</p>
            </div>
        </div>
    </lightning-card>
</template>
```

```javascript
// profileBinding.js
import { LightningElement } from 'lwc';

export default class ProfileBinding extends LightningElement {
    firstName = '';
    lastName = '';
    subscribed = false;

    handleChange(event) {
        const { name, type, value, checked } = event.target;
        this[name] = type === 'checkbox' ? checked : value;
    }

    handleClear() {
        this.firstName = '';
        this.lastName = '';
        this.subscribed = false; // inputs update because value/checked are bound
    }

    get fullName() {
        return `${this.firstName} ${this.lastName}`.trim().toUpperCase() || '(empty)';
    }

    get subscribedLabel() {
        return this.subscribed ? 'Yes' : 'No';
    }
}
```

**Explanation:**
- LWC has one-way data binding. "Two-way" is done by hand: `value={field}` pushes JS to the input, and `onchange` pushes the input back to JS.
- `lightning-input` fires `change` as the user types, so the preview updates live. Checkboxes use `checked`, not `value`.
- Because the input's `value` is bound, the Clear button resets the UI just by resetting the fields.

**Follow-ups:**
1. *Why doesn't LWC have automatic two-way binding like Aura's `{!v.value}`?* One-way flow makes it obvious who changes the data and avoids hidden update loops. You opt in explicitly with a handler.
2. *`onchange` vs `oninput` vs `onblur`?* For `lightning-input`, `onchange` fires on each value change (each keystroke). Use `onblur` (or `oncommit` for some inputs) when you only want the final value, for example before running expensive validation.

### Q24. Toggle a section and switch CSS classes dynamically. — 🟢 Easy

**Problem:** A "Show details / Hide details" button toggles a details panel. The button label and icon change, and the panel gets a highlighted border when open.

```html
<!-- detailsToggle.html -->
<template>
    <lightning-card title="Order 1001">
        <div class="slds-p-around_medium">
            <lightning-button label={buttonLabel} icon-name={buttonIcon} onclick={toggle}></lightning-button>
            <div class={panelClass}>
                <template lwc:if={isOpen}>
                    <p>Ship to: 221B Baker Street</p>
                    <p>Items: 3</p>
                </template>
            </div>
        </div>
    </lightning-card>
</template>
```

```javascript
// detailsToggle.js
import { LightningElement } from 'lwc';

export default class DetailsToggle extends LightningElement {
    isOpen = false;

    toggle() {
        this.isOpen = !this.isOpen;
    }

    get buttonLabel() {
        return this.isOpen ? 'Hide details' : 'Show details';
    }

    get buttonIcon() {
        return this.isOpen ? 'utility:chevronup' : 'utility:chevrondown';
    }

    get panelClass() {
        return this.isOpen ? 'slds-box slds-theme_shade slds-m-top_small' : 'slds-m-top_small';
    }
}
```

**Explanation:**
- One boolean drives everything: the label, icon, class, and whether content renders. Getters translate the boolean into strings.
- Dynamic classes are just getters returning a class string. Templates cannot concatenate strings.
- `lwc:if` removes the content from the DOM when closed.

**Follow-ups:**
1. *How would you keep a child's state (for example, a half-filled form) while hidden?* Do not use `lwc:if`; keep it rendered and toggle `slds-hide` in the class getter.
2. *How do you make it accessible?* Add `aria-expanded={isOpen}` (as a string) on the button and `aria-controls` pointing to the panel, or use `lightning-accordion`, which handles this for you.

---

## 6. Toasts and Navigation

### Q25. Show success, error, warning, and info toasts. — 🟢 Easy

**Problem:** Build a component with four buttons that each show a different toast. The error toast should stay until the user closes it.

```html
<!-- toastDemo.html -->
<template>
    <lightning-card title="Toast Demo">
        <div class="slds-p-around_medium">
            <lightning-button label="Success" data-variant="success" onclick={showToast}></lightning-button>
            <lightning-button label="Error" data-variant="error" onclick={showToast}></lightning-button>
            <lightning-button label="Warning" data-variant="warning" onclick={showToast}></lightning-button>
            <lightning-button label="Info" data-variant="info" onclick={showToast}></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// toastDemo.js
import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ToastDemo extends LightningElement {
    showToast(event) {
        const variant = event.target.dataset.variant;
        this.dispatchEvent(new ShowToastEvent({
            title: variant.toUpperCase(),
            message: `This is a ${variant} message. See {0}.`,
            messageData: [{ url: 'https://help.salesforce.com', label: 'Help' }],
            variant,
            mode: variant === 'error' ? 'sticky' : 'dismissible'
        }));
    }
}
```

**Explanation:**
- `ShowToastEvent` is a standard event; you dispatch it from the component and the Lightning Experience container shows it.
- `variant`: `info` (default), `success`, `warning`, `error`. `mode`: `dismissible` (default; auto-closes and has a close button), `sticky` (stays until closed), `pester` (auto-closes, no close button).
- `messageData` fills `{0}`, `{1}` placeholders, and can include links.

**Follow-ups:**
1. *Where does `ShowToastEvent` not work?* It needs a container that handles it, such as Lightning Experience, the Salesforce mobile app, and Aura-based Experience Cloud sites. It does not show in Lightning Out or standalone apps. For LWR sites and newer usage, the `lightning/toast` module (`Toast.show({...}, this)`) is the alternative.
2. *How do you show an Apex error message in a toast?* `message: error.body?.message || 'Unknown error'` with `variant: 'error'`. For mixed error shapes, use a `reduceErrors` helper and join the messages.

### Q26. Navigate to a record page (view and edit) with `NavigationMixin`. — 🟢 Easy

**Problem:** Given a contact Id, add "View Contact" and "Edit Contact" buttons, plus a real link that supports open-in-new-tab.

```html
<!-- contactNav.html -->
<template>
    <lightning-card title="Contact Navigation">
        <div class="slds-p-around_medium">
            <lightning-button label="View Contact" onclick={viewRecord}></lightning-button>
            <lightning-button label="Edit Contact" onclick={editRecord} class="slds-m-left_x-small"></lightning-button>
            <p class="slds-m-top_small">
                <a href={recordUrl} onclick={viewRecord}>Open contact (link)</a>
            </p>
        </div>
    </lightning-card>
</template>
```

```javascript
// contactNav.js
import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class ContactNav extends NavigationMixin(LightningElement) {
    @api contactId = '003000000000001AAA'; // example Id
    recordUrl;

    get recordPageRef() {
        return {
            type: 'standard__recordPage',
            attributes: {
                recordId: this.contactId,
                objectApiName: 'Contact',
                actionName: 'view'
            }
        };
    }

    connectedCallback() {
        // Build a real URL so right-click / Ctrl+click work
        this[NavigationMixin.GenerateUrl](this.recordPageRef).then((url) => {
            this.recordUrl = url;
        });
    }

    viewRecord(event) {
        event.preventDefault(); // for the <a>: let the router navigate instead of a full page load
        this[NavigationMixin.Navigate](this.recordPageRef);
    }

    editRecord() {
        this[NavigationMixin.Navigate]({
            ...this.recordPageRef,
            attributes: { ...this.recordPageRef.attributes, actionName: 'edit' }
        });
    }
}
```

**Explanation:**
- Extend `NavigationMixin(LightningElement)`, then call `this[NavigationMixin.Navigate](pageReference)`. A page reference has a `type`, `attributes`, and optional `state`.
- `standard__recordPage` with `actionName` `view` or `edit` (the edit modal). `objectApiName` is optional but recommended.
- `GenerateUrl` returns a Promise with a URL, so you can render a real `href`. Never hard-code `/lightning/r/...` URLs; they differ between Lightning Experience, mobile, and Experience Cloud.

**Follow-ups:**
1. *How do you open the record in a new browser tab?* Generate the URL with `GenerateUrl`, then `window.open(url, '_blank')`. `Navigate` has a second argument, `replace` (true replaces the browser history entry); it does not open new tabs.
2. *How do you navigate to a related list?* `type: 'standard__recordRelationshipPage'`, `attributes: { recordId, objectApiName: 'Account', relationshipApiName: 'Contacts', actionName: 'view' }`.

### Q27. Navigate to an object's list view, a home page, and the "New record" page. — 🟢 Easy

**Problem:** Add three buttons: "All Accounts" (a specific list view), "Accounts Home", and "New Account" with Industry pre-filled.

```html
<!-- accountNavButtons.html -->
<template>
    <lightning-card title="Account Shortcuts">
        <div class="slds-p-around_medium">
            <lightning-button label="All Accounts" onclick={goToListView}></lightning-button>
            <lightning-button label="Accounts Home" onclick={goToHome} class="slds-m-left_x-small"></lightning-button>
            <lightning-button label="New Account" onclick={goToNew} class="slds-m-left_x-small"></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// accountNavButtons.js
import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';

export default class AccountNavButtons extends NavigationMixin(LightningElement) {
    goToListView() {
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: 'Account', actionName: 'list' },
            state: { filterName: 'AllAccounts' } // list view API name or Id; 'Recent' also works
        });
    }

    goToHome() {
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: 'Account', actionName: 'home' }
        });
    }

    goToNew() {
        const defaultValues = encodeDefaultFieldValues({ Industry: 'Technology' });
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: 'Account', actionName: 'new' },
            state: { defaultFieldValues: defaultValues }
        });
    }
}
```

**Explanation:**
- All three use `standard__objectPage`; only `actionName` changes: `list`, `home`, or `new`.
- For `list`, `state.filterName` picks the list view by its API name or Id. Without it, the user lands on their last-used list view.
- `encodeDefaultFieldValues` from `lightning/pageReferenceUtils` builds the encoded string for pre-filling fields on the New page.

**Follow-ups:**
1. *What other page reference types do you use often?* `standard__navItemPage` (a custom tab, attribute `apiName`), `standard__namedPage` (for example `home`), `standard__webPage` (an external URL), `standard__recordRelationshipPage` (related list), and `standard__component` (navigate to an LWC wrapped in an Aura component or exposed via `lightning__UrlAddressable`).
2. *How do you read URL state in the target component?* `@wire(CurrentPageReference) pageRef;` from `lightning/navigation`, then read `pageRef.state.c__myParam`. Custom state keys must be prefixed with `c__`.

### Q28. After creating a record, show a toast and navigate to the new record. — 🟡 Medium

**Problem:** A small "Quick Opportunity" form (Name, Close Date, Stage) creates the record with LDS (no Apex), shows a success toast, and opens the new record.

```html
<!-- quickOpportunity.html -->
<template>
    <lightning-card title="Quick Opportunity">
        <div class="slds-p-around_medium">
            <lightning-input label="Name" name="name" required onchange={handleChange}></lightning-input>
            <lightning-input type="date" label="Close Date" name="closeDate" required onchange={handleChange}></lightning-input>
            <lightning-combobox label="Stage" name="stage" value={stage} options={stageOptions}
                onchange={handleChange}></lightning-combobox>
            <lightning-button label="Create" variant="brand" onclick={handleCreate}
                disabled={isSaving} class="slds-m-top_small"></lightning-button>
        </div>
    </lightning-card>
</template>
```

```javascript
// quickOpportunity.js
import { LightningElement } from 'lwc';
import { createRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import NAME_FIELD from '@salesforce/schema/Opportunity.Name';
import CLOSE_DATE_FIELD from '@salesforce/schema/Opportunity.CloseDate';
import STAGE_FIELD from '@salesforce/schema/Opportunity.StageName';

export default class QuickOpportunity extends NavigationMixin(LightningElement) {
    name;
    closeDate;
    stage = 'Prospecting';
    isSaving = false;

    stageOptions = [
        { label: 'Prospecting', value: 'Prospecting' },
        { label: 'Qualification', value: 'Qualification' },
        { label: 'Closed Won', value: 'Closed Won' }
    ];

    handleChange(event) {
        this[event.target.name] = event.target.value;
    }

    async handleCreate() {
        const inputs = [...this.template.querySelectorAll('lightning-input, lightning-combobox')];
        if (!inputs.every((i) => i.reportValidity())) {
            return;
        }
        const fields = {
            [NAME_FIELD.fieldApiName]: this.name,
            [CLOSE_DATE_FIELD.fieldApiName]: this.closeDate,
            [STAGE_FIELD.fieldApiName]: this.stage
        };
        this.isSaving = true;
        try {
            const record = await createRecord({ apiName: OPPORTUNITY_OBJECT.objectApiName, fields });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Opportunity created', message: this.name, variant: 'success'
            }));
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: record.id, objectApiName: 'Opportunity', actionName: 'view' }
            });
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error creating opportunity',
                message: error.body?.message || 'Unknown error',
                variant: 'error'
            }));
        } finally {
            this.isSaving = false;
        }
    }
}
```

**Explanation:**
- `createRecord({ apiName, fields })` from `lightning/uiRecordApi` inserts through LDS and returns the new record; its Id is `record.id`.
- Using `NAME_FIELD.fieldApiName` and `OPPORTUNITY_OBJECT.objectApiName` keeps the code tied to schema imports instead of strings.
- The flow is: validate, save, toast, navigate. Errors show an error toast and keep the user on the form.
- `inputs.every(...)` stops at the first invalid input; use the `reduce` pattern from Q17 if you want every error shown at once.

**Follow-ups:**
1. *`createRecord` vs Apex insert vs `lightning-record-edit-form`?* Record-edit-form: least code, standard UI. `createRecord`: custom UI, still no Apex. Apex: when you need multiple objects in one transaction or server-side logic.
2. *The date input returns what format?* An ISO date string like `2026-10-13`, which is exactly what the UI API expects for a Date field.

---

## 7. Advanced (optional)

These go beyond a basic live-coding round. Skim them if you have time; they are good talking points for a 3+ year role.

### A1. Server-side pagination with Previous / Next buttons. — 🔴 Hard

**Problem:** Show accounts 10 at a time with Previous/Next buttons and "Page x of y". Do not load all records at once.

```apex
// AccountPagingController.cls
public with sharing class AccountPagingController {
    public class PageResult {
        @AuraEnabled public List<Account> records;
        @AuraEnabled public Integer totalCount;
    }

    @AuraEnabled(cacheable=true)
    public static PageResult getAccountPage(Integer pageSize, Integer pageNumber) {
        Integer offsetVal = (pageNumber - 1) * pageSize;
        PageResult result = new PageResult();
        result.totalCount = [SELECT COUNT() FROM Account WITH USER_MODE];
        result.records = [
            SELECT Id, Name, Industry FROM Account
            WITH USER_MODE
            ORDER BY Name, Id
            LIMIT :pageSize OFFSET :offsetVal
        ];
        return result;
    }
}
```

```html
<!-- accountPager.html -->
<template>
    <lightning-card title="Accounts (paged)">
        <template lwc:if={page.data}>
            <lightning-datatable key-field="Id" data={page.data.records} columns={columns}
                hide-checkbox-column></lightning-datatable>
            <div class="slds-p-around_small slds-grid slds-grid_align-spread">
                <lightning-button label="Previous" onclick={prev} disabled={isFirst}></lightning-button>
                <span>Page {pageNumber} of {totalPages}</span>
                <lightning-button label="Next" onclick={next} disabled={isLast}></lightning-button>
            </div>
        </template>
    </lightning-card>
</template>
```

```javascript
// accountPager.js
import { LightningElement, wire } from 'lwc';
import getAccountPage from '@salesforce/apex/AccountPagingController.getAccountPage';

export default class AccountPager extends LightningElement {
    pageSize = 10;
    pageNumber = 1;
    columns = [
        { label: 'Name', fieldName: 'Name' },
        { label: 'Industry', fieldName: 'Industry' }
    ];

    @wire(getAccountPage, { pageSize: '$pageSize', pageNumber: '$pageNumber' })
    page;

    get totalPages() {
        const total = this.page.data ? this.page.data.totalCount : 0;
        return Math.max(1, Math.ceil(total / this.pageSize));
    }

    get isFirst() {
        return this.pageNumber <= 1;
    }

    get isLast() {
        return this.pageNumber >= this.totalPages;
    }

    prev() {
        if (!this.isFirst) this.pageNumber--;
    }

    next() {
        if (!this.isLast) this.pageNumber++;
    }
}
```

**Explanation:** Changing `pageNumber` re-runs the reactive wire, and each page is cached, so going back is instant. The wrapper class returns records and the total count in one call. `ORDER BY Name, Id` makes the paging order stable.

**Follow-ups:**
1. *What is the limit of `OFFSET`?* The maximum OFFSET is 2,000 rows. For larger data, use keyset pagination: `WHERE Name > :lastName` (plus Id as a tie-breaker) ordered by the same fields, and pass the last row's values instead of a page number.

### A2. Metadata-driven form: fields come from Custom Metadata. — 🔴 Hard

**Problem:** Admins want to choose which fields a form shows, per object, without code changes. Build a component that reads a field list from Custom Metadata and renders a `lightning-record-edit-form` dynamically.

```apex
// FormConfigController.cls
// Custom Metadata Type: Form_Field__mdt with fields Object_API_Name__c, Field_API_Name__c, Order__c, Required__c
public with sharing class FormConfigController {
    @AuraEnabled(cacheable=true)
    public static List<Form_Field__mdt> getFormFields(String objectApiName) {
        return [
            SELECT Field_API_Name__c, Required__c
            FROM Form_Field__mdt
            WHERE Object_API_Name__c = :objectApiName
            ORDER BY Order__c
        ];
    }
}
```

```html
<!-- dynamicForm.html -->
<template>
    <lightning-card title="Dynamic Form">
        <div class="slds-p-around_medium">
            <template lwc:if={fields}>
                <lightning-record-edit-form object-api-name={objectApiName} record-id={recordId}
                    onsuccess={handleSuccess}>
                    <lightning-messages></lightning-messages>
                    <template for:each={fields} for:item="f">
                        <lightning-input-field key={f.Field_API_Name__c} field-name={f.Field_API_Name__c}
                            required={f.Required__c}></lightning-input-field>
                    </template>
                    <lightning-button type="submit" label="Save" variant="brand"></lightning-button>
                </lightning-record-edit-form>
            </template>
        </div>
    </lightning-card>
</template>
```

```javascript
// dynamicForm.js
import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getFormFields from '@salesforce/apex/FormConfigController.getFormFields';

export default class DynamicForm extends LightningElement {
    @api recordId;
    @api objectApiName;
    fields;

    @wire(getFormFields, { objectApiName: '$objectApiName' })
    wiredFields({ data, error }) {
        if (data) {
            this.fields = data;
        } else if (error) {
            this.fields = undefined;
            this.dispatchEvent(new ShowToastEvent({
                title: 'Form config error', message: error.body?.message, variant: 'error'
            }));
        }
    }

    handleSuccess() {
        this.dispatchEvent(new ShowToastEvent({ title: 'Saved', variant: 'success' }));
    }
}
```

**Explanation:** `field-name` accepts a string, so the field list can come from data. `lightning-input-field` still enforces FLS and renders the right input per type. Custom Metadata is cached and deployable, so config moves between orgs with the code. This is the pattern behind most "metadata-driven" LWCs.

**Follow-ups:**
1. *What if a configured field does not exist or the user lacks access?* `lightning-input-field` will not render a usable input (and the form may log an error). Validate the config server-side with `Schema.getGlobalDescribe()` / `DescribeFieldResult.isAccessible()` and drop bad or hidden fields before returning them.

### A3. Notify LDS after an Apex update so `getRecord` components refresh. — 🔴 Hard

**Problem:** An Apex method updates the current Account's Rating. Other components on the page use `getRecord` and the standard record detail. Make them show the new value without a page reload.

```apex
// AccountRatingController.cls
public with sharing class AccountRatingController {
    @AuraEnabled
    public static void setHotRating(Id accountId) {
        update as user new Account(Id = accountId, Rating = 'Hot');
    }
}
```

```html
<!-- markHot.html -->
<template>
    <lightning-button label="Mark as Hot" onclick={handleClick}></lightning-button>
</template>
```

```javascript
// markHot.js
import { LightningElement, api } from 'lwc';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import setHotRating from '@salesforce/apex/AccountRatingController.setHotRating';

export default class MarkHot extends LightningElement {
    @api recordId;

    async handleClick() {
        try {
            await setHotRating({ accountId: this.recordId });
            // Tell LDS the record changed on the server; LDS re-fetches it
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            this.dispatchEvent(new ShowToastEvent({ title: 'Rating updated', variant: 'success' }));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error', message: error.body?.message, variant: 'error'
            }));
        }
    }
}
```

**Explanation:** LDS does not know about changes made by Apex. `notifyRecordUpdateAvailable(recordIds)` (it replaced the deprecated `getRecordNotifyChange`) tells LDS to refresh those records, so every `getRecord` wire, `lightning-record-form`, and the standard detail panel update. It does not refresh Apex wires; use `refreshApex` for those.

**Follow-ups:**
1. *When would you skip Apex entirely here?* For a single-field update, `updateRecord({ fields: { Id: this.recordId, Rating: 'Hot' } })` from `lightning/uiRecordApi` updates LDS's cache automatically, so no notify call is needed.
