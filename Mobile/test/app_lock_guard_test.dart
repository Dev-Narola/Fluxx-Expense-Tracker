import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/services/app_lock_guard.dart';
import 'package:flux/app/routes/app_pages.dart';

void main() {
  bool relock({
    Duration away = const Duration(minutes: 2),
    Duration relockAfter = const Duration(minutes: 1),
    bool lockEnabled = true,
    bool authenticated = true,
    String route = Routes.DASHBOARD,
  }) =>
      AppLockGuard.shouldRelock(
        away: away,
        relockAfter: relockAfter,
        lockEnabled: lockEnabled,
        authenticated: authenticated,
        currentRoute: route,
      );

  test('relocks once the chosen auto-lock time has passed', () {
    expect(relock(), isTrue);
    expect(relock(away: const Duration(minutes: 1)), isTrue);
    expect(relock(route: Routes.ADD_TRANSACTION), isTrue);
    expect(relock(away: const Duration(minutes: 15), relockAfter: const Duration(minutes: 15)), isTrue);
  });

  test('short trips out of the app (camera, share sheet) do not relock', () {
    expect(relock(away: const Duration(seconds: 59)), isFalse);
    expect(relock(away: const Duration(minutes: 4), relockAfter: const Duration(minutes: 5)), isFalse);
  });

  test('does not relock when lock is off, signed out, or already locked', () {
    expect(relock(lockEnabled: false), isFalse);
    expect(relock(authenticated: false), isFalse);
    expect(relock(route: Routes.APP_LOCK), isFalse);
    expect(relock(route: Routes.SPLASH), isFalse);
    expect(relock(route: Routes.BALANCE_SETUP), isFalse);
  });
}
