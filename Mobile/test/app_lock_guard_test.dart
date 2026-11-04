import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/core/services/app_lock_guard.dart';
import 'package:flux/app/routes/app_pages.dart';

void main() {
  bool relock({
    Duration away = const Duration(minutes: 2),
    bool lockEnabled = true,
    bool authenticated = true,
    String route = Routes.DASHBOARD,
  }) =>
      AppLockGuard.shouldRelock(
        away: away,
        lockEnabled: lockEnabled,
        authenticated: authenticated,
        currentRoute: route,
      );

  test('relocks after a minute or more in the background', () {
    expect(relock(), isTrue);
    expect(relock(away: AppLockGuard.relockAfter), isTrue);
    expect(relock(route: Routes.ADD_TRANSACTION), isTrue);
  });

  test('short trips out of the app (camera, share sheet) do not relock', () {
    expect(relock(away: const Duration(seconds: 59)), isFalse);
  });

  test('does not relock when lock is off, signed out, or already locked', () {
    expect(relock(lockEnabled: false), isFalse);
    expect(relock(authenticated: false), isFalse);
    expect(relock(route: Routes.APP_LOCK), isFalse);
    expect(relock(route: Routes.SPLASH), isFalse);
  });
}
