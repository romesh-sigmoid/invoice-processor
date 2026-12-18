from decimal import Decimal

import pytest

from invoices.parser import InvoiceParseError, parse_invoices

HEADER = "invoice_id,vendor,issue_date,currency,description,quantity,unit_price\n"


def test_groups_lines_by_invoice_and_totals():
    invoices = parse_invoices(HEADER + "A,Acme,2026-12-01,eur,x,2,10.50\nA,Acme,2026-12-01,EUR,y,1,4\nB,Acme,2026-12-02,EUR,z,1,1\n")
    assert [i.invoice_id for i in invoices] == ["A", "B"]
    assert invoices[0].total == Decimal("25.00")
    assert invoices[0].currency == "EUR"


def test_accepts_bytes_with_bom():
    assert parse_invoices(("﻿" + HEADER + "A,Acme,2026-12-01,EUR,x,1,1\n").encode())[0].invoice_id == "A"


@pytest.mark.parametrize("body,msg", [
    ("A,Acme,2026-13-01,EUR,x,1,1\n", "line 2"),
    ("A,Acme,2026-12-01,EUR,x,0,1\n", "quantity"),
    ("A,Acme,2026-12-01,EUR,x,abc,1\n", "line 2"),
    ("A,Acme,2026-12-01,EUR,x,1,1\nA,Other,2026-12-01,EUR,y,1,1\n", "differ"),
    ("", "no invoice rows"),
])
def test_rejects_bad_rows(body, msg):
    with pytest.raises(InvoiceParseError, match=msg):
        parse_invoices(HEADER + body)


def test_rejects_missing_columns():
    with pytest.raises(InvoiceParseError, match="missing columns"):
        parse_invoices("invoice_id,vendor\nA,Acme\n")
