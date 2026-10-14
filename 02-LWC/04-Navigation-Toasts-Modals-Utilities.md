# 04 - Navigation, Toasts, Modals & Platform Utilities

> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

## Table of Contents

1. [NavigationMixin](#1-navigationmixin) - Q1-Q10
2. [CurrentPageReference & URL State](#2-currentpagereference--url-state) - Q11-Q14
3. [Toasts](#3-toasts) - Q15-Q20
4. [Modals: LightningModal](#4-modals-lightningmodal) - Q21-Q27
5. [lightning/alert, confirm, prompt](#5-lightningalert-confirm-prompt) - Q28-Q31
6. [Quick Actions (Screen & Headless)](#6-quick-actions-screen--headless) - Q32-Q38
7. [LWC in Flow](#7-lwc-in-flow) - Q39-Q47
8. [Experience Cloud Considerations](#8-experience-cloud-considerations) - Q48-Q54
9. [Third-Party Libraries: loadScript / loadStyle (Chart.js)](#9-third-party-libraries-loadscript--loadstyle-chartjs) - Q55-Q61
10. [Lightning Locker vs Lightning Web Security](#10-lightning-locker-vs-lightning-web-security) - Q62-Q68
11. [Other Useful Modules](#11-other-useful-modules) - Q69-Q73

---

## 1. NavigationMixin

### Q1. How do you navigate in LWC? [Basic]

Extend `NavigationMixin` from `lightning/navigation` and call `this[NavigationMixin.Navigate](pageReference)`.

```javascript
import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class GoToRecord extends NavigationMixin(LightningElement) {
    @api recordId;

    viewRecord() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: this.recordId, objectApiName: 'Account', actionName: 'view' }
        });
    }
}
```

### Q2. What is a PageReference? [Basic]

A JS object that describes a page:
- `type`: the page type
- `attributes`: identifies the page
- `state`: optional query params; custom keys need a namespace prefix such as `c__`

Using PageReferences instead of hardcoded URLs keeps navigation working across Lightning Experience, mobile, and Experience Cloud.

### Q3. List common PageReference types. [Intermediate]

| Type | Attributes | Example use |
|---|---|---|
| `standard__recordPage` | `recordId`, `objectApiName`, `actionName` (view/edit/clone) | Open or edit a record |
| `standard__objectPage` | `objectApiName`, `actionName` (home/list/new), `state.filterName` | List view or New record |
| `standard__recordRelationshipPage` | `recordId`, `objectApiName`, `relationshipApiName`, `actionName: 'view'` | Related list page |
| `standard__navItemPage` | `apiName` (custom tab) | Custom tab (LWC/App page tab) |
| `standard__namedPage` | `pageName` (home, chatter, today, ...) | Standard pages |
| `standard__webPage` | `url` | External URL |
| `standard__component` | `componentName: 'c__myCmp'` | URL-addressable LWC (target `lightning__UrlAddressable`) |
| `standard__knowledgeArticlePage` | `articleType`, `urlName` | Knowledge |
| `standard__app` | `appTarget` | Switch app |
| `comm__namedPage` | `name` (API name of the Experience page) | Experience Cloud pages |
| `comm__loginPage` | `actionName: 'login'/'logout'` | Experience login/logout |

### Q4. Open the New record page with default field values. [Intermediate]

```javascript
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';

createContact() {
    const defaultValues = encodeDefaultFieldValues({
        AccountId: this.recordId,
        LeadSource: 'Web'
    });
    this[NavigationMixin.Navigate]({
        type: 'standard__objectPage',
        attributes: { objectApiName: 'Contact', actionName: 'new' },
        state: { defaultFieldValues: defaultValues, nooverride: '1' }
    });
}
```

- `nooverride: '1'` skips any New button override.
- `useRecordTypeCheck: '1'` shows record type selection.

### Q5. How do you generate a URL instead of navigating (for an `<a href>`)? [Intermediate]

```javascript
async connectedCallback() {
    this.recordUrl = await this[NavigationMixin.GenerateUrl]({
        type: 'standard__recordPage',
        attributes: { recordId: this.recordId, actionName: 'view' }
    });
}
```

Use it for links (accessibility, open in new tab, right-click). Open in a new tab with `window.open(url, '_blank')`. Note that some containers (the mobile app) behave differently.

### Q6. How do you navigate to another LWC? [Intermediate]

There are two options:
1. Put the target LWC in a **Lightning tab** or **App page**, and use `standard__navItemPage` with `apiName` plus `state` for params.
2. Make the target **URL addressable**: add `<target>lightning__UrlAddressable</target>` and use `standard__component`:

```javascript
this[NavigationMixin.Navigate]({
    type: 'standard__component',
    attributes: { componentName: 'c__studentProfile' },
    state: { c__studentId: this.studentId }
});
```

The target reads `c__studentId` via `CurrentPageReference`. URL-addressable LWC is supported in Lightning Experience and the mobile app. **Check the docs for Experience Cloud.**

### Q7. Why must state params be prefixed with `c__`? [Basic]

State keys without a namespace are reserved for Salesforce. Custom params need a namespace prefix (`c__` for the default namespace, or `yourNs__`). Otherwise they're dropped. Values must be strings.

### Q8. How do you navigate to a list view with a specific filter? [Basic]

```javascript
this[NavigationMixin.Navigate]({
    type: 'standard__objectPage',
    attributes: { objectApiName: 'Case', actionName: 'list' },
    state: { filterName: 'MyOpenCases' }   // list view API name or Id; 'Recent' works too
});
```

### Q9. Navigate to a file preview. [Intermediate]

```javascript
this[NavigationMixin.Navigate]({
    type: 'standard__namedPage',
    attributes: { pageName: 'filePreview' },
    state: { selectedRecordId: contentDocumentId, recordIds: allDocIds.join(',') }
});
```

This works in Lightning Experience. Check support in Experience Cloud.

### Q10. Can you use NavigationMixin in a component that doesn't extend LightningElement directly? [Advanced]

The mixin wraps any class that extends `LightningElement`. You can stack mixins: `export default class X extends NavigationMixin(SomeOtherMixin(LightningElement))`. For Jest, mock `lightning/navigation`. The sfdx-lwc-jest stub supports `getNavigateCalledWith()`.

---

## 2. CurrentPageReference & URL State

### Q11. How do you read URL params in LWC? [Basic]

```javascript
import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';

export default class TermDashboard extends LightningElement {
    termId;

    @wire(CurrentPageReference)
    setPageRef(pageRef) {
        if (pageRef) {
            this.termId = pageRef.state?.c__termId;
            // pageRef.attributes.recordId, pageRef.type also available
        }
    }
}
```

The wire re-fires when the URL state changes. Use it for deep-linkable dashboards.

### Q12. How do you update URL state without a full reload (e.g., filters)? [Intermediate]

Navigate to the same page with new state. `Navigate(pageRef, true)` replaces the history entry:

```javascript
updateFilter(term) {
    this[NavigationMixin.Navigate]({
        ...this.pageRef,
        state: { ...this.pageRef.state, c__termId: term }
    }, true);   // replace = true
}
```

### Q13. When is `recordId` not available and you need CurrentPageReference? [Intermediate]

- In some quick-action or utility contexts, and on App pages, `recordId` isn't injected.
- A utility bar component can read `pageRef.attributes.recordId` when on a record page. **Behavior varies.** Test in your app.

### Q14. In Experience Cloud, how do you read params? [Intermediate]

`CurrentPageReference` works there too. Standard query params in Experience sites might not need the `c__` prefix in some site types, but use namespaced params for consistency. Check behavior for LWR vs Aura sites.

---

## 3. Toasts

### Q15. How do you show a toast in LWC? [Basic]

```javascript
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

showToast(title, message, variant = 'info') {
    this.dispatchEvent(new ShowToastEvent({
        title,
        message,
        variant,           // info | success | warning | error
        mode: 'dismissible' // dismissible | pester | sticky
    }));
}
```

### Q16. How do you add a link inside a toast? [Intermediate]

```javascript
this.dispatchEvent(new ShowToastEvent({
    title: 'Record created',
    message: 'Record {0} created. See it {1}!',
    messageData: [
        'Salesforce',
        { url: this.recordUrl, label: 'here' }
    ],
    variant: 'success'
}));
```

### Q17. Where does `ShowToastEvent` NOT work? [Intermediate]

It doesn't work in:
- Lightning Out
- Standalone apps or containers that don't handle the event
- Some Experience Cloud **LWR** sites, historically

**Newer alternative:** `lightning/toast` provides a `Toast` component (`Toast.show({...}, this)`) that works in LWR sites and Lightning Experience. Check its availability in your org's release, and use `ShowToastEvent` as the broadly supported default.

```javascript
import Toast from 'lightning/toast';
Toast.show({
    label: 'Saved',
    message: 'Your changes were saved',
    mode: 'dismissible',
    variant: 'success'
}, this);
```

### Q18. Can you show a toast from a Flow screen LWC or quick action? [Intermediate]

Yes, `ShowToastEvent` works in Lightning Experience flows and quick actions. In flows running outside Lightning Experience (for example, some Experience sites or a Visualforce-embedded flow), the result varies.

### Q19. What is `lightning/platformShowToastEvent` vs `force:showToast`? [Basic]

`lightning/platformShowToastEvent` is the LWC module that provides `ShowToastEvent`. `force:showToast` is the Aura equivalent (`$A.get('e.force:showToast')`).

### Q20. Toasts vs inline errors - UX guidance. [Intermediate]

- Use toasts for transient confirmations ("Saved") and global errors.
- Use inline errors (field-level, `setCustomValidity` + `reportValidity`, `lightning-messages`) for validation the user must fix.
- Don't show sticky error toasts for every failure.
- For accessibility, base toasts are announced by screen readers.

---

## 4. Modals: LightningModal

### Q21. How do you create a modal in LWC? [Intermediate]

Use `LightningModal` (`lightning/modal`), GA in **Winter '23**. Create a component that extends `LightningModal`:

```html
<!-- confirmDeleteModal.html -->
<template>
    <lightning-modal-header label={label}></lightning-modal-header>
    <lightning-modal-body>
        Delete {count} selected record(s)? This cannot be undone.
    </lightning-modal-body>
    <lightning-modal-footer>
        <lightning-button label="Cancel" onclick={handleCancel}></lightning-button>
        <lightning-button label="Delete" variant="destructive" onclick={handleDelete} class="slds-m-left_x-small"></lightning-button>
    </lightning-modal-footer>
</template>
```
```javascript
// confirmDeleteModal.js
import { api } from 'lwc';
import LightningModal from 'lightning/modal';

export default class ConfirmDeleteModal extends LightningModal {
    @api label;
    @api count;

    handleCancel() { this.close('cancel'); }
    handleDelete() { this.close('delete'); }
}
```

Open it from another component:

```javascript
import ConfirmDeleteModal from 'c/confirmDeleteModal';

async handleDeleteClick() {
    const result = await ConfirmDeleteModal.open({
        size: 'small',             // small | medium | large | full
        description: 'Confirm deletion of selected records',  // accessibility
        label: 'Confirm Delete',
        count: this.selectedRows.length
    });
    if (result === 'delete') {
        await this.deleteSelected();
    }
    // result is undefined if the user closed via X or Esc
}
```

### Q22. How do you pass data into and out of a LightningModal? [Intermediate]

- **In:** `@api` properties passed in `open({...})`.
- **Out:** `this.close(value)` resolves the promise returned by `open()` with that value. Closing with the X or Escape resolves with `undefined`.
- **Live events from modal to opener:** pass handler functions in `open()` options, for example `onselect: (e) => {...}`, with the modal dispatching `new CustomEvent('select', ...)`. Check that your release supports event handlers via `open()`.

### Q23. How do you prevent closing while saving? [Advanced]

Set `this.disableClose = true` during async work, so X and Esc are ignored. Set it back to `false` afterward.

### Q24. Can you use `lightning-record-edit-form` inside a modal? [Intermediate]

Yes. Put it in `lightning-modal-body`. Put the submit button inside the form, or call `submit()` from the footer button through `this.refs.form.submit()`.

### Q25. How were modals built before LightningModal? [Basic]

Before LightningModal, developers used custom SLDS modal markup (`section.slds-modal` + `slds-backdrop`) toggled with `lwc:if`. That required manual focus trapping, Esc handling, and ARIA attributes. LightningModal handles focus management, accessibility, and stacking, so prefer it.

### Q26. Does LightningModal work in Experience Cloud? [Intermediate]

Yes, in Aura and LWR sites according to the docs. Verify the styling under native shadow in LWR, and test it.

### Q27. How do you test a LightningModal opener in Jest? [Advanced]

Mock the modal module's `open` method:

```javascript
import ConfirmDeleteModal from 'c/confirmDeleteModal';
jest.mock('c/confirmDeleteModal', () => ({ __esModule: true, default: { open: jest.fn() } }));
ConfirmDeleteModal.open.mockResolvedValue('delete');
```

---

## 5. lightning/alert, confirm, prompt

### Q28. Why does LWC provide `lightning/alert`, `lightning/confirm`, `lightning/prompt`? [Intermediate]

Browsers (Chrome first) deprecated native `window.alert/confirm/prompt` in **cross-origin iframes**, and Lightning components can run in such contexts. Salesforce provides promise-based, SLDS-styled replacements, introduced around **Winter '23**.

### Q29. Show LightningConfirm usage. [Basic]

```javascript
import LightningConfirm from 'lightning/confirm';

async handleReset() {
    const ok = await LightningConfirm.open({
        message: 'Reset all dashboard filters?',
        variant: 'header',   // 'header' (default) or 'headerless'
        label: 'Reset filters',
        theme: 'warning'     // SLDS themes: default, shade, inverse, alt-inverse, success, info, warning, error, offline
    });
    if (ok) this.resetFilters();
}
```

### Q30. Show LightningAlert and LightningPrompt. [Basic]

```javascript
import LightningAlert from 'lightning/alert';
import LightningPrompt from 'lightning/prompt';

await LightningAlert.open({ message: 'Import finished', theme: 'success', label: 'Done' });

const name = await LightningPrompt.open({
    message: 'Name this saved view', label: 'Save View', defaultValue: 'My View'
});
if (name !== null) { /* user clicked OK */ }   // null on cancel
```

### Q31. When to use LightningConfirm vs LightningModal? [Intermediate]

Use LightningConfirm for simple yes/no decisions. Use LightningModal when you need custom content (forms, tables, multi-step UIs).

---

## 6. Quick Actions (Screen & Headless)

### Q32. How do you configure an LWC as a quick action? [Intermediate]

```xml
<targets>
    <target>lightning__RecordAction</target>
</targets>
<targetConfigs>
    <targetConfig targets="lightning__RecordAction">
        <actionType>ScreenAction</actionType>   <!-- or Action for headless -->
    </targetConfig>
</targetConfigs>
```

Then create the quick action in Setup (Object Manager → Buttons, Links, and Actions → New Action → Lightning Web Component) and add it to the page layout or Dynamic Actions. LWC quick actions arrived in **Summer '21**. They're supported on record pages in Lightning Experience and the mobile app (check mobile support for screen vs headless actions).

### Q33. Screen action - how do you close it? [Basic]

```javascript
import { CloseActionScreenEvent } from 'lightning/actions';

handleCancel() {
    this.dispatchEvent(new CloseActionScreenEvent());
}
```

For a nicer layout, use `lightning-quick-action-panel` with `header` and a `footer` slot:

```html
<template>
    <lightning-quick-action-panel header="Log Advising Note">
        <lightning-textarea label="Note" onchange={handleNote}></lightning-textarea>
        <div slot="footer">
            <lightning-button label="Cancel" onclick={handleCancel}></lightning-button>
            <lightning-button variant="brand" label="Save" onclick={handleSave} class="slds-m-left_x-small"></lightning-button>
        </div>
    </lightning-quick-action-panel>
</template>
```

### Q34. Headless quick action - how does it work? [Intermediate]

There's no UI. The component must expose `@api invoke()`, which runs when the action is clicked. The HTML template can be empty or omitted.

```javascript
import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import recalcScores from '@salesforce/apex/ScoreService.recalc';

export default class RecalcAction extends LightningElement {
    @api recordId;
    isExecuting = false;

    @api async invoke() {
        if (this.isExecuting) return;   // guard against double clicks
        this.isExecuting = true;
        try {
            await recalcScores({ recordId: this.recordId });
            this.dispatchEvent(new ShowToastEvent({ title: 'Recalculated', variant: 'success' }));
        } catch (e) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: e.body?.message, variant: 'error' }));
        } finally {
            this.isExecuting = false;
        }
    }
}
```

### Q35. `recordId` is undefined in my quick action's `connectedCallback` - why? [Advanced]

In screen quick actions, `recordId` is set after the component is created, so it's not available in `connectedCallback` in some cases. Fixes:
- Use a setter on `@api recordId` that triggers the load.
- Use a `@wire` with `'$recordId'`.
- Read it in `renderedCallback` on the first run.

`objectApiName` can similarly be late.

### Q36. How do you refresh the record page after a quick action saves via Apex? [Intermediate]

Call `notifyRecordUpdateAvailable([{recordId}])`, or dispatch `RefreshEvent` (Summer '23+). Then close the action with `CloseActionScreenEvent`.

### Q37. Can LWC be a Global action? [Intermediate]

**Version-dependent.** Historically, LWC global actions weren't supported (Aura was needed). Check the current release notes for `lightning__GlobalAction` support before claiming it.

### Q38. How do you size a screen quick action? [Basic]

The modal size is controlled by the platform. Use `lightning-quick-action-panel`, and keep the content height reasonable. Custom CSS on the panel's host or the use of `lightning-modal` sizing isn't supported for actions.

---

## 7. LWC in Flow

### Q39. How do you expose an LWC to Flow screens? [Basic]

```xml
<targets>
    <target>lightning__FlowScreen</target>
</targets>
<targetConfigs>
    <targetConfig targets="lightning__FlowScreen">
        <property name="programId" type="String" label="Program Id" role="inputOnly"/>
        <property name="selectedCourseIds" type="String[]" label="Selected Course Ids" role="outputOnly"/>
        <property name="courses" type="@salesforce/schema/Course__c[]" label="Courses"/>
    </targetConfig>
</targetConfigs>
```

- `role`: `inputOnly`, `outputOnly`, or omitted (both).
- Types include `String`, `Integer`, `Boolean`, `Date`, `DateTime`, `@salesforce/schema/Object` (record), arrays (`[]`), and Apex-defined types (`apex://ClassName`).

### Q40. How do you send values back to the Flow? [Intermediate]

Use `FlowAttributeChangeEvent` from `lightning/flowSupport`:

```javascript
import { LightningElement, api } from 'lwc';
import { FlowAttributeChangeEvent, FlowNavigationNextEvent } from 'lightning/flowSupport';

export default class CoursePicker extends LightningElement {
    @api programId;
    @api selectedCourseIds = [];
    @api availableActions = [];   // NEXT, BACK, FINISH, PAUSE

    handleSelection(e) {
        const ids = e.detail.selectedRows.map(r => r.Id);
        this.dispatchEvent(new FlowAttributeChangeEvent('selectedCourseIds', ids));
    }

    handleNext() {
        if (this.availableActions.includes('NEXT')) {
            this.dispatchEvent(new FlowNavigationNextEvent());
        }
    }
}
```

**Why not just set `this.selectedCourseIds`?** Flow won't know the value changed. In reactive screens (Winter '24+), the event is also what triggers reactivity in other components on the same screen.

### Q41. What Flow navigation events exist? [Basic]

`FlowNavigationNextEvent`, `FlowNavigationBackEvent`, `FlowNavigationFinishEvent`, `FlowNavigationPauseEvent`. Check `availableActions` before firing.

### Q42. How do you validate input in a Flow screen LWC? [Intermediate]

Expose `@api validate()`. Flow calls it when the user clicks Next or Finish.

```javascript
@api
validate() {
    if (this.selectedCourseIds.length === 0) {
        return { isValid: false, errorMessage: 'Select at least one course.' };
    }
    return { isValid: true };
}
```

### Q43. What are reactive screen components in Flow? [Advanced]

Since around **Winter '24 (GA)**, components on the same Flow screen can react to each other's outputs without navigating. Your LWC must fire `FlowAttributeChangeEvent` for its outputs, and should handle input changes via setters, because inputs can change while the screen is displayed. **Version-dependent:** check the specific feature support (for example, which standard components are reactive).

### Q44. What is `lightning__FlowAction`? [Advanced]

It's a target for **local actions**: headless LWCs called from a Flow action element, running client-side with `@api invoke()`. Examples: opening a URL or showing a toast. Historically local actions were Aura only. **Check that LWC local actions are GA in your release.**

### Q45. Can you embed a Flow inside an LWC? [Intermediate]

Yes, with `lightning-flow`:

```html
<lightning-flow flow-api-name="Enroll_Student" flow-input-variables={inputVars}
    onstatuschange={handleStatusChange}></lightning-flow>
```
```javascript
inputVars = [{ name: 'recordId', type: 'String', value: this.recordId }];
handleStatusChange(e) {
    if (e.detail.status === 'FINISHED') { /* read e.detail.outputVariables */ }
}
```

Compute `inputVars` in `connectedCallback` or a getter. Field initializers run before `recordId` is set.

### Q46. How do you build a custom property editor for Flow? [Advanced]

Use `configurationEditor="c-my-cpe"` on the `targetConfig`. The CPE receives `@api builderContext` and `@api inputVariables`, and dispatches `configuration_editor_input_value_changed` events. It's for admin-friendly configuration. It's an advanced topic, so mention it briefly.

### Q47. How do you pass record collections to and from Flow? [Intermediate]

Use `type="@salesforce/schema/Account[]"`. The LWC receives an array of plain objects. To output records, dispatch `FlowAttributeChangeEvent` with an array of `{ Id, Field__c, ... }`.

---

## 8. Experience Cloud Considerations

### Q48. What targets are used for Experience Builder? [Basic]

- `lightningCommunity__Page`: makes the component available in Experience Builder.
- `lightningCommunity__Default`: enables properties in the Builder property panel. Use it with `targetConfig`.
- `lightningCommunity__Page_Layout` / `lightningCommunity__Theme_Layout`: custom layouts. The supported targets differ for Aura and LWR sites. Check the docs.

### Q49. Aura sites vs LWR sites - what changes for LWC developers? [Intermediate]

| | Aura-based site | LWR site |
|---|---|---|
| Runtime | Aura framework | Lightning Web Runtime (faster, static-friendly) |
| Shadow DOM | Synthetic | Native (global CSS doesn't pierce it) |
| Components | LWC and Aura | LWC only |
| Caching | Standard | Aggressive CDN/publish-time caching; changes require **publish** |
| Some APIs | Wider support | Some modules unsupported or different (check LMS, toast, navigation types, empApi) |
| Light DOM | Supported | Common pattern for theming/SEO |

### Q50. How do you get the site base path or community ID? [Basic]

```javascript
import basePath from '@salesforce/community/basePath';
import communityId from '@salesforce/community/Id';
import isGuest from '@salesforce/user/isGuest';
```

Build links with `basePath`, or better, navigate with `comm__namedPage`.

### Q51. How do you navigate in Experience Cloud? [Intermediate]

```javascript
this[NavigationMixin.Navigate]({
    type: 'comm__namedPage',
    attributes: { name: 'Course_Catalog__c' }   // page API name from Builder
});
```

`standard__recordPage` also works for record detail pages in sites. `standard__webPage` works for external URLs.

### Q52. Guest user considerations for LWC in sites. [Advanced]

- Apex class access must be granted on the guest profile.
- Use guest sharing rules.
- No `@AuraEnabled` method should expose more than intended. Validate everything.
- `cacheable=true scope='global'` for public data.
- Some UI API adapters have limited guest support.
- Images and static resources must be accessible.
- Protect against enumeration and spam (rate limiting, CAPTCHA).

### Q53. How do you expose CSS customization for site builders? [Intermediate]

Use `@api` properties with `targetConfig` for colors or variants, and CSS custom properties. In LWR, use the theme's `--dxp-*` styling hooks (branding sets) so the component follows the site's theme. Use light DOM where global theme CSS must apply.

### Q54. Why don't my code changes show on the LWR site? [Basic]

LWR sites are published as static snapshots, so you must **republish** the site after deploying component changes. Also clear the CDN or browser cache if needed.

---

## 9. Third-Party Libraries: loadScript / loadStyle (Chart.js)

### Q55. How do you load a third-party JS library in LWC? [Intermediate]

1. Upload the library as a **static resource**: a single file, or a zip.
2. Import it with `@salesforce/resourceUrl/<name>`.
3. Load it with `loadScript` / `loadStyle` from `lightning/platformResourceLoader`. They return promises, and the platform only loads each file once per page.

```javascript
import { loadScript, loadStyle } from 'lightning/platformResourceLoader';
import CHARTJS from '@salesforce/resourceUrl/chartjs';   // e.g., zip containing chart.umd.min.js

Promise.all([
    loadScript(this, CHARTJS + '/chart.umd.min.js'),
    // loadStyle(this, LIB + '/lib.css')
]).then(() => { /* window.Chart available */ });
```

**Rules:**
- You can't load scripts from CDNs with `<script src>`. External script URLs are blocked, and libraries must be static resources.
- CSP Trusted Sites don't allow external scripts in Lightning Experience.

### Q56. Build a Chart.js dashboard tile. [Advanced]

```html
<!-- enrollmentChart.html -->
<template>
    <lightning-card title={title} icon-name="standard:dashboard">
        <div class="slds-p-around_small chart-wrapper">
            <canvas class="chart" lwc:ref="canvas" role="img" aria-label={ariaLabel}></canvas>
        </div>
        <template lwc:if={error}>
            <p class="slds-text-color_error slds-p-around_small">{error}</p>
        </template>
    </lightning-card>
</template>
```
```javascript
// enrollmentChart.js
import { LightningElement, api, wire } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import CHARTJS from '@salesforce/resourceUrl/chartjs';
import getEnrollmentsByTerm from '@salesforce/apex/DashboardController.getEnrollmentsByTerm';

export default class EnrollmentChart extends LightningElement {
    @api title = 'Enrollments by Term';
    @api programId;
    chart;
    chartJsLoaded = false;
    chartData;
    error;

    @wire(getEnrollmentsByTerm, { programId: '$programId' })
    wiredData({ data, error }) {
        if (data) {
            this.chartData = data;   // [{label:'Fall 2026', value: 120}, ...]
            this.renderChart();
        } else if (error) {
            this.error = error.body?.message;
        }
    }

    get ariaLabel() { return `${this.title} bar chart`; }

    async renderedCallback() {
        if (this.chartJsLoaded) return;
        this.chartJsLoaded = true;
        try {
            await loadScript(this, CHARTJS + '/chart.umd.min.js');
            this.renderChart();
        } catch (e) {
            this.error = 'Failed to load Chart.js';
        }
    }

    renderChart() {
        if (!window.Chart || !this.chartData || !this.refs.canvas) return;
        const labels = this.chartData.map(d => d.label);
        const values = this.chartData.map(d => d.value);
        if (this.chart) {   // update instead of re-creating
            this.chart.data.labels = labels;
            this.chart.data.datasets[0].data = values;
            this.chart.update();
            return;
        }
        this.chart = new window.Chart(this.refs.canvas.getContext('2d'), {
            type: 'bar',
            data: { labels, datasets: [{ label: 'Enrollments', data: values }] },
            options: { responsive: true, maintainAspectRatio: false, animation: false }
        });
    }

    disconnectedCallback() {
        if (this.chart) { this.chart.destroy(); this.chart = null; }
    }
}
```
```css
.chart-wrapper { position: relative; height: 300px; }
```
```apex
public with sharing class DashboardController {
    public class Point { @AuraEnabled public String label; @AuraEnabled public Integer value; }

    @AuraEnabled(cacheable=true)
    public static List<Point> getEnrollmentsByTerm(Id programId) {
        List<Point> pts = new List<Point>();
        for (AggregateResult ar : [
            SELECT Term__r.Name termName, COUNT(Id) cnt
            FROM Enrollment__c
            WHERE Program__c = :programId
            WITH USER_MODE
            GROUP BY Term__r.Name
            ORDER BY Term__r.Name
        ]) {
            Point p = new Point();
            p.label = (String) ar.get('termName');
            p.value = (Integer) ar.get('cnt');
            pts.add(p);
        }
        return pts;
    }
}
```

**Key points:**
- Load once, with a guard.
- Wait for **both** the library and the data (either can arrive first).
- Update the chart instead of re-creating it.
- Destroy it on disconnect.
- Set `animation: false` for faster dashboards.
- Handle accessibility with `role="img"` and an `aria-label` (plus a data table alternative).
- **Locker vs LWS:** Under Locker, newer Chart.js versions sometimes broke, and teams pinned Chart.js 2.x. With LWS, modern versions generally work. Mention this nuance.
- Object names like `Enrollment__c` and `Term__c` are illustrative. Education Cloud has its own standard objects (for example, `CourseOfferingParticipant`, `LearnerProgram`), so use the actual data model from your project.

**Tie to your experience:** "Our analytics dashboards used Chart.js through `loadScript`, cacheable Apex aggregates, and an empApi listener to refresh tiles in near real time."

### Q57. Why use `lwc:dom="manual"` with some libraries? [Intermediate]

If the library **creates DOM** inside a container element (for example, D3 appending SVG, or a grid library), mark the container `lwc:dom="manual"` so LWC doesn't complain or overwrite it. A `<canvas>` that a library just draws on doesn't need it.

### Q58. What if a library expects `document.getElementById`? [Advanced]

Shadow DOM breaks global ID lookups, and LWC also rewrites IDs in templates. Options:
- Pass element references directly (most libraries accept an element).
- Use light DOM.
- Choose a library that accepts element references.

### Q59. What about ES-module libraries (npm packages)? [Advanced]

You can't `import` npm packages directly on the platform. The options:
- Bundle the library as a UMD/IIFE build in a static resource and use `loadScript`.
- Copy the library code into an LWC module (a service component) if the license allows and it's ES-module compatible. Under LWS, many work.

### Q60. How do you load multiple dependent scripts in order? [Intermediate]

```javascript
await loadScript(this, LIB + '/core.js');
await loadScript(this, LIB + '/plugin.js');   // depends on core
await loadStyle(this, LIB + '/styles.css');
```

### Q61. How do you handle `ResizeObserver` or resizing for charts? [Advanced]

Use Chart.js `responsive: true` with a sized wrapper. For custom libraries, use `ResizeObserver` on the wrapper (supported in modern browsers), and disconnect it in `disconnectedCallback`.

---

## 10. Lightning Locker vs Lightning Web Security

### Q62. What is Lightning Locker? [Intermediate]

Locker was the original security architecture for Lightning components:
- It isolates each namespace by wrapping DOM objects and globals in **secure wrappers** (`SecureWindow`, `SecureDocument`, `SecureElement`).
- It enforces strict mode.
- It restricts access to other namespaces' DOM.
- It blocks some APIs.

The downsides: performance overhead, and breaking many third-party libraries.

### Q63. What is Lightning Web Security (LWS)? [Intermediate]

LWS is the newer security architecture for LWC:
- It's **enabled by default in new orgs** and was rolled out broadly starting in 2022/2023. It's toggled in Session Settings: "Use Lightning Web Security for Lightning web components (and Aura components)".
- It runs each namespace's code in a **JavaScript sandbox** (a virtual environment) with its own copy of globals.
- It applies **distortions**, modifying the behavior of sensitive APIs (for example, blocking access to cookies or to other namespaces' DOM), instead of wrapping everything.

### Q64. Locker vs LWS comparison. [Intermediate]

| | Locker | LWS |
|---|---|---|
| Mechanism | Secure wrappers / proxies | Sandboxes plus API distortions |
| Third-party libraries | Many break | Most work |
| Cross-namespace import | Not allowed | LWS allows importing components from other namespaces (for example, managed packages) |
| Performance | Wrapper overhead | Better |
| Aura support | Yes | LWS for Aura was introduced later (beta, then GA per release notes). Check the status. |
| Debugging | Wrapped objects are confusing | Closer to the native experience |

### Q65. What does LWS NOT protect against? [Advanced]

LWS doesn't protect against:
- Insecure Apex (missing FLS/sharing checks)
- XSS you introduce via `innerHTML` with unsanitized input (mitigated somewhat by distortions, but still your responsibility)
- Exposure of secrets in client code
- Business-logic flaws

### Q66. Does LWS affect how you write code? [Intermediate]

Mostly no. Code that follows standards works. Things that are restricted:
- Accessing global objects that other namespaces modify
- `document.cookie`
- `eval`-like constructs (restricted)
- Accessing `window.top` / parent frames
- Some patching of prototypes

The **LWS Distortion Viewer** in the docs lists the distortions.

### Q67. How do CSP and Trusted URLs relate to LWC? [Intermediate]

Content Security Policy restricts resource sources. To call external APIs from LWC with `fetch`, the domain must be added to **Trusted URLs** (renamed from "CSP Trusted Sites" in recent releases) with the `connect-src` directive. For images, use `img-src`, and so on. Scripts can't be loaded from external domains in Lightning Experience, so use static resources. Most external API calls should go through **Apex + Named Credentials** instead, for security (no secrets in the browser, no CORS issues).

### Q68. What is CORS vs CSP in Salesforce context? [Advanced]

- **CSP (Trusted URLs):** Controls what *your* Salesforce page may load or connect to.
- **CORS allowlist (Setup → CORS):** Controls which external origins may call *Salesforce APIs* from a browser.

A calling LWC needs the target added to Trusted URLs, and the external server must also allow CORS from the Salesforce domain.

---

## 11. Other Useful Modules

### Q69. What is `@salesforce/i18n` used for? [Basic]

It gives locale info such as `@salesforce/i18n/locale`, `currency`, `timeZone`, `lang`, `dir`, and `firstDayOfWeek`. Use it with `Intl.NumberFormat` / `Intl.DateTimeFormat`, or with base formatted components (`lightning-formatted-number`, `-date-time`).

### Q70. How do you check permissions in LWC? [Basic]

```javascript
import hasManageScores from '@salesforce/customPermission/Manage_Scores';
import canViewSetup from '@salesforce/userPermission/ViewSetup';
get showAdminPanel() { return hasManageScores; }
```

This is for UI only. Enforce the same permission in Apex.

### Q71. How do you use custom labels? [Basic]

```javascript
import SAVE_LABEL from '@salesforce/label/c.Save_Button';
labels = { save: SAVE_LABEL };
```

Use custom labels for translation and admin-editable text.

### Q72. What is `lightning/platformWorkspaceApi`? [Advanced]

It's an LWC module for console apps (open tabs, subtabs, set tab labels and icons, close tabs). It was introduced as **beta and then GA in recent releases** (around 2023-2024). Check your release before saying it's GA. Older orgs needed an Aura wrapper with `lightning:workspaceAPI`.

### Q73. What is `lightning/empApi`? [Intermediate]

It's the Streaming API client for LWC, used to subscribe to Platform Events, Change Data Capture, PushTopics, and generic streaming channels. Its functions are `subscribe`, `unsubscribe`, `onError`, `setDebugFlag`, and `isEmpEnabled`. It's supported in Lightning Experience and the mobile app, but **not in Experience Cloud sites** (per the docs). See file 06 for a full real-time example.
