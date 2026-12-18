"""Run the blob-trigger logic locally on sample-invoices/ without Azure, Azurite or Core Tools.

Usage: python scripts/simulate.py [files...]   (writes results to out/)
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
os.environ.setdefault("APPROVED_VENDORS", "Acme Supplies,Northwind Traders")

from invoices.pipeline import process_file  # noqa: E402

root = os.path.join(os.path.dirname(__file__), "..")
files = sys.argv[1:] or sorted(
    os.path.join(root, "sample-invoices", f) for f in os.listdir(os.path.join(root, "sample-invoices"))
)
os.makedirs(os.path.join(root, "out"), exist_ok=True)
for path in files:
    name = os.path.basename(path)
    with open(path, "rb") as fh:
        result = process_file(name, fh.read())
    with open(os.path.join(root, "out", name + ".json"), "w") as fh:
        fh.write(result.document)
    print(f"{name:28} -> out/{name}.json   approvals queued: {len(result.approval_messages)}")
    for m in result.approval_messages:
        print("    queue invoice-approvals <-", m)
