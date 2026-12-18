"""Parse supplier invoices uploaded as CSV.

Expected columns: invoice_id, vendor, issue_date, currency, description, quantity, unit_price.
One row per line item; rows with the same invoice_id belong to the same invoice.
"""
import csv
import io
from datetime import date
from decimal import Decimal, InvalidOperation

from .models import Invoice, LineItem

REQUIRED_COLUMNS = {"invoice_id", "vendor", "issue_date", "currency", "description", "quantity", "unit_price"}


class InvoiceParseError(ValueError):
    pass


def parse_invoices(content: bytes | str) -> list[Invoice]:
    text = content.decode("utf-8-sig") if isinstance(content, bytes) else content
    reader = csv.DictReader(io.StringIO(text))
    missing = REQUIRED_COLUMNS - set(reader.fieldnames or [])
    if missing:
        raise InvoiceParseError(f"missing columns: {', '.join(sorted(missing))}")

    invoices: dict[str, Invoice] = {}
    for lineno, row in enumerate(reader, start=2):
        row = {k: (v or "").strip() for k, v in row.items()}
        if not row["invoice_id"]:
            raise InvoiceParseError(f"line {lineno}: invoice_id is empty")
        try:
            date.fromisoformat(row["issue_date"])
            qty, price = Decimal(row["quantity"]), Decimal(row["unit_price"])
        except (ValueError, InvalidOperation) as exc:
            raise InvoiceParseError(f"line {lineno}: {exc}") from exc
        if qty <= 0 or price < 0:
            raise InvoiceParseError(f"line {lineno}: quantity must be > 0 and unit_price >= 0")

        inv = invoices.setdefault(
            row["invoice_id"],
            Invoice(row["invoice_id"], row["vendor"], row["issue_date"], row["currency"].upper()),
        )
        if (inv.vendor, inv.currency) != (row["vendor"], row["currency"].upper()):
            raise InvoiceParseError(f"line {lineno}: vendor/currency differ within invoice {inv.invoice_id}")
        inv.lines.append(LineItem(row["description"], qty, price))
    if not invoices:
        raise InvoiceParseError("file contains no invoice rows")
    return list(invoices.values())
