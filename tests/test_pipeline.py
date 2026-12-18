import json

from invoices.pipeline import process_file

HEADER = "invoice_id,vendor,issue_date,currency,description,quantity,unit_price\n"


def test_small_invoice_from_approved_vendor_is_auto_approved(monkeypatch):
    monkeypatch.setenv("APPROVED_VENDORS", "Acme")
    out = process_file("a.csv", (HEADER + "A,Acme,2026-12-01,EUR,x,1,100\n").encode())
    doc = json.loads(out.document)
    assert doc["invoices"][0]["decision"]["status"] == "auto-approved"
    assert out.approval_messages == []


def test_large_invoice_and_unknown_vendor_are_queued(monkeypatch):
    monkeypatch.setenv("APPROVED_VENDORS", "Acme")
    monkeypatch.setenv("APPROVAL_THRESHOLD", "500")
    out = process_file("b.csv", (HEADER + "A,Acme,2026-12-01,EUR,x,10,100\nB,Globex,2026-12-01,USD,y,1,1\n").encode())
    queued = [json.loads(m) for m in out.approval_messages]
    assert [m["invoice_id"] for m in queued] == ["A", "B"]
    assert "exceeds" in queued[0]["reasons"][0]
    assert "not on the approved list" in queued[1]["reasons"][0]


def test_unsupported_currency_is_rejected_not_queued():
    out = process_file("c.csv", (HEADER + "A,Acme,2026-12-01,JPY,x,1,1\n").encode())
    assert json.loads(out.document)["invoices"][0]["decision"]["status"] == "rejected"
    assert out.approval_messages == []


def test_invalid_file_produces_invalid_document():
    doc = json.loads(process_file("d.csv", b"nope\n1\n").document)
    assert doc["status"] == "invalid" and "missing columns" in doc["error"]
