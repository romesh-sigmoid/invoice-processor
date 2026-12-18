# invoice-processor: deployment handover

Client profile: **example-client-a**. Azure, westeurope, Terraform, GitHub Actions, private networking.
Nothing has been provisioned or deployed. Every command below is **you run** and needs cloud access (E) and/or provisioning (F) for that environment.

## 1. Selected architecture

**Azure Functions on the Flex Consumption plan (code deploy), selected by the user; it was also the recommendation.**
The app is already an Azure Functions v2 Python app with no long-running server: an EventGrid-sourced blob trigger, a queue trigger, a timer and an HTTP health route. Traffic is low and bursty. Flex Consumption scales to zero, natively supports the Event Grid blob trigger the code uses, integrates with the spoke VNet, and reaches storage and Key Vault through private endpoints. No registry or container image is needed. Client-a lists Functions as its approved host for event workloads.
Alternative: Container Apps, using the existing Dockerfile (adds ACR, image build and scanning). Advanced: AKS (not a fit: no scale to zero, ops complexity 5/5).

Resource names (client-a pattern, short app code `invproc`): `rg-cla-invproc-<env>-weu`, `func-cla-invproc-<env>-weu`, `stclainvproc<env>weu`, `kv-cla-invproc-<env>-weu`, `id-…`, `asp-…`, `appi-…`, `evgt-…`, `pe-…-{blob,queue,vault,sites}`. `staging` is shortened to `stg`.

## 2. Files

```
.devops/
  codebase-analysis.json  requirements.json  recommendation.json
  deployment-plan.yaml    function-details.md  consent-log.md
  validation-report.json  DEPLOYMENT.md
infra/terraform/
  versions.tf  variables.tf  locals.tf  main.tf  storage.tf  keyvault.tf
  function.tf  network.tf  eventgrid.tf  outputs.tf
  environments/{dev,qa,staging,prod}.tfvars
  environments/{dev,qa,staging,prod}.backend.hcl
.github/workflows/ci-cd.yml
.funcignore
```
No existing file was changed. The `Dockerfile` stays as it is; this plan doesn't use it.

## 3. Validation

| Check | Target | Status | Detail |
|---|---|---|---|
| plan schema and naming | .devops/deployment-plan.yaml | passed | all names within Azure limits |
| terraform fmt | infra/terraform | passed | |
| terraform rules (built-in) | infra/terraform | passed | |
| terraform validate | infra/terraform | not executed | needs a provider download (C), and local Terraform 1.4.6 is older than the required 1.5. It also runs in CI (`infra-validate` job, TF 1.9.8) |
| tflint | infra/terraform | blocked | not installed (release binary, permission C) |
| actionlint | .github/workflows/ci-cd.yml | blocked | not installed: `brew install actionlint` (C) |
| pipeline gate rules (built-in) | .github/workflows/ci-cd.yml | passed | SHA pins, OIDC, approvals, concurrency |
| hadolint | Dockerfile | blocked | not installed: `brew install hadolint` (C); built-in rules passed |
| dockerfile rules (built-in) | Dockerfile | passed | |
| secret exposure scan | repo | passed | |
| terraform plan | per environment | not executed | needs E (subscription access) |

Overall: **incomplete**. Nothing failed, but some checks didn't run.

## 4. Consent

- A (read repo): granted. D (write files): granted for `.devops/`, `infra/terraform/`, `.github/workflows/ci-cd.yml` and `.funcignore`.
- B: none. All five optional external skills (`azure:azure-prepare`, `azure:azure-validate`, `devops-skills:terraform-generator`, `devops-skills:github-actions-generator`, `devops-skills:github-actions-validator`) were not installed and the consent question went unanswered, so they're recorded as unavailable. The internal specialists did the work.
- C, E, F: not granted. Nothing was installed, no cloud access happened, nothing was deployed.

## 5. Deployment steps (per environment, in order)

### Before the first run (platform team / you)
1. A spoke VNet for each environment, peered to the hub, with:
   - an integration subnet delegated to `Microsoft.App/environments` (/27 or larger)
   - a private endpoint subnet
