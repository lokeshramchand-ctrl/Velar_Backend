from engines.rule_engine import RuleEngine, rule_engine
from models.schemas import Transaction, TransactionCategory, TransactionType
from statements.pdf_parser import ParsedTransaction


class TransactionBuilder:
    """Turns parsed statement rows into categorized Transactions. Money out
    ("Paid to X") goes through the rule engine; money in ("Received from X")
    is a person or a source like "Google Pay rewards", not a spending
    category, so it is simply Income."""

    def __init__(self, rules: RuleEngine) -> None:
        self._rules = rules

    def build(self, user_id: str, statement_id: str, record: ParsedTransaction) -> Transaction:
        if record.direction == "Paid to":
            result = self._rules.categorize(record.counterparty_raw)
            merchant, category, confidence = result["merchant"], result["category"], result["confidence"]
            transaction_type = TransactionType.DEBIT
        else:
            merchant, category, confidence = record.counterparty_raw, TransactionCategory.INCOME.value, None
            transaction_type = TransactionType.CREDIT

        return Transaction(
            raw_text=f"{record.direction} {record.counterparty_raw}",
            merchant=merchant,
            amount=record.amount,
            category=category,
            user_id=user_id,
            timestamp=record.timestamp,
            statement_id=statement_id,
            transaction_type=transaction_type,
            counterparty_raw=record.counterparty_raw,
            reference_number=record.reference_number,
            bank=record.bank,
            account_last4=record.account_last4,
            categorization_confidence=confidence,
        )

    def build_all(self, user_id: str, statement_id: str, records: list[ParsedTransaction]) -> list[Transaction]:
        return [self.build(user_id, statement_id, r) for r in records]


transaction_builder = TransactionBuilder(rule_engine)
