import 'dart:convert';

class LocalReport {
  final String id;
  final String title;
  final String categoryOrOrg;
  final String lang;
  final String domainCode;
  final String transcript;
  final String reportText;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LocalReport({
    required this.id,
    required this.title,
    this.categoryOrOrg = '',
    this.lang = 'AR',
    this.domainCode = 'GEN',
    required this.transcript,
    required this.reportText,
    required this.createdAt,
    required this.updatedAt,
  });

  LocalReport copyWith({
    String? id,
    String? title,
    String? categoryOrOrg,
    String? lang,
    String? domainCode,
    String? transcript,
    String? reportText,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LocalReport(
      id: id ?? this.id,
      title: title ?? this.title,
      categoryOrOrg: categoryOrOrg ?? this.categoryOrOrg,
      lang: lang ?? this.lang,
      domainCode: domainCode ?? this.domainCode,
      transcript: transcript ?? this.transcript,
      reportText: reportText ?? this.reportText,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'categoryOrOrg': categoryOrOrg,
        'lang': lang,
        'domainCode': domainCode,
        'transcript': transcript,
        'reportText': reportText,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory LocalReport.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return LocalReport(
      id: (json['id'] ?? now.millisecondsSinceEpoch.toString()).toString(),
      title: (json['title'] ?? 'تقرير بدون عنوان').toString(),
      categoryOrOrg: (json['categoryOrOrg'] ?? '').toString(),
      lang: (json['lang'] ?? 'AR').toString(),
      domainCode: (json['domainCode'] ?? 'GEN').toString(),
      transcript: (json['transcript'] ?? '').toString(),
      reportText: (json['reportText'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? now,
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ?? now,
    );
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}
