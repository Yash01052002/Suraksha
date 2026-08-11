import 'package:cloud_firestore/cloud_firestore.dart';

/// A community report about how safe an area feels.
///
/// Reports are pseudonymous:
/// [reporterId] is retained for moderation purposes
/// but is not displayed to other users.
enum SafetyCategory {
  safe(
    'Feels safe',
    true,
  ),
  wellLit(
    'Well lit / busy',
    true,
  ),
  poorlyLit(
    'Poorly lit',
    false,
  ),
  harassment(
    'Harassment reported',
    false,
  ),
  unsafe(
    'Feels unsafe',
    false,
  ),
  other(
    'Other',
    false,
  );

  const SafetyCategory(
    this.label,
    this.isPositive,
  );

  final String label;

  /// True for positive/safe signals.
  ///
  /// False means the report represents a caution/unsafe signal.
  final bool isPositive;
}

class SafetyReport {
  const SafetyReport({
    required this.id,
    required this.reporterId,
    required this.lat,
    required this.lng,
    required this.category,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String reporterId;

  final double lat;
  final double lng;

  final SafetyCategory category;

  final String? note;

  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'reporterId': reporterId,
      'lat': lat,
      'lng': lng,
      'category': category.name,
      'note': note,

      // Store dates using Firestore's native timestamp type.
      'createdAt': Timestamp.fromDate(
        createdAt,
      ),
    };
  }

  factory SafetyReport.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return SafetyReport(
      id: id,

      reporterId:
          map['reporterId'] as String? ??
              '',

      lat:
          (map['lat'] as num?)
                  ?.toDouble() ??
              0.0,

      lng:
          (map['lng'] as num?)
                  ?.toDouble() ??
              0.0,

      category:
          SafetyCategory.values.firstWhere(
        (category) =>
            category.name ==
            map['category'],
        orElse: () =>
            SafetyCategory.other,
      ),

      note:
          map['note'] as String?,

      createdAt:
          _parseDateTime(
        map['createdAt'],
      ),
    );
  }

  /// Supports both:
  ///
  /// Firestore Timestamp
  /// ISO-8601 String
  /// DateTime
  ///
  /// This keeps older reports compatible while allowing
  /// new reports to use Firestore's native Timestamp.
  static DateTime _parseDateTime(
    dynamic value,
  ) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(
            value,
          ) ??
          DateTime.now();
    }

    return DateTime.now();
  }
}