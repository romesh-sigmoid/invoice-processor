# invoice-processor — function and settings details (input for specialists)

Repo/app name: `invoice-processor`. Resource short code: `invproc` (client-a naming `{type}-cla-invproc-{env}-weu`; Key Vault/storage 24-char limit).

Runtime: Python 3.11, Azure Functions v4 host, Python v2 programming model (`function_app.py`). Flex Consumption plan.

| Function | Trigger | Outputs |
|---|---|---|
| process_invoice | blob `invoices-incoming/{name}`, **source EventGrid** (needs Event Grid system topic on storage + subscription to `/runtime/webhooks/blobs?functionName=Host.Functions.process_invoice`, extension `blobs`) | blob `invoices-processed/{name}.json`, queue `invoice-approvals` |
| request_approval | queue `invoice-approvals` (poison: `invoice-approvals-poison`, maxDequeueCount 5) | HTTPS POST to `APPROVAL_WEBHOOK_URL` (outbound through hub firewall) |
| daily_summary | timer `0 0 6 * * *` (UTC) | blob `invoices-processed/summaries/<date>.json` |
| health | HTTP GET `/api/health`, anonymous | — |

App settings (names only):
- `AzureWebJobsStorage__accountName`, `AzureWebJobsStorage__credential=managedidentity`, `AzureWebJobsStorage__clientId` (identity-based host storage; no keys)
- `STORAGE_ACCOUNT_URL` (blob endpoint; daily_summary uses DefaultAzureCredential — needs `AZURE_CLIENT_ID` = UAMI client id)
- `APPROVAL_THRESHOLD` (default 5000), `APPROVED_VENDORS` (comma list), `PROCESSED_CONTAINER` (invoices-processed)
- `APPROVAL_WEBHOOK_URL` — **secret**, Key Vault reference (`APPROVAL-WEBHOOK-URL`)
- `APPLICATIONINSIGHTS_CONNECTION_STRING` (or `APPLICATIONINSIGHTS_AUTHENTICATION_STRING` with managed identity)

Managed identity RBAC on the storage account: Storage Blob Data Owner, Storage Queue Data Contributor, Storage Account Contributor (host), plus Key Vault Secrets User on the vault, Monitoring Metrics Publisher on App Insights.

Tests: `pip install -r requirements-dev.txt && python -m pytest`. Package excludes: tests/, sample-invoices/, scripts/, .devops/, infra/, .github/, Dockerfile, *.md, local.settings.json*.
