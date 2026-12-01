import 'package:flutter/foundation.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';

/// Supported payload types pinned as an Echo on a track timestamp.
enum EchoKind {
  /// Short text note (`<= 80` characters).
  text,

  /// Single emoji reaction marker.
  emoji,

  /// Recorded voice note (`<= 15` seconds).
  voice,
}

/// Timestamped reaction, note, or voice clip pinned to a song inside a circle.
@immutable
class EchoMarker {
  /// Creates an [EchoMarker] enforcing product length budgets.
  EchoMarker({
    required this.id,
    required this.songId,
    required this.atSeconds,
    required this.authorId,
    required this.authorName,
    required this.crew,
    required this.kind,
    required this.circleId,
    this.text,
    this.emoji,
    this.voiceDurationSeconds,
  }) : assert(
         text == null || text.length <= maxTextLength,
         'Echo text notes must be <= $maxTextLength characters.',
       ),
       assert(
         voiceDurationSeconds == null ||
             voiceDurationSeconds <= maxVoiceSeconds,
         'Echo voice notes must be <= ${maxVoiceSeconds}s.',
       );

  /// Maximum character length for a text Echo.
  static const int maxTextLength = 80;

  /// Maximum duration in seconds for a voice Echo.
  static const int maxVoiceSeconds = 15;

  /// Unique Echo id.
  final String id;

  /// Target track identifier.
  final String songId;

  /// Pinned timestamp in seconds.
  final int atSeconds;

  /// Author user id.
  final String authorId;

  /// Author display name.
  final String authorName;

  /// Author crew identity coloring waveform pins and preview rings.
  final CrewIdentity crew;

  /// Marker type (`text`, `emoji`, or `voice`).
  final EchoKind kind;

  /// Chat or circle scope id so Echoes stay private to that circle.
  final String circleId;

  /// Text note when [kind] is `EchoKind.text` (`<= 80` chars).
  final String? text;

  /// Emoji character when [kind] is `EchoKind.emoji`.
  final String? emoji;

  /// Clip length in seconds when [kind] is `EchoKind.voice` (`<= 15`s).
  final int? voiceDurationSeconds;

  /// Human-readable summary shown in playback ring previews.
  String get summary {
    return switch (kind) {
      EchoKind.emoji => emoji ?? '✨',
      EchoKind.voice => 'Voice note (${voiceDurationSeconds ?? 6}s)',
      EchoKind.text => text ?? '',
    };
  }
}
