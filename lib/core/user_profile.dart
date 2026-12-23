import 'dart:convert';

class UserProfessionalProfile {
  final String fullName;
  final String jobTitle;
  final String organization;
  final Map<String, String> customCorrections;

  const UserProfessionalProfile({
    this.fullName = '',
    this.jobTitle = '',
    this.organization = '',
    this.customCorrections = const {},
  });

  bool get isConfigured =>
      fullName.trim().isNotEmpty ||
      jobTitle.trim().isNotEmpty ||
      organization.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'jobTitle': jobTitle,
        'organization': organization,
        'customCorrections': customCorrections,
      };

  factory UserProfessionalProfile.fromJson(Map<String, dynamic> json) {
    final rawMap = json['customCorrections'];
    final Map<String, String> corrections = {};
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        if (k != null && v != null) {
          corrections[k.toString()] = v.toString();
        }
      });
    }
    return UserProfessionalProfile(
      fullName: (json['fullName'] ?? '').toString(),
      jobTitle: (json['jobTitle'] ?? '').toString(),
      organization: (json['organization'] ?? '').toString(),
      customCorrections: corrections,
    );
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}
