# 05 – Deployment, DevOps & Org Strategy

> Audience: Salesforce Developer (~2 yrs) preparing for 3+ yr roles. At 3+ years, interviewers expect you to have *owned* a deployment, not just built the metadata. Be ready to explain how code gets from your scratch org/sandbox to production safely, and what you do when it fails.
> Difficulty tags: **[Basic]** **[Intermediate]** **[Advanced]**. Written for the Winter '27 timeframe (Oct 2026). The `sf` CLI (v2) replaced the old `sfdx force:*` commands — always use `sf` syntax in interviews; mention you know the old names only if asked.

---

## Table of Contents

1. [Environments & Sandboxes](#1-environments--sandboxes) – Q1–Q8
2. [Change Sets & Metadata API](#2-change-sets--metadata-api) – Q9–Q15
3. [Salesforce DX, Scratch Orgs & Source-Driven Development](#3-salesforce-dx-scratch-orgs--source-driven-development) – Q16–Q23
4. [Packaging](#4-packaging) – Q24–Q30
5. [Git Branching & DevOps Center](#5-git-branching--devops-center) – Q31–Q34
6. [CI/CD with GitHub Actions](#6-cicd-with-github-actions) – Q35–Q38
7. [Deployment Mechanics: Tests, Quick Deploy, Destructive Changes](#7-deployment-mechanics-tests-quick-deploy-destructive-changes) – Q39–Q43
8. [Release Management & Org Strategy](#8-release-management--org-strategy) – Q44–Q45
9. [sf CLI Command Reference](#9-sf-cli-command-reference) – Q46–Q47
10. [Quick Revision](#quick-revision)

---

## 1. Environments & Sandboxes

### Q1. What sandbox types exist and how do they differ? [Basic]

| Type | Copies | Storage (approx.) | Refresh interval | Typical use |
|---|---|---|---|---|
| **Developer** | Metadata only | 200 MB data / 200 MB files | 1 day | Individual dev/config work, unit testing |
| **Developer Pro** | Metadata only | 1 GB data / 1 GB files | 1 day | Dev with larger test data sets, integration dev |
| **Partial Copy** | Metadata + sample of data defined by a **sandbox template** (up to ~10,000 records per selected object) | 5 GB data / files = prod | 5 days | QA, integration testing, demos |
| **Full** | Metadata + all data (template can limit objects; history/Chatter optional) | Same as production | 29 days | UAT, staging, performance testing, training |

Interview points:
- Numbers are defaults; quote "approximately" and say you'd confirm in *Setup → Sandboxes*.
- The number of sandboxes of each type depends on edition and purchased add-ons (Unlimited/Performance include a Full sandbox; Enterprise normally does not).
- Full sandbox refresh is slow (can take a day or more for large orgs) — plan UAT around it.

---

### Q2. What happens to users, emails and integrations when a sandbox is created or refreshed? [Intermediate]

- **Usernames** get the sandbox name appended: `jane@acme.com.uat`.
- **User emails** are changed to `jane=acme.com@example.com` (invalid) so users don't receive sandbox emails — you must manually fix emails for testers.
- **Email deliverability** defaults to *System email only* in new sandboxes.
- **Scheduled jobs** are copied in some cases but outbound integrations (Named Credentials pointing to prod endpoints) still point to production URLs — **a classic incident source**. Update endpoints after refresh.
- The **Org ID changes** on every refresh, so anything keyed by Org ID breaks.
- Data in a Developer/Dev Pro sandbox is empty; you load test data (sf data import tree, Data Loader, or a seed script).

**Best practice:** a **post-copy Apex class** implementing `SandboxPostCopy` runs automatically after create/refresh — use it to mask PII, fix Named Credential endpoints via custom metadata, deactivate integration users, and seed reference data.

```apex
global class SandboxSetup implements SandboxPostCopy {
    global void runApexClass(SandboxContext ctx) {
        System.debug('Org: ' + ctx.organizationId() + ' Sandbox: ' + ctx.sandboxName());
        // e.g. enqueue a job that masks Contact emails and seeds Custom Settings
        System.enqueueJob(new MaskContactEmailsJob());
    }
}
```

---

### Q3. How do you protect sensitive data in a Full or Partial Copy sandbox? [Intermediate]

- **Data Mask** (managed package / add-on from Salesforce) — anonymises, pseudonymises or deletes fields after refresh.
- Post-copy Apex scripts for simple masking.
- Sandbox templates to exclude sensitive objects entirely.
- Restrict who has access to Full sandboxes (they hold real production data and are within compliance scope — GDPR/DPDP Act).
- Shield Platform Encryption policies are copied, but key material handling differs — verify with the security team.

---

### Q4. What is a typical sandbox strategy for a mid-sized project? [Intermediate]

```
Dev sandboxes / scratch orgs (one per developer)
        │   feature branches
        ▼
  Integration (Dev Pro) ── CI validates every PR, merges deploy here
        ▼
  QA (Partial Copy) ── testers, regression
        ▼
  UAT / Staging (Full) ── business sign-off, performance, data migration rehearsal
        ▼
  Production
  (+ optional Hotfix sandbox kept in sync with prod)
```

- Each environment maps to a Git branch (see Section 5).
- Keep a **hotfix** path so a prod bug doesn't have to wait behind half-tested features in QA.
- Refresh lower sandboxes after each release so they don't drift from production.

---

### Q5. What is a sandbox template? [Basic]

A template selects which objects (and therefore records) are copied into a **Partial Copy** (required) or **Full** (optional) sandbox. Parent objects required by relationships are auto-selected. Use it to keep Partial Copy under its storage limit and to exclude sensitive objects.

---

### Q6. Can you clone a sandbox? [Intermediate]

Yes — **sandbox cloning** lets you create a sandbox from another sandbox (not just from production). Useful to copy the state of a configured sandbox (e.g., a "golden" training sandbox) without first deploying everything to production. The clone is the same type/licence as you choose and counts against your allocation.

---

### Q7. What happens to sandboxes during a Salesforce major release? [Intermediate]

Salesforce upgrades sandboxes on **preview instances** about 4–6 weeks before production. Whether your sandbox gets the preview depends on the instance it lives on, which you can influence by **refreshing during the preview window** (Salesforce publishes a "Sandbox Preview Guide" for each release). Use the preview sandbox to run all Apex tests and regression-test key flows before production is upgraded. See also Q55.

---

### Q8. Developer Edition org vs sandbox vs scratch org — when do you use each? [Basic]

| Org | Linked to prod? | Lifespan | Use |
|---|---|---|---|
| Developer Edition | No (free, standalone) | Long-lived (may be deactivated if inactive) | Learning, Trailhead, POCs, 1GP managed package development |
| Sandbox | Yes (copy of a prod org) | Until deleted/refreshed | Org-based development and testing with prod metadata |
| Scratch org | Created from a **Dev Hub**, shape defined by a JSON file | 1–30 days (default 7) | Source-driven dev, package development, CI test runs |

---

## 2. Change Sets & Metadata API

### Q9. How do change sets work? [Basic]

1. In the target org, set up a **deployment connection** that allows inbound changes from the source org (*Setup → Deployment Settings*).
2. In the source org, create an **outbound change set**, add components (and "View/Add Dependencies"), upload.
3. In the target, the **inbound change set** appears; **Validate** (runs tests) then **Deploy**.

Rules:
- Only between orgs **related to the same production org** (prod ↔ its sandboxes).
- Each upload is immutable — to change it you clone the change set and re-upload.
- Profiles in change sets only carry permissions for the *other components in the set*.

---

### Q10. What are the limitations of change sets? Why do teams move away from them? [Intermediate]

- **No deletion** of components (you must delete manually or use destructive changes via Metadata API).
- Not all metadata types are supported; some settings must be done manually.
- **No version control** — no history, no diff, no rollback, no code review.
- Manual, click-heavy, error-prone (forgotten components, wrong dependencies).
- Can't deploy between unrelated orgs (e.g., client sandbox → your Developer Edition).
- Hard to automate or repeat; no CI.
- Upload can be slow for large sets; you can't edit after upload.

**Interview line:** "Change sets are fine for a small admin team with occasional changes, but for a team with multiple developers I'd push for source control + sf CLI (or DevOps Center as a stepping stone) because we get review, history and repeatable deployments."

---

### Q11. What is the Metadata API? [Basic]

A SOAP-based API to **retrieve, deploy, create, update and delete** org customisations (metadata) as XML files described by a `package.xml` manifest. Everything — change sets, the sf CLI, IDE extensions, DevOps Center, third-party tools (Copado, Gearset, Flosum, AutoRABIT) — ultimately uses the Metadata API (or the Source Tracking layer on top of it) to deploy.

Related APIs:
- **Tooling API** — fine-grained access to dev metadata (ApexClass, debug logs, code coverage, `MetadataComponentDependency` for dependency queries).
- **Metadata API `deploy()` / `retrieve()`** are asynchronous; the CLI polls for status.

---

### Q12. What does a package.xml look like? [Basic]

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <types>
        <members>AccountTriggerHandler</members>
        <members>AccountTriggerHandlerTest</members>
        <name>ApexClass</name>
    </types>
    <types>
        <members>Account.Region__c</members>
        <name>CustomField</name>
    </types>
    <types>
        <members>*</members>
        <name>Flow</name>
    </types>
    <version>65.0</version>
</Package>
```

- `*` wildcard works for many (not all) types; it doesn't work for standard objects in `CustomObject` (list them explicitly).
- The `<version>` is the API version; keep it aligned with `sourceApiVersion` in `sfdx-project.json`. (API version numbers rise by one each release — confirm the current one for the release you're on.)
- Generate one with `sf project generate manifest --source-dir force-app --name package.xml` or `--from-org`.

---

### Q13. Source format vs Metadata API (mdapi) format? [Intermediate]

| Source format (SFDX) | Metadata API format |
|---|---|
| Objects decomposed: `objects/Account/fields/Region__c.field-meta.xml` | One big `objects/Account.object` file |
| Files end with `-meta.xml` | Different suffixes (`.cls` + `.cls-meta.xml`, `.object`) |
| Git-friendly — small files, fewer merge conflicts | Merge-conflict-prone |
| Used by `sf project deploy/retrieve` with `sfdx-project.json` | Used with `package.xml` and zip deploys |

Convert with `sf project convert source` (source → mdapi) and `sf project convert mdapi` (mdapi → source). The CLI converts automatically when deploying, so you rarely need to do it manually.

---

### Q14. Which components commonly fail or need manual steps when deploying? [Intermediate]

- **Profiles** — huge, org-specific; deploying a partial profile *overwrites only included permissions* but can still surprise you. Prefer **permission sets / permission set groups** in source control and keep profiles minimal. (Salesforce had announced and then postponed the end of permissions on profiles — treat "move permissions to permission sets" as best practice rather than a dated retirement.)
- **Standard value sets, picklists with record types** — record-type picklist assignments must be included.
- **Flows** — deploy as *Active* or *Draft* depending on the org's "Deploy processes and flows as active" setting; production requires test coverage for active autolaunched flows/processes only if that setting is on.
- **Settings** (e.g., Case Settings, Org Preferences), **Queues members**, **Email-to-Case routing addresses**, **Named Credential secrets**, **Connected App consumer secrets**, **Remote site/CSP trust URLs pointing to different endpoints** — often handled as pre/post-deployment manual steps.
- **Reports/dashboards in private folders**, **list views with "My" filters**.
- Features that must be **enabled in the target** first (Person Accounts, Knowledge, Omni-Channel, multi-currency, Data Cloud).

Always maintain a **deployment runbook** listing manual pre/post steps.

---

### Q15. How do you find dependencies before deleting or changing a field? [Intermediate]

- *Where is this used?* button on the field (Setup) — covers Apex, Flows, layouts, reports, etc.
- Tooling API `MetadataComponentDependency` query (GA for many types; very large result sets have limits).
- Search the Git repo (`grep -r "Region__c" force-app`) — fastest for code, LWC, Flows.
- Check external integrations (middleware mappings, Data Cloud data streams, reports scheduled externally) — not visible in the org.

---

## 3. Salesforce DX, Scratch Orgs & Source-Driven Development

### Q16. What is Salesforce DX and "source-driven development"? [Basic]

Salesforce DX is a set of tools and practices (sf CLI, scratch orgs, Dev Hub, source tracking, 2GP packaging, VS Code extensions) where **the Git repository — not an org — is the source of truth**. Orgs are disposable environments you deploy *to*; every change flows through version control, code review and automated deployment.

**Org-based development** (the opposite): the sandbox is the truth, and changes are moved with change sets. Easy to start, hard to scale.

---

### Q17. What is a Dev Hub? [Basic]

A production org (or a Developer Edition / trial for learning) with **Dev Hub enabled** (*Setup → Dev Hub*). It is required to:
- create and manage **scratch orgs**,
- create **unlocked and 2GP managed packages** and package versions.

Enabling Dev Hub in prod is safe and irreversible; you'll also typically enable **Unlocked Packages and Second-Generation Managed Packages** there.

---

### Q18. What is a scratch org and how is it defined? [Intermediate]

A temporary, empty, fully configurable org created from a Dev Hub using a **definition file**:

```json
// config/project-scratch-def.json
{
  "orgName": "Acme Dev",
  "edition": "Enterprise",
  "features": ["PersonAccounts", "Communities"],
  "settings": {
    "lightningExperienceSettings": { "enableS1DesktopEnabled": true },
    "securitySettings": { "passwordPolicies": { "enableSetPasswordInApi": true } }
  }
}
```

```bash
sf org create scratch --definition-file config/project-scratch-def.json \
  --alias feature-123 --duration-days 7 --set-default --target-dev-hub DevHub
sf project deploy start          # push source (tracked)
sf org assign permset --name Acme_Admin
sf data import tree --plan data/sample-data-plan.json
sf org open
```

Key facts:
- Lifespan 1–30 days (default 7); then deleted automatically.
- Active and daily scratch org creation limits depend on the Dev Hub edition.
- **Org shape** (`sf org create shape`) and **snapshots** can capture the features/settings of an existing org — handy when the org has many features enabled (check availability for your Dev Hub).
- Scratch orgs have **source tracking**, so `sf project deploy start` / `retrieve start` move only changes.

---

### Q19. Scratch orgs vs Developer sandboxes — which would you pick? [Intermediate]

| Scratch org | Developer sandbox |
|---|---|
| Starts empty — forces the repo to be complete and deployable | Has all prod metadata (and "hidden" config) |
| Created in minutes, disposable | Refresh limited to once per day; creation slower |
| Ideal for package development and CI | Ideal for org-based dev in a big, unmodularised org |
| Hard for huge monolithic orgs with many managed packages and features | Works with any org complexity |

Many enterprise teams (and most SI/consulting projects) use **Developer sandboxes with source tracking enabled** — you get `sf project retrieve start` / `deploy start` tracking in sandboxes too (*Setup → Dev Hub → Enable Source Tracking in Developer and Developer Pro Sandboxes*).

---

### Q20. What is source tracking? [Intermediate]

The org records which metadata changed since the last sync (scratch orgs and, when enabled, Developer/Developer Pro sandboxes). The CLI uses it to:
- `sf project retrieve start` with no arguments → pull only what changed in the org,
- `sf project deploy start` with no arguments → push only local changes,
- `sf project retrieve preview` / `deploy preview` → see what would move and detect **conflicts** (changed in both places).

Without tracking (UAT/prod), you deploy explicitly by `--source-dir`, `--metadata` or `--manifest`.

---

### Q21. What is in an sfdx-project.json? [Basic]

```json
{
  "packageDirectories": [
    { "path": "force-app", "default": true },
    { "path": "unpackaged" }
  ],
  "name": "acme-crm",
  "namespace": "",
  "sfdcLoginUrl": "https://login.salesforce.com",
  "sourceApiVersion": "65.0"
}
```

`packageDirectories` lists folders of source (and, for packages, `package`, `versionName`, `versionNumber`, `dependencies`); `packageAliases` maps package names to IDs (`0Ho…` package, `04t…` version).

---

### Q22. What does the .forceignore file do? [Basic]

Like `.gitignore`, but for the CLI: listed paths are **never deployed or retrieved**. Typical entries: `**/jsconfig.json`, `**/.eslintrc.json`, `**/__tests__/**`, `**/profiles/**` (if you don't manage profiles), org-specific settings, `package.xml` used only for retrieval.

---

### Q23. Walk me through your daily source-driven workflow. [Intermediate]

1. `git checkout -b feature/JIRA-123-case-routing` from `develop`.
2. Spin up a scratch org or use my tracked Dev sandbox.
3. Build: Apex/LWC in VS Code; declarative changes (fields, flows, layouts) in the org UI.
4. `sf project retrieve start` to pull the declarative changes into source; review the diff in Git (remove noise like unrelated profile changes).
5. Write/update tests; run `sf apex run test --tests MyClassTest --result-format human --code-coverage`.
6. Commit with a meaningful message, push, open a PR.
7. CI validates the PR against the integration org (check-only deployment + tests + static analysis with Salesforce Code Analyzer).
8. Peer review → merge → CI deploys to the integration sandbox → promoted through QA/UAT → production in the release window.

---

## 4. Packaging

### Q24. What package types exist on Salesforce? [Basic]

| Type | Who uses it | Upgradeable | Namespace | IP protected | Notes |
|---|---|---|---|---|---|
| **Unmanaged** | Templates, sharing samples | No — once installed, it's just org metadata | No | No | Can't be upgraded; components become editable |
| **Unlocked (2GP)** | Internal enterprise teams | Yes (versioned) | Optional | No — code visible & editable in subscriber (changes overwritten by next upgrade) | Modularise a big org into deployable units |
| **Managed 1GP** | ISVs (legacy approach) | Yes | Required | Yes | Built in a packaging org; still widely used by older AppExchange apps |
| **Managed 2GP** | ISVs (current recommendation) | Yes | Required | Yes | Built from source with the CLI and a Dev Hub; supports multiple packages sharing a namespace |

---

### Q25. What is an unlocked package and why would an enterprise use one? [Intermediate]

An unlocked package is a **versioned, installable container of metadata** created from source in the CLI. Benefits:
- **Modularity** — split a monolithic org into domains (`core-data-model`, `case-management`, `integrations-zoho`) with declared dependencies.
- **Versioning & upgrade** — install `04t…` version 1.3.0, upgrade to 1.4.0; **components removed from a new version are deprecated/deleted** in the subscriber on upgrade (depending on settings) — cleaner than destructive changes.
- **Visibility** — *Setup → Installed Packages* shows what's installed and what each component belongs to.
- Admins can still hot-fix in prod (unlocked), but the next upgrade overwrites the change — so process discipline is needed.

**Org-dependent unlocked packages** (`--org-dependent`) skip validation of dependencies at build time and are validated at install — useful for very entangled orgs.

---

### Q26. How do you create and release an unlocked package version? [Intermediate]

```bash
# one-time
sf package create --name "acme-case-mgmt" --package-type Unlocked \
  --path force-app --target-dev-hub DevHub

# each release
sf package version create --package "acme-case-mgmt" \
  --installation-key-bypass --code-coverage --wait 30
sf package version promote --package "acme-case-mgmt@1.2.0-1"
sf package install --package "acme-case-mgmt@1.2.0-1" \
  --target-org uat --wait 20 --security-type AdminsOnly
```

- `--code-coverage` computes coverage; **a version must have ≥75% coverage to be promoted (released)**. Beta (unpromoted) versions can only be installed in scratch orgs/sandboxes.
- `--skip-validation` creates versions faster but they can't be promoted.

---

### Q27. 1GP vs 2GP managed packages? [Advanced]

| 1GP | 2GP |
|---|---|
| Source of truth is a **packaging org** | Source of truth is **version control** |
| One package per namespace | Multiple packages can share a namespace |
| Patch orgs needed for patches | Patch versions created from the CLI |
| Manual, org-centric | Scriptable, CI-friendly |

ISVs build new products on 2GP; Salesforce provides a path to migrate 1GP packages to 2GP (check the current ISVforce guide for availability).

---

### Q28. What are the restrictions of managed packages for the subscriber? [Intermediate]

- Code is hidden (`global` methods are the only callable API), components locked (some attributes editable, e.g., picklist values, help text depending on manageability).
- Package's Apex runs under its own **namespace with separate governor limits for certified (AppExchange) managed packages** for some limits (e.g., SOQL/DML per namespace) — but CPU time and heap are shared across the transaction.
- Removing components in a managed package requires deprecation; `global` signatures cannot be removed once released.
- Subscribers can't see package debug logs unless the ISV grants access (subscriber support/login access).

---

### Q29. When would you *not* use packaging for an internal project? [Intermediate]

- Small org / single team / tight timeline — package boundaries add overhead.
- Highly entangled legacy metadata where untangling costs more than it saves.
- Teams without the CLI/Git maturity; start with source-driven deploys via sf CLI or DevOps Center first, then package later.

**Answer pattern:** "I'd first move to source control with org-based deploys, then carve out well-bounded modules (e.g., an integration layer) into unlocked packages."

---

### Q30. How are package dependencies declared? [Advanced]

```json
"packageDirectories": [
  {
    "path": "case-mgmt",
    "package": "acme-case-mgmt",
    "versionNumber": "1.3.0.NEXT",
    "dependencies": [
      { "package": "acme-core", "versionNumber": "2.1.0.LATEST" }
    ]
  }
],
"packageAliases": {
  "acme-core": "0Ho...",
  "acme-case-mgmt": "0Ho..."
}
```

Install dependencies in order (base package first); in CI, script the installs in dependency order before installing the dependent package. `.LATEST` resolves to the latest version of the dependency at version-create time.

---

## 5. Git Branching & DevOps Center

### Q31. What branching strategy would you use for Salesforce, and why? [Intermediate]
Git is the source of truth; orgs are deployment targets. Common model:
- `main` = what is in production.
- `release/x` or `uat` = what is in the UAT/staging sandbox (optional).
- `feature/<ticket>` = one branch per user story, created from main, reviewed through a pull request.

Flow: feature branch -> PR (static analysis + validate-only deploy + tests) -> merge to integration/UAT -> merge to main -> deploy to prod.
Key pain points: Salesforce metadata files (profiles, flows, layouts) merge-conflict easily, so keep PRs small, merge often, prefer permission sets over profiles, and deploy only the changed components (delta).
**Interview tip:** Say you prefer short-lived branches (trunk-based flavour) over long-lived ones because long-lived branches cause painful metadata conflicts.

### Q32. What is DevOps Center and how does it differ from change sets? [Intermediate]
DevOps Center is Salesforce's free, UI-driven, Git-backed release tool. Admins and developers create **work items**, work in a dev sandbox (or scratch org), have changes detected and committed to a feature branch, then promote through a **pipeline** (e.g. Integration -> UAT -> Production) with PR-based review.
Versus change sets: change sets are manual, have no version history, no diff, no rollback and cannot be automated. DevOps Center gives version control and traceability while hiding most Git complexity.
Limits: less flexible than a custom CLI pipeline (verify supported metadata types and current feature set in release notes). Many teams combine it with CI checks.

### Q33. How do you handle merge conflicts in metadata such as Profiles or Flows? [Advanced]
- Reduce the surface: use permission sets / permission set groups instead of profile edits; keep one Flow per object/purpose.
- Pull main into your feature branch frequently.
- For XML conflicts, resolve in the XML with a diff tool, then validate with `sf project deploy validate`; for Flows, prefer re-saving the flow in the org from the merged version and re-retrieving.
- For profiles, use `sf project retrieve` only for the specific changes and don't commit entire profile dumps.
- Agree on ownership: one person edits a given flow at a time.

### Q34. Which things should NOT be committed to the repo? [Basic]
Secrets (JWT private key, auth URLs, consumer secrets), `.sfdx/` and `.sf/` local folders, and org-specific data. Use `.gitignore` and `.forceignore` (the latter excludes metadata from deploy/retrieve, e.g. unwanted profiles or managed-package components). Store secrets in CI secret stores (GitHub Actions secrets).

---

## 6. CI/CD with GitHub Actions

### Q35. Describe a typical Salesforce CI/CD pipeline. [Intermediate]
1. Developer opens a PR to `main`/`uat`.
2. CI: install `sf` CLI, authenticate (JWT) to a sandbox, run PMD / code analyzer, Prettier/ESLint for LWC and Jest tests.
3. CI: **validate-only** deployment with required tests (`--test-level RunLocalTests` or `RunSpecifiedTests`).
4. Review + approval -> merge.
5. CD: deploy to the next environment; for production, run a validation first and then a **quick deploy** of the validated ID in the release window.
6. Post-deploy smoke checks and notification.

### Q36. Show a GitHub Actions workflow that validates a PR against a sandbox. [Advanced]
```yaml
name: validate-pr
on:
  pull_request:
    branches: [main]
    paths: ['force-app/**']

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }          # needed for delta/diff against base

      - uses: actions/setup-node@v4
        with: { node-version: '20' }

      - name: Install Salesforce CLI
        run: npm install --global @salesforce/cli

      - name: Authenticate with JWT
        run: |
          echo "${{ secrets.SF_JWT_KEY }}" > server.key
          sf org login jwt \
            --client-id "${{ secrets.SF_CLIENT_ID }}" \
            --jwt-key-file server.key \
            --username "${{ secrets.SF_USERNAME }}" \
            --instance-url https://test.salesforce.com \
            --alias ci-sandbox
          rm server.key

      - name: LWC Jest tests
        run: npm ci && npm run test:unit

      - name: Validate deployment (no changes saved)
        run: |
          sf project deploy validate \
            --source-dir force-app \
            --target-org ci-sandbox \
            --test-level RunLocalTests \
            --wait 60
```
Notes: use `--dry-run`/`validate` so nothing is saved; a delta tool (e.g. sfdx-git-delta plugin) can restrict the deploy to changed files. Secrets live in GitHub encrypted secrets. Some orgs prefer `--test-level RunSpecifiedTests` on PRs for speed.

### Q37. How does JWT authentication for CI work? [Intermediate]
Create a **Connected App** with "Use digital signatures" (upload the public certificate), enable OAuth scopes (api, refresh_token/offline_access), and pre-authorize the integration user via a permission set or profile. The CLI signs a JWT with the private key and exchanges it for an access token — no interactive login or stored password. Rotate certificates periodically. Note: for new orgs Salesforce is steering toward **External Client Apps** over Connected Apps (verify in current release notes).

### Q38. How do you promote the same build to UAT and Production safely? [Advanced]
Build once, deploy the same source/commit to each environment (do not re-edit per environment). Environment differences go in config: Named Credentials, Custom Metadata, Custom Settings, `sfdx-project.json` replacements / string replacement in CI. Validate against production ahead of time and keep the validation ID; deploy the same commit SHA everywhere to guarantee what was tested is what ships.

---

## 7. Deployment Mechanics: Tests, Quick Deploy, Destructive Changes

### Q39. What are the Apex test levels for deployment? [Basic]
| Level | Behavior |
|---|---|
| `NoTestRun` | No tests; allowed only for non-production targets (sandbox/dev) |
| `RunSpecifiedTests` | Runs only named classes/methods; each deployed class/trigger needs 75% coverage from those tests (verify current rules) |
| `RunLocalTests` | All tests except managed-package tests; the default for production deploys that include Apex |
| `RunAllTestsInOrg` | Everything including managed-package tests |

Production requires 75% overall org coverage (and every trigger with some coverage) for Apex deployments, with all tests passing. Aim for 85–90% with meaningful assertions.

### Q40. What is Quick Deploy? [Intermediate]
After a successful validation in production with tests run, you can deploy the validated package without re-running tests, if done within **10 days** (verify) of the validation. Shortens the release window to minutes.
```
sf project deploy validate --source-dir force-app --target-org prod --test-level RunLocalTests
sf project deploy quick --job-id 0Af... --target-org prod
```
Constraints: requires the validation ran tests (not `NoTestRun`) and no changes to the target org's relevant metadata that would invalidate it.

### Q41. How do you delete components with a deployment (destructive changes)? [Intermediate]
Include a `destructiveChanges.xml` (and a `package.xml`) in a Metadata API deploy:
```xml
<!-- destructiveChanges.xml -->
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
  <types>
    <members>Old_Field__c</members>
    <name>CustomField</name>
  </types>
  <version>62.0</version>
</Package>
```
```
sf project deploy start --manifest package.xml --post-destructive-changes destructiveChanges.xml --target-org prod
```
Use `--pre-destructive-changes` to delete before deploying (useful when new code replaces a dependency) and post when new metadata must go in first. Deletes fail if something still references the component. Deleted custom fields go to the recycle bin for 15 days. Change sets cannot delete components.

### Q42. A production deployment failed halfway. What do you do? [Advanced]
Metadata API deploys are **atomic by default** (`rollbackOnError`): if any component fails, nothing is committed. So: read the deploy result error list, fix the root cause (missing dependency, test failure, coverage, field-level security, API version), and re-validate. If a deployment succeeded but caused a defect, the fix is a **forward fix** or redeploying the previous commit from Git; data changes and destructive deletes are not rolled back automatically, so keep backups (data export) before risky changes.

### Q43. Common deployment errors and their causes? [Intermediate]
- *Missing dependency / "no such column"*: component not in manifest or order issue.
- *Test failures that pass in sandbox*: depend on org data (`SeeAllData`), different sharing, validation rules/required fields in prod.
- *Code coverage < 75%*.
- *"Entity is locked" / "UNABLE_TO_LOCK_ROW"*: concurrent Apex jobs or Flow activity; schedule outside peak.
- *Active flow can't be overwritten / version issues*: check flow status handling.
- *Permission/profile deploy errors* from missing fields or apps in target.

---

## 8. Release Management & Org Strategy

### Q44. How do you plan and govern a release? [Intermediate]
Release calendar (e.g. fortnightly), scoped release notes, regression/UAT sign-off in Full/Partial sandbox, change approval (CAB for large orgs), deployment in low-traffic window, communication to users, rollback/forward-fix plan, post-release verification. Keep a **release manifest** listing the work items, dependencies, manual steps (e.g. flow activation, data loads, permission assignment). Also account for Salesforce's three major releases per year (Spring, Summer, Winter): sandbox preview happens before production upgrade, so test critical flows in a preview sandbox.

### Q45. Single org vs multi-org strategy: how do you decide? [Advanced]
Single org: shared data and users, one 360 view, lower cost; risk is complexity, governor/limit contention, and conflicting teams. Multi-org: separation for regulatory/data residency, different business units, M&A, or independent release cadences; cost is integration, duplicated config, and fragmented reporting (mitigated by Data Cloud, MuleSoft, Salesforce Connect). Decide on data-sharing needs, compliance, ownership, release independence, and total cost. Relate to a multi-org Data Cloud project if you have worked on one: [describe your role and how data was unified].

---

## 9. sf CLI Command Reference

### Q46. Which `sf` commands should you know cold? [Basic]
```
sf org login web --alias dev                      # interactive login
sf org list
sf org create scratch --definition-file config/project-scratch-def.json --alias scr --duration-days 7
sf project deploy start --source-dir force-app --target-org dev
sf project deploy validate --manifest package.xml --target-org prod --test-level RunLocalTests
sf project deploy quick --job-id <id> --target-org prod
sf project deploy report --job-id <id>
sf project retrieve start --manifest package.xml --target-org dev
sf project generate manifest --source-dir force-app
sf apex run test --test-level RunLocalTests --result-format human --code-coverage --target-org dev
sf apex run --file scripts/anon.apex --target-org dev
sf data query --query "SELECT Id, Name FROM Account LIMIT 5" --target-org dev
sf data import tree --plan data/plan.json --target-org dev
sf package version create --package acme-core --installation-key-bypass --wait 20 --code-coverage
sf org open --target-org dev
```
**Tip:** Mention old `sfdx force:source:deploy` is retired in favour of `sf project deploy start`.

### Q47. How do you debug in CLI-based workflows? [Intermediate]
`sf apex tail log --target-org dev` streams debug logs; `sf apex get log`, `sf apex list log` for stored logs; `sf project deploy report` for deploy errors; `--json` output for scripting; `sf doctor` for CLI diagnostics. Use `sf apex run test --synchronous` for quick targeted tests.

---

## Quick Revision
- Git = source of truth; build once, promote the same commit.
- Validate in prod ahead of time, then Quick Deploy (within 10 days).
- `RunLocalTests` for prod Apex deploys; 75% minimum coverage.
- Destructive changes: `destructiveChanges.xml`, pre or post; change sets cannot delete.
- JWT + Connected/External Client App for CI auth; secrets in CI store.
- Metadata API deploy is atomic; fix forward or redeploy previous commit.
- Use `sf` v2 commands, not `sfdx force:*`.
