import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

class AndroidScrollMomentum {
  final _samples = <(Duration, Offset)>[];
  Offset _lastMotion = Offset.zero;

  void reset() {
    _samples.clear();
    _lastMotion = Offset.zero;
  }

  void add(Duration time, Offset delta) {
    if (delta == Offset.zero) return;
    if (_samples.isNotEmpty) {
      final previous = _samples.last;
      if (time < previous.$1 ||
          time - previous.$1 > const Duration(milliseconds: 40)) {
        reset();
      } else if (delta.dx * _lastMotion.dx + delta.dy * _lastMotion.dy < 0) {
        reset();
        _samples.add(previous);
      }
    }
    _lastMotion = delta;
    final position = (_samples.lastOrNull?.$2 ?? Offset.zero) + delta;
    // Two contacts can update the focal point at the same event timestamp.
    if (_samples.lastOrNull?.$1 == time) _samples.removeLast();
    _samples.removeWhere((s) => time - s.$1 > const Duration(milliseconds: 64));
    _samples.add((time, position));
  }

  Offset release(Duration time) {
    if (_samples.isEmpty) return Offset.zero;
    final first = _samples.first;
    final last = _samples.last;
    reset();
    final duration = last.$1 - first.$1;
    final pause = time - last.$1;
    if (duration < const Duration(milliseconds: 16) ||
        pause.isNegative ||
        pause > const Duration(milliseconds: 40)) {
      return Offset.zero;
    }
    return (last.$2 - first.$2) *
        (Duration.microsecondsPerSecond / duration.inMicroseconds);
  }

  // Flutter 3.24.5 macOS BouncingScrollPhysics.fast, without viewport edges.
  static FrictionSimulation? simulation(double speed) {
    const physics =
        BouncingScrollPhysics(decelerationRate: ScrollDecelerationRate.fast);
    if (speed < physics.minFlingVelocity) return null;
    return FrictionSimulation(
        0.135, 0, speed.clamp(0.0, physics.maxFlingVelocity),
        constantDeceleration: 1400);
  }
}
