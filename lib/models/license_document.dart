import 'photo_ref.dart';

enum DocumentType {
  fishingLicense('Fischereischein'),
  levyStamp('Fischereiabgabe'),
  permit('Angelkarte / Erlaubnisschein'),
  clubCard('Vereinsausweis'),
  other('Sonstiges');

  const DocumentType(this.label);
  final String label;

  static DocumentType parse(String? s) =>
      values.firstWhere((t) => t.name == s, orElse: () => DocumentType.other);
}

/// Ein digital abgelegtes Dokument (Fischereischein, Angelkarte …) mit Ablaufdatum.
class LicenseDocument {
  const LicenseDocument({
    required this.id,
    required this.type,
    required this.title,
    this.number,
    this.issuer,
    this.validFrom,
    this.validUntil,
    this.photoPath,
    this.notes,
    this.remindDaysBefore = 14,
  });

  final String id;
  final DocumentType type;
  final String title;
  final String? number;
  final String? issuer;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final String? photoPath;
  final String? notes;
  final int remindDaysBefore;

  bool isExpired(DateTime now) => validUntil != null && validUntil!.isBefore(DateTime(now.year, now.month, now.day));

  int? daysLeft(DateTime now) {
    if (validUntil == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(validUntil!.year, validUntil!.month, validUntil!.day).difference(today).inDays;
  }

  bool expiresSoon(DateTime now) {
    final d = daysLeft(now);
    return d != null && d >= 0 && d <= remindDaysBefore;
  }

  LicenseDocument copyWith({
    DocumentType? type,
    String? title,
    String? number,
    String? issuer,
    DateTime? validFrom,
    DateTime? validUntil,
    bool clearValidUntil = false,
    String? photoPath,
    String? notes,
    int? remindDaysBefore,
  }) =>
      LicenseDocument(
        id: id,
        type: type ?? this.type,
        title: title ?? this.title,
        number: number ?? this.number,
        issuer: issuer ?? this.issuer,
        validFrom: validFrom ?? this.validFrom,
        validUntil: clearValidUntil ? null : (validUntil ?? this.validUntil),
        photoPath: photoPath ?? this.photoPath,
        notes: notes ?? this.notes,
        remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        if (number != null) 'number': number,
        if (issuer != null) 'issuer': issuer,
        if (validFrom != null) 'validFrom': validFrom!.toIso8601String(),
        if (validUntil != null) 'validUntil': validUntil!.toIso8601String(),
        if (photoPath != null) 'photoPath': photoPath,
        if (notes != null) 'notes': notes,
        'remindDaysBefore': remindDaysBefore,
      };

  factory LicenseDocument.fromJson(Map<String, dynamic> j) => LicenseDocument(
        id: j['id'] as String,
        type: DocumentType.parse(j['type'] as String?),
        title: j['title'] as String,
        number: j['number'] as String?,
        issuer: j['issuer'] as String?,
        validFrom: j['validFrom'] == null ? null : DateTime.parse(j['validFrom'] as String),
        validUntil: j['validUntil'] == null ? null : DateTime.parse(j['validUntil'] as String),
        photoPath: j['photoPath'] == null ? null : normalizePhotoRef(j['photoPath'] as String),
        notes: j['notes'] as String?,
        remindDaysBefore: j['remindDaysBefore'] as int? ?? 14,
      );
}
