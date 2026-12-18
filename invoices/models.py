from dataclasses import asdict, dataclass, field
from decimal import Decimal


@dataclass
class LineItem:
    description: str
    quantity: Decimal
    unit_price: Decimal

    @property
    def amount(self) -> Decimal:
        return (self.quantity * self.unit_price).quantize(Decimal("0.01"))


@dataclass
class Invoice:
    invoice_id: str
    vendor: str
    issue_date: str
    currency: str
    lines: list[LineItem] = field(default_factory=list)

    @property
    def total(self) -> Decimal:
        return sum((line.amount for line in self.lines), Decimal("0.00"))

    def to_dict(self) -> dict:
        data = asdict(self)
        data["lines"] = [
            {"description": l.description, "quantity": str(l.quantity), "unit_price": str(l.unit_price), "amount": str(l.amount)}
            for l in self.lines
        ]
        data["total"] = str(self.total)
        return data
