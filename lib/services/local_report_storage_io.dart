import 'dart:convert';
import 'dart:io';
import '../core/local_vault_cipher.dart';
import '../core/user_profile.dart';
import '../models/report_model.dart';

class LocalReportStorage {
  final String folderName;

  LocalReportStorage({this.folderName = 'saved_voice_reports'});

  Future<Directory> _getReportsDir() async {
    final String basePath;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final home = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          Directory.current.path;
      basePath = '$home${Platform.pathSeparator}Documents';
    } else {
      basePath = Directory.systemTemp.parent.path;
    }

    final dir = Directory('$basePath${Platform.pathSeparator}$folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _reportFile(String id) async {
    final dir = await _getReportsDir();
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}${Platform.pathSeparator}report_$safeId.vault');
  }

  Future<File> _profileFile() async {
    final dir = await _getReportsDir();
    return File('${dir.path}${Platform.pathSeparator}user_profile.vault');
  }

  Future<String> saveReport(LocalReport report) async {
    final encrypted = LocalVaultCipher.encryptText(report.toPrettyJson());
    final file = await _reportFile(report.id);
    await file.writeAsString(encrypted, encoding: utf8);
    return file.path;
  }

  Future<List<LocalReport>> loadAllReports() async {
    final List<LocalReport> reports = [];
    final dir = await _getReportsDir();

    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File &&
          (entity.path.endsWith('.vault') || entity.path.endsWith('.json')) &&
          !entity.path.endsWith('user_profile.vault')) {
        try {
          final rawContent = await entity.readAsString(encoding: utf8);
          final plainJson = LocalVaultCipher.decryptText(rawContent);
          final decoded = jsonDecode(plainJson);
          if (decoded is Map<String, dynamic>) {
            reports.add(LocalReport.fromJson(decoded));
          }
        } catch (_) {}
      }
    }

    reports.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return reports;
  }

  Future<bool> deleteReport(String id) async {
    final vaultFile = await _reportFile(id);
    if (await vaultFile.exists()) {
      await vaultFile.delete();
      return true;
    }
    final dir = await _getReportsDir();
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final legacyJson =
        File('${dir.path}${Platform.pathSeparator}report_$safeId.json');
    if (await legacyJson.exists()) {
      await legacyJson.delete();
      return true;
    }
    return false;
  }

  Future<void> saveUserProfile(UserProfessionalProfile profile) async {
    final encrypted = LocalVaultCipher.encryptText(profile.toPrettyJson());
    final file = await _profileFile();
    await file.writeAsString(encrypted, encoding: utf8);
  }

  Future<UserProfessionalProfile> loadUserProfile() async {
    try {
      final file = await _profileFile();
      if (await file.exists()) {
        final raw = await file.readAsString(encoding: utf8);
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
    final dir = await _getReportsDir();
    final safeId = report.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final txtFile =
        File('${dir.path}${Platform.pathSeparator}report_$safeId.txt');

    final buffer = StringBuffer()..writeln('العنوان: ${report.title}');
    if (report.categoryOrOrg.trim().isNotEmpty) {
      buffer.writeln('الجهة / التصنيف: ${report.categoryOrOrg}');
    }
    buffer
      ..writeln('التخصص: ${report.domainCode}')
      ..writeln('اللغة: ${report.lang}')
      ..writeln('تاريخ الإنشاء: ${report.createdAt.toIso8601String()}')
      ..writeln('آخر تحديث: ${report.updatedAt.toIso8601String()}')
      ..writeln('========================================')
      ..writeln('التقرير:')
      ..writeln(report.reportText)
      ..writeln('========================================')
      ..writeln('النص المفرغ:')
      ..writeln(report.transcript);

    await txtFile.writeAsString(buffer.toString(), encoding: utf8);
    return txtFile.path;
  }
}
