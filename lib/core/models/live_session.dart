/// A proactive (non-emergency) live-location sharing session —
/// for example: "share my location with Mom until I get home".
///
/// This is distinct from an SOS event, but it reuses the same
/// public tracking projection so guardians can watch it from
/// the existing web page and in-app map.
class LiveSession {
  final String id;
  final String userId;
  final DateTime startedAt;

  /// When sharing auto-expires.
  /// Null means "until I stop".
  final DateTime? expiresAt;

  final bool active;

  const LiveSession({
    required this.id,
    required this.userId,
    required this.startedAt,
    this.expiresAt,
    this.active = true,
  });

  bool get isExpired =>
      expiresAt?.isBefore(DateTime.now()) ?? false;

  Duration? get remaining =>
      expiresAt?.difference(DateTime.now());

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'startedAt': startedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'active': active,
      };

  factory LiveSession.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    final expiresAtValue =
        map['expiresAt'] as String?;

    return LiveSession(
      id: id,
      userId: map['userId'] as String? ?? '',
      startedAt: DateTime.tryParse(
            map['startedAt'] as String? ?? '',
          ) ??
          DateTime.now(),
      expiresAt: expiresAtValue == null
          ? null
          : DateTime.tryParse(expiresAtValue),
      active: map['active'] as bool? ?? true,
    );
  }
}

/// Preset durations offered in the share sheet.
enum ShareDuration {
  fifteenMin(
    Duration(minutes: 15),
    '15 minutes',
  ),
  oneHour(
    Duration(hours: 1),
    '1 hour',
  ),
  eightHours(
    Duration(hours: 8),
    '8 hours',
  ),
  untilStopped(
    null,
    'Until I stop',
  );

  const ShareDuration(
    this.duration,
    this.label,
  );

  final Duration? duration;
  final String label;
}