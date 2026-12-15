// ignore_for_file: constant_identifier_names

import '../modules/wallets/views/income_detail_view.dart';
import 'package:flux/app/modules/subscriptions/views/edit_subscription_view.dart';
import 'package:get/get.dart';

import '../modules/export/bindings/export_binding.dart';
import '../modules/export/views/export_view.dart';
import '../modules/notifications/bindings/notification_center_binding.dart';
import '../modules/notifications/views/notification_center_view.dart';
import '../modules/statement_import/bindings/statement_import_binding.dart';
import '../modules/statement_import/views/statement_import_view.dart';
import '../modules/account/bindings/account_binding.dart';
import '../modules/account/views/account_views.dart';

import '../modules/analytics/bindings/analytics_binding.dart';
import '../modules/analytics/views/analytics_category_detail_view.dart';
import '../modules/analytics/views/analytics_view.dart';
import '../modules/app_lock/bindings/app_lock_binding.dart';
import '../modules/app_lock/views/app_lock_view.dart';
import '../modules/auth/bindings/auth_binding.dart';
import '../modules/auth/views/balance_setup_view.dart';
import '../modules/auth/views/biometric_setup_view.dart';
import '../modules/change_pin/bindings/change_pin_binding.dart';
import '../modules/change_pin/views/change_pin_view.dart';
import '../modules/auth/views/login_view.dart';
import '../modules/auth/views/onboarding_view.dart';
import '../modules/auth/views/otp_verification_view.dart';
import '../modules/auth/views/pin_setup_view.dart';
import '../modules/auth/views/add_mobile_number_view.dart';
import '../modules/auth/views/pin_verify_view.dart';
import '../modules/auth/views/register_view.dart';
import '../modules/borrow_lend/bindings/borrow_lend_binding.dart';
import '../modules/borrow_lend/views/add_contact_view.dart';
import '../modules/borrow_lend/views/add_entry_view.dart';
import '../modules/borrow_lend/views/borrow_lend_view.dart';
import '../modules/borrow_lend/views/contact_ledger_view.dart';
import '../modules/borrow_lend/views/contact_profile_view.dart';
import '../modules/borrow_lend/views/import_contacts_view.dart';
import '../modules/budget/bindings/budget_binding.dart';
import '../modules/budget/views/budget_view.dart';
import '../modules/dashboard/bindings/dashboard_binding.dart';
import '../modules/dashboard/views/dashboard_view.dart';
import '../modules/settings/bindings/settings_binding.dart';
import '../modules/settings/views/edit_profile_view.dart';
import '../modules/settings/views/profile_view.dart';
import '../modules/settings/views/settings_view.dart';
import '../modules/splash/bindings/splash_binding.dart';
import '../modules/splash/views/splash_view.dart';
import '../modules/splash/views/root_warning_view.dart';
import '../modules/subscriptions/bindings/subscriptions_binding.dart';
import '../modules/subscriptions/views/add_subscription_view.dart';
import '../modules/subscriptions/views/subscription_detail_view.dart';
import '../modules/subscriptions/views/subscriptions_view.dart';
import '../modules/transactions/bindings/transactions_binding.dart';
import '../modules/transactions/views/add_transaction_view.dart';
import '../modules/transactions/views/transaction_detail_view.dart';
import '../modules/transactions/views/transactions_view.dart';
import '../modules/transactions/views/recently_deleted_view.dart';
import '../modules/transactions/views/recurring_view.dart';
import '../modules/settings/views/sms_templates_view.dart';
import '../modules/wallets/bindings/wallets_binding.dart';
import '../modules/wallets/views/add_income_view.dart';
import '../modules/wallets/views/add_wallet_view.dart';
import '../modules/wallets/views/wallet_adjust_view.dart';
import '../modules/wallets/views/wallets_overview_view.dart';
import '../modules/wallets/views/wallets_view.dart';
import '../modules/pro/pro_view.dart';

part 'app_routes.dart';

class AppPages {
  static const INITIAL = Routes.SPLASH;

