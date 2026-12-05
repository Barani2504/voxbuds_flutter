import 'package:flutter/foundation.dart';

/// Evaluates password strength across 5 security criteria for account creation.
@immutable
class VoxPasswordStrength {
  /// Computes strength metrics for [password].
  factory evaluate(String password) {
    final hasMinLength = password.length >= 8;
    final hasUppercase = RegExp('[A-Z]').hasMatch(password);
    final hasLowercase = RegExp('[a-z]').hasMatch(password);
    final hasDigit = RegExp('[0-9]').hasMatch(password);
    final hasSpecial = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-\[\]\\/~`+=;]')
        .hasMatch(password);

    var score = 0;
    if (hasMinLength) score++;
    if (hasUppercase) score++;
    if (hasLowercase) score++;
    if (hasDigit) score++;
    if (hasSpecial) score++;

    final label = switch (score) {
      0 => 'Enter password',
      1 => 'Weak',
      2 => 'Fair',
      3 => 'Good',
      4 => 'Strong',
      _ => 'Fortified',
    };

    return VoxPasswordStrength._(
      score: score,
      hasMinLength: hasMinLength,
      hasUppercase: hasUppercase,
      hasLowercase: hasLowercase,
      hasDigit: hasDigit,
      hasSpecial: hasSpecial,
      label: label,
    );
  }

  const new _(
    {
    required this.score,
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSpecial,
    required this.label,
  });

  /// Score from `0` (empty) to `5` (all criteria met).
  final int score;
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecial;
  final String label;

  /// Normalized `[0.0 .. 1.0]` fraction for animated progress meters.
  double get fraction => score / 5.0;

  /// Requires at least 4 of 5 criteria AND 8+ characters for account creation.
  bool get isAcceptable => hasMinLength && score >= 4;
}
