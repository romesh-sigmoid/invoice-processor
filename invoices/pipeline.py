"""Pure processing step shared by the blob trigger and the local simulator."""
import json
from dataclasses import asdict, dataclass
from datetime import datetime, timezone

from . import settings
from .parser import InvoiceParseError, parse_invoices
from .rules import decide


@dataclass
class ProcessResult:
    document: str          # JSON written to the processed container
    approval_messages: list[str]  # one queue message per invoice needing approval


def process_file(name: str, content: bytes) -> ProcessResult:
    processed_at = datetime.now(timezone.utc).isoformat()
    try:
        invoices = parse_invoices(content)
    except InvoiceParseError as exc:
        doc = {"source": name, "processed_at": processed_at, "status": "invalid", "error": str(exc), "invoices": []}
        return ProcessResult(json.dumps(doc, indent=2), [])

    threshold, vendors = settings.approval_threshold(), settings.approved_vendors()
    results, messages = [], []
    for inv in invoices:
        decision = decide(inv, threshold, vendors)
        results.append({**inv.to_dict(), "decision": asdict(decision)})
        if decision.status == "needs-approval":
            messages.append(json.dumps({
                "source": name, "invoice_id": inv.invoice_id, "vendor": inv.vendor,
                "total": str(inv.total), "currency": inv.currency, "reasons": decision.reasons,
            }))
    doc = {"source": name, "processed_at": processed_at, "status": "processed", "invoices": results}
    return ProcessResult(json.dumps(doc, indent=2), messages)
