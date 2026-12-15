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


# Symbols for the currencies people most often pick; any other ISO code is shown as "CODE 12.00".
_SYMBOLS = {
    "INR": "₹", "USD": "$", "EUR": "€", "GBP": "£", "JPY": "¥", "CNY": "¥", "AUD": "A$", "CAD": "C$",
    "SGD": "S$", "NZD": "NZ$", "HKD": "HK$", "AED": "AED ", "SAR": "SAR ", "QAR": "QAR ", "KWD": "KWD ",
    "CHF": "CHF ", "SEK": "kr ", "NOK": "kr ", "DKK": "kr ", "ZAR": "R", "NGN": "₦", "KES": "KSh ",
    "BDT": "৳", "PKR": "Rs ", "LKR": "Rs ", "NPR": "Rs ", "MYR": "RM", "IDR": "Rp", "PHP": "₱",
    "THB": "฿", "KRW": "₩", "VND": "₫", "BRL": "R$", "MXN": "MX$", "TRY": "₺", "RUB": "₽", "PLN": "zł ",
}
_NO_DECIMALS = {"JPY", "KRW", "VND", "IDR", "CLP", "HUF", "ISK", "UGX"}


def money(amount: float, currency: str = "INR") -> str:
    """An amount the way the user reads it: ₹12,34,567.50, $1,234,567.50, ¥1,235."""
    code = (currency or "INR").upper()
    symbol = _SYMBOLS.get(code, f"{code} ")
    if code == "INR":
        number = format_inr(abs(amount))
    elif code in _NO_DECIMALS:
        number = f"{abs(amount):,.0f}"
    else:
        number = f"{abs(amount):,.2f}"
    return f"{'-' if amount < 0 else ''}{symbol}{number}"
