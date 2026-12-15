import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flux/app/core/constants/api_constants.dart';
import 'package:flux/app/core/constants/currency_data.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/services/notification_service.dart';
import 'package:flux/app/core/network/offline_cache_interceptor.dart';
import '../../../core/services/security_service.dart';
import 'package:flux/repository/auth_repository.dart';
import '../../../routes/app_pages.dart';

class AuthController extends GetxController {
  AuthController({required this.repository});

  final AuthRepository repository;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final SecurityService _securityService = Get.find<SecurityService>();

  final isAuthenticated = false.obs;
  final isLoading = false.obs;
  final userEmail = ''.obs;
  final userName = ''.obs;
  final userPhone = ''.obs;
  final userAvatar = ''.obs;
  final memberSince = Rxn<DateTime>();
  final authProvider = ''.obs;
  /// Low-balance alert limit from the server (C1); null until the profile loads.
  final lowBalanceThreshold = RxnDouble();

  Worker? _authWorker;

  @override
  void onInit() {
    super.onInit();
    _authWorker = ever<bool>(isAuthenticated, (value) {
      if (!value) {
        userEmail.value = '';
        userName.value = '';
        userPhone.value = '';
        userAvatar.value = '';
        memberSince.value = null;
        authProvider.value = '';
      }
    });
    // Initialize local state without network calls
    _syncLocalAuthState();
  }

  @override
  void onClose() {
    _authWorker?.dispose();
    super.onClose();
  }

  String errorMessage(dynamic error) {
    if (error is DioException && error.response?.data != null) {
      final data = error.response!.data;
      if (data is Map<String, dynamic> && data.containsKey('detail')) {
        final detail = data['detail'];
        if (detail is String) return detail;
        if (detail is List && detail.isNotEmpty) {
          return detail.first['msg']?.toString() ?? 'Validation error';
        }
      }
    }
    if (error is DioException) {
      return error.response?.statusMessage ?? error.message ?? 'Server error';
    }
    return error.toString();
  }

  /// Checks local storage for token existence without making API calls.
  Future<void> _syncLocalAuthState() async {
    final accessToken = await _storage.read(key: 'access_token');
    final refreshToken = await _storage.read(key: 'refresh_token');
    isAuthenticated.value = accessToken != null || refreshToken != null;
  }

  /// Syncs auth state from local storage and optionally fetches the user profile.
  Future<void> syncAuthStateFromStorage({bool fetchProfile = false}) async {
    await _syncLocalAuthState();
    if (isAuthenticated.value && fetchProfile) {
      fetchUserProfile();
    }
  }

  Future<void> updateSessionTokens(
    String accessToken,
    String refreshToken, {
    String? email,
    String? name,
  }) async {
    await _storage.write(key: 'access_token', value: accessToken);
    await _storage.write(key: 'refresh_token', value: refreshToken);

    isAuthenticated.value = true;
    if (email != null) userEmail.value = email;
    if (name != null) userName.value = name;

    // Fetch full profile in background
    fetchUserProfile();
  }

  Future<void> fetchUserProfile() async {
    try {
      final response = await repository.getMe();
      if (response.containsKey('name')) userName.value = response['name'] ?? '';
      if (response.containsKey('email')) {
        userEmail.value = response['email'] ?? '';
      }
      if (response.containsKey('phone')) {
        userPhone.value = response['phone'] ?? '';
      }
      if (response.containsKey('avatar_url')) {
        userAvatar.value = response['avatar_url'] ?? '';
      }
      memberSince.value = DateTime.tryParse(response['created_at'] ?? '');
      authProvider.value = response['auth_provider'] ?? '';
      // The server is the source of truth for a locked PIN (B2).
      if (response['pin_locked'] is bool) {
        await _securityService.setPinLocked(response['pin_locked'] as bool);
      }
      lowBalanceThreshold.value = (response['low_balance_threshold'] as num?)?.toDouble();
      await _syncLocale(response);
    } catch (e) {
      Get.log('AuthController: Error fetching profile: $e');
      // We don't logout here because the interceptor handles 401s.
      // If we are here, it might be a temporary network issue.
    }
  }

  /// A fresh install takes the account's currency; a currency picked on this phone, or a
  /// new time zone (travel), goes to the server so SMS and reminders match.
  Future<void> _syncLocale(Map<String, dynamic> profile) async {
    final settings = Get.find<SettingsService>();
    final serverCurrency = profile['currency']?.toString();
    String? currency;
    if (serverCurrency != null && serverCurrency != settings.code) {
      if (settings.currencyChosen) {
        currency = settings.code;
      } else {
        final known = CurrencyData.currencies.firstWhereOrNull((c) => c['code'] == serverCurrency);
        await settings.setCurrency(known?['symbol'] ?? serverCurrency, serverCurrency);
      }
    }
    final prefs = profile['notification_preferences'];
    final tz = settings.timeZone;
    final timezone = (tz != null && prefs is Map && prefs['timezone'] != tz) ? tz : null;
    if (currency != null || timezone != null) {
      try {
        await repository.updateProfile(currency: currency, timezone: timezone);
      } catch (_) {
        // Tried again on the next start.
      }
    }
  }

  /// After the currency is changed in Settings.
  Future<void> saveCurrency(String code) async {
    try {
      await repository.updateProfile(currency: code);
    } catch (_) {
      // _syncLocale sends it on the next start.
    }
  }

