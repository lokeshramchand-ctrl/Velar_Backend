from models.schemas import Statement

_EPSILON = 0.01  # rupees: below a paisa of rounding drift is a match


class Reconciler:
    """Compares what was parsed against the totals the statement itself prints."""

    @staticmethod
    def check(statement: Statement, computed_sent: float, computed_received: float) -> bool | None:
        """None when the statement declared no totals, so nothing can be checked."""
        if statement.declared_sent_amount is None or statement.declared_received_amount is None:
            return None
        return (
            abs(computed_sent - statement.declared_sent_amount) < _EPSILON
            and abs(computed_received - statement.declared_received_amount) < _EPSILON
        )
