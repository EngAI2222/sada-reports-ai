import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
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

    switch (format) {
      case ExportFormat.plainText:
        _triggerWebDownload(
          content: report.reportText,
          fileName: '$safeTitle.txt',
          mimeType: 'text/plain;charset=utf-8',
        );
        return 'تم تنزيل ملف النص ($safeTitle.txt)';

      case ExportFormat.markdown:
        final md = '# ${report.title}\n'
            '**التصنيف:** ${spec.titleAr} \vert{} **الجهة:** ${report.categoryOrOrg}\n\n'
            '---\n\n'
            '${report.reportText}\n';
        _triggerWebDownload(
          content: md,
          fileName: '$safeTitle.md',
          mimeType: 'text/markdown;charset=utf-8',
        );
        return 'تم تنزيل ملف Markdown ($safeTitle.md)';

      case ExportFormat.wordDoc:
        final htmlDoc = _buildFormalHtmlDocument(report, spec);
        _triggerWebDownload(
          content: htmlDoc,
          fileName: '$safeTitle.doc',
          mimeType: 'application/msword;charset=utf-8',
        );
        return 'تم تصدير مستند Word الرسمي ($safeTitle.doc)';

      case ExportFormat.pdfPrint:
        final htmlDoc = _buildFormalHtmlDocument(report, spec, autoPrint: true);
        final blobParts = [htmlDoc.toJS].toJS;
        final blobOpts = JSObject();
        blobOpts['type'] = 'text/html;charset=utf-8'.toJS;
        final blobCtor = globalContext['Blob'] as JSFunction;
        final blob = blobCtor.callAsConstructor<JSObject>(blobParts, blobOpts);
        final urlObj = globalContext['URL'] as JSObject;
        final url = urlObj.callMethod<JSString>('createObjectURL'.toJS, blob);
        globalContext.callMethod<JSAny?>('open'.toJS, url, '_blank'.toJS);
        return 'تم فتح معاينة الطباعة والتصدير إلى PDF';
    }
  }

  static void _triggerWebDownload({
    required String content,
    required String fileName,
    required String mimeType,
  }) {
    final bytes = utf8.encode('\uFEFF$content');
    final b64 = base64Encode(bytes);
    final dataUri = 'data:$mimeType;base64,$b64';

    final document = globalContext['document'] as JSObject;
    final anchor =
        document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
    anchor['href'] = dataUri.toJS;
    anchor['download'] = fileName.toJS;
    anchor.callMethod<JSAny?>('click'.toJS);
  }

  static String _buildFormalHtmlDocument(
    LocalReport report,
    ReportDomainSpec spec, {
    bool autoPrint = false,
  }) {
    final dir = report.lang.toUpperCase() == 'EN' ? 'ltr' : 'rtl';
    final escapedBody =
        const HtmlEscape().convert(report.reportText).replaceAll('\n', '<br>');
    final printScript = autoPrint
        ? '<script>window.onload=function(){window.print();}</script>'
        : '';

    return '''
<!DOCTYPE html>
<html dir="$dir">
<head>
<meta charset="utf-8">
<title>${report.title}</title>
<style>
  body { font-family: 'Segoe UI', Tahoma, Arial, sans-serif; padding: 36px; color: #0f172a; line-height: 1.75; }
  .header { border-bottom: 3px solid #0284c7; padding-bottom: 14px; margin-bottom: 22px; }
  .badge { background: #e0f2fe; color: #0369a1; padding: 4px 12px; border-radius: 6px; font-weight: bold; font-size: 13px; }
  h1 { margin: 10px 0 4px 0; font-size: 22px; color: #0f172a; }
  .meta { color: #475569; font-size: 13px; }
  .content { background: #f8fafc; border: 1px solid #cbd5e1; border-radius: 8px; padding: 22px; font-size: 15px; }
  .footer { margin-top: 28px; font-size: 12px; color: #64748b; border-top: 1px solid #e2e8f0; padding-top: 10px; }
</style>
$printScript
</head>
<body>
  <div class="header">
    <span class="badge">${spec.titleAr} •${spec.titleEn}</span>
    <h1>${report.title}</h1>
    <div class="meta">الجهة: ${report.categoryOrOrg.isEmpty ? 'عام' : report.categoryOrOrg} \vert{} التاريخ: ${report.updatedAt.toString().substring(0, 16)}</div>
  </div>
  <div class="content">$escapedBody</div>
  <div class="footer">تم التوليد والتنسيق عبر منصة صدى التقارير الذكية (Sada Reports AI)</div>
</body>
</html>
''';
  }
}