  static final routes = <GetPage<dynamic>>[
    GetPage(
      name: Routes.SPLASH,
      page: () => const SplashScreen(),
      binding: SplashBinding(),
    ),
    GetPage(
      name: Routes.ONBOARDING,
      page: () => const OnboardingScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.LOGIN,
      page: () => const LoginScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.REGISTER,
      page: () => const RegisterScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.ADD_MOBILE_NUMBER,
      page: () => const AddMobileNumberScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.OTP_VERIFICATION,
      page: () => const OtpVerificationScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.PIN_SETUP,
      page: () => const PinSetupScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.PIN_VERIFY,
      page: () => const PinVerifyScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.BALANCE_SETUP,
      page: () => const BalanceSetupScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.BIOMETRIC_SETUP,
      page: () => const BiometricSetupScreen(),
    ),
    GetPage(
      name: Routes.APP_LOCK,
      page: () => const AppLockView(),
      binding: AppLockBinding(),
    ),
    GetPage(
      name: Routes.CHANGE_PIN,
      page: () => const ChangePinView(),
      binding: ChangePinBinding(),
    ),
    GetPage(
      name: Routes.DASHBOARD,
      page: () => const DashboardView(),
      binding: DashboardBinding(),
    ),
    GetPage(
      name: Routes.ANALYTICS,
      page: () => const AnalyticsScreen(),
      binding: AnalyticsBinding(),
    ),
    GetPage(
      name: Routes.ANALYTICS_CATEGORY_DETAIL,
      page: () {
        final args = (Get.arguments as Map<String, dynamic>?) ?? {};
        return CategoryDetailScreen(
          categoryId: args['categoryId']?.toString() ?? '',
          categoryName: args['categoryName']?.toString() ?? 'Category',
          categoryColor: args['categoryColor'],
        );
      },
      binding: AnalyticsBinding(),
    ),
    GetPage(
      name: Routes.WALLETS,
      page: () => const WalletDetailScreen(),
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.WALLETS_OVERVIEW,
      page: () => const WalletsOverviewView(),
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.ADD_WALLET,
      page: () => const AddWalletView(),
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.ADD_INCOME,
      page: () {
        Get.log('AppPages: Navigating to ADD_INCOME (AddIncomeScreen)');
        return const AddIncomeScreen();
      },
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.INCOME_DETAIL,
      page: () => const IncomeDetailScreen(),
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.WALLET_ADJUST,
      page: () => const WalletAdjustScreen(),
      binding: WalletsBinding(),
    ),
    GetPage(
      name: Routes.TRANSACTIONS,
      page: () => const ExpenseListScreen(),
      binding: TransactionsBinding(),
    ),
    GetPage(
      name: Routes.ADD_TRANSACTION,
      page: () => const AddExpenseScreen(),
      binding: TransactionsBinding(),
    ),
    GetPage(
      name: Routes.EDIT_TRANSACTION,
      page: () => const AddExpenseScreen(),
      binding: TransactionsBinding(),
    ),
    GetPage(
      name: Routes.TRANSACTION_DETAIL,
      page: () => const ExpenseDetailScreen(),
      binding: TransactionsBinding(),
    ),
    GetPage(
      name: Routes.BUDGET,
      page: () => const CategoryListScreen(),
      binding: BudgetBinding(),
    ),
    GetPage(
      name: Routes.BORROW_LEND,
      page: () => const BorrowLendHomeScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(
      name: Routes.ADD_CONTACT,
      page: () => const AddContactScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(
      name: Routes.CONTACT_LEDGER,
      page: () => const ContactLedgerScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(
      name: Routes.ADD_ENTRY,
      page: () => const AddEntryScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(
      name: Routes.CONTACT_PROFILE,
      page: () => const ContactProfileScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(
      name: Routes.SUBSCRIPTIONS,
      page: () => const SubscriptionListScreen(),
      binding: SubscriptionsBinding(),
    ),
    GetPage(
      name: Routes.ADD_SUBSCRIPTION,
      page: () => const AddSubscriptionScreen(),
      binding: SubscriptionsBinding(),
    ),
    GetPage(
      name: Routes.EDIT_SUBSCRIPTION,
      page: () => const EditSubscriptionScreen(),
      binding: SubscriptionsBinding(),
    ),
    GetPage(
      name: Routes.SUBSCRIPTION_DETAIL,
      page: () => const SubscriptionDetailScreen(),
      binding: SubscriptionsBinding(),
    ),
    GetPage(
      name: Routes.SETTINGS,
      page: () => const SettingsScreen(),
      binding: SettingsBinding(),
    ),
    GetPage(
      name: Routes.PROFILE,
      page: () => const ProfileView(),
      binding: SettingsBinding(),
    ),
    GetPage(
      name: Routes.EDIT_PROFILE,
      page: () => const EditProfileView(),
      binding: SettingsBinding(),
    ),
    GetPage(
      name: Routes.STATEMENT_IMPORT,
      page: () => const StatementImportScreen(),
      binding: StatementImportBinding(),
    ),
    GetPage(
      name: Routes.EXPORT_DATA,
      page: () => const ExportScreen(),
      binding: ExportBinding(),
    ),
    GetPage(
      name: Routes.NOTIFICATIONS,
      page: () => const NotificationCenterScreen(),
      binding: NotificationCenterBinding(),
    ),
    GetPage(name: Routes.ROOT_WARNING, page: () => const RootWarningScreen()),
    GetPage(name: Routes.RECENTLY_DELETED, page: () => const RecentlyDeletedScreen()),
    GetPage(
      name: Routes.IMPORT_CONTACTS,
      page: () => const ImportContactsScreen(),
      binding: BorrowLendBinding(),
    ),
    GetPage(name: Routes.RECURRING_EXPENSES, page: () => const RecurringScreen()),
    GetPage(name: Routes.SMS_TEMPLATES, page: () => const SmsTemplatesScreen()),
    GetPage(name: Routes.PRO, page: () => const ProScreen()),
    GetPage(
      name: Routes.FORGOT_PASSWORD,
      page: () => const ForgotPasswordView(),
      binding: AccountBinding(),
    ),
    GetPage(
      name: Routes.CHANGE_PASSWORD,
      page: () => const ChangePasswordView(),
      binding: AccountBinding(),
    ),
    GetPage(
      name: Routes.NOTIFICATION_PREFERENCES,
      page: () => const NotificationPreferencesView(),
      binding: AccountBinding(),
    ),
  ];
}
