import 'dart:convert';
import '../core/local_vault_cipher.dart';
import '../core/user_profile.dart';
import '../models/report_model.dart';

class LocalReportStorage {
  final String folderName;
  static final Map<String, String> _webEncryptedReports = {};
  static String? _webEncryptedProfile;

  LocalReportStorage({this.folderName = 'saved_voice_reports'});

  Future<String> saveReport(LocalReport report) async {
    final encrypted = LocalVaultCipher.encryptText(report.toPrettyJson());
    _webEncryptedReports[report.id] = encrypted;
    return 'vault://web/${report.id}';
  }

  Future<List<LocalReport>> loadAllReports() async {
    final List<LocalReport> reports = [];
    for (final enc in _webEncryptedReports.values) {
      try {
        final plain = LocalVaultCipher.decryptText(enc);
        final decoded = jsonDecode(plain);
        if (decoded is Map<String, dynamic>) {
          reports.add(LocalReport.fromJson(decoded));
        }
      } catch (_) {}
    }
    reports.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return reports;
  }

  Future<bool> deleteReport(String id) async {
    return _webEncryptedReports.remove(id) != null;
  }

  Future<void> saveUserProfile(UserProfessionalProfile profile) async {
    _webEncryptedProfile = LocalVaultCipher.encryptText(profile.toPrettyJson());
  }

  Future<UserProfessionalProfile> loadUserProfile() async {
    try {
      final raw = _webEncryptedProfile;
      if (raw != null && raw.isNotEmpty) {
        final plain = LocalVaultCipher.decryptText(raw);
        final decoded = jsonDecode(plain);
        if (decoded is Map<String, dynamic>) {
          return UserProfessionalProfile.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const UserProfessionalProfile();
  }

  Future<String> exportAsTextFile(LocalReport report) async {
    return 'تم تجهيز التقرير النصي (${report.title}.txt) — استخدم زر النسخ للمشاركة المباشرة';
  }
}
