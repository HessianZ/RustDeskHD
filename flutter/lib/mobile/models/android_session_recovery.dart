import 'dart:async';
import 'dart:ui';

enum RecoveryAction { pass, retry, pending, stop }

/// One instance per remote page. Mobile reuses both the FFI and its session ID.
class AndroidSessionRecovery {
  AndroidSessionRecovery(this.reconnect);

  final VoidCallback reconnect;
  static const _delays = [1, 2, 4, 8, 16, 16];
  Timer? _timer;
  bool _background = false;
  bool _connected = false;
  bool _switched = false;
  bool _pending = false;
  int _attempt = 0;

  void connected() {
    reset();
    _connected = true;
    _switched = _background;
  }

  void reset() {
    _timer?.cancel();
    _connected = _switched = _pending = false;
    _attempt = 0;
  }

  void lifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _background = true;
      if (_connected) _switched = true;
      _timer?.cancel();
    } else if (state == AppLifecycleState.resumed && _background) {
      _background = false;
      // Rust posts the error before marking the round disconnected.
      if (_pending) _timer = Timer(const Duration(seconds: 1), _retry);
    }
  }

  RecoveryAction message(String type, String title, String text) {
    final peerGone = type == 'restarting-show' && title == 'Connecting...';
    if (!peerGone && title != 'Connection Error') {
      if (title == 'Login Error' ||
          type == 'restarting' ||
          type == 'restarting-show' ||
          type.contains('password') ||
          type == 'input-2fa' ||
          type == 'wait-remote-accept-nook') {
        reset();
      }
      return RecoveryAction.pass;
    }
    if (!_switched) return RecoveryAction.pass;
    if (!peerGone &&
        (!(type == 'error' || type == 'relay-hint' || type == 'relay-hint2') ||
            !_transportError(text))) {
      reset();
      return RecoveryAction.stop;
    }
    if (_pending) return RecoveryAction.pending;
    if (_attempt == _delays.length) {
      reset();
      return RecoveryAction.stop;
    }
    _pending = true;
    if (!_background) {
      _timer = Timer(Duration(seconds: _delays[_attempt]), _retry);
    }
    return RecoveryAction.retry;
  }

  void _retry() {
    _pending = false;
    _attempt++;
    reconnect();
  }

  static bool _transportError(String text) {
    final error = text.toLowerCase();
    return error == 'timeout' ||
        error == 'reset by the peer' ||
        error == 'remote desktop is offline' ||
        error.startsWith('failed to lookup address information:') ||
        error.startsWith('failed to look up host for ') ||
        (error.startsWith('failed to connect to ') &&
            (error.contains('network is unreachable') ||
                error.contains('no route to host') ||
                error.contains('timed out') ||
                error.contains('deadline has elapsed'))) ||
        error.startsWith('failed to connect to rendezvous server') ||
        error.startsWith('failed to connect via rendezvous server') ||
        error.startsWith('failed to connect to relay server') ||
        error.startsWith('network is unreachable') ||
        error.startsWith('no route to host') ||
        error.startsWith('connection timed out') ||
        error.startsWith('connection reset by peer') ||
        error == 'software caused connection abort (os error 103)' ||
        error.startsWith('broken pipe') ||
        error.startsWith('deadline has elapsed');
  }
}
