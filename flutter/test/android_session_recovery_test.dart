import 'dart:ui';
import 'package:flutter_hbb/mobile/models/android_session_recovery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const dns =
      'failed to lookup address information: No address associated with hostname';
  const title = 'Connection Error';
  late AndroidSessionRecovery session;
  var attempts = 0;
  setUp(() {
    attempts = 0;
    session = AndroidSessionRecovery(() => attempts++);
  });

  for (final background in [true, false]) {
    testWidgets(
        'Android TCP abort before resume: $background, then DNS failure',
        (t) async {
      session.connected();
      session.lifecycle(AppLifecycleState.paused);
      if (!background) session.lifecycle(AppLifecycleState.resumed);
      expect(
          session.message('error', title,
              'Software caused connection abort (os error 103)'),
          RecoveryAction.retry);
      if (background) {
        await t.pump(const Duration(seconds: 65));
        expect(attempts, 0);
        session.lifecycle(AppLifecycleState.resumed);
      }
      await t.pump(const Duration(seconds: 1));
      expect(attempts, 1);
      expect(session.message('error', title, dns), RecoveryAction.retry);
      await t.pump(const Duration(seconds: 2));
      expect(attempts, 2);
    });
  }

  testWidgets('Only an established, interrupted session retries on resume',
      (t) async {
    session.lifecycle(AppLifecycleState.paused);
    session.lifecycle(AppLifecycleState.resumed);
    expect(session.message('error', title, dns), RecoveryAction.pass);
    session.connected();
    session.lifecycle(AppLifecycleState.hidden);
    session.lifecycle(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 5));
    expect(attempts, 0);
    session.lifecycle(AppLifecycleState.paused);
    expect(session.message('error', title, 'Timeout'), RecoveryAction.retry);
    await t.pump(const Duration(minutes: 1));
    expect(attempts, 0);
    session.lifecycle(AppLifecycleState.resumed);
    session.lifecycle(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    expect(attempts, 1);
    session.message('error', title, dns);
    session.lifecycle(AppLifecycleState.hidden);
    await t.pump(const Duration(seconds: 5));
    expect(attempts, 1);
    session.lifecycle(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 5));
    expect(attempts, 2);
  });

  testWidgets(
      'Late DNS failures back off once per failure and stop at the limit',
      (t) async {
    session.connected();
    session.lifecycle(AppLifecycleState.paused);
    session.lifecycle(AppLifecycleState.resumed);
    var expected = 0;
    for (final delay in [1, 2, 4, 8, 16, 16]) {
      expect(session.message('error', title, dns), RecoveryAction.retry);
      expect(session.message('error', title, dns), RecoveryAction.pending);
      await t.pump(Duration(seconds: delay - 1));
      expect(attempts, expected);
      await t.pump(const Duration(seconds: 1));
      expect(attempts, ++expected);
    }
    expect(session.message('error', title, 'Timeout'), RecoveryAction.stop);
    await t.pump(const Duration(minutes: 1));
    expect(attempts, expected);
  });

  testWidgets(
      'Success, cancellation, login and peer decisions cancel pending work',
      (t) async {
    for (final stop in [
      session.connected,
      session.reset,
      () => session.message('error', title, 'Closed manually by the peer'),
      () => session.message('error', title, 'Connection not allowed'),
      () => session.message('error', 'Login Error', 'Rejected'),
      () => session.message('re-input-password', 'Wrong Password', ''),
      () => session.message('restarting-show', 'Restarting remote device', ''),
    ]) {
      session.connected();
      session.lifecycle(AppLifecycleState.paused);
      session.lifecycle(AppLifecycleState.resumed);
      expect(session.message('restarting-show', 'Connecting...', ''),
          RecoveryAction.retry);
      stop();
      await t.pump(const Duration(seconds: 3));
      expect(attempts, 0);
    }
    session.connected();
    session.lifecycle(AppLifecycleState.paused);
    session.lifecycle(AppLifecycleState.resumed);
    session.message('error', title, 'Reset by the peer');
    await t.pump(const Duration(seconds: 1));
    expect(attempts, 1);
  });
}
