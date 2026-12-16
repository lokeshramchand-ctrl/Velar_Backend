from models.schemas import Statement

_EPSILON = 0.01


class Reconciler:

    @staticmethod
    def check(statement: Statement, computed_sent: float, computed_received: float) -> bool | None:
        if statement.declared_sent_amount is None or statement.declared_received_amount is None:
            return None
        return (
            abs(computed_sent - statement.declared_sent_amount) < _EPSILON
            and abs(computed_received - statement.declared_received_amount) < _EPSILON
        )