  Future<void> updateProfile({String? name, String? phone}) async {
    isLoading.value = true;
    try {
      final response = await repository.updateProfile(name: name, phone: phone);
      if (response.containsKey('name')) {
        userName.value = response['name'] ?? '';
      }
      if (response.containsKey('phone')) {
        userPhone.value = response['phone'] ?? '';
      }
      Get.back();
      Get.snackbar('Success', 'Profile updated successfully');
    } catch (error) {
      Get.snackbar('Update Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadAvatar(String filePath) async {
    isLoading.value = true;
    try {
      final response = await repository.uploadAvatar(filePath);
      if (response.containsKey('avatar_url')) {
        userAvatar.value = response['avatar_url'] ?? '';
      }
      Get.snackbar('Success', 'Profile picture updated');
    } catch (error) {
      Get.snackbar('Upload Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> clearSession({bool navigateToLogin = false}) async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
    isAuthenticated.value = false;
    // Saved screens belong to this account; the next sign-in must not see them (S6).
    await OfflineCacheInterceptor.clear();

    if (navigateToLogin) {
      Get.offAllNamed(Routes.LOGIN);
    }
  }

  Future<void> login(String email, String password) async {
    isLoading.value = true;
    try {
      final response = await repository.login(email, password);
      await updateSessionTokens(
        response['access_token'],
        response['refresh_token'],
        email: email,
      );
      _navigateAfterAuth();
    } catch (error) {
      Get.snackbar('Login Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  void _navigateAfterAuth() {
    final hasPin = _securityService.hasPin.value;
    final isLockOn = _securityService.isAppLockEnabled.value;

    if (hasPin && isLockOn) {
      Get.offAllNamed(Routes.APP_LOCK);
    } else {
      Get.offAllNamed(Routes.DASHBOARD);
    }
  }

  Future<void> signInWithGoogle() async {
    isLoading.value = true;
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: ApiConstants.googleWebClientId,
        scopes: const ['email', 'profile'],
      );

      await googleSignIn.signOut();
      final account = await googleSignIn.signIn();
      if (account == null) return;

      final auth = await account.authentication;
      final idToken = auth.idToken;

      if (idToken == null) {
        Get.snackbar('Error', 'Failed to get Google ID token');
        return;
      }

      final response = await repository.googleSignIn(idToken);
      await updateSessionTokens(
        response['access_token'],
        response['refresh_token'],
        email: account.email,
        name: account.displayName ?? '',
      );

      if (response['is_new_user'] ?? false) {
        if (userPhone.value.isEmpty) {
            Get.offAllNamed(Routes.ADD_MOBILE_NUMBER);
        } else {
            Get.offAllNamed(Routes.PIN_SETUP);
        }
      } else {
        if (userPhone.value.isEmpty) {
            Get.offAllNamed(Routes.ADD_MOBILE_NUMBER);
        } else {
            _navigateAfterAuth();
        }
      }
    } catch (error) {
      Get.snackbar('Google Sign-In Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    isLoading.value = true;
    try {
      // Stop pushes to this device before the session (and its token) goes away.
      await Get.find<NotificationService>().deregisterToken();
      final refreshToken = await _storage.read(key: 'refresh_token');
      if (refreshToken != null) {
        await repository.logout(refreshToken);
      }
    } catch (e) {
      Get.log(
        'AuthController: Logout API failed, clearing local session anyway: $e',
      );
    } finally {
      await clearSession(navigateToLogin: true);
      isLoading.value = false;
    }
  }

  // Simplified existing methods to follow patterns
  Future<void> register(String name, String email, String password, String phone) async {
    isLoading.value = true;
    try {
      await repository.register(name, email, password, phone);
      userEmail.value = email;
      userName.value = name;
      Get.offNamed(Routes.OTP_VERIFICATION);
    } catch (error) {
      Get.snackbar('Registration Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> verifyOtp(String otp) async {
    isLoading.value = true;
    try {
      final response = await repository.verifyEmail(userEmail.value, otp);
      await updateSessionTokens(
        response['access_token'],
        response['refresh_token'],
      );
      await Future.delayed(const Duration(milliseconds: 500));
      Get.offNamed(Routes.PIN_SETUP);
    } catch (error) {
      Get.snackbar('Verification Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> resendOtp() async {
    isLoading.value = true;
    try {
      await repository.resendOtp(userEmail.value);
      Get.snackbar(
        'Code Sent',
        'A new OTP has been sent to ${userEmail.value}.',
      );
    } catch (error) {
      Get.snackbar('Resend Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> verifyPin(String pin) async {
    isLoading.value = true;
    try {
      await repository.verifyPin(pin);
      await _securityService.savePin(pin);
      await _syncLocalAuthState();
      Get.offAllNamed(Routes.DASHBOARD);
      return true;
    } catch (error) {
      Get.snackbar('Verification Failed', errorMessage(error));
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> setupPin(String pin) async {
    isLoading.value = true;
    try {
      await repository.setupPin(pin);
      await _securityService.savePin(pin);
      // Offer fingerprint/face unlock first when the phone has it (B1).
      final hasBiometric = await _securityService.refreshBiometricAvailability();
      Get.offNamed(hasBiometric ? Routes.BIOMETRIC_SETUP : Routes.BALANCE_SETUP);
    } catch (error) {
      Get.snackbar('PIN Setup Failed', errorMessage(error));
    } finally {
      isLoading.value = false;
    }
  }

  /// Permanently deletes the account server-side, then wipes local state.
  Future<bool> deleteAccount({String? password}) async {
    isLoading.value = true;
    try {
      await Get.find<NotificationService>().deregisterToken();
      final refreshToken = await _storage.read(key: 'refresh_token');
      await repository.deleteAccount(password: password, refreshToken: refreshToken);
      await _securityService.resetSecurity();
      await clearSession(navigateToLogin: true);
      Get.snackbar('Account Deleted', 'Your account and all data have been removed.');
      return true;
    } catch (error) {
      Get.snackbar('Delete Failed', errorMessage(error));
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
