def format_inr(amount: float) -> str:
    """Indian digit grouping (PRD 8.7): 1234567.5 -> 12,34,567.50."""
    whole, _, cents = f"{abs(amount):.2f}".partition(".")
    head, tail = whole[:-3], whole[-3:]
    groups = []
    while head:
        groups.insert(0, head[-2:])
        head = head[:-2]
    grouped = ",".join(groups + [tail])
    return f"{'-' if amount < 0 else ''}{grouped}.{cents}"
