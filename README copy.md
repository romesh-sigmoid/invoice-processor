# Invoice Processor

Event-driven accounts-payable automation. Suppliers' invoice CSVs dropped into blob storage are parsed, checked against
approval rules, and either auto-approved or queued for a human approver. A daily summary is written each morning.

There is **no web server, no database and no Redis**: storage blobs and queues carry all state.
Infrastructure-as-code and CI/CD pipelines are **intentionally absent**. The master-devops-agent skill generates them.

| | |
|---|---|
| Runtime | Python 3.10+ |
| Framework | Azure Functions, Python v2 programming model (`function_app.py`) |
| Triggers | blob (`invoices-incoming/{name}`), queue (`invoice-approvals`), timer (`0 0 6 * * *`), HTTP `GET /api/health` |
| Outputs | blob (`invoices-processed/{name}.json`), queue (`invoice-approvals`), approvals webhook |
| State | Azure Storage (blobs + queues) only |

## Flow

```
supplier CSV ──► [invoices-incoming] ──blob trigger──► process_invoice ──► [invoices-processed]/<name>.json
                                                             │
                                                             └─ total > APPROVAL_THRESHOLD or unknown vendor
                                                                        ▼
                                          [invoice-approvals queue] ──queue trigger──► request_approval ──► APPROVAL_WEBHOOK_URL
timer 06:00 UTC ──► daily_summary ──► [invoices-processed]/summaries/<date>.json
```

## Layout

```
invoice-processor/
├── function_app.py          # the 4 functions (bindings only; logic lives in invoices/)
├── host.json                # Functions host config, extension bundle, retries
├── invoices/                # parser, rules, pipeline, settings (pure Python, unit-tested)
├── tests/                   # pytest
├── sample-invoices/         # CSVs to upload in a demo
├── scripts/simulate.py      # runs the pipeline locally without Azure
├── requirements.txt         # deployed with the function app
└── local.settings.json.example
```

## Run locally

```bash
python -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt
pytest
python scripts/simulate.py           # processes sample-invoices/ into out/
```

Full local host (needs Azure Functions Core Tools v4 and Azurite):

```bash
cp local.settings.json.example local.settings.json
azurite --silent &                   # local blob/queue emulator
func start
```

## Configuration

| Setting | Purpose |
|---|---|
| `AzureWebJobsStorage` | Storage account for triggers/bindings (use identity-based `AzureWebJobsStorage__accountName` in Azure) |
| `STORAGE_ACCOUNT_URL` | Blob endpoint used by `daily_summary` with managed identity |
| `APPROVAL_THRESHOLD` | Invoices above this total need approval (default 5000) |
| `APPROVED_VENDORS` | Comma-separated vendor names that may be auto-approved |
| `APPROVAL_WEBHOOK_URL` | Where approval requests are POSTed. Treat as a secret (it may embed a token) |
| `PROCESSED_CONTAINER` | Output container (default `invoices-processed`) |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Telemetry |
