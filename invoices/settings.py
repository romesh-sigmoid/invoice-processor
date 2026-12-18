import os
from decimal import Decimal


def approval_threshold() -> Decimal:
    return Decimal(os.environ.get("APPROVAL_THRESHOLD", "5000"))


def approved_vendors() -> set[str]:
    raw = os.environ.get("APPROVED_VENDORS", "")
    return {v.strip() for v in raw.split(",") if v.strip()}


def approval_webhook_url() -> str | None:
    return os.environ.get("APPROVAL_WEBHOOK_URL") or None


def processed_container() -> str:
    return os.environ.get("PROCESSED_CONTAINER", "invoices-processed")