2. Hub private DNS zone IDs: `privatelink.blob.core.windows.net`, `privatelink.queue.core.windows.net`, `privatelink.vaultcore.azure.net`, `privatelink.azurewebsites.net`.
3. A Terraform state storage account in the platform subscription. Fill in `environments/<env>.backend.hcl`.
4. Fill the `<…>` placeholders in `environments/<env>.tfvars` (subscription, tags, workspace and subnet IDs, vendors).
5. Run Terraform with Terraform 1.5 or newer, from a host that can reach the private endpoints (the containers are created through ARM, so a host outside the VNet also works for the infrastructure).

### GitHub setup (names only)
- Environments `dev`, `qa`, `staging`, `prod`. `staging` and `prod` need **required reviewers**.
- One Entra app registration or UAMI per environment, with a **federated credential** for subject `repo:<org>/<repo>:environment:<env>`. Give it the role **Website Contributor** on `func-cla-invproc-<env>-weu`.
- Environment variables: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `RESOURCE_GROUP`, `FUNCTION_APP_NAME`.
- Repository variables: `DEPLOY_RUNNER` is a self-hosted runner label or group inside or peered to the spoke VNet. It's required, because the app's SCM and health endpoints are private. `BUILD_RUNNER` is optional.

### dev (repeat for qa, staging, prod; the env file changes)
```bash
cd infra/terraform
# E: reads subscription + state
terraform init -backend-config=environments/dev.backend.hcl
terraform plan -var-file=environments/dev.tfvars -out dev.tfplan
# F: creates resources
terraform apply dev.tfplan

# F: set the secret value (never in git/Terraform)
az keyvault secret set --vault-name kv-cla-invproc-dev-weu --name APPROVAL-WEBHOOK-URL --value "<webhook url>"   # from a host on the VNet

# F: first code deploy. Push to main (the pipeline deploys dev), or manually:
az functionapp deployment source config-zip -g rg-cla-invproc-dev-weu -n func-cla-invproc-dev-weu --src app.zip

# F: phase 2, the Event Grid subscription for the blob trigger
#   set enable_blob_event_subscription = true in environments/dev.tfvars, then:
terraform plan -var-file=environments/dev.tfvars -out dev.tfplan && terraform apply dev.tfplan
```

### prod (needs its own F authorization)
```bash
cd infra/terraform
terraform init -reconfigure -backend-config=environments/prod.backend.hcl
terraform plan -var-file=environments/prod.tfvars -out prod.tfplan
terraform apply prod.tfplan
az keyvault secret set --vault-name kv-cla-invproc-prod-weu --name APPROVAL-WEBHOOK-URL --value "<webhook url>"
# code: approve the `deploy (prod)` job in GitHub Actions
# then set enable_blob_event_subscription = true in prod.tfvars, plan and apply again
```
For staging the names use `stg`: `kv-cla-invproc-stg-weu`, `func-cla-invproc-stg-weu`.

Rollback: re-run the `ci-cd` workflow for the previous good commit (workflow_dispatch). Its artifact is kept for 30 days.

## 6. Open items

1. **Policy conflict, needs a decision.** The EventGrid blob trigger requires Event Grid to call the function's public hostname. The app has public access with a **default-deny** rule that admits only the `AzureEventGrid` service tag. Client-a says "no public endpoints in staging/prod". Choose one:
   - (a) get a security exception for the service-tag-restricted inbound, or
   - (b) change the code to Event Grid → Storage queue → queue trigger, which makes it fully private (code change).
2. **App short name `invproc`** is used in resource names because of the 24-character limit. Please confirm.
3. **Region** westeurope (client primary) is a default. northeurope DR isn't provisioned.
4. **Runners.** Deploys and the smoke test need a self-hosted runner in the VNet (`vars.DEPLOY_RUNNER`).
5. **Two identities.** The user-assigned identity does the work. The system-assigned identity is enabled only to resolve the Key Vault reference, and both get the `Key Vault Secrets User` role.
6. **Blobs-extension key in state.** The Event Grid webhook URL contains the blobs-extension key, so it's stored in Terraform state. Keep the state backend access-controlled.
7. **Alerts not generated.** Add alerts for poison queue `invoice-approvals-poison` depth > 0 and for function failures (needs an action group from the platform team).
8. **Unverified provider arguments.** `terraform validate` hasn't run anywhere yet. It runs in CI (`infra-validate`), or locally after upgrading Terraform to 1.5+ and allowing the provider download. The flex resource and `storage_account_id` container arguments need azurerm ≥ 4.30.
9. **Blocked linters.** To run them: `brew install actionlint hadolint`, plus the tflint release binary (permission C).
