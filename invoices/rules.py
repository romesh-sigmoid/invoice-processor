"""Business rules: which invoices can be auto-approved and which need a human."""
from dataclasses import dataclass
from decimal import Decimal

from .models import Invoice

SUPPORTED_CURRENCIES = {"EUR", "USD", "GBP", "INR"}


@dataclass
class Decision:
    invoice_id: str
    status: str  # auto-approved | needs-approval | rejected
    reasons: list[str]


def decide(invoice: Invoice, approval_threshold: Decimal, approved_vendors: set[str]) -> Decision:
    reasons: list[str] = []
    if invoice.currency not in SUPPORTED_CURRENCIES:
        return Decision(invoice.invoice_id, "rejected", [f"unsupported currency {invoice.currency}"])
    if invoice.total > approval_threshold:
        reasons.append(f"total {invoice.total} {invoice.currency} exceeds {approval_threshold}")
    if approved_vendors and invoice.vendor not in approved_vendors:
        reasons.append(f"vendor '{invoice.vendor}' is not on the approved list")
    return Decision(invoice.invoice_id, "needs-approval" if reasons else "auto-approved", reasons)
