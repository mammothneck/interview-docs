# 02 – Security & Sharing

> The single most-tested admin topic in developer interviews. Expect: "walk me through the layers", "user can't see a record – debug it", and "how does this interact with Apex (`with sharing`, `WITH USER_MODE`)".
> You've worked with FLS, sharing rules and permission sets — lean on real examples from your projects.
> Tags: **[Basic] [Intermediate] [Advanced]**

---

## Table of Contents

1. [The Security Model at a Glance](#1-the-security-model-at-a-glance) – Q1–Q3
2. [Org-Level Security](#2-org-level-security) – Q4–Q9
3. [Object-Level: Profiles, Permission Sets, PSGs, Muting](#3-object-level-security) – Q10–Q21
4. [Field-Level Security](#4-field-level-security) – Q22–Q25
5. [Record-Level: OWD & Role Hierarchy](#5-record-level-owd--role-hierarchy) – Q26–Q33
6. [Sharing Rules, Manual Sharing, Teams, Territories](#6-sharing-rules-manual-sharing-teams-territories) – Q34–Q43
7. [Implicit Sharing, Apex Managed Sharing](#7-implicit-sharing--apex-managed-sharing) – Q44–Q49
8. [Restriction Rules & Scoping Rules](#8-restriction-rules--scoping-rules) – Q50–Q53
9. [View All / Modify All, Groups, Queues](#9-view-all--modify-all-groups-queues) – Q54–Q59
10. [Experience Cloud Sharing](#10-experience-cloud-sharing) – Q60–Q64
11. [Security in Code (developer angle)](#11-security-in-code) – Q65–Q69
12. [Troubleshooting Scenarios](#12-troubleshooting-scenarios) – Q70–Q82

---

## 1. The Security Model at a Glance

### Q1. Explain the layers of Salesforce data security. [Basic]

```
┌──────────────────────────────────────────────────────────────┐
│ ORG ACCESS    Login IP ranges, login hours, MFA, SSO,        │
│               session settings, trusted IPs, network access   │
├──────────────────────────────────────────────────────────────┤
│ OBJECT        Profile + Permission Sets/PSGs: CRED           │
│               (Create, Read, Edit, Delete, View All, Modify All)│
├──────────────────────────────────────────────────────────────┤
│ FIELD         Field-Level Security: Read / Edit per field    │
├──────────────────────────────────────────────────────────────┤
│ RECORD        OWD (baseline, most restrictive)               │
│               → Role hierarchy → Sharing rules → Teams →     │
│               Territories → Manual → Apex managed sharing    │
│               (open UP access)                               │
│               Restriction rules (narrow DOWN)                 │
└──────────────────────────────────────────────────────────────┘
```

Key principle: **Object → Field → Record**. A user must pass *all* applicable layers. Record sharing can never grant more than object permissions allow (sharing Read/Write on a record does nothing if the user lacks Edit on the object).

---

### Q2. What's the guiding principle for designing the record-level model? [Basic]

Set **OWD to the most restrictive level needed** for the *least privileged* user, then **open up** access with role hierarchy, sharing rules, teams, etc. Restriction rules are the only declarative tool that *narrows* access below what sharing grants.

---

### Q3. What's the difference between "access" and "visibility"? [Intermediate]

- **Access/security**: whether the user *can* read/edit the data at all (permissions, FLS, sharing).
- **Visibility/UX**: what's *shown* (page layouts, Dynamic Forms visibility, list views, scoping rules, app/tab visibility).

Hiding a field on a layout isn't security — the user can still get it via reports, API, list views, or global search if FLS allows. Interviewers like candidates who make this distinction.

---

## 2. Org-Level Security

### Q4. What org-level security controls exist? [Basic]

| Control | Where | Effect |
|---|---|---|
| **Login IP Ranges** | Profile | Users **can't log in** from outside the ranges (hard restriction; also enforced on API depending on settings) |
| **Trusted IP Ranges (Network Access)** | Setup → Network Access | Org-wide; users from these IPs **skip identity verification** challenges — doesn't block other IPs |
| **Login Hours** | Profile | Users can't log in outside hours; existing sessions are logged out at end of window |
| **MFA** | Session settings / permission "Multi-Factor Authentication for User Interface Logins" | Required for UI logins (contractual requirement since Feb 2022; Salesforce enforced/auto-enabled it for orgs during 2023–2024) |
| **SSO** (SAML/OpenID Connect), My Domain | Setup | Centralized identity |
| **Session Settings** | Setup | Timeout, lock sessions to IP/domain, clickjack protection, HttpOnly, CSP |
| **Password Policies** | Org & profile | Complexity, expiry, lockout |
| **Session security levels / High Assurance** | Session settings, profile, connected app | Require high-assurance (MFA) sessions for specific resources (reports, connected apps) |
| **Connected App policies** | App Manager | IP relaxation, permitted users, refresh token policy |
| **Event Monitoring / Transaction Security** | Shield | Detect & block risky actions |

---

### Q5. Login IP Ranges on a profile vs Trusted IP Ranges — difference? [Intermediate]

- **Profile Login IP Ranges** = *allowlist*: login denied outside range.
- **Org Trusted IPs** = *convenience*: no verification code when logging in from them; logins from other IPs still allowed but challenged.

**Scenario:** "Users in the office shouldn't get verification emails, but remote users must still be able to log in" → Trusted IP ranges. "Call-center agents must only log in from the office" → Profile login IP ranges.

---

### Q6. What happens to a user logged in when login hours end? [Basic]

They're logged out at the end of the allowed hours; they can't log back in until the window opens again. (Login hours are evaluated in the org's default time zone.)

---

### Q7. How is MFA handled for API/integration users? [Intermediate]

MFA requirement applies to **UI logins**. Integration users authenticate via OAuth flows (JWT bearer, client credentials) through **connected apps / external client apps** and aren't prompted for MFA. Best practice: use the **Salesforce Integration user license** (API-only user, minimal permissions via permission sets) — Salesforce provides a limited number of these free per org. Avoid username/password + security token auth.

---

### Q8. What is "Lock sessions to the IP address from which they originated"? [Intermediate]

A session setting that invalidates a session if the IP changes (mitigates session hijacking). Can break users on mobile networks or behind rotating proxies.

---

### Q9. How do you audit who changed security settings? [Basic]

**Setup Audit Trail** (last 180 days of setup changes; downloadable). **Login History** for logins (6 months). **Field History** for data. **Event Monitoring** (Shield) for detailed logs (report exports, API calls, Lightning page views).

---

## 3. Object-Level Security

### Q10. Profile vs Permission Set — what's the difference? [Basic]

| | Profile | Permission Set |
|---|---|---|
| Per user | Exactly **one** (required) | **Many** (0..n) |
| Purpose (current best practice) | Baseline: login hours/IP, default apps, default record type, page layout assignments, session settings | **All** object, field, user, app, Apex, VF, custom permissions |
| Can remove access? | It's the base | **No** — perm sets only add (except muting perm sets inside PSGs) |
| Licensing | Tied to user license | Can be tied to a license or "None" (any user) |
| Page layout assignment | ✅ | ❌ |

Salesforce's direction is **"minimum access profile + permission sets / permission set groups"**. Salesforce had announced that permissions on profiles would be retired (originally targeted Spring '26) and later **walked back the hard deadline** — but the recommended model is unchanged: keep profiles minimal and grant access with permission sets. Say this in interviews; it shows you're current.

---

### Q11. What's the "Minimum Access – Salesforce" profile? [Intermediate]

A standard profile with almost no permissions. Recommended as the base for new users (and for integration users "Minimum Access – API Only Integrations" with the Salesforce Integration license). All real access comes through permission sets/PSGs, making access auditable and composable.

---

### Q12. What is a Permission Set Group (PSG)? [Basic]

A bundle of permission sets assigned as one unit, representing a **persona** (e.g., "Admissions Counselor" = Base Education PS + Application Edit PS + Reports PS). Benefits:
- Assign one PSG instead of many PSs.
- Change once → all assignees updated (PSG recalculates; status "Updated"/"Outdated" during recalculation).
- Can include a **muting permission set**.
- Can have expiry when assigned (time-bound assignments supported for perm sets and PSGs).

---

### Q13. What is a muting permission set? [Intermediate]

A special permission set that exists **only inside a PSG** and **removes** permissions that other permission sets in *that group* grant. Example: PSG "Sales Ops" includes PS "Opportunity Full" (with Delete), and a muting PS that mutes **Delete** on Opportunity for junior analysts.

Important: muting only affects permissions granted **within that PSG** — if the user gets Delete from their profile or another PS/PSG, they still have it. It's not a global "deny".

---

### Q14. What do people mean by "profile → permission set direction"? [Intermediate]

The migration from profile-centric security to **permission-set-led security**:
1. Create a minimal base profile per license type (login settings, defaults, layouts).
2. Move object/field/system permissions into **feature-based** permission sets.
3. Group them into persona-based **PSGs**.
4. Use the **"User Access Summary"** / "View Summary" on users and the Permission Set "Object Settings"/"Field Permissions" views to audit.
5. Tools: Salesforce's **User Access Policies** (automate assignment of PS/PSGs/groups/queues based on user criteria, e.g., Department = Admissions), and the **"Profile to Permission Set" migration** tooling/guidance.

Benefits: least privilege, fewer profiles, clean deployments (profiles are painful to deploy because of their huge metadata), easier audits.

---

### Q15. What are User Access Policies? [Intermediate]

A Setup feature that automatically grants or revokes **permission sets, PSGs, permission set licenses, package licenses, public groups and queues** when users match criteria (user fields like Profile, Role, Department, custom fields). They can run on user create/update (automatic) or be applied manually. Great for onboarding at scale. (Became GA in 2024; check feature availability in your edition.)

---

### Q16. What object permissions exist? [Basic]

**Read, Create, Edit, Delete, View All, Modify All** (+ **View All Fields** on some objects in newer releases). Dependencies: Create/Edit require Read; Delete requires Edit; Modify All requires View All + Delete.

---

### Q17. What are system permissions examples that matter for developers? [Intermediate]

- **Author Apex**, **Customize Application**, **Modify Metadata Through Metadata API Functions**
- **API Enabled**, **API Only User**
- **View Setup and Configuration**
- **Manage Users**, **Assign Permission Sets**
- **View All Data / Modify All Data**
- **Run Flows**, **Manage Flow**
- **Bulk API Hard Delete**
- **View Encrypted Data** (Classic encrypted text)
- **Manage Sharing**, **Transfer Record**
- **Export Reports**, **Manage Public List Views**

---

### Q18. What are Custom Permissions and how do you check them? [Intermediate]

Admin-defined permissions to gate custom features. Assigned via PS/profile.

- Apex: `FeatureManagement.checkPermission('Approve_Scholarship')`
- Formula/validation: `$Permission.Approve_Scholarship`
- Flow: `$Permission` global variable
- LWC: `import hasPerm from '@salesforce/customPermission/Approve_Scholarship';`

Use for automation bypass, feature toggles per persona, and controlling UI.

---

### Q19. Can a permission set grant a record type and a tab? An app? [Basic]

Yes — permission sets can grant: object/field permissions, record types, tab settings (Available/Visible), apps, Apex classes, VF pages, custom permissions, connected apps, custom metadata/settings access, flows, and system permissions. **Page layout assignments** and **default record type/app** stay on the profile.

---

### Q20. What is a Permission Set License (PSL)? [Intermediate]

A license that unlocks features beyond the user license (e.g., Education Cloud features, Health Cloud, Sales Cloud Einstein, Agentforce-related licenses in some SKUs). You assign the PSL to the user, then assign permission sets that use it. Common error: "can't assign perm set, missing license" — check PSL assignment.

---

### Q21. Session-based permission sets — what are they? [Advanced]

Permission sets activated only during a specific session (activated via Flow, Apex `SessionPermSetActivation`, or connected app/login flow). Example: grant elevated export permission only after the user completes MFA step-up in a flow.

---

## 4. Field-Level Security

### Q22. What is FLS and where is it set? [Basic]

FLS controls **Read (visible)** and **Edit** per field, per profile/permission set. Hidden fields are excluded from page layouts, reports, list views, search, API responses (for that user), and related lists.

Set via: Object Manager → Field → *Set Field-Level Security*; Profile/PS → Object Settings; or **Field Accessibility** view (Setup → Field Accessibility) to see the combined effect with layouts.

---

### Q23. Page layout read-only vs FLS read-only? [Basic]

- **FLS read-only** is enforced everywhere (UI + API).
- **Layout read-only** is UI only — Data Loader/API/Apex can still edit.
- If FLS = hidden, layout settings don't matter.
- The most restrictive of the two wins in the UI.

---

### Q24. Does Apex respect FLS? [Intermediate]

Not automatically. Apex runs in **system mode** for object & field permissions by default (classes ignore CRUD/FLS), even when `with sharing` enforces record sharing. You must enforce FLS explicitly:

```apex
// Preferred (API 57.0+ / current): user mode
List<Contact> cons = [SELECT Id, Email FROM Contact WITH USER_MODE];
Database.insert(newRecords, AccessLevel.USER_MODE);

// Older approaches
[SELECT Id, Email FROM Contact WITH SECURITY_ENFORCED];  // throws if any field inaccessible
Security.stripInaccessible(AccessType.READABLE, records);  // removes fields silently
Schema.sObjectType.Contact.fields.Email.isAccessible();   // manual describe checks
```

`WITH USER_MODE` also enforces **sharing** and supports polymorphic fields; it reports *all* inaccessible fields in the exception. Salesforce recommends user mode over `WITH SECURITY_ENFORCED`.

---

### Q25. Do Flows respect FLS? [Intermediate]

- Every flow has a **"How to Run the Flow"** setting (Advanced settings): *Default Mode*, *User or System Context – Depends on How Flow is Launched*, *System Context With Sharing – Enforces Record-Level Access*, *System Context Without Sharing – Access All Data*.
- **Screen flows** launched by users run in **user context** by default (CRUD, FLS and sharing enforced for record operations).
- **Record-triggered, schedule-triggered and platform event-triggered** flows run in **system context without sharing**.
- Best practice: don't rely on defaults for sensitive flows — set the run mode explicitly and document it.

Developer insight: "System Context Without Sharing" in a screen flow can expose data — treat it like a `without sharing` Apex class and review carefully, especially in Experience Cloud (guest user) flows.

---

## 5. Record-Level: OWD & Role Hierarchy

### Q26. What OWD options exist? [Basic]

| OWD | Meaning |
|---|---|
| **Private** | Only owner (and above in role hierarchy, and anyone granted via sharing) can see |
| **Public Read Only** | Everyone can view; only owner/shared can edit |
| **Public Read/Write** | Everyone can view & edit (not delete/transfer unless owner/permissions) |
| **Public Read/Write/Transfer** | Leads & Cases only — anyone can transfer ownership |
| **Public Full Access** | Campaigns only |
| **Controlled by Parent** | Detail in MD, and Contact (when set), Order, etc. |
| **View Only / Use** | Price books (Use = can add products) |
| **No Access / View Only / Use** for some objects like Price Book; Activities = Private or Controlled by Parent |

There are separate **Default Internal Access** and **Default External Access** (external ≤ internal). External OWD matters for Experience Cloud users and guest users (guest user external OWD is enforced as Private for most objects since the guest user security changes).

---

### Q27. What does the role hierarchy do? [Basic]

Users in higher roles get the same access as users below them for records **owned by** (or shared to) subordinates — when **"Grant Access Using Hierarchies"** is enabled (always on for standard objects; optional for custom objects).

Role hierarchy ≠ org chart necessarily: it represents **data access** needs. Also used in forecasting, reporting ("My team's"), and role-based sharing rules.

Also: role-level settings for **Account → Opportunity/Case/Contact access** on the *owner's role* determine what account owners can see on child records they don't own.

---

### Q28. What does "Grant Access Using Hierarchies" do when unchecked? [Intermediate]

On a custom object with OWD Private/Public Read Only, unchecking it means managers **don't** automatically see subordinates' records. Access must come from sharing rules/manual sharing/etc. Note: users with **View All / Modify All** on the object or **View All Data** still see everything. Standard objects always use hierarchies (can't uncheck).

Use case: HR "Grievance__c" records that a manager must not see.

---

### Q29. Is a user with no role able to see records? [Intermediate]

A user without a role still sees records they own and records shared with them via OWD/sharing rules targeting them individually or groups they're in. They aren't included in role-based sharing rules. Integration/system users with no role owning many records is actually recommended **to avoid ownership-skew sharing recalculation** issues (a skewed owner should have no role or be at the top of a separate branch).

---

### Q30. What's the order in which record access is granted? [Intermediate]

Access is the **union** (most permissive) of all grants, filtered by object perms and restriction rules:
1. Ownership
2. OWD
3. Role hierarchy
4. Sharing rules (owner/criteria/guest)
5. Teams (Account/Opportunity/Case)
6. Territory assignment
7. Manual sharing
8. Implicit sharing
9. Apex managed sharing
10. View All / Modify All / View All Data

Then **restriction rules** filter what's returned (for supported objects).

---

### Q31. Can a sharing rule be more restrictive than OWD? [Basic]

No. Sharing rules only **extend** access. If OWD is Public Read Only, a "Read Only" sharing rule adds nothing. To restrict, lower OWD (or use restriction rules).

---

### Q32. What is the effect of changing OWD on a big org? [Advanced]

Changing OWD triggers **sharing recalculation** — can take hours for large data volumes and locks some sharing operations. Plan in a maintenance window, consider **Defer Sharing Calculations** (permission/feature enabled by Support), and communicate. Going more restrictive can break integrations or users' workflows; test in Full sandbox.

---

### Q33. What are role-hierarchy best practices? [Intermediate]

- Keep it **flat** (fewer levels = faster sharing recalc).
- Model access, not titles.
- Don't create a role per user.
- Avoid assigning large-volume record owners to deep roles (ownership skew).
- Use **Partner/Customer roles** (Experience Cloud) carefully – each partner account can create up to 3 roles (configurable) adding to role count.

---

## 6. Sharing Rules, Manual Sharing, Teams, Territories

### Q34. What types of sharing rules exist? [Basic]

| Type | Based on | Example |
|---|---|---|
| **Owner-based** | Records owned by users in a group/role/role & subordinates/territory | Share Opportunities owned by "India Sales" role with "APAC Ops" group (Read Only) |
| **Criteria-based** | Field values on the record (not owner) | Share Cases where `Type = 'Billing'` with "Billing Team" public group (Read/Write) |
| **Guest user sharing rules** | Criteria — grant **Read Only** to unauthenticated guest users | Show `Event__c` where `Public__c = true` on a public site |

Limits (approx.): **300 sharing rules per object**, of which up to **50 criteria-based** (verify current limits). Criteria-based rules can't use formula fields referencing… (formula fields are not available as criteria in many cases; use a stored field).

---

### Q35. Who can sharing rules share with? [Basic]

Public groups, roles, roles & subordinates (internal, or internal & portal), territories, territories & subordinates, and (for Experience Cloud) portal roles. **Not** individual users directly — wrap a user in a public group.

---

### Q36. What is manual sharing and when is it removed? [Intermediate]

Record owner (or users above them in hierarchy, or users with Full Access/Modify All) clicks **Sharing** to grant Read or Read/Write to users/groups/roles.

- Requires OWD Private or Public Read Only.
- Stored in the share object with **RowCause = 'Manual'**.
- **Removed when record owner changes** — common interview gotcha.
- In Lightning, the "Sharing" button / Sharing Hierarchy button must be on the layout.

---

### Q37. What are Account Teams, Opportunity Teams, and Case Teams? [Intermediate]

| Team | Purpose | Access |
|---|---|---|
| Account Team | Group of users collaborating on an account with roles (Account Manager, Executive Sponsor) | Each member gets Account/Opportunity/Case/Contact access levels set per member |
| Opportunity Team | Users collaborating on a deal; required for **opportunity splits** | Read or Read/Write |
| Case Team | Support roles on a case | Defined by **Case Team Roles** with access levels; predefined teams can be auto-added via assignment rules |

Users can have **Default Account/Opportunity Teams** added automatically when they own records. Team shares have RowCause `Team`.

---

### Q38. What is Enterprise Territory Management? [Intermediate]

A sharing & forecasting model for organizing **accounts** (and related opps/cases) by territory (geography, industry, size), independent of the role hierarchy.

Components: **Territory Model** (only one **Active** at a time; others Planning/Archived), **Territory Types** (with priority), **Territories** (hierarchy), **Assignment Rules** (criteria on Account fields), user assignments with access levels.

- Accounts can be in **multiple territories** (unlike single-owner roles).
- Opportunities get a **Territory2Id** (single territory; filter-based assignment via Apex `TerritoryMgmt.OpportunityTerritory2AssignmentFilter`).
- Territory forecasts available.
- In recent releases this feature is referred to as **Sales Territories** in parts of the UI/docs. The original "Territory Management 1.0" is **retired**.

---

### Q39. Role hierarchy vs territory hierarchy — when territory? [Intermediate]

Use territories when **access is driven by account attributes** (region/industry/segment), when accounts must be accessible to **multiple** sales teams, or when the matrix of access doesn't map to a single reporting line. Role hierarchy is still needed for general data access & reporting.

---

### Q40. Can you create a sharing rule on a detail object in MD? [Basic]

No — detail records are **Controlled by Parent**. Share the master instead.

---

### Q41. A criteria-based sharing rule isn't sharing records — reasons? [Intermediate]

- The criteria field changed but the rule uses a **formula field** (not supported in criteria) or a field type not allowed.
- **Recalculation pending** (rule changes recalc asynchronously; large volumes take time; an email arrives on completion).
- Target group doesn't contain the user (nested groups, inactive users).
- Object permission missing (rule grants record access but user lacks object Read).
- **Restriction rule** filtering the record.
- OWD already more permissive (rule has no effect) — or record is a **detail** in MD.

---

### Q42. How are sharing rules evaluated for performance? [Advanced]

Sharing rules are pre-computed into **share tables** (`AccountShare`, `Invoice__Share`) and **group membership tables**. Queries join against these. Too many groups/rules or deep hierarchies increase recalc time. For high volume:
- Prefer **public groups** over roles in rules where possible (stable).
- Use **Defer Sharing Calculations** during bulk changes.
- **Parallel sharing rule recalculation** happens automatically for large data.
- Granular locking reduces group membership lock errors.

---

### Q43. What's the difference between Public Groups and Roles for sharing? [Intermediate]

| | Role | Public Group |
|---|---|---|
| One per user | Yes | No – many groups |
| Hierarchical access | Yes | Optional ("Grant Access Using Hierarchies" on group adds managers) |
| Members | Users in role | Users, roles, roles & subordinates, other groups, territories, portal roles |
| Typical use | Org structure & reporting | Cross-functional teams, sharing targets |

---

## 7. Implicit Sharing & Apex Managed Sharing

### Q44. What is implicit sharing? [Intermediate]

Built-in, non-configurable sharing between **Account** and its children (Contacts, Opportunities, Cases) — also for some other standard objects.

| Type | Behavior |
|---|---|
| **Parent implicit sharing** | Users with access to a child (Contact/Opp/Case) get **Read-only** access to the parent Account |
| **Child implicit sharing** | Account owner gets access to child records per the **role's** settings (Opportunity/Case/Contact access levels on the role) |
| **Portal/community implicit** | External users get access to their own account & contacts per settings |

Implicit shares appear with RowCause `ImplicitChild`/`ImplicitParent` (visible in queries on `AccountShare` with certain conditions).

---

### Q45. What is Apex managed sharing? [Advanced]

Programmatically inserting share records when declarative sharing can't express the logic (e.g., share `Application__c` with the advisor stored in a lookup field; criteria rules can't target a *dynamic user*).

```apex
public with sharing class ApplicationSharingService {
    public static void shareWithAdvisor(List<Application__c> apps) {
        List<Application__Share> shares = new List<Application__Share>();
        for (Application__c a : apps) {
            if (a.Advisor__c == null) continue;
            shares.add(new Application__Share(
                ParentId      = a.Id,
                UserOrGroupId = a.Advisor__c,
                AccessLevel   = 'Edit',                                  // 'Read' | 'Edit' | ('All' not allowed)
                RowCause      = Schema.Application__Share.RowCause.Advisor_Access__c // custom Apex sharing reason
            ));
        }
        Database.insert(shares, false); // partial success: skip duplicates/inactive users
    }
}
```

Key points:
- **Apex Sharing Reasons** (custom RowCause) exist only for **custom objects**. Shares with a custom reason **persist on owner change**, unlike Manual.
- For **standard objects** (`AccountShare`, `OpportunityShare`), you can only use `RowCause = 'Manual'` → removed when the owner changes, so re-share in an owner-change trigger.
- `AccountShare` requires `AccountAccessLevel`, `OpportunityAccessLevel`, `CaseAccessLevel` (and `ContactAccessLevel` if contact sharing is not Controlled by Parent).
- Requires OWD Private/Public Read Only (share objects don't exist for Public Read/Write objects).
- Handle **recalculation**: implement a class extending `Database.Batchable` registered as the **Apex Sharing Recalculation** class for the object, to rebuild shares after OWD changes.
- Remove stale shares when the advisor changes (delete old share where RowCause = Advisor_Access__c).

---

### Q46. Why is sharing via an Apex trigger on a lookup change hard to get right? [Advanced]

Edge cases: bulk updates, lookup set to null, user inactive (insert fails), duplicate share (already shared via a higher access), owner equals the advisor (insert error "trivial share"), sharing recalcs, and mixed-DML (if creating users/groups in the same transaction — `setup` vs `non-setup` objects need separation, e.g., via `@future`/Queueable).

---

### Q47. What are share object fields? [Intermediate]

`ParentId` (or `AccountId`, `OpportunityId` on standard), `UserOrGroupId`, `AccessLevel` (`Read`, `Edit`, `All` – `All` only for owner/system), `RowCause` (`Owner`, `Manual`, `Rule`, `Team`, `Territory`, `ImplicitChild`, custom reasons…).

---

### Q48. `with sharing`, `without sharing`, `inherited sharing` — summarize. [Intermediate]

| Keyword | Behavior |
|---|---|
| `with sharing` | Enforces record-level sharing of the running user |
| `without sharing` | Ignores sharing (system) |
| `inherited sharing` | Takes the caller's mode; if entry point (e.g., LWC controller, VF), runs **with sharing** |
| (omitted) | Inherits from caller; if entry point, behaves as **without sharing** (except for some contexts) — so always declare explicitly |

None of these enforce CRUD/FLS — use `WITH USER_MODE` / `AccessLevel.USER_MODE`. Lightning (`@AuraEnabled`) controllers should be `with sharing` (security review requirement).

---

### Q49. How do you check if a user has access to a record from Apex? [Intermediate]

Query `UserRecordAccess`:
```apex
UserRecordAccess ura = [
  SELECT RecordId, HasReadAccess, HasEditAccess, HasDeleteAccess, MaxAccessLevel
  FROM UserRecordAccess
  WHERE UserId = :userId AND RecordId = :recId
];
```
(Up to 200 record IDs per query.) In the UI: **Sharing Hierarchy** button / "Why can this user see this record?" via **"View Sharing Hierarchy"** / Sharing button → Expand List → **Why?**

---

## 8. Restriction Rules & Scoping Rules

### Q50. What are restriction rules? [Intermediate]

Declarative rules that **narrow** record visibility for users matching user criteria — the only tool that restricts *below* what sharing grants (besides object perms).

- Defined per object: **User criteria** (e.g., `$User.Department = 'Contractor'`) + **Record criteria** (e.g., `Region__c = $User.Region__c`). Users who match only see records matching record criteria.
- Supported objects include **custom objects, external objects, Contracts, Events, Tasks, Time Sheets, Time Sheet Entries** and a growing list of standard objects — check the current docs for your release.
- Limits: small number of active rules per object (e.g., 2 in Enterprise/Developer, 5 in Performance/Unlimited; verify).
- Applies to list views, lookups, related lists, reports, search, SOQL, SOSL (with exceptions).
- **Not** a substitute for OWD — still set a sensible OWD.

Use case: contractors in a Public Read Only org should only see tasks related to their own projects.

---

### Q51. Do restriction rules apply to users with View All Data? [Advanced]

The interaction between restriction rules and broad permissions (View All / Modify All / View All Data) and certain features (e.g., some report and search contexts) is documented with specific exceptions that have changed across releases. Good interview answer: "I'd check the restriction-rule considerations page for the current release and verify by logging in as a matching test user." Safer design: don't give the restricted segment (e.g., contractors) View All in the first place, and treat restriction rules as a layer on top of a sensible OWD.

---

### Q52. What are scoping rules? [Intermediate]

Scoping rules control which records users see **by default** (e.g., in list views, lookups, reports, and in SOQL via `USING SCOPE scopingRule`) — to reduce noise, **not to secure**. Users can still access other records they have sharing access to (e.g., by choosing a different scope or opening the record directly).

| | Restriction Rules | Scoping Rules |
|---|---|---|
| Security? | Yes – blocks access | No – default filter only |
| User can bypass? | No | Yes (choose "All records" scope) |
| Objects | Custom + many standard (see docs) | Account, Case, Contact, Event, Lead, Opportunity, Task, custom objects (check docs) |

---

### Q53. Restriction rule vs Private OWD + sharing — which? [Advanced]

- **Private OWD + sharing** is the main model; best when most users should see limited data.
- **Restriction rule** when most users should see broad data (Public Read Only) but a **specific segment** (contractors, a subsidiary) must see less. It avoids making OWD private for everyone and re-opening with dozens of rules.

---

## 9. View All / Modify All, Groups, Queues

### Q54. View All / Modify All (object) vs View All Data / Modify All Data (system)? [Basic]

| Permission | Scope | Notes |
|---|---|---|
| **View All** (object) | All records of **that object**, regardless of sharing | Good for e.g. "Auditors see all Applications" |
| **Modify All** (object) | Read/edit/delete/transfer/approve all records of that object | Includes View All |
| **View All Data** (system) | All records of **all objects** | Admin-level, overrides sharing everywhere |
| **Modify All Data** (system) | Edit/delete all data + many admin capabilities | Effectively admin |
| **View All Fields** (object, newer) | Read access to all fields on an object | Doesn't grant record access |

Object-level View All is the **least-privilege** way to give broad visibility on one object. Interview point: don't hand out View All Data to solve one object's visibility.

---

### Q55. What is a public group and why use nested groups? [Basic]

Collection of users/roles/other groups used as a sharing target, list view visibility target, report folder sharing, queue membership, etc. Nested groups simplify maintenance but deep nesting impacts sharing recalc performance.

---

### Q56. What is a queue? [Basic]

A holding area for records awaiting ownership (supported for Leads, Cases, custom objects, Orders, Knowledge article versions, Service Contracts, etc.). Records owned by a queue are visible to queue members (they can take ownership). Queues are used with assignment rules, Omni-Channel routing, and flows.

- Queue members: users, roles, roles & subordinates, public groups.
- Queue email notifications.
- Records owned by a queue: members + those above members in hierarchy get access.

---

### Q57. Queue vs Public Group? [Basic]

- **Queue** can **own** records; group can't.
- **Group** is a sharing target; queue isn't used in sharing rules as a target (you'd share with a group).
- Both have members.

---

### Q58. How do report folder and list view visibility relate to sharing? [Intermediate]

Folder/list view sharing controls who can **see the report/list definition**. The data inside still respects each viewer's record & field access (except **dynamic dashboards** "run as specified user", which show the running user's data to all viewers — see file 04).

---

### Q59. "Transfer Record" permission vs owner change rights? [Intermediate]

Owners can transfer their own records; users with **Transfer Record** permission (and Edit) can transfer others' records they can edit; Leads/Cases with Public Read/Write/Transfer allow anyone. Owner change removes manual shares and team members (unless "keep team" option) and can re-run assignment/sharing.

---

## 10. Experience Cloud Sharing

### Q60. How do Experience Cloud licenses affect sharing? [Intermediate]

| License | Role-based sharing? | Typical users | Sharing tools |
|---|---|---|---|
| **Customer Community** (high-volume) | **No roles** | B2C customers, students | **Sharing Sets**, Share Groups |
| **Customer Community Plus** | Yes (roles) | B2B customers needing reports, delegated admin | Roles, sharing rules, sharing sets |
| **Partner Community** | Yes (roles) | Resellers, channel partners | Roles, sharing rules, leads/opps |
| **External Apps** licenses | Varies | Custom portals | |

---

### Q61. What is a sharing set? [Intermediate]

Grants **high-volume (no-role) external users** access to records whose lookup matches the user's **Account** or **Contact** (e.g., all `Application__c` where `Applicant_Contact__c = User.ContactId`). Supports access through lookups on the record to Account/Contact (including some indirect paths). Configured in **Setup → Digital Experiences → Settings → Sharing Sets**.

**Share Groups**: share records **owned** by high-volume users with **internal users** (e.g., let a support team see cases created by community users).

---

### Q62. What is the guest user and what are guest user security rules? [Advanced]

The **guest user** represents unauthenticated visitors of a public site. Since the Winter '20–'21 guest user security hardening:
- **Guest external OWD is Private** for all objects (can't be opened).
- Access only via **guest user sharing rules** (criteria-based, Read Only).
- Records created by guests are **owned by a default internal owner**, not the guest.
- Guests can't be added to queues/groups; "View All Users" off; secure guest user record access enforced.
- Apex/flows executed by the guest run as the guest user — beware `without sharing` code paths exposing data (classic security-review finding).

---

### Q63. A community user can't see their own Cases. Troubleshoot. [Intermediate]

1. Profile/PS: Read on Case; Case tab in the site.
2. External OWD Private → need sharing set (Case.ContactId = User.Contact) or role-based access for Plus licenses.
3. Case record's `ContactId/AccountId` populated correctly.
4. Site navigation/component audience filters.
5. FLS on displayed fields.
6. If created via guest flow: owner is the default guest owner — sharing set still applies if ContactId matches.

---

### Q64. How do you let partner users see each other's leads in the same partner account? [Intermediate]

Partner roles (Executive/Manager/User) — give partner users manager roles or share with the "Partner Account role and subordinates" via sharing rules; or use sharing sets (if high-volume). Enable "Super User Access" for partner/customer plus super users to see records owned by others in their account.

---

## 11. Security in Code

### Q65. How do you enforce security in an `@AuraEnabled` method returning records to LWC? [Intermediate]

```apex
public with sharing class StudentController {
    @AuraEnabled(cacheable=true)
    public static List<Contact> getStudents(Id programId) {
        return [
            SELECT Id, Name, Email
            FROM Contact
            WHERE Program__c = :programId
            WITH USER_MODE
            LIMIT 200
        ];
    }
}
```
- Class `with sharing` (record access) + `WITH USER_MODE` (CRUD/FLS + sharing).
- Use bind variables (prevent SOQL injection); `String.escapeSingleQuotes` for dynamic SOQL, or `Database.queryWithBinds`.
- LWC `lightning-record-*` / UI API components already honor FLS and sharing.

---

### Q66. What runs in system mode by default? [Intermediate]

- Apex (object/field perms ignored; sharing depends on keyword).
- Record-triggered/scheduled/autolaunched flows (system context without sharing).
- Anonymous Apex executes **as the current user** (it won't compile if it references objects/fields the user has no permission for) — don't use it to reason about how production classes behave.
- Triggers run in system context (`without sharing` behavior) — classes they call follow their own declarations.

---

### Q67. What is `Security.stripInaccessible` and when would you use it over `WITH USER_MODE`? [Advanced]

`stripInaccessible` removes fields the user can't access from records (READABLE, CREATABLE, UPDATABLE, UPSERTABLE) and returns a `SObjectAccessDecision` with `getRecords()` and `getRemovedFields()`. Use it when you want **graceful degradation** (show what's allowed) rather than throwing exceptions; e.g., sanitizing user input before DML from an LWC form.

---

### Q68. What does `System.runAs` do in tests regarding security? [Intermediate]

Enforces the **record sharing** of the specified user in test code (not CRUD/FLS — unless your code uses user mode, which then checks the runAs user's perms). Also allows mixed DML in tests (setup + non-setup objects). Use to test that a `with sharing` controller hides records from users without access, and that permission sets grant expected access (assign PS in the test).

---

### Q69. How would you test sharing logic with permission sets in Apex tests? [Advanced]

```apex
@IsTest
static void advisorCanSeeSharedApplication() {
    User advisor = TestFactory.createUser('Minimum Access - Salesforce');
    insert new PermissionSetAssignment(
        AssigneeId = advisor.Id,
        PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Advisor'].Id
    );
    Application__c app;
    System.runAs(new User(Id = UserInfo.getUserId())) {
        app = new Application__c(Name='A1', Advisor__c = advisor.Id);
        insert app; // trigger creates Application__Share
    }
    System.runAs(advisor) {
        Assert.areEqual(1, [SELECT COUNT() FROM Application__c WHERE Id = :app.Id]);
    }
}
```

---

## 12. Troubleshooting Scenarios

### Q70. "User can't see a record." Walk through your debugging process. [Intermediate]

A structured top-down approach (say it in this order):

1. **Is the user active / logged in correctly?** (login hours/IP, correct org/app.)
2. **Object access**: does the user have **Read** on the object (profile + all perm sets/PSGs, minus muting)? Use *User → Permission Set Assignments* / *View Summary* ("User Access Summary").
3. **Tab/App**: object tab visible? (UX only, but users often mean "can't find".)
4. **Record access**: Open the record as admin → **Sharing** → **Expand List** → find user → **Why?** Or query `UserRecordAccess`. Or **"Login as"** the user (if admin login-as is enabled).
   - OWD for the object (internal vs external).
   - Owner and the owner's role vs the user's role — is the user above the owner? Is "Grant access using hierarchies" disabled on that custom object?
   - Sharing rules: does any rule cover it? Recalculation pending? Is the user actually in the target group?
   - Teams/territories: account team member? Territory assignment correct, model active?
   - Manual share removed due to owner change?
   - MD child: does user have access to the **master**?
   - Implicit sharing expectations (Contact under an Account they can't see).
5. **Restriction rules** on that object matching the user.
6. **Scoping rules / list view filter** – maybe they *can* access but the list view hides it.
7. **Field-level**: they see the record but not fields → FLS.
8. **Record type / layout / Dynamic Forms visibility** — they see the record but not sections.
9. **Experience Cloud**: external OWD, sharing sets, license type.
10. **Recently changed?** Check Setup Audit Trail for permission/OWD changes.

Close with the fix + principle of least privilege (grant via a perm set or sharing rule, not by making OWD public).

---

### Q71. A manager can't see a subordinate's custom object records. Why? [Intermediate]

- "Grant Access Using Hierarchies" is **unchecked** on that object.
- Manager is not actually above the owner in the **role** hierarchy (the `ManagerId` field on User doesn't matter for sharing!).
- Manager lacks object Read permission.
- Record is owned by a **queue** (the hierarchy applies to queue members only).
- A restriction rule applies.

---

### Q72. A user can see a record but can't edit it. Why? [Intermediate]

Object Edit permission missing; record shared Read Only; FLS read-only on fields; record **locked** by an approval process; validation rule/flow error; layout read-only; record type not assigned for edit of picklist; Lightning page component lacks edit; record is a detail and user has only Read on master with the MD sharing setting "Read/Write"; record owned by a queue the user isn't part of.

---

### Q73. Users can see Opportunity Amount in reports even though it's hidden on the layout. Fix? [Basic]

Layout hiding isn't security. Remove **Read FLS** for Amount on their profile/perm sets. Reports and list views respect FLS.

---

### Q74. Sales reps should see all Accounts but only their own Opportunities. Design. [Basic]

- Account OWD: **Public Read Only** (or Read/Write if editing is OK).
- Opportunity OWD: **Private**.
- Role hierarchy gives managers subordinate opps.
- Note implicit parent sharing doesn't matter here since accounts are already public.

---

### Q75. Support agents should see all Cases of their region only, and managers across regions. Design. [Intermediate]

- Case OWD Private.
- Criteria-based sharing rules: `Region__c = 'EMEA'` → Public Group "EMEA Support" (Read/Write). One rule per region (or Apex managed sharing if regions are dynamic).
- Managers above regional roles via hierarchy, or a "Global Support Managers" group with View All on Case (object-level).
- Optional: Omni-Channel queues per region for routing.

---

### Q76. Students (community users) must only see their own applications and documents. Design. [Intermediate]

- Customer Community license (no roles) → **Sharing set**: `Application__c.Applicant__c` (Contact lookup) = User.Contact.
- Files: `ContentDocumentLink` with visibility `AllUsers` on records they can access; set file sharing settings to "Set by record".
- External OWD Private.
- Guest flows for public application form create records owned by internal default owner; then relate to the student's contact after registration.

---

### Q77. An integration user is getting `INSUFFICIENT_ACCESS_OR_READONLY` on updates. Troubleshoot. [Intermediate]

- Object Edit permission missing on the integration user's perm sets.
- Record not shared with the integration user (Private OWD) → grant "Modify All" on that object to the integration user (least privilege per object) or ensure ownership/sharing.
- Record locked (approval).
- FLS read-only on a field being updated (error usually `INVALID_FIELD_FOR_INSERT_UPDATE`).
- Lookup to a record the user can't see (`INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY`).

---

### Q78. What's `INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY`? [Intermediate]

Thrown when inserting/updating a record that references (lookup/MD/OwnerId) a record the running user can't access, or when inserting a share for a record the user can't share. Classic in Apex sharing code and in data loads with private parents. Fix: run in proper context, grant access to parent, or use a system-context process.

---

### Q79. Business wants "HR records invisible to everyone, including managers and admins except HR". Possible? [Advanced]

- OWD Private, **uncheck Grant Access Using Hierarchies** (custom object), share with HR group via sharing rule.
- Remove View All / Modify All on that object from all non-HR perm sets.
- **System Administrators with View All Data/Modify All Data will still see them** — can't hide from them via sharing. Options: limit who has admin, use a custom admin profile without View All Data, **Shield Platform Encryption** (protects data at rest, not from authorized users), Event Monitoring for audit, or a restriction rule (verify whether it applies to View All Data users per current docs).
- Be honest in interviews: true "hide from admins" isn't how Salesforce is designed.

---

### Q80. After an owner change, a colleague lost access to a record. Why? [Basic]

They had **manual sharing** (RowCause Manual) or were on an **opportunity/account team** that wasn't kept — both are removed on owner change (account teams of the previous owner may be removed depending on transfer options). Use criteria-based sharing or Apex sharing reasons (custom objects) for durable access.

---

### Q81. Users report a list view shows records they shouldn't see. Investigate. [Intermediate]

- Check OWD (maybe Public Read Only).
- Role hierarchy placement (are they above?).
- Sharing rules recently added (Setup Audit Trail).
- Object-level **View All** or **View All Data** in a newly assigned PSG.
- Team memberships.
- Implicit parent access (seeing Accounts because they own child Opps — expected).
- Then fix with least privilege and possibly restriction rules.

---

### Q82. How would you audit "who has access to object X / field Y" across the org? [Advanced]

- There's no single native "who has access to X" report; combine the **User Access Summary** (per user), permission set **Object Settings**, and SOQL on the permission tables:
```sql
SELECT Parent.Name, Parent.IsOwnedByProfile, PermissionsRead, PermissionsEdit
FROM ObjectPermissions WHERE SobjectType = 'Application__c'

SELECT Parent.Label, PermissionsRead, PermissionsEdit
FROM FieldPermissions WHERE Field = 'Application__c.SSN__c'

SELECT Assignee.Name FROM PermissionSetAssignment WHERE PermissionSet.Name = 'Advisor'
```
(`PermissionSet.IsOwnedByProfile = true` rows represent profiles.)
- Also the **Security Health Check** and **Salesforce Optimizer** / **Security Center** (paid) for org-wide posture.

---

### Quick Revision

| Topic | Remember |
|---|---|
| Layers | Org → Object → Field → Record |
| Profile | One per user, minimal; defaults & layouts |
| Perm Set / PSG | Additive; PSG bundles; muting only within PSG |
| OWD | Most restrictive baseline; internal vs external |
| Hierarchy | Can disable only for custom objects |
| Sharing rules | Owner/criteria/guest; only extend; target groups/roles/territories |
| Manual share | Removed on owner change |
| Apex sharing reasons | Custom objects only; survive owner change |
| Restriction rules | Only declarative way to narrow access |
| Scoping rules | Default filter, not security |
| View All (object) | Least-privilege broad visibility on one object |
| Sharing sets | High-volume community users |
| Apex | System mode by default — use `with sharing` + `WITH USER_MODE` |
