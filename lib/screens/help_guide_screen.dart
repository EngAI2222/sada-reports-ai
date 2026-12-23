import 'package:flutter/material.dart';

class HelpGuideScreen extends StatelessWidget {
  const HelpGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const emerald = Color(0xFF34D399);
    const amber = Color(0xFFF59E0B);
    const indigo = Color(0xFF818CF8);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'دليل الاستخدام والمساعدة',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: const [
          _GuideCard(
            step: '1',
            icon: Icons.mic_rounded,
            color: cyan,
            title: 'التسجيل الصوتي أو رفع ملف من الجهاز',
            body:
                'من صفحة «استوديو التسجيل» اضغط زر الميكروفون وتحدث بشكل طبيعي، أو اضغط «إضافة ملف صوتي من الجهاز» لرفع تسجيل بصيغة WAV / MP3 / M4A وتفريغه تلقائياً.',
          ),
          SizedBox(height: 12),
          _GuideCard(
            step: '2',
            icon: Icons.dashboard_customize_rounded,
            color: indigo,
            title: 'اللوحة الجانبية للتخصصات الـ 12',
            body:
                'اختر نوع التقرير من اللوحة الجانبية (حكومي، صيانة، شركات، ميداني، طبي، قانوني...) وسيقوم المحرك الذكي بتنظيف النص وفصل الملخص عن الملاحظات والتوصيات ذاتياً.',
          ),
          SizedBox(height: 12),
          _GuideCard(
            step: '3',
            icon: Icons.folder_special_rounded,
            color: emerald,
            title: 'أين تُحفظ تقاريرك؟ (الحفظ المحلي الآمن)',
            body:
                'يُحفظ كل تقرير تلقائياً محلياً على جهازك داخل مجلد:\n/Documents/SadaReports/\nولا تُرفع ملفاتك لأي خادم خارجي. يمكنك الوصول إليها دائماً من تبويب «مجلد التقارير».',
          ),
          SizedBox(height: 12),
          _GuideCard(
            step: '4',
            icon: Icons.ios_share_rounded,
            color: amber,
            title: 'تصدير التقارير بصيغ متعددة',
            body:
                'من صفحة «التقرير النهائي» أو «مجلد التقارير» يمكنك تصدير أي تقرير بضغطة واحدة إلى مستند Word (.doc) أو طباعة/حفظ PDF أو Markdown (.md) أو نص منسق (.txt).',
          ),
        ],
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  final String step;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _GuideCard({
    required this.step,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$step. $title',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.color
                          ?.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
