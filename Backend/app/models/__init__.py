from .audit_log import AuditLog
from .contact import Contact
from .device_token import DeviceToken
from .expense import Expense, PaymentMethod, RecurrenceCycle
from .expense_category import ExpenseCategory, HiddenCategory
from .income_entry import IncomeEntry, IncomeSource
from .ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus
from .notification import Notification
from .subscription import Subscription, SubscriptionCycle, SubscriptionStatus
from .user import AuthProvider, User
from .wallet import Wallet
from .wallet_transaction import WalletTransaction, WalletTransactionSource, WalletTransactionType

# Every collection the app uses: the single list passed to init_beanie.
DOCUMENT_MODELS = [
    AuditLog, Contact, DeviceToken, Expense, ExpenseCategory, HiddenCategory, IncomeEntry,
    LedgerEntry, Notification, Subscription, User, Wallet, WalletTransaction,
]

__all__ = [
    "AuditLog", "AuthProvider", "Contact", "DeviceToken", "DOCUMENT_MODELS", "Expense",
    "ExpenseCategory", "HiddenCategory", "IncomeEntry", "IncomeSource", "LedgerDirection",
    "LedgerEntry", "LedgerStatus", "Notification", "PaymentMethod", "RecurrenceCycle",
    "Subscription", "SubscriptionCycle", "SubscriptionStatus", "User", "Wallet",
    "WalletTransaction", "WalletTransactionSource", "WalletTransactionType",
]
