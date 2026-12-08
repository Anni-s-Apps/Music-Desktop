import 'dart:math' as math;

enum EightDDirection {
  leftToRight(1, 'Left to Right'),
  rightToLeft(-1, 'Right to Left');

  final int sign;
  final String label;

  const EightDDirection(this.sign, this.label);

  static EightDDirection fromString(String? value) {
    if (value == null) return EightDDirection.leftToRight;
    for (final dir in EightDDirection.values) {
      if (dir.name == value ||
          dir.toString() == value ||
          dir.name.toLowerCase() == value.toLowerCase()) {
        return dir;
      }
    }
    return EightDDirection.leftToRight;
  }
}

/// 8D Audio spatial effect configuration.
///
/// Follows the SonicLab / SimpMusic standard:
/// - Direction: Left to Right (+1) or Right to Left (-1)
/// - Period: 3.0s to 30.0s, default 10.0s, stepped at 0.5s intervals.
/// - Frequency: LFO angular velocity ω = sign * 2π / period.
class EightDEffect {
  final bool enabled;
  final EightDDirection direction;
  final double periodSeconds;

  const EightDEffect({
    this.enabled = false,
    this.direction = EightDDirection.leftToRight,
    this.periodSeconds = defaultPeriodSeconds,
  });

  static const double minPeriodSeconds = 3.0;
  static const double maxPeriodSeconds = 30.0;
  static const double periodStepSeconds = 0.5;
  static const double defaultPeriodSeconds = 10.0;
  static const int transitionMs = 50;

  /// Angular velocity in radians per second for LFO azimuth rotation.
  double get radiansPerSecond {
    final period = normalizePeriod(periodSeconds);
    return direction.sign * 2 * math.pi / period;
  }

  EightDEffect copyWith({
    bool? enabled,
    EightDDirection? direction,
    double? periodSeconds,
  }) {
    return EightDEffect(
      enabled: enabled ?? this.enabled,
      direction: direction ?? this.direction,
      periodSeconds: periodSeconds ?? this.periodSeconds,
    );
  }

  EightDEffect normalized() {
    return copyWith(periodSeconds: normalizePeriod(periodSeconds));
  }

  static double normalizePeriod(double value) {
    if (!value.isFinite) return defaultPeriodSeconds;
    final clamped = value.clamp(minPeriodSeconds, maxPeriodSeconds);
    return (clamped / periodStepSeconds).round() * periodStepSeconds;
  }

  Map<String, dynamic> toJson() {
    return {
      'enabled': enabled,
      'direction': direction.name,
      'periodSeconds': periodSeconds,
    };
  }

  factory EightDEffect.fromJson(Map<String, dynamic> json) {
    return EightDEffect(
      enabled: json['enabled'] as bool? ?? false,
      direction: EightDDirection.fromString(json['direction'] as String?),
      periodSeconds: (json['periodSeconds'] as num?)?.toDouble() ?? defaultPeriodSeconds,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EightDEffect &&
        other.enabled == enabled &&
        other.direction == direction &&
        other.periodSeconds == periodSeconds;
  }

  @override
  int get hashCode => Object.hash(enabled, direction, periodSeconds);
}

/// Spherical-head model (Brown & Duda 1998, "A Structural Model for Binaural Sound Synthesis")
/// Constants: adult head radius a = 8.75 cm, speed of sound c = 343 m/s, α_min = 0.1, θ_min = 150°.
class EightDHead {
  EightDHead._();

  static const double headRadiusM = 0.0875;
  static const double speedOfSoundMS = 343.0;
  static const double alphaMin = 0.1;
  static final double thetaMinRadians = 150.0 * math.pi / 180.0;

  /// Shadow beta in rad/s: 2 * c / a
  static const double shadowBetaRadiansPerSecond = 2 * speedOfSoundMS / headRadiusM;

  /// Longest ear delay: (a / c) * (1 + π/2) ≈ 0.656 ms
  static final double maxDelaySeconds = headRadiusM / speedOfSoundMS * (1 + math.pi / 2);

  /// Ear axes: Left ear at -π/2, Right ear at +π/2
  static const double leftEarAxis = -math.pi / 2;
  static const double rightEarAxis = math.pi / 2;

  /// Incidence angle θ for a given ear axis in [0, π].
  static double incidence(double azimuth, double earAxis) {
    final u = azimuth - earAxis + math.pi;
    return (u - 2 * math.pi * (u / (2 * math.pi)).floor() - math.pi).abs();
  }

  /// Equation (5): head-shadow zero position (2 at ear, 0.1 at 150°).
  static double alpha(double theta) {
    return (1 + alphaMin / 2) +
        (1 - alphaMin / 2) * math.cos(theta / thetaMinRadians * math.pi);
  }

  /// Response of the brighter ear between θ and (π - θ).
  static double brighterAlpha(double theta) {
    return math.max(alpha(theta), alpha(math.pi - theta));
  }

  /// Relative high-frequency gain at incidence angle θ.
  static double shadowGain(double theta) {
    return alpha(theta) / brighterAlpha(theta);
  }

  /// Pole in rad/s: β / α_brighter.
  static double shadowPole(double theta) {
    return shadowBetaRadiansPerSecond / brighterAlpha(theta);
  }

  /// Woodworth interaural ear delay in seconds.
  static double earDelaySeconds(double theta) {
    const r = headRadiusM / speedOfSoundMS;
    final relative = theta < (math.pi / 2)
        ? -r * math.cos(theta)
        : r * (theta - math.pi / 2);
    return relative + r;
  }

  /// Wraps any angle into [0, 2π).
  static double wrapPhase(double radians) {
    const cycle = 2 * math.pi;
    final phase = radians % cycle;
    return phase < 0 ? phase + cycle : phase;
  }
}

/// Instantaneous snapshot of the 8D audio azimuth orbit and spatial panning parameters.
class EightDSnapshot {
  final double phaseRadians;
  final double pan;
  final double leftGain;
  final double rightGain;
  final double depth;
  final bool isPlaying;
  final bool isEnabled;

  const EightDSnapshot({
    required this.phaseRadians,
    required this.pan,
    required this.leftGain,
    required this.rightGain,
    required this.depth,
    required this.isPlaying,
    required this.isEnabled,
  });

  factory EightDSnapshot.initial() {
    return const EightDSnapshot(
      phaseRadians: 0.0,
      pan: 0.0,
      leftGain: 1.0,
      rightGain: 1.0,
      depth: 1.0,
      isPlaying: false,
      isEnabled: false,
    );
  }
}
