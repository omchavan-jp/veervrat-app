# Deployment Runbook — Veervrat

The live runbook. **This must describe what is actually deployed**, not what we intend to
deploy. Update it in any infra PR.

Delivery rules live in [Git and Release Governance](documentation/25_Git-and-Release-Governance.md)
and Terraform rules in `documentation/21_Infrastructure-Conventions.md`. This file is the
procedure. [Governance rollout status](ops/github-governance-status.md) distinguishes agreed
gates from mechanisms actually implemented and verified.

---

## ⚠️ Azure is shut down (since 2026-12-27)

UAT and production are offline. Their databases, Redis instances, jobs, secrets, storage, image
registry, deployment identities and Terraform state no longer exist. The procedures below describe the environments as they were built. Read
[the shutdown record](ops/azure-shutdown-2026-12.md) before running Terraform, enabling CD or
restoring data.

---

## Delivery controls verified (2026-10-12)

Terraform state copies have been verified in dedicated shared/UAT/production containers.
The backend configuration merged in #350 and CD was restored. See
[state cutover evidence](ops/terraform-state-migration.md) before operating:
deployment verification is separate from the copy; scoped client activation and legacy
retirement are now recorded in the identity cutover evidence.

GitHub environment configuration was read back after activation: `build` permits branch
`main` and tags `prod-*`; `uat` permits only branch `main`; `prod` permits only branch
`main` for the trusted controller and requires `omchavan-jp` approval, with administrator bypass disabled.
Owner self-approval remains allowed. Desired settings live in
[environment-policy.json](.github/environment-policy.json). Production approval has
been verified in the owner-authorized `prod-2026-10-12` release through the native reviewer gate.
Active build/deployment paths now use separate verified identities. Legacy trusts/grants were
removed, and fresh federation to the old client was explicitly rejected. Build/UAT writes are
verified; production Terraform, migration, exact-digest promotion and private record writes
passed in [release run 38262172088/1](https://github.com/omchavan-jp/veervrat-app/actions/runs/38262172088).

The [scoped identity cutover](ops/azure-identity-cutover.md) stages candidate grants and
read-only verification before replacing active deployment credentials. Provisioning a new
resource group, subscription provider or IAM assignment requires a maintainer bootstrap apply;
routine deployment identities do not gain access-management authority to do this automatically.

## Digest-pinned UAT receipts

UAT digest deployment and receipt creation are verified in
[CD run 38142359832](https://github.com/omchavan-jp/veervrat-app/actions/runs/38142359832)
at commit `4fad255e6ba982066dd876e3ca91fa90c349e6dd`, after checked PRs #361/#362.
The private receipt is `receipts/uat/38142359832/1.json`. See
[release-control evidence](ops/release-controls-rollout.md) for limits and remaining work.
Build jobs export their exact pushed digests with full commit/run/attempt metadata. UAT consumes
those records, not a later lookup by SHA tag. Migration/maintenance/backup jobs and app images
use explicit references; apps retain their exact current references until migration succeeds.
Routine digest CD plans first and refuses deletion/replacement. Migration logs are scoped to
the selected execution, and inability to verify migration output stops app rollout.

After ready revisions, database/Redis readiness, cross-tier wiring and exact-main-commit checks
pass, CD writes `receipts/uat/<run>/<attempt>.json` in private durable record storage. The set
includes configured maintenance/backup images; it does not claim every job executed. A docs-only
deployment changes only web's digest while preserving the rest (unit-tested; a separate live
docs-only rollout has not been claimed). The receipt is not human acceptance.

For an accepted release, the owner selects CD operation `accept-uat` on main and supplies that
successful run/attempt plus a concrete, **non-secret** verification note. Workflow inputs/logs
may be public. Acceptance verifies the live exact set and evidence, then stores a separate
decision and an exact-commit acceptance index. Do not fabricate notes or accept on the owner's behalf.
Production promotion is verified in the deliberate accepted release below. Rollback is implemented
and source-tested, but has not been executed against production merely to test it.

Build handoff artifacts expire after seven days, but durable receipts/acceptance do not depend
on their later availability. A failed-only rerun cannot reuse a build artifact from a different
run attempt: rerun the full UAT workflow deliberately to produce a consistent attempt, never
silently relax artifact identity checks. A later deployment cannot overwrite historical receipts.

## Owner checklist for a planned production release

1. Select an actual successful UAT CD run/attempt, check its receipt and exercise the intended
   browser flows on [UAT](https://uat.veervrat.jnanaprabodhini.org). Health checks alone are not
   owner acceptance. Review migrations since production for compatibility, ordering and recovery.
2. In **Actions → CD → Run workflow**, choose branch `main`, operation `accept-uat`, the exact
   `uat_run_id`/`uat_run_attempt` and a concrete `verification_note` describing what you actually
   tested (at least six words, no secrets or personal data). Wait for `accept-uat` to succeed.
   A newer UAT image set refuses stale acceptance; retest/select the new receipt rather than bypass.
3. Create a new immutable `prod-YYYY-MM-DD` tag (or `-2`, `-3`, …) at that receipt's full commit
   SHA, not blindly at latest main: later Markdown-only merges may not represent a new UAT deploy.
   Push only that tag. The controller creates the GitHub Release and manifest automatically.
4. In **Actions → Production release**, inspect the prepared tag, application commit, controller
   commit, accepted digests and UAT note. The workflow runs from `main` even though its release
   tag may select an older accepted commit. Select **Review deployments → prod → Approve**
   only when ready for the infrastructure/migration/application changes now.
5. Require the deploy job, fresh exact-image/health verification and final private/public audit
   steps to finish successfully. A green endpoint or editable Release description alone does
   not prove completed release evidence. On failure, stop and assess actual state; do not rerun
   the controller or move/reuse the tag. Deliberate rollback is described below.

The first verified promotion used #365 commit `b9d5c0c7929908f5835a654e735110c801be4e68`,
receipt `38231047598/1` and owner acceptance `38261941774/1` for `prod-2026-10-12`.
For a subsequent release, select/test its actual UAT receipt and use a new tag/approval;
do not reuse that completed release request. [Rollout evidence](ops/release-controls-rollout.md)
separates the earlier non-deploying setup tests from this deliberate production deployment.

## Verified production release (2026-10-12)

[Release `prod-2026-10-12`](https://github.com/omchavan-jp/veervrat-app/releases/tag/prod-2026-10-12)
promoted exactly the accepted UAT digests without rebuilding. The main controller
`f32e5f9110a9e7a2c85246125000eb7e62049311` deployed application commit
`b9d5c0c7929908f5835a654e735110c801be4e68` after recorded owner acceptance and native approval.
Terraform kept old app references through verified migration execution
`veervrat-prod-migrate-yq6wmgs`, then deployed the approved set. Migration review against
the actual previous production commit `3037e8757ac3f069c36d2e678c8d18e0e3566f05` found only
the additive `product_docs_view` capability enum value; no field/data removal was included.

The deploy job and final private/public audit steps succeeded. Independent read-back confirmed
all four production app/job references match the manifest, sole active healthy app revisions,
database/Redis readiness, exact served production API wiring and a verified private success
outcome with its claim closed. Production web has `SENTRY_DSN` configured and
`PRODUCT_DOCS_MODE=off`; this does not claim a new Sentry delivery test, job execution for
every maintenance/backup job, or fresh production browser-flow acceptance.
The manifest/outcome digests and record keys are in [release evidence](ops/release-controls-rollout.md).
An independent read-only production plan with the exact deployed image references/commit
metadata returned no changes; no manual follow-up apply was performed.

### Owner confirmation (2026-10-15)

The maintainer subsequently reported "Everything is working in prod." This is owner-reported
production acceptance, separate from the automated 2026-10-12 release evidence above.
It is not an independently observed per-feature browser matrix or a separate WebSocket,
Sentry-delivery, backup-restoration or live-rollback drill. See the
[verification limits](ops/release-controls-rollout.md#owner-production-confirmation-2026-10-15).

### Authority of older command examples

The bootstrap and maintenance examples below explain underlying resources, not an alternative
routine production deployment path. Production releases use the owner checklist above and
`production-release.yml`; do not substitute mutable SHA tags for the accepted four digests.
Any exceptional bootstrap, secret/configuration repair, migration resolution or data-recovery
operation needs explicit maintainer authorization, exact deployed image preservation, a reviewed
normally locked plan when Terraform is involved, and independent outcome evidence. Stop if the
operation cannot satisfy the active authorization boundary; do not use a laptop apply to bypass
the native production gate, migration-output proof or release records.

## Historical deployment snapshot (2026-09-02)

The following image, health, login and resource observations describe that date, not a
fresh certification of today's deployment. Refresh live observations before operating.

**Both environments are live** on image `3037e87` (BullMQ hash-tag fix, PR #293).
`/ready` green on all four tiers. The `/api/v1` rewrite proxy is gone — browsers call the api
directly on its own hostname. Cookies are `Secure; SameSite=Lax` host-scoped.

✅ **Login works in both environments.** Email delivers via JP IT's SMTP relay, credential
signup completes verification, and Google OAuth is configured in UAT. Users exist in both
environments. The browser-verified checks (session persistence, CSRF across hosts) are confirmed.

✅ **Prod is correctly wired** — prod's web calls `api.veervrat.jnanaprabodhini.org`, `og:url`
names the prod domain, the old proxy path returns 404.

⚠️ **Both environments were stopped by the cost guard on 2026-09-02** and restored same day
via manual terraform deploy (see "Recovering from the cost guard" below). Root cause: BullMQ
CROSSSLOT errors flooded Log Analytics at ₹19,230 in 12 hours. Fixed by PR #293.

| Piece                | State                                                                                                                                                                                                                                                   |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Azure subscription   | `veervrat` · Central India · grant-funded (expires 2027-08-14)                                                                                                                                                                                          |
| Terraform            | `infra/terraform/` — `envs/shared`, `envs/uat`, `envs/prod` all applied, plans clean                                                                                                                                                                    |
| Container registry   | `veervratacr.azurecr.io` — `veervrat-api`, `veervrat-api-migrate`, `veervrat-web`                                                                                                                                                                       |
| CI/CD                | `ci.yml` + `integration.yml` (PR gates) · `cd.yml` (build → migrate → deploy). GitHub→Azure via OIDC, no stored secrets                                                                                                                                 |
| UAT Postgres         | `veervrat-uat-psql` (v18, Burstable B1ms) — running, **schema migrated** (`pg_trgm` allow-listed via `azure.extensions`)                                                                                                                                |
| UAT Redis            | `veervrat-uat-redis` (Azure Managed Redis, Balanced_B0) — running                                                                                                                                                                                       |
| UAT secrets          | `veervrat-uat-kv` — `database-url`, `redis-url`, `session-secret`, `postgres-admin-password`                                                                                                                                                            |
| UAT data             | ✅ **seeded** — 6 virtues, 35 weaknesses, 226 sentences, 82 exposures, 128 resolutions, 31 challenges                                                                                                                                                   |
| UAT compute          | api + web Container Apps **running** in `veervrat-uat-cae`, scale-to-zero when idle                                                                                                                                                                     |
| UAT web              | https://uat.veervrat.jnanaprabodhini.org (custom domain, live 2026-08-17) — internal: https://veervrat-uat-web.proudcoast-d3aa08a0.centralindia.azurecontainerapps.io                                                                                   |
| UAT api              | https://api.uat.veervrat.jnanaprabodhini.org (custom domain, live 2026-08-17) — **called directly by the browser**; the rewrite proxy was removed 2026-08-17. Internal: https://veervrat-uat-api.proudcoast-d3aa08a0.centralindia.azurecontainerapps.io |
| prod Postgres        | `veervrat-prod-psql` (v18, Burstable B1ms) — running, 35-day backup retention, schema migrated                                                                                                                                                          |
| prod Redis           | `veervrat-prod-redis` (Azure Managed Redis, Balanced_B0) — running                                                                                                                                                                                      |
| prod secrets         | `veervrat-prod-kv` — `database-url`, `redis-url`, `session-secret`, `postgres-admin-password`                                                                                                                                                           |
| prod data            | seeded (same content set as UAT)                                                                                                                                                                                                                        |
| prod compute         | api + web Container Apps **running** in `veervrat-prod-cae` on image `3037e87`, scale-to-zero (`min_replicas=0` — revisit once real traffic is expected). ⚠️ Both environments stopped by cost guard 2026-09-02 and restored same day                   |
| prod web             | https://veervrat.jnanaprabodhini.org (custom domain, live 2026-08-17) — internal: https://veervrat-prod-web.graydesert-a1bc836e.centralindia.azurecontainerapps.io                                                                                      |
| prod api             | https://api.veervrat.jnanaprabodhini.org (custom domain, live 2026-08-17) — **called directly by the browser**; the rewrite proxy was removed 2026-08-17. Internal: https://veervrat-prod-api.graydesert-a1bc836e.centralindia.azurecontainerapps.io    |
| DNS                  | **live** — per-record (not delegation, see `ops/PROJECT-STATUS.md` D14/O1); both custom domains bound with managed TLS certs as of 2026-08-17                                                                                                           |
| Email                | ✅ **delivering on both environments** — nodemailer over JP IT's relay (`dhoomketu.in:587`, STARTTLS). SMTP password set in both Key Vaults                                                                                                             |
| Object storage       | ✅ **Azure Blob wired for uploads** (#139, 2026-08-24) — `StorageProvider` seam with Azure Blob implementation. ⚠️ `content-overrides` still speaks S3 only (separate path)                                                                             |
| Search (Meilisearch) | deferred                                                                                                                                                                                                                                                |

---

## How code reaches each environment

The checked-in [CD workflow](.github/workflows/cd.yml) and
[deploy action](.github/actions/deploy-environment/action.yml) define executable behavior.
The following describes the active path; live verification is recorded above:

```
merge PR to main  →  classify paths  →  build changed app/web image set
                  →  deploy to UAT (app migrations only for app changes)

owner UAT acceptance → immutable prod-YYYY-MM-DD tag request
                    → protected-main controller validates evidence and publishes manifest
                    → native owner approval → promote exact digests → durable outcome
```

`production-release.yml` never builds images. It reads the accepted receipt, verifies exact
archived workflow attempts/checks, and creates the prerequisite GitHub Release/manifest.
After native `prod` approval it revalidates that published asset's SHA-256 digest and baseline,
persists the authorized manifest and claim privately, holds apps through migration, then moves
them to those exact digests. Configured migration/maintenance/backup references are included.
Historical tag workflow code cannot acquire the now-main-only production environment.

**A merge triggers only the affected UAT image set.** Changes under
`product-design/` build/deploy only the web image with its static Fumadocs
export; API and migration images remain on their current tag and no migration
runs. App changes retain the existing app deployment path; mixed pushes use
that path. Ordinary doc-only merges (`documentation/`, `ops/`,
`openspec/`, `spec/`, `.claude/`, any `*.md`) are skipped. Unknown paths default
to an app build. `prod-*` tags request production preparation, not another build.
Details and the reasoning for not making UAT tag-gated instead:
`documentation/21_Infrastructure-Conventions.md` §16.

Explicit production environment approval and separate cloud identities are configured.
A tag alone does not prove UAT acceptance or authorize production. Source tests, actual
UAT receipt verification and the first production-write verification are distinct evidence;
consult rollout status before claiming all three complete.

Fumadocs builds a static export from canonical `product-design/` sources inside
the web image. It is copied outside the public directory. Browsers enter at
the existing web domain's `/product-docs/*` route; the web gateway checks the
API's current session and `PRODUCT_DOCS_VIEW` grant before reading each file.
An admin can grant or revoke the capability per user. Production retains the
same bytes in its web image but sets the runtime gate to `off`, so tagged commits
containing design files do not expose the route. A docs-only UAT apply deploys
only a new web SHA while pinning API/migration images and skipping migration.
There is no separate docs Container App or public docs hostname.

**Historical rollout note:** the original internal renderer needed a conditioned
registry-scoped RBAC Administrator grant so CI could assign `AcrPull` to its
managed identity. The 2026-10-04 first apply failed before migration because
the grant was missing. PR #307 bootstrapped it; the static cutover superseded
the renderer. Its UAT Container App, identity, and `AcrPull` assignment are
removed by environment Terraform before a privileged shared-state apply
removes the temporary registry delegation. CI does not apply shared state.

Local development is `docker-compose` and is not a deploy target — no pipeline touches it.

---

## Standing up a NEW environment, from zero

The ordered sequence. Verified end-to-end twice — UAT (2026-08-16, by hand) and prod
(2026-08-16, Terraform). **Every arrow below is a step that broke at least once**, which is
why this is written as a sequence rather than a set of facts.

Read `documentation/21_Infrastructure-Conventions.md` §14 first — it lists the traps with
their guards. This section is the happy path; that one is why the path has this shape.

### 0. Prerequisites

- The environment name must be `uat` or `prod` (the module validates this — D10 allows no
  third deployed environment).
- `envs/shared` must already exist: it holds the container registry and the GitHub OIDC
  federated credentials, and the
  new environment's apps pull images from that registry.
- Azure CLI logged in to the `veervrat` subscription.
  ⚠️ **If `az` hangs with no output, check IPv6 before anything else** — see §14.

### 1. Infrastructure only — no apps, no image needed

```bash
cd infra/terraform/envs/<env>          # copy envs/prod/main.tf as the template
terraform init
terraform plan                          # read the summary line; expect ~23 to add, 0 to destroy
terraform apply
```

Creates the resource group, Key Vault, Postgres, Redis, Container Apps *environment*,
identities and alerting. **Deliberately no apps and no jobs** — `image_tag` is empty, so
`local.deploy` and `local.jobs` are both false.

Takes ~10 minutes; Redis alone is ~7.

**Decide these before applying — they are immutable after creation:**

| Setting                                | Why it cannot wait                                        |
| -------------------------------------- | --------------------------------------------------------- |
| `postgres_backup_retention_days`       | changing it later **replaces the server**                 |
| Key Vault `soft_delete_retention_days` | Azure rejects the change outright once set                |
| Postgres `zone`                        | assigned by Azure if unset, then shows as permanent drift |

Verify: `terraform plan` again → **No changes**.

### 2. Build and push images — all from ONE commit

CD does this automatically on merge to `main`. By hand:

```bash
SHA=$(git rev-parse --short HEAD)      # clean tree — the tag is a label you choose, nothing enforces it
az acr build --registry veervratacr --image "veervrat-api:$SHA" --file apps/api/Dockerfile .
az acr build --registry veervratacr --image "veervrat-api-migrate:$SHA" --target build --file apps/api/Dockerfile .
az acr build --registry veervratacr --image "veervrat-web:$SHA" --file apps/web/Dockerfile \
  --build-arg NEXT_PUBLIC_COMMIT_SHA="$SHA"
# Note: API_BASE_URL, SITE_URL, and FEEDBACK_MODE are RUNTIME env vars on the Container App,
# not build args. Only NEXT_PUBLIC_COMMIT_SHA is baked (it describes the image, not the
# environment). See §17 in documentation/21_Infrastructure-Conventions.md.
```

The `<default-domain>` is knowable **before the apps exist**:

```bash
az containerapp env show -n veervrat-<env>-cae -g veervrat-<env> \
  --query properties.defaultDomain -o tsv
```

**Then verify the tags actually exist** — Container Apps resolves the tag, not the build job:

```bash
for r in veervrat-api veervrat-api-migrate veervrat-web; do
  az acr repository show-tags --name veervratacr --repository "$r" -o tsv | grep -qx "$SHA" \
    && echo "ok $r" || echo "MISSING $r"
done
```

### 3. Create the jobs (still no apps)

```bash
terraform apply -var="image_tag=$SHA"
```

`image_tag` being non-empty creates the migrate and seed jobs. Apps stay absent because
`deploy_apps` defaults to false.

### 4. Migrate — before any app serves the new schema

```bash
az containerapp job start -n veervrat-<env>-migrate -g veervrat-<env>
az containerapp job execution list -n veervrat-<env>-migrate -g veervrat-<env> -o table
```

**Wait for `Succeeded`.** If it fails, read the logs and fix the cause — a failed Prisma
migration blocks every later one until a human resolves it (see the migrations section
below). Do not proceed to step 5 on a failed migration; the app would query columns that do
not exist.

### 5. Seed reference content

```bash
az containerapp job start -n veervrat-<env>-seed -g veervrat-<env>
```

Without this the environment is *serving* but not *usable* — no virtues, weaknesses or
sentences means no weakness test and no journeys. Verify from the job logs, which print row
counts per table (expect 6 virtues / 35 weaknesses / 226 sentences at time of writing).

### 6. Deploy the apps

```bash
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true"
```

### 7. Verify — the check that actually proves it

```bash
API=$(az containerapp show -n veervrat-<env>-api -g veervrat-<env> \
  --query properties.configuration.ingress.fqdn -o tsv)

curl -s "https://$API/ready"     # {"status":"ok","checks":{"database":"up","redis":"up"}}
curl -s "https://$API/api/v1/auth/check-username?username=probe"   # proves the schema landed
```

A green `/ready` means images, Key Vault secrets via managed identity, networking **and**
schema are all correct together. `/health` only proves the process started — it is not the
check that matters. First request after idle may be slow: `min_replicas = 0` means a cold
start.

**`/ready` is not sufficient on its own.** It checks each service in isolation and cannot tell
you whether the tiers are wired to *this* environment's peers — prod ran for a day with a green
`/ready` while its web tier talked to UAT's database. Also confirm:

```bash
WEB=$(az containerapp show -n veervrat-<env>-web -g veervrat-<env> \
  --query properties.configuration.ingress.fqdn -o tsv)

# The served HTML carries the api URL the browser will use — it must be THIS environment's api
curl -s "https://$WEB/login" | grep -o 'api[a-z.\-]*veervrat[a-z.\-]*'
```

CD runs this automatically (`.github/actions/deploy-environment`), but do it by hand for an
environment stood up outside the pipeline.

### 8. Confirm somebody can actually log in

**An environment is not finished until a human can sign in.** Easy to miss: `/ready` is
green, wiring is correct, content is seeded — and the environment is still unusable, because
health checks cannot see that there is no way in.

A freshly provisioned environment has **no users at all** — the seed loads content only. So
one of these must be true before the environment counts as done:

- Email is wired, so credential signup can complete verification (login refuses an unverified
  address), **or**
- Real Google OAuth credentials are in place — the Terraform default is
  `placeholder-not-configured`, which fails before reaching Google.

Both are now true for UAT (email wired 2026-08-17, Google OAuth configured). Prod has
email delivery; Google OAuth credentials are configured. See
`documentation/21_Infrastructure-Conventions.md` §18 for the original sequencing concern.

### 9. Record it

Update this file's *Current state* table and `ops/azure-account-facts.md` §5. The facts
file is the source of truth for what exists; if it disagrees with reality, reality is a bug
in the file.

---

## Database migrations — reviewed, ordered, and authorized

Migrations may run automatically as an ordered deployment step. Under the governance policy,
every production-changing step must follow explicit production approval. The older blanket
"never automatic" instruction is superseded; this documentation change does not activate the gate.
A bad migration against real user data is expensive to undo.

**They run as a one-off Container Apps Job inside Azure**, using the same image as the app.
Two reasons this is not done from a laptop:

1. Azure Postgres accepts connections from Azure services only. A local `prisma migrate
   deploy` is refused by the firewall. (Punching a temporary hole for your IP works, but
   leaves a security exception to remember to close.)
2. Running from a laptop risks a different Prisma version than the one in the image that
   will actually serve traffic.

**Order matters and is not negotiable:**

```
1. build + push image (tagged with the git SHA)
2. run the migration job on that image
3. deploy the app on that same image
```

Reversed, the app boots and queries columns that don't exist yet.

Migrations are **forward-only**. A bad migration is corrected with a new migration —
never `migrate reset` against a deployed database.

Every migration PR must state changes to schema/data, compatibility with the current and previous
app, rollout order, irreversible effects and recovery if migration or rollout fails. Before an
application rollback, explicitly check compatibility with the resulting schema. If the old app
cannot run safely, use a corrective migration or forward fix. Database restore is a separate,
owner-authorized recovery decision because it may lose newer writes.

### Active release procedure

This sequence is implemented by the owner checklist and trusted-main controller above.
Use [rollout status](ops/github-governance-status.md) for activation and verification evidence.
Do not create a production tag merely to test these gates.

1. Select a successful UAT deployment and its actual API/web/migration/backup image digests.
   A path-filtered deployment can contain mixed component versions; do not infer them from HEAD.
2. Verify required checks for the exact candidate commit and manually exercise the affected flows.
3. The owner records UAT acceptance: deployment, full commit SHA, digests, identity/time and
   meaningful verification notes. Retain the record when UAT advances.
4. Create a new date-based production tag targeting a commit in main history. Eligibility
   validation rejects missing checks, missing/mismatched acceptance, or missing artifacts.
5. Prepare a GitHub Release/manifest showing changes, evidence, intended image set and recovery
   considerations before production changes. Do not authorize a different image set after review.
6. Obtain the owner's production environment approval. The owner may self-approve for this
   iteration; administrator bypass is disabled. All production credentials and changing steps
   must remain behind this boundary, including Terraform and migrations.
7. Serialize the whole production operation across tags. Promote accepted digests without rebuild,
   run authorized migrations before the new app, and stop later stages when any step fails.
8. Verify deployment health and record success/failure, approvals and run links in the release.
   Missing outcome evidence is visible incomplete work, not a successful audit record.

For recovery, select a previous verified image set, assess schema compatibility, and use a new
recovery release record/tag with explicit approval. Never move an old tag or automatically restore
the database. Failure detection can be automatic; the rollback decision remains deliberate.

### Procedure

The job is defined in `infra/terraform/modules/environment/migration-job.tf` as
`veervrat-<env>-migrate`. It runs the **build**-stage image
(`veervrat-api-migrate:<sha>`) — *not* the runtime image, because `prisma` is a
devDependency and is pruned out of runtime, which ships the migration files but not the
tool that applies them.

**CD does this automatically** (`.github/actions/deploy-environment`). The SHA-tag commands
below document the historical mechanism, not the current digest-pinned production procedure.
For an exceptional failed-migration repair, obtain a reviewed recovery plan and explicit owner
authorization first, preserving all actual deployed digests and the production approval boundary.
Do not run these examples verbatim against current production or infer authorization from them.

```bash
ENV=uat   # or prod
SHA=<git sha of an image already in the registry>

# Move the JOB (not the apps) to the new image, then run it. The apps stay on the old image
# because app_image_tag holds them there — that is what enforces migrate-before-deploy.
#
# ⚠️ Never pass --image to `job start`. It does not override just the image: it replaces the
# whole container spec, dropping command, args and env. The execution then runs the image's
# default entrypoint with no DATABASE_URL, migrates nothing, and exits 0 — reported as
# Succeeded. Prod ran three such "successful" migrations against an empty database.
cd infra/terraform/envs/$ENV
terraform apply -var="image_tag=$SHA" -var="app_image_tag=$CURRENT_SHA" -var="deploy_apps=true"
az containerapp job start -n veervrat-$ENV-migrate -g veervrat-$ENV

az containerapp job execution list -n veervrat-$ENV-migrate -g veervrat-$ENV -o table
# Job logs: the replica is reaped quickly, so `logs show` usually misses them. Log Analytics
# is the reliable source — note ContainerAppName_s is EMPTY for jobs, so filter on the
# container name, and allow ~2 min for ingestion.
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(30m) | where ContainerName_s == 'migrate' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table

# Expect "N migrations found in prisma/migrations". No output at all means the container ran
# without its command — the migration did NOT happen, whatever the status says.

# Only once migrations succeed:
cd infra/terraform/envs/$ENV
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true"
```

**Recovering a failed migration.** Prisma records the failure (`P3018`) and refuses every
later `deploy` until a human states whether it rolled back — deliberately not automatic,
which is also why the job has `replica_retry_limit = 0`:

```bash
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true" \
  -var='migrate_command=migrate resolve --rolled-back <migration_name>'
az containerapp job start -n veervrat-$ENV-migrate -g veervrat-$ENV
# then re-apply with the default migrate_command and run the job again
```

`prisma migrate deploy` applies committed migrations only — it never generates one and
never resets. `replica_retry_limit = 0` is deliberate: re-running a partially-applied
migration should be a human decision, not an automatic retry.

---

## Seeding reference data — a separate job, deliberately not a migration

The app is unusable without reference content: virtues, subvirtues, weaknesses, sentences,
challenges, resolutions, exposures. You cannot take a weakness test or start a journey
against an empty database, so a freshly-migrated environment is *serving* but not *usable*.

**Seed is not part of migrations, on purpose:**

- Migrations are **schema**, one-shot and forward-only. Seed is **content**, idempotent
  (`src/database/seed.ts` uses upserts) and re-runnable.
- Put seeding in a migration and it can never be re-run — and every content correction (a new
  virtue, fixed Marathi wording) would need a fresh migration, which cannot be edited once
  applied anywhere.
- Content changes on a product cadence and gets product review; schema changes on an
  engineering cadence. Different lifecycles should not share a mechanism.

It reuses the **same one-off job machinery as migrations** — same build-stage image (it needs
`ts-node`, which like the `prisma` CLI is a devDependency pruned out of runtime), same managed
identity, same manual trigger. Only the command differs:

```bash
# Seed has its OWN job (seed-job.tf) with the command and DATABASE_URL already wired, so it
# is started with no overrides — same rule as migrate. Overridden executions also produce no
# retrievable logs, so you would not be able to tell whether it worked. See §21.
az containerapp job start -n veervrat-$ENV-seed -g veervrat-$ENV

# Verify by its output, not its exit code:
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(30m) | where ContainerName_s == 'seed' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table
# Expect "Seed complete:" followed by per-table counts.
```

Per **O11**, UAT holds seeded reference data and **never real users**. Prod gets the same
reference seed (Neon migration was cancelled — D19; prod was created fresh and seeded).

---

## Environment variables

Runtime secrets come from the environment's Key Vault (`veervrat-<env>-kv`) via managed
identity — never pasted into the portal, never committed.

### api

| Var                                         | Source                                                                                                | Notes                                                                                                                                                                                              |
| ------------------------------------------- | ----------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `DATABASE_URL`                              | Key Vault `database-url`                                                                              | generated by Terraform                                                                                                                                                                             |
| `REDIS_URL`                                 | Key Vault `redis-url`                                                                                 | generated by Terraform                                                                                                                                                                             |
| `SESSION_SECRET`                            | Key Vault                                                                                             | 32+ random chars                                                                                                                                                                                   |
| `NODE_ENV`                                  | `production`                                                                                          |                                                                                                                                                                                                    |
| `PORT`                                      | `3001`                                                                                                |                                                                                                                                                                                                    |
| `FRONTEND_URL`                              | the web app's URL                                                                                     | CORS + cookie origin                                                                                                                                                                               |
| `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` | Key Vault                                                                                             | ⚠️ **required at boot** — read via `getOrThrow` and _not_ in the Joi schema, so a missing value crash-loops the api with no friendly error                                                         |
| `GOOGLE_CALLBACK_URL`                       | must match the Google console exactly                                                                 | ⚠️ also required at boot                                                                                                                                                                           |
| `DATABASE_POOL_MAX`                         | default 10                                                                                            | ⚠️ the real limit is `POOL_MAX × maxReplicas + headroom ≤ server max_connections`. Burstable Postgres allows few connections; exhausting them fails every request at once, health probes included. |
| `SHUTDOWN_TIMEOUT_MS`                       | default 10000                                                                                         | must stay under the platform's SIGTERM→SIGKILL grace period                                                                                                                                        |
| `S3_*`                                      | unset for now                                                                                         | uploads degrade gracefully — chat image upload is disabled, nothing else breaks                                                                                                                    |
| `MEILI_*`                                   | unset                                                                                                 | search deferred                                                                                                                                                                                    |
| `PRODUCT_DOCS_MODE`                         | `granted` in UAT, `off` in prod; API enforces `PRODUCT_DOCS_VIEW` per-user grants and forces prod off |

### web — **runtime**, except the commit SHA

Rewritten 2026-08-17. These used to be build-time `NEXT_PUBLIC_*`, which broke under
"promote, never rebuild": one image carried UAT's values into prod, and prod's web tier
called UAT's api. See `documentation/21_Infrastructure-Conventions.md` §17.

Runtime — set on the Container App, changed with a restart, no rebuild:

| Var                        | Notes                                                                                                                                                           |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `API_BASE_URL`             | absolute api URL incl. `/api/v1`. The browser calls the api directly — there is no proxy                                                                        |
| `SITE_URL`                 | og:image / canonical URL base                                                                                                                                   |
| `FEEDBACK_MODE`            | `off` (nobody) or `granted` (holders of the `FEEDBACK_WIDGET` capability). Unrecognised values fail closed. Per-user grants via admin dashboard                 |
| `PRODUCT_DOCS_MODE`        | `granted` in UAT, `off` in prod. The gateway returns 404 before reading the static export when off; prod also forces off in code.                               |
| `PRODUCT_DOCS_STATIC_ROOT` | Set by the web Dockerfile to `/app/product-docs-export`, outside `public`. For local use, defaults to `product-design/tooling/out` relative to the web package. |

Build-time, and only these:

| Var                      | Notes                                                                                                                                                          |
| ------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `NEXT_PUBLIC_COMMIT_SHA` | build id attached to feedback reports — describes the _image_, so baking is correct                                                                            |
| `CONTENT_EDIT_ENABLED`   | runtime gate on api — routes 404 when false. The web side uses `dynamic()` to keep editor code in a chunk nobody on prod fetches. See §23 in infra conventions |

**The test before adding anything here:** does the value describe the _image_, or the
_environment the image runs in_? Only the former may be baked.

---

## Architectural gotchas that survived the move off Railway

These bit us before and will bite again if forgotten.

**Same-origin proxy and cookies.** On Railway, web and api sat on separate
`up.railway.app` subdomains — a public-suffix domain — so browsers treated the api's
session cookie as third-party and blocked it. The workaround was a Next.js rewrite proxying
`/api/v1/*` plus `SameSite=None`.

On a **shared custom domain** (`veervrat.jnanaprabodhini.org` + `api.veervrat.…`) this
whole problem disappears: set `COOKIE_SAMESITE=lax` and drop the proxy. Prefer that.

**WebSocket chat needs the custom domain.** Next.js rewrites do not proxy WebSocket
upgrades, so chat was broken on Railway. Two independent causes existed — that, and the
missing Socket.IO Redis adapter. **Both are resolved:** the adapter is fixed, and the
rewrite proxy is gone (browser calls the api directly on its custom domain). WS transport
has not been tested end-to-end yet.

**OAuth callback chicken-and-egg.** `GOOGLE_CALLBACK_URL` must exactly match the Google
console entry, and it should point at whichever origin makes the `Set-Cookie` first-party.

---

## External dependencies — what we do NOT run

Two pieces of the production stack are **not ours**, are **not on Azure**, and are **not in
Terraform**. Anyone deploying, migrating, or costing this system needs them stated plainly,
because none of it is discoverable from the code.

### DNS — managed by JP IT

`veervrat.jnanaprabodhini.org` is a **subdomain of Jnana Prabodhini's existing domain**, and the
records are added by **JP IT (Shantanoo Mahajan)** on their nameservers, per-record.

- We do **not** control the zone. Adding or changing a hostname is a **request to a person**, not
  a `terraform apply`. Plan for human turnaround.
- Four records are live: `veervrat`, `uat.veervrat`, `api.veervrat`, `api.uat.veervrat`.
- The Azure DNS zone left over from the abandoned NS-delegation plan was **removed 2026-08-24**
  (#80). DNS is per-record on `jnanaprabodhini.org` and changes go through JP's operator.
- ⚠️ The hostname must also be **bound to the Container App** on our side, and a managed
  certificate issued. DNS being live is not the same as the site working — that gap produced a
  404 on the real domain once, which looked like JP IT's problem and was ours.

**Cost: nil.** We use an existing domain. A standalone domain would be a new annual cost, and a
new thing to own.

### Email — JP IT's SMTP relay

Outbound mail goes through **JP IT's relay** (`dhoomketu.in:587`, STARTTLS), sending as
`do-not-reply-veervrat@notifications.jnanaprabodhini.org` — a dedicated *notifications*
subdomain, deliberately not staff mail, which is what resolved the sender-reputation concern
behind **D9**.

- Credentials are issued by JP IT and live in each environment's Key Vault (`smtp-password`),
  set **out of band** — Terraform creates the secret with a placeholder.
- ⚠️ `SMTP_SECURE=false` is correct: port 587 upgrades via STARTTLS. `true` means implicit TLS on
  465 and fails with an error that does not name the cause.
- Replaced Resend (D9), removing an external account and its 3,000/month ceiling.

**Cost: nil**, and no per-message ceiling.

### Why this matters beyond deployment

Both are **portability assets**. Neither depends on Azure, so both survive a move to any other
host untouched — email and DNS are simply not part of a cloud migration.

Both are also **organisational dependencies**: they rely on JP IT's goodwill and on one named
person's availability. That belongs in the risk register alongside the technical ones. If the
relationship or the person changes, the replacement costs are a paid mail service (~$10–20/month
at this volume) and a domain (~$10–15/year) — small, but not zero, and they would need owners.

---

## DNS cutover checklist

**DNS is live** — per-record CNAMEs on `jnanaprabodhini.org` (D14, not NS delegation). The
Azure DNS zone was destroyed 2026-08-24 (#80). All four hostnames resolve, custom domains
bound, managed TLS certs issued.

- [x] DNS records live: `veervrat`, `uat.veervrat`, `api.veervrat`, `api.uat.veervrat` (per-record CNAMEs, not delegation)
- [x] Custom domains + managed TLS certs bound to all Container Apps (2026-08-17)
- [x] Cookies set to `SameSite=Lax` — the `SameSite=None` workaround removed with the proxy
- [x] Next.js `/api/v1/*` rewrite proxy **removed** (2026-08-17) — browser calls api directly
- [x] Per-environment values moved to **runtime** — `API_BASE_URL`, `SITE_URL` are runtime env vars, not build args
- [x] `GOOGLE_CALLBACK_URL` updated in both environments and Google console
- [x] Email wired: SMTP via JP IT relay, delivering in both environments
- [ ] **Rotate the exposed secrets (O12):** GitHub PAT, `SESSION_SECRET`, R2 keys — all
      sat in plaintext in `apps/api/.env.railway`
- [ ] Verify chat WebSocket — Redis adapter fixed, but WS transport not yet tested end-to-end

---

---

## Bootstrapping the first admin

The admin dashboard is gated on the `ADMIN` role. Signup assigns `VRATARTHI`, the seed creates
no users, and changing roles requires an endpoint that already needs `ADMIN` — so a fresh
environment has a complete admin surface that nobody can open. The `grant-admin` job is the way
in.

**It matches on an existing account**, so that person must sign up in this environment first.

```bash
ENV=uat   # prove it here before prod

cd infra/terraform/envs/$ENV
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true" \
  -var='bootstrap_admin_email=someone@jnanaprabodhini.org'

az containerapp job start -n veervrat-$ENV-grant-admin -g veervrat-$ENV
```

Verify by its **output**, never its exit code (§21 — a job that reports Succeeded having done
nothing is the failure this project has already shipped once):

```bash
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(30m) | where ContainerName_s == 'grant-admin' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table
```

Expected:

```
granting ADMIN to someone@jnanaprabodhini.org (a1b2...)
roles: [VRATARTHI] -> [VRATARTHI, ADMIN]
audit event recorded: admin.role.bootstrap_granted
```

**Then reset the variable**, so the standing default targets nobody:

```bash
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true"
```

**Unverified addresses are refused.** Admin is effectively superadmin — any admin can add or
remove `ADMIN` on anyone — so handing it to an address nobody has proven they own is not a
default worth having. Override deliberately, and only for recovery (no admins left, mail
delivery broken):

```bash
terraform apply ... -var='bootstrap_admin_allow_unverified=true'
```

The override is recorded in the audit row's `emailVerified: false`, so it is visible later
rather than living in someone's memory.

**Other outcomes:**

| Output                            | Meaning                                                     |
| --------------------------------- | ----------------------------------------------------------- |
| `nothing to do`                   | no email configured — the job is safe to start unconfigured |
| `No user with email ...` (exit 1) | typo, or that account has not signed up here yet            |
| `already an admin — no change`    | idempotent; no audit row is written for a non-grant         |

**Keep the job after use.** The day admin access is lost — and the self-lockout guard is
per-person, so reaching zero admins is possible — this is the only way back in. Idle Container
Apps jobs cost nothing.

---

## Wiping an environment's users

⚠️ **The most destructive operation in this repository.** It removes every account and
user-linked PostgreSQL data. There is no undo short of a database restore (~10 minutes, and it
restores to a *new* server — see the restore runbook below).

**What it is for:** resetting a pre-launch environment — clearing test accounts before handing
UAT to real testers, or clearing the accounts created while proving prod works. Nothing else.

**What it is not for:** removing one person's data. That is the account-deletion flow, which
*anonymises* rather than deletes, because most of the 23 relations pointing at a user are
`Restrict` — deleting a single row is not something the schema permits. This job sidesteps that
with `TRUNCATE ... CASCADE`, which is only defensible when the answer is "all of them".

### What survives

The truncation closure is `users` plus the 31 tables that reference it, directly or
transitively. **`cms_pages` is not in it** — `updated_by_id` carries no foreign key — so the
terms and privacy documents survive, as does every seeded reference row (virtues, and the rest
of the catalogue). After a wipe the environment is a working, content-complete install with no
accounts, not an empty database.

**Current scope limitation:** this job only truncates PostgreSQL `users` and the tables in its
foreign-key dependency closure. It does not clear uploaded blobs, Redis data/queues, logs,
backups, or independent PostgreSQL records outside that closure. It is not a complete
account-data erasure across the environment. The intended cleanup and retention scope, and
any resulting job changes, are tracked in [issue #383](https://github.com/omchavan-jp/veervrat-app/issues/383).
Do not assume retained logs or backups should be deleted as part of a reset.

### Three guards

| Guard                                          | What it stops                                                                                                       |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `wipe_users_confirm` defaults to `""`          | the job exists but targets nothing; starting it unconfigured prints `nothing to do`                                 |
| the confirmation must **name the environment** | a value left set in one environment's config, or carried into another by a copied file, does nothing where it lands |
| refuses above **50 accounts**                  | a real user base is not a disposable dataset; past that number the answer is no                                     |

The second guard is why the variable is a string and not a boolean. `true` means the same thing
everywhere it appears; `uat` does not.

### Running it

```bash
ENV=uat   # prove it here before prod

cd infra/terraform/envs/$ENV
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true" \
  -var="wipe_users_confirm=$ENV"

az containerapp job start -n veervrat-$ENV-wipe-users -g veervrat-$ENV
```

Verify by its **output**, never its exit code (§21):

```bash
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(30m) | where ContainerName_s == 'wipe-users' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table
```

Expected:

```
Removing 6 account(s) and all data belonging to them, in uat.
Done. 0 accounts remain.
```

**Then reset the variable in the same sitting** — a standing armed confirmation is the whole
risk this design exists to avoid:

```bash
terraform apply -var="image_tag=$SHA" -var="deploy_apps=true"
```

### Other outcomes

| Output                                                  | Meaning                                                   |
| ------------------------------------------------------- | --------------------------------------------------------- |
| `WIPE_USERS_CONFIRM is not set — nothing to do.`        | unconfigured; safe                                        |
| `Refusing: ... is "uat" but this environment is "prod"` | the confirmation names somewhere else — the guard working |
| `Refusing: N accounts exist, which is more than 50`     | past the disposable-data threshold                        |
| `No users to remove.`                                   | already empty; idempotent                                 |
| `accounts remain` (exit 1)                              | the truncation did not take — investigate before retrying |

**Remove this job once the environment has real users.** Guard 3 will refuse on its own, but a
loaded mechanism with no legitimate remaining use is not something to leave lying in the
infrastructure.

---

## The scheduled cleanup job

`veervrat-<env>-cleanup-expired` runs nightly at **20:30 UTC (02:00 IST)** and deletes rows that
have expired and serve no further purpose: sessions, verification tokens and pending signups.

It is the only job here on a schedule rather than a manual trigger, and the only one with no
confirmation guard — every row it touches is already unusable, so running it twice or during live
traffic changes nothing anyone could have used. `invitations` is deliberately excluded despite
having `expires_at`: an expired invitation is a record a user can still see explained.

**Nothing alerts if it stops running.** Until #79 lands, the check is manual — read its last
execution:

```bash
ENV=uat
az containerapp job execution list -n veervrat-$ENV-cleanup-expired -g veervrat-$ENV \
  --query "[0].{name:name,status:properties.status,started:properties.startTime}" -o table
```

Then its output, which reports what it removed:

```bash
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(2d) | where ContainerName_s == 'cleanup-expired' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table
```

```
Cleanup complete:
  sessions: 128
  verification_tokens: 14
  pending_signups: 3
```

Zeros across several consecutive nights on an environment in real use is the signal worth
noticing — it means the job is running but matching nothing, which is more likely a broken query
than a genuinely clean database.

---

## Publishing a new version of the policy documents

Raising a document's version is what **re-prompts every user for consent**. It is a deliberate
act, not part of a deploy — which is why this is a manually-triggered job and why CD never runs
it.

⚠️ **Never publish a version bump before the consent re-prompt is deployed.** Both documents
promise, in English and Marathi, that a material change means being asked to accept the new
version. Publishing without a working prompt breaks that promise inside the document being
published.

**The rule the job applies**, per document:

| Database vs image        | What happens                                                                                                  |
| ------------------------ | ------------------------------------------------------------------------------------------------------------- |
| image version **higher** | published, text and title in both languages replaced                                                          |
| **equal**                | left alone — this preserves an edit an administrator made through the admin panel without raising the version |
| database **higher**      | **refused**, exit 1 — an older image is deployed, and publishing would roll the live policy backwards         |

```bash
ENV=uat   # prove it here first

az containerapp job start -n veervrat-$ENV-publish-policies -g veervrat-$ENV
```

Verify by its **output**, never its exit code (§21):

```bash
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(30m) | where ContainerName_s == 'publish-policies' | project TimeGenerated, Log_s | order by TimeGenerated asc" -o table
```

```
terms: published v1 -> v2
privacy: published v1 -> v2

2 document(s) published. Every user whose recorded consent is now behind will be asked to
accept again on their next visit.
```

**Then check the documents actually changed**, in both languages — an English-only publish is
worse than none, because half the readers would be shown one policy and consented to another:

```bash
B=https://api.$ENV.veervrat.jnanaprabodhini.org/api/v1   # prod: https://api.veervrat.jnanaprabodhini.org/api/v1
for K in terms privacy; do curl -s "$B/cms-pages/$K" | python3 -m json.tool | head -5; done
```

**Then confirm the prompt appears.** Sign in as a user who accepted the previous version; the
consent dialog should block the app until accepted, and not reappear afterwards. If it does not
appear, the version bumped and nobody was asked — the exact failure this ordering exists to
prevent.

---

## Setting a secret out of band — a restart is not enough

Several secrets are created by Terraform with a placeholder and their real value set afterwards:
`smtp-password`, `google-client-secret`, `sentry-dsn`. Setting the value in Key Vault is only
half the job.

**Container Apps caches Key Vault secret references.** Restarting a revision reuses the cached
value; only a **new revision** re-resolves it. (It also refreshes on its own roughly every 30
minutes, which is worse than it sounds — it means a change appears to have failed, and then
silently starts working later, so whoever tested it concluded the wrong thing.)

Observed on 2026-08-23: the DSN was set, the revision restarted, `/ready` returned 200, and the
app still logged `Error tracking DISABLED … placeholder-set-out-of-b`. Nothing was broken; the
container simply never saw the new value.

```bash
ENV=uat
NAME=veervrat-$ENV-api

# 1. Set the value from a file, so it never appears in shell history or the process list.
az keyvault secret set --vault-name veervrat-$ENV-kv --name sentry-dsn \
  --file ~/.secrets/veervrat/sentry-dsn-$ENV --encoding utf-8 -o none

# 2. Force a NEW revision. `revision restart` does not do this, and `revision copy` with no
#    changes is a no-op in Single revision mode.
az containerapp update -n $NAME -g veervrat-$ENV --revision-suffix sec$(date +%H%M) -o none
```

**Then verify by the app's own output, never by the configuration looking right:**

```bash
WS=$(az monitor log-analytics workspace show -g veervrat-$ENV -n veervrat-$ENV-logs --query customerId -o tsv)
az monitor log-analytics query -w "$WS" --analytics-query \
  "ContainerAppConsoleLogs_CL | where TimeGenerated > ago(15m) | where ContainerName_s == 'api' | where Log_s contains 'Error tracking' | project TimeGenerated, Log_s | order by TimeGenerated desc | take 2" -o table
```

`Error tracking enabled for "uat" at release <sha>` means it took. `DISABLED` means the revision
is still on the old value — repeat step 2.

⚠️ **Check nothing was dropped.** `az containerapp update` patches rather than replaces for
*apps*, unlike jobs (§21), but confirm rather than assume — compare the env-var count, image and
secret count before and after:

```bash
az containerapp show -n $NAME -g veervrat-$ENV \
  --query "{envs:length(properties.template.containers[0].env),image:properties.template.containers[0].image,secrets:length(properties.configuration.secrets)}" -o table
```

**The suffix is not tracked by Terraform** (`revision_mode = "Single"`, no `revision_suffix`), so
this creates no drift — the next CD deploy makes its own revision and re-resolves secrets anyway.
Which is the other way to do this: push any commit and let CD do it.

---

## Verifying rate limiting actually works

**Do this after any change to `trust_proxy_hops`, and once per environment after a platform
move.** Rate limiting is the one control in this system that fails completely silently: every
unit test passes, CI is green, the config looks right, and nothing is enforced. That is not
hypothetical — it was the state of both UAT and prod until #161, where seven requests against a
five-per-hour limit were all accepted.

**A passing test suite is not evidence here.** The defect was that the setting was never applied
to the running app, which no unit test can see. Only a measurement against a deployed
environment counts.

```bash
B=https://api.uat.veervrat.jnanaprabodhini.org/api/v1
C=probe-$RANDOM

# forgot-password is limited to 5/hour per client. The 6th must be refused.
for i in $(seq 1 6); do
  curl -s -X POST "$B/auth/forgot-password" -H 'Content-Type: application/json' \
    -H "Cookie: csrf-token=$C" -H "X-CSRF-Token: $C" \
    -d '{"email":"nobody-probe@example.com"}' | head -c 80; echo
done
```

Expected — the first five accepted, the sixth refused:

```
{"data":{"status":"sent"}}          ×5
{"statusCode":429,"error":"RATE_LIMITED","message":"Too many requests. Try again in ... seconds."}
```

`"status":"sent"` six times means **throttling is off**, whatever the configuration says. The
address is deliberately one that does not exist: the endpoint answers identically either way, so
no mail is sent.

### Confirming it keys on the client and not the proxy

The check above proves counting works. It does **not** prove the counter is per-client — if
`req.ip` were the ingress address, every caller on the internet would share one bucket and the
sixth request would still be refused. Distinguish them one of two ways:

- **From a second network** (a phone off wifi): one request must be accepted while the first
  client is still blocked.
- **From the audit log**: sign in as an admin and open a recent `auth.login_failure` row. Its
  `ipAddress` should be your real public address (`curl https://api.ipify.org`), not a `10.x`
  or `100.x` internal one. An internal address means `trust_proxy_hops` is too low.

If a client's own `X-Forwarded-For` changes which bucket it lands in, the value is too **high** —
the client is choosing its own key, which is worse than no limiting at all. Lower it.

---

## Verifying a deploy

```bash
curl https://<api-url>/health   # cheap liveness — process is up
curl https://<api-url>/ready    # actually pings Postgres + Redis
```

A green `/ready` means env vars, secrets and networking are all correct — it is the check
that matters. Then: sign up / log in through the web UI and confirm the session cookie is
set and a dashboard loads.

---

## Restoring the database from backup — rehearsed, not theoretical

**Rehearsed on UAT 2026-08-21** (#89). Before that date "we have backups" was a configuration
setting, not a demonstrated recovery. Never rehearse on prod.

⚠️ **Scope: this covers provider-managed backups only.** Those live inside the same Azure
subscription and the same region as the database they protect, and geo-redundant backup is
disabled in both environments. They therefore protect against **deletion, corruption and
operator error** — not against losing the region, and not against losing the subscription
itself.

A separate, encrypted nightly dump now exists for that case, and is pulled off Azure by
`scripts/pull-backups.sh` — **UAT since 2026-08-27, prod since `prod-2026-08-30`**, which is the
tag that created `veervratprodbackups` and the `veervrat-prod-backup` job. Restoring from one is
"Restoring from an off-site dump" below.

**Final backups:** see [the shutdown record](ops/azure-shutdown-2026-12.md) for where they are kept.
The rest of this section describes the nightly copies made while the environments ran.

⚠️ That copy still lives on **one laptop**, so it does not yet answer "what if we lose the
account" in a way anyone should rely on — losing the machine loses both environments' copies.
#267 tracks replacing it, and `pull-backups.sh --status` reports the position rather than assuming
it.

### The number that matters

**9 minutes 1 second** from command to a `Ready` server (19:03:00 → 19:12:01 UTC), B1ms / 32GB.
Deletion afterwards took 1m19s. Plan a recovery around ~10 minutes for the restore itself, plus
whatever re-pointing the app needs.

### ⚠️ You cannot restore in place

Flexible Server always restores to a **new server**. There is no "roll this one back". So a real
recovery is:

1. restore to a new server (~9 min)
2. verify it
3. **re-point the app at it** — the connection string lives in Key Vault (`database-url`), so this
   is a secret update plus a revision restart, not a Terraform change
4. decide what happens to the old server — and to Terraform state, which still references it

Step 4 is the one people meet at the worst moment. `prevent_destroy` is set on the Postgres
resource, so Terraform will not remove the old server for you.

### Doing it

```bash
ENV=uat   # never prod
RESTORE_TIME=$(python3 -c "import datetime;print((datetime.datetime.now(datetime.timezone.utc)-datetime.timedelta(minutes=12)).strftime('%Y-%m-%dT%H:%M:%SZ'))")

# Check the window first — PITR only reaches back backupRetentionDays.
az postgres flexible-server show -n veervrat-$ENV-psql -g veervrat-$ENV \
  --query "{retentionDays:backup.backupRetentionDays,earliest:backup.earliestRestoreDate}"

az postgres flexible-server restore \
  --name veervrat-$ENV-psql-rehearsal \
  --source-server veervrat-$ENV-psql \
  --restore-time "$RESTORE_TIME" \
  -g veervrat-$ENV --no-wait

until [ "$(az postgres flexible-server show -n veervrat-$ENV-psql-rehearsal -g veervrat-$ENV --query state -o tsv)" = "Ready" ]; do sleep 30; done
```

### Verifying it — connecting is the fiddly part

Postgres admits **Azure services only**, so a laptop cannot reach the restored server until you
say so. Add a rule **on the restored server only**, never the live one:

```bash
MYIP=$(curl -s https://api.ipify.org)
az postgres flexible-server firewall-rule create -g veervrat-$ENV \
  -s veervrat-$ENV-psql-rehearsal -n rehearsal-verify \
  --start-ip-address $MYIP --end-ip-address $MYIP
```

⚠️ The server is `-s/--server-name` here and `-n/--name` is the *rule*. Passing `-n` for the
server fails with an "unrecognized arguments" error that is easy to skim past as success — it
was, once. Confirm with `firewall-rule list` rather than trusting the create.

⚠️ `az postgres flexible-server execute` needs the `rdbms-connect` extension, whose `psycopg2`
fails on macOS with a missing `libpq`. Use a container instead — no local install, works anywhere:

```bash
PW=$(az keyvault secret show --vault-name veervrat-$ENV-kv --name postgres-admin-password --query value -o tsv)
docker run --rm -e PGPASSWORD="$PW" --platform linux/amd64 postgres:18-alpine \
  psql -h veervrat-$ENV-psql-rehearsal.postgres.database.azure.com -U veervrat_admin -d veervrat \
  -c "select count(*) from users;"
```

### What "verified" should mean

Row counts alone are weak — they look right in a stale snapshot too. Check that the restored
database is **internally consistent with its own history**:

- reference content matches the seed job's output (6 virtues, 33 subvirtues, 35 weaknesses,
  226 sentences, 128 resolutions, 82 exposures, 31 challenges)
- `_prisma_migrations` contains the **most recent** migration — proof that schema changes are
  captured, not just data
- state matches the audit log. In the rehearsal, `user_capabilities` held exactly one grant, and
  `audit_events` explained precisely why: every other grant had a matching revoke.

That last check is what distinguishes a real restore from a plausible-looking one.

### Clean up — part of the exercise, not an afterthought

```bash
az postgres flexible-server delete -n veervrat-$ENV-psql-rehearsal -g veervrat-$ENV --yes
```

The rehearsal server bills while it exists (~₹35/day at B1ms). Deleting it also removes its
firewall rule. Confirm the **live** server is still `Ready` afterwards.

### Retention, as configured

|                  | UAT      | Prod                                                                                          |
| ---------------- | -------- | --------------------------------------------------------------------------------------------- |
| Backup retention | 7 days   | **35 days** — the Flexible Server maximum, set at creation because it is immutable afterwards |
| Geo-redundant    | Disabled | Disabled                                                                                      |

⚠️ Geo-redundancy is off in both. A regional failure in Central India is not covered by this
procedure. That is a deliberate beta trade-off, not an oversight — but it should be a stated one.

---

## Restoring from an off-site dump

Different from the point-in-time restore above, and needed in a different situation. PITR
reaches back through Azure's own managed backups, which live in the same subscription as the
database — so it answers deletion, corruption and operator error, and answers nothing if the
subscription itself is gone. That is what the nightly dump exists for (#131,
`openspec/changes/offsite-backup`).

**Performed 2026-08-30, and this describes what was actually done.** Restoring from a logical
dump inherits none of PITR's assurance — it is a different operation, so it was rehearsed rather
than assumed.

### What you need, and what you deliberately do not

Two artefacts, both outside Azure:

1. **The dump** — `~/veervrat-backups/veervrat-<env>-<timestamp>.dump.enc`, put there by
   `scripts/pull-backups.sh`.
2. **The key** — `~/.secrets/veervrat/<env>-backup-encryption-key`, and a second copy in
   Bitwarden shared with another maintainer.

⚠️ **No `az`, no Key Vault, no Azure at all.** That is the point of the exercise, not an
incidental detail. If the subscription is what was lost then Key Vault went with it, so a
procedure that quietly reads the key from there proves the opposite of what it claims. The
rehearsal was done with the network irrelevant.

Note there is **one key per environment**. A prod dump will not open with the UAT key.

### The procedure

```bash
# 1 — decrypt. Nothing here reaches the network.
openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
  -in ~/veervrat-backups/veervrat-uat-<timestamp>.dump.enc \
  -pass file:$HOME/.secrets/veervrat/uat-backup-encryption-key \
  -out /tmp/dump.bin

# 2 — a scratch database. Never restore over a live one to "check" a backup.
createdb rehearsal            # or: psql -c 'CREATE DATABASE rehearsal;'

# 3 — restore
pg_restore -d rehearsal --no-owner --no-privileges /tmp/dump.bin

# 4 — check the DATA, not the exit code
psql -d rehearsal -c "SELECT count(*) FROM users;"

# 5 — clean up, including the decrypted plaintext
dropdb rehearsal && rm -f /tmp/dump.bin
```

`--no-owner --no-privileges` because the dump was taken with them: it restores into whatever
role you are using rather than demanding `veervrat_admin` exist on the target.

### What the rehearsal actually found

A 259,264-byte UAT dump restored into a scratch database: **54 tables, 10 users, 226 sentences,
176 audit events, 35 weaknesses**, `pg_restore` exit 0 with no errors, and spot-checked rows that
were real — a user created 2026-08-22, a genuine sentence.

The 10 users is the number that makes this evidence rather than a green tick: the same count had
been measured directly against UAT hours earlier, by an entirely different route. A restore that
merely completes proves less than one whose contents match something known independently.

### What this does NOT cover

- **Object storage.** The dump is the database only. Uploaded images in
  `veervrat<env>uploads` have their own copy problem and no answer yet.
- **Restoring into Azure.** This rehearsal restored locally. Putting a dump back into a fresh
  Azure Postgres adds provisioning, firewall and connection-string steps that have not been
  exercised.
- **Prod.** Prod backup exists since `prod-2026-08-30` (`veervratprodbackups` storage,
  `veervrat-prod-backup` job). Same procedure applies with the prod key.

## Recovering from the cost guard

The cost guard (`stop-veervrat` runbook, #93) historically stopped both environments.
Do not infer its current effect from the requested `maxReplicas: 0` value: that value can be
rejected by Azure. Inspect actual app/revision state and the automation execution evidence.
This documentation reconciliation did not execute or recertify the stop mechanism.

CD verifies migrations through execution-scoped Prisma output in Log Analytics. If
`daily_quota_gb` is also hit, new log ingestion is blocked until midnight UTC and rollout
correctly stops. An empty last-commit migration diff is not permission to bypass that proof.

### Procedure

1. Diagnose/fix the cause and inspect current resources, exact image references, migration
   state and any unfinished release claim. Coordinate with other operators and workflows.
2. If migration output cannot be verified, wait for ingestion recovery (normally midnight UTC,
   05:30 IST), then deliberately use the appropriate UAT deployment workflow. Do not skip proof.
3. Production uses the accepted-release controller. For rollback, use the separate procedure
   below after current-schema assessment; it deliberately skips migrations by design, not as a
   workaround for missing migration evidence. Controller attempts must not be rerun.
4. If actual infrastructure/configuration damage prevents that path, stop and obtain an explicit
   reviewed recovery decision. Generic direct Terraform applies are not an approved fallback.
5. Verify `/api/v1/ready` on both API hosts, actual served web/API wiring, exact healthy revisions
   and image references, and the resulting release/recovery audit. Health alone is insufficient.

### `daily_quota_gb` — the real-time cost guard for logging

Both Log Analytics workspaces have `daily_quota_gb = 2` (added 2026-09-02, PR #293). This caps
log **ingestion** at 2 GB/day. Past the cap, ingestion stops until midnight UTC; queries still
work.

At ~₹363/GB, the maximum daily cost from log ingestion is ~₹730. Without this cap, a logging
error loop consumed ₹19,230 in 12 hours on 2026-09-02 — faster than the 12–24 hour billing
pipeline could fire the budget alerts or cost guard.

When the quota is hit:
- New logs **cannot** be ingested (including migration job output)
- Existing logs **can** still be queried
- CD's migration verification fails (it reads Prisma output from Log Analytics)
- The quota resets at **midnight UTC** (05:30 IST)

**Do not raise `daily_quota_gb` without understanding the consequences.** If it is removed, the
cost guard (12–24 hour lag) is the only remaining protection against a logging spike.

---

## Rollback

Use `Production release` on `main`, operation `register-rollback`, before creating a new tag.
Supply `release_tag` (new immutable tag name), `rollback_tag` (previous successful
controller-verified release), `schema_compatible=true` and a concrete `schema_note`.
The request reads private production evidence; an arbitrary old tag is not an eligible target.
After the request succeeds, create that new tag at the selected target commit, inspect its
prepared manifest, and approve its separate native prod gate. The controller keeps current
infrastructure and permits only image/commit changes; it never reruns migration jobs.
If configuration drift or incompatible schema prevents this, stop and assess a forward fix.

Database migrations are forward-only and are **not** rolled back — correct them with a new
migration. Do not rerun production controller attempts or move/reuse release tags. If deployment
or audit fails, inspect the recorded failure and current actual state before a new request.
An unfinished private claim requires operator reconciliation, not a guessed success or bypass.

---

## Known gaps

| Gap                                 | Status                                                                                                                                                                                                         |
| ----------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| WebSocket chat                      | Redis adapter fixed, WS transport not tested end-to-end                                                                                                                                                        |
| ~~Content-editing object storage~~  | **Closed.** `content-overrides` now goes through `StorageProvider`, so it works on Azure Blob as well as S3. It was the last direct S3 consumer; `@aws-sdk/client-s3` is now used only by `S3StorageProvider`. |
| Search                              | Meilisearch deferred; three reads being moved to Postgres FTS (#194)                                                                                                                                           |
| Secret rotation (O12)               | GitHub PAT, `SESSION_SECRET`, R2 keys exposed in old `.env.railway`                                                                                                                                            |
| Off-site backup lives on one laptop | #267 tracks replacing `pull-backups.sh` local-only copy                                                                                                                                                        |

---

## Content-editing configuration (local/UAT only)

The existing local/UAT app lets an authorized content editor edit UI copy (en/mr) in-context
and publish changes as a PR. No separate developer environment was introduced by this rollout.
The runtime `CONTENT_EDIT_ENABLED` gate must be enabled on both tiers, and the person needs
the server-enforced `CONTENT_EDIT` capability. UAT enables the gate; production disables it
and refuses content editing. **Never enable it on production.**

Requires, on top of the normal vars:

| Var                               | Value                                                                                                                                                                             |
| --------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `CONTENT_EDIT_ENABLED` (web) | Runtime gate; must agree with API configuration. Do not use the retired build-time `NEXT_PUBLIC_CONTENT_EDIT` flag. |
| `CONTENT_EDIT_ENABLED` (api)      | `true` — master gate; routes 404 when false                                                                                                                                       |
| `ENVIRONMENT`                     | `local` \| `uat` \| `prod`. Named explicitly — `NODE_ENV` is `production` on UAT too. `content.edit` is refused outright when this is `prod` (O7)                                 |
| `FEEDBACK_MODE`                   | `off` \| `granted`. ⚠️ Must be set on the **api** as well as the web tier, or the widget is hidden rather than denied. `all` mode was removed                                     |
| `CONTENT_EDIT_GITHUB_TOKEN`       | fine-grained PAT, this repo only, Contents + PR write                                                                                                                             |
| `CONTENT_EDIT_GITHUB_REPO`        | `omchavan-jp/veervrat-app` — confirm against `gh repo view` before setting; the repo has moved owners once already (2026-08-24) and a move to `jnanaprabodhini` is planned (#132) |
| `CONTENT_EDIT_GITHUB_BASE_BRANCH` | `main`                                                                                                                                                                            |

Overrides stage under `content-overrides/` through the injected `StorageProvider`, including
provider-specific not-found translation inside each adapter. The former direct-S3 blocker is
resolved; infrastructure conventions §28 records UAT read/write verification on 2026-09-05.
This reconciliation source-checks that boundary and the runtime configuration; it does not
claim a new production content-editing test (the feature is deliberately unavailable there).
