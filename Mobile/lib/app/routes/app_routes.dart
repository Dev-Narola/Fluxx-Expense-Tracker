// ignore_for_file: constant_identifier_names

part of 'app_pages.dart';

abstract class Routes {
  // Splash
  static const SPLASH = '/splash';
  static const ROOT_WARNING = '/root-warning';

  // Auth
  static const ONBOARDING = '/onboarding';
  static const LOGIN = '/login';
  static const REGISTER = '/register';
  static const ADD_MOBILE_NUMBER = '/add-mobile-number';
  static const OTP_VERIFICATION = '/otp';
  static const PIN_SETUP = '/pin-setup';
  static const PIN_VERIFY = '/pin-verify';
  static const BALANCE_SETUP = '/balance-setup';
  static const BIOMETRIC_SETUP = '/biometric-setup';
  static const APP_LOCK = '/app-lock';
  static const CHANGE_PIN = '/change-pin';
  static const FORGOT_PASSWORD = '/forgot-password';
  static const CHANGE_PASSWORD = '/change-password';
  static const NOTIFICATION_PREFERENCES = '/notification-preferences';

  // Dashboard
  static const DASHBOARD = '/dashboard';

  // Analytics
  static const ANALYTICS = '/analytics';
  static const ANALYTICS_CATEGORY_DETAIL = '/analytics/category-detail';

  // Transactions
  static const TRANSACTIONS = '/expenses';
  static const ADD_TRANSACTION = '/add-expense';
  static const EDIT_TRANSACTION = '/edit-expense';
  static const TRANSACTION_DETAIL = '/expense-detail';
  static const RECENTLY_DELETED = '/recently-deleted';
  static const RECURRING_EXPENSES = '/recurring';

  // Wallet
  static const WALLETS = '/wallet-detail';
  static const WALLETS_OVERVIEW = '/wallets-overview';
  static const ADD_WALLET = '/add-wallet';
  static const ADD_INCOME = '/add-income';
  static const INCOME_DETAIL = '/income-detail';
  static const WALLET_ADJUST = '/wallet-adjust';

  // Budget
  static const BUDGET = '/categories';

  // Borrow & Lend
  static const BORROW_LEND = '/borrow-lend';
  static const ADD_CONTACT = '/borrow-lend/contact/add';
  static const CONTACT_LEDGER = '/borrow-lend/contact';
  static const ADD_ENTRY = '/borrow-lend/entry/add';
  static const CONTACT_PROFILE = '/borrow-lend/profile';
  static const IMPORT_CONTACTS = '/borrow-lend/import';

  // Subscriptions
  static const SUBSCRIPTIONS = '/subscriptions';
  static const ADD_SUBSCRIPTION = '/add-subscription';
  static const EDIT_SUBSCRIPTION = '/edit-subscription';
  static const SUBSCRIPTION_DETAIL = '/subscription-detail';

  // Settings
  static const SETTINGS = '/settings';
  static const PROFILE = '/profile';
  static const EDIT_PROFILE = '/edit-profile';
  static const SMS_TEMPLATES = '/sms-templates';
  static const PRO = '/pro';

  // Import & Export
  static const STATEMENT_IMPORT = '/statement-import';
  static const EXPORT_DATA = '/export-data';

  // Notifications
  static const NOTIFICATIONS = '/notifications';
}
