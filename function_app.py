"""Invoice processor: Azure Functions (Python v2 programming model).

Flow
  1. A supplier CSV lands in blob container `invoices-incoming`      -> process_invoice (blob trigger)
  2. Parsed result is written to `invoices-processed/<name>.json`    (blob output)
  3. Invoices over the threshold / from unknown vendors are queued   -> `invoice-approvals` (queue output)
  4. Each queued invoice is posted to the approvals webhook          -> request_approval (queue trigger)
  5. Every morning a summary of the last 24 h is written             -> daily_summary (timer trigger)
"""
import json
import logging
import os
import urllib.request
from datetime import datetime, timedelta, timezone

import azure.functions as func

from invoices import settings
from invoices.pipeline import process_file

app = func.FunctionApp()
STORAGE = "AzureWebJobsStorage"


# source=EVENT_GRID: Event Grid pushes each new blob to /runtime/webhooks/blobs, so the app can scale to zero on
# Container Apps (a polling blob trigger would keep a replica alive scanning the container).
@app.blob_trigger(arg_name="blob", path="invoices-incoming/{name}", connection=STORAGE, source=func.BlobSource.EVENT_GRID)
@app.blob_output(arg_name="result", path="invoices-processed/{name}.json", connection=STORAGE)
@app.queue_output(arg_name="approvals", queue_name="invoice-approvals", connection=STORAGE)
def process_invoice(blob: func.InputStream, result: func.Out[str], approvals: func.Out[list[str]]) -> None:
    name = (blob.name or "unknown").split("/", 1)[-1]
    outcome = process_file(name, blob.read())
    result.set(outcome.document)
    if outcome.approval_messages:
        approvals.set(outcome.approval_messages)
    logging.info("processed %s: %d invoice(s) queued for approval", name, len(outcome.approval_messages))


@app.queue_trigger(arg_name="msg", queue_name="invoice-approvals", connection=STORAGE)
def request_approval(msg: func.QueueMessage) -> None:
    payload = msg.get_json()
    url = settings.approval_webhook_url()
    if not url:
        logging.warning("APPROVAL_WEBHOOK_URL not set; approval request for %s only logged", payload["invoice_id"])
        return
    req = urllib.request.Request(url, data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=10) as resp:  # failures raise -> message retried, then poison queue
        logging.info("approval requested for %s (HTTP %s)", payload["invoice_id"], resp.status)


@app.timer_trigger(arg_name="timer", schedule="0 0 6 * * *", run_on_startup=False)
def daily_summary(timer: func.TimerRequest) -> None:
    from azure.storage.blob import BlobServiceClient  # imported lazily: only this function needs the SDK

    account_url = os.environ.get("STORAGE_ACCOUNT_URL")
    if account_url:  # managed identity in Azure
        from azure.identity import DefaultAzureCredential
        service = BlobServiceClient(account_url, credential=DefaultAzureCredential())
    else:  # local development against Azurite
        service = BlobServiceClient.from_connection_string(os.environ[STORAGE])

    container = service.get_container_client(settings.processed_container())
    since = datetime.now(timezone.utc) - timedelta(days=1)
    counts = {"auto-approved": 0, "needs-approval": 0, "rejected": 0, "invalid-files": 0}
    for props in container.list_blobs():
        if props.last_modified < since or props.name.startswith("summaries/"):
            continue
        doc = json.loads(container.download_blob(props.name).readall())
        if doc["status"] == "invalid":
            counts["invalid-files"] += 1
        for inv in doc["invoices"]:
            counts[inv["decision"]["status"]] += 1

    day = datetime.now(timezone.utc).date().isoformat()
    container.upload_blob(f"summaries/{day}.json", json.dumps({"date": day, "counts": counts}), overwrite=True)
    logging.info("daily summary %s: %s", day, counts)


@app.route(route="health", methods=["GET"], auth_level=func.AuthLevel.ANONYMOUS)
def health(req: func.HttpRequest) -> func.HttpResponse:
    return func.HttpResponse(json.dumps({"status": "ok"}), mimetype="application/json")
