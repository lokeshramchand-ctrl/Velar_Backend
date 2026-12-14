from database.mongo import db
from models.schemas import InsightItem, InsightSeverity, TransactionType

_Z_SCORE_THRESHOLD = 3.0  # the 3-sigma rule


class AnomalyDetector:
    """Flags payments far outside a merchant's learned spending baseline."""

    async def flag_statement(self, user_id: str, statement_id: str) -> list[InsightItem]:
        """One WARNING per debit in this statement that sits more than three
        standard deviations from its merchant's mean. Needs a baseline: a
        merchant with no profile or zero variance is skipped, never flagged."""
        debits = [
            t async for t in db.transactions.find(
                {"user_id": user_id, "statement_id": statement_id, "transaction_type": TransactionType.DEBIT.value}
            )
        ]
        merchants = list({t["merchant"] for t in debits if t.get("merchant")})
        baselines = {
            p["merchant_name"]: p async for p in db.behavior_patterns.find({"merchant_name": {"$in": merchants}})
        }

        signals = []
        for t in debits:
            baseline = baselines.get(t.get("merchant"))
            if not baseline or baseline["std_dev"] == 0:
                continue
            z = abs(t["amount"] - baseline["avg_amount"]) / baseline["std_dev"]
            if z > _Z_SCORE_THRESHOLD:
                direction = "higher" if t["amount"] > baseline["avg_amount"] else "lower"
                signals.append(
                    InsightItem(
                        type="anomaly",
                        message=(
                            f"₹{t['amount']:,.0f} to {t['merchant']} is unusually {direction} "
                            f"than the typical ₹{baseline['avg_amount']:,.0f}."
                        ),
                        severity=InsightSeverity.WARNING,
                    )
                )
        return signals


anomaly_detector = AnomalyDetector()
