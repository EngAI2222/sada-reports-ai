import 'dart:convert';
import 'dart:io';
import '../core/report_domain.dart';
import '../models/report_model.dart';

enum ExportFormat { wordDoc, pdfPrint, markdown, plainText }

class ReportExporter {
  static Future<String> exportReport(
    LocalReport report,
    ExportFormat format,
  ) async {
    final spec = ReportDomainSpec.byCode(report.domainCode);
    final safeTitle = report.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

    // ── حفظ في مجلد "التنزيلات" (مرئي) ──
    final downloadsDir = await _getDownloadsDir();
    final ts = DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    final baseName = '${safeTitle}_$ts';

    switch (format) {
      case ExportFormat.plainText:
        final file = File('${downloadsDir.path}\\$baseName.txt');
        await file.writeAsString(report.reportText, flush: true);
        await _openFile(file.path);
        return '✅ تم الحفظ في Downloads: $baseName.txt';

      case ExportFormat.markdown:
        final md = '# ${report.title}\n'
            '**التصنيف:** ${spec.titleAr} | **الجهة:** ${report.categoryOrOrg}\n\n'
            '---\n\n'
            '${report.reportText}\n';
        final file = File('${downloadsDir.path}\\$baseName.md');
        await file.writeAsString(md, flush: true);
        await _openFile(file.path);
        return '✅ تم الحفظ في Downloads: $baseName.md';

      case ExportFormat.wordDoc:
        final textDir = report.lang.toUpperCase() == 'EN' ? 'ltr' : 'rtl';
        final escapedBody = const HtmlEscape()
            .convert(report.reportText)
            .replaceAll('\n', '<br>');
        final htmlDoc = _buildHtmlDoc(
          title: report.title,
          specTitle: spec.titleAr,
          org: report.categoryOrOrg,
          date: report.updatedAt.toString().substring(0, 16),
          body: escapedBody,
          textDir: textDir,
          forPrint: false,
        );
        final file = File('${downloadsDir.path}\\$baseName.doc');
        await file.writeAsString(htmlDoc, flush: true);
        await _openFile(file.path);
        return '✅ تم الحفظ في Downloads: $baseName.doc';

      case ExportFormat.pdfPrint:
        final textDir = report.lang.toUpperCase() == 'EN' ? 'ltr' : 'rtl';
        final escapedBody = const HtmlEscape()
            .convert(report.reportText)
            .replaceAll('\n', '<br>');
        final htmlDoc = _buildHtmlDoc(
          title: report.title,
          specTitle: spec.titleAr,
          org: report.categoryOrOrg,
          date: report.updatedAt.toString().substring(0, 16),
          body: escapedBody,
          textDir: textDir,
          forPrint: true,
        );
        final file = File('${downloadsDir.path}\\$baseName.html');
        await file.writeAsString(htmlDoc, flush: true);
        await _openFile(file.path);
        return '✅ فُتح للطباعة — اختر "حفظ كـ PDF" من نافذة الطباعة';
    }
  }

  // ── إيجاد مجلد Downloads ──
  static Future<Directory> _getDownloadsDir() async {
    final home = Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'] ??
        Directory.current.path;
    var downloads = Directory('$home\\Downloads');
    if (!await downloads.exists()) {
      // بعض الأنظمة تستخدم "التنزيلات" أو مسار مختلف
      final alt = Directory('$home\\التنزيلات');
      if (await alt.exists()) {
        downloads = alt;
      } else {
        await downloads.create(recursive: true);
      }
    }
    return downloads;
  }

  // ── توليد HTML للتقرير ──
  static String _buildHtmlDoc({
    required String title,
    required String specTitle,
    required String org,
    required String date,
    required String body,
    required String textDir,
    required bool forPrint,
  }) {
    return '''
<!DOCTYPE html>
<html dir="$textDir" lang="${textDir == 'rtl' ? 'ar' : 'en'}">
<head>
  <meta charset="utf-8">
  <title>$title</title>
  <style>
    @page { size: A4; margin: 20mm; }
    body {
      font-family: 'Segoe UI', 'Tahoma', 'Arial', sans-serif;
      line-height: 1.9;
      font-size: 13pt;
      color: #1a1a1a;
      padding: ${forPrint ? '0' : '40px'};
      max-width: 900px;
      margin: 0 auto;
    }
    h2 {
      color: #0F766E;
      border-bottom: 3px solid #0F766E;
      padding-bottom: 10px;
      margin-bottom: 15px;
      font-size: 20pt;
    }
    .meta {
      color: #555;
      font-size: 11pt;
      margin-bottom: 20px;
      padding: 10px;
      background: #f0fdfa;
      border-right: 4px solid #0F766E;
      ${textDir == 'ltr' ? 'border-left: 4px solid #0F766E; border-right: none;' : ''}
    }
    hr {
      border: 1px solid #ddd;
      margin: 20px 0;
    }
    .content {
      white-space: pre-wrap;
      text-align: ${textDir == 'rtl' ? 'right' : 'left'};
    }
    @media print {
      body { padding: 0; }
    }
  </style>
</head>
<body>
  <h2>$title</h2>
  <div class="meta">
    <strong>التصنيف:</strong> $specTitle &nbsp;|&nbsp;
    <strong>الجهة:</strong> ${org.isEmpty ? 'غير محدد' : org} &nbsp;|&nbsp;
    <strong>التاريخ:</strong> $date
  </div>
  <hr>
  <div class="content">$body</div>
  ${forPrint ? '<script>window.onload = function() { setTimeout(function() { window.print(); }, 600); };</script>' : ''}
</body>
</html>
''';
  }

  // ── فتح الملف بالتطبيق الافتراضي ──
  static Future<void> _openFile(String path) async {
    try {
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', path]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [path]);
      }
    } catch (e) {
      print('Failed to open file: $e');
    }
  }
}
