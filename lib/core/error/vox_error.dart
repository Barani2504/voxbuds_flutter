/// Typed domain error hierarchy for VoxBuds repositories and services.
sealed class VoxError {
  const new(this.message, {this.recoveryHint});

  /// Plain-language description of what went wrong.
  final String message;

  /// Actionable recovery instruction for the user.
  final String? recoveryHint;
}

/// Network connectivity or timeout failure.
final class NetworkVoxError extends VoxError {
  const new(super.message, {super.recoveryHint});
}

/// Authentication or permission denial failure.
final class PermissionVoxError extends VoxError {
  const new(super.message, {super.recoveryHint});
}

/// Validation or business-rule failure (e.g., expired invite code).
final class ValidationVoxError extends VoxError {
  const new(super.message, {super.recoveryHint});
}

/// Unexpected internal failure.
final class UnexpectedVoxError extends VoxError {
  const new(super.message, {super.recoveryHint});
}

/// Discriminated result type avoiding unchecked exceptions across layers.
sealed class Result<T> {
  const new();
}

/// Successful operation outcome carrying [value].
final class Ok<T> extends Result<T> {
  const new(this.value);

  final T value;
}

/// Failed operation outcome carrying [error].
final class Err<T> extends Result<T> {
  const new(this.error);

  final VoxError error;
}
