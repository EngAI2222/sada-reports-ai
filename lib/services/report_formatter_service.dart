import '../core/report_domain.dart';
import '../core/user_profile.dart';

enum PolishMode {
  fullStructured,
  executiveBrief,
  bulletSummary,
}

class _AnalyzedReportSegments {
  final String cleanSummary;
  final List<String> findings;
  final List<String> actions;
  final bool needsPartsOrPending;

  const _AnalyzedReportSegments({
    required this.cleanSummary,
    required this.findings,
    required this.actions,
    required this.needsPartsOrPending,
  });
}

class ReportFormatterService {
  static String _normalizeArabic(String s) {
    return s
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .toLowerCase();
  }

  // ═════════════════════════════════════════════════════════════
  // detectDomain — نظام نقاط موزون
  // ═════════════════════════════════════════════════════════════
  static ReportDomain detectDomain(String text) {
    final t = _normalizeArabic(text);

    int scoreOf(List<String> strong, List<String> weak) {
      int score = 0;
      for (final k in strong) {
        if (t.contains(_normalizeArabic(k))) score += 3;
      }
      for (final k in weak) {
        if (t.contains(_normalizeArabic(k))) score += 1;
      }
      return score;
    }

    final scores = <ReportDomain, int>{};

    // Resignation — كلمات محددة جداً
    scores[ReportDomain.resignation] = scoreOf(
      ['استقالة', 'إخلاء طرف', 'آخر يوم عمل', 'تسليم عهدة'],
      ['استقالتي', 'قرار استقالة', 'العهد', 'تسليم مسؤوليات'],
    );

    // Recruitment — كلمات محددة
    scores[ReportDomain.recruitment] = scoreOf(
      ['مقابلة عمل', 'مرشح', 'عرض عمل', 'توظيف'],
      ['خبرة سنوات', 'سيرة ذاتية', 'مؤهل', 'تعيين', 'وظيفة', 'خبرة'],
    );

    // Legal
    scores[ReportDomain.legal] = scoreOf(
      ['رأي قانوني', 'مراجعة قانونية', 'بنود العقد', 'قضية قانونية'],
      ['عقد', 'بند', 'بنود', 'التزام', 'محكمة', 'قاضي', 'غرامة', 'تعويض'],
    );

    // Financial
    scores[ReportDomain.financial] = scoreOf(
      ['تدقيق مالي', 'قوائم مالية', 'ميزان مراجعة', 'تقرير تدقيق'],
      [
        'مصروفات',
        'إيرادات',
        'أرباح',
        'خسائر',
        'فواتير',
        'قيود محاسبية',
        'دفتر أستاذ',
        'أرصدة',
        'تدقيق',
        'ميزانية'
      ],
    );

    // Academic
    scores[ReportDomain.academic] = scoreOf(
      ['تجربة علمية', 'منهجية البحث', 'مراجع علمية', 'ورقة علمية', 'بحث علمي'],
      [
        'بحث',
        'دراسة',
        'نتائج',
        'فرضية',
        'محاضرة',
        'مؤتمر',
        'دورية علمية',
        'أكاديمي',
        'تجربة'
      ],
    );

    // Medical
    scores[ReportDomain.medical] = scoreOf(
      ['تشخيص طبي', 'وصفة طبية', 'فحص سريري', 'عيادة', 'مريض'],
      [
        'أعراض',
        'علاج',
        'دواء',
        'طبيب',
        'ضغط دم',
        'نبض',
        'حرارة',
        'أشعة',
        'تحليل دم',
        'التهاب'
      ],
    );

    // Maintenance
    scores[ReportDomain.maintenance] = scoreOf(
      [
        'صيانة',
        'عطل',
        'أعطال',
        'استبدال قطعة',
        'قطع غيار',
        'جاهزية تشغيلية',
        'فحص فني'
      ],
      [
        'محرك',
        'تلف',
        'حساس',
        'تبريد',
        'مضخة',
        'مروحة',
        'تشحيم',
        'اهتزاز',
        'تسريب',
        'انسداد',
        'ضغط',
        'فلتر',
        'سير'
      ],
    );

    // Field Engineering
    scores[ReportDomain.fieldEngineering] = scoreOf(
      [
        'زيارة ميدانية',
        'موقع المشروع',
        'حديد تسليح',
        'خرسانة مسلحة',
        'مشروع البناء'
      ],
      [
        'إنشائي',
        'خرساني',
        'خرسانية',
        'مقاول',
        'مخططات',
        'بناء',
        'أساسات',
        'أعمدة',
        'جدران',
        'ميداني',
        'هندسي',
        'موقع'
      ],
    );

    // Government
    scores[ReportDomain.government] = scoreOf(
      ['تعميم', 'وزارة', 'مخاطبة', 'أرشفة', 'معاملات معلقة', 'قرار وزاري'],
      ['لجنة', 'اعتماد', 'سجلات', 'أقسام', 'معلقة', 'رسمي', 'وزاري', 'إداري'],
    );

    // Meeting Minutes
    scores[ReportDomain.meetingMinutes] = scoreOf(
      ['جدول الأعمال', 'تم رفع الجلسة', 'افتتح الاجتماع', 'محضر اجتماع'],
      [
        'اجتماع',
        'حضور',
        'غياب',
        'قرار',
        'توصية',
        'متابعة',
        'بنود اجتماع',
        'مناقشة'
      ],
    );

    // Corporate (الأقل تحديداً — يأتي أخيراً)
    scores[ReportDomain.corporate] = scoreOf(
      [
        'مجلس الإدارة',
        'المدير التنفيذي',
        'مدراء الأقسام',
        'الميزانية التقديرية',
        'أعضاء مجلس'
      ],
      [
        'اجتماع',
        'مبيعات',
        'ربع',
        'ميزانية',
        'إيرادات',
        'عميل',
        'فريق',
        'أداء',
        'استراتيجية',
        'خطة'
      ],
    );

    // أولوية الأعلى في حالة التعادل
    final priority = <ReportDomain, int>{
      ReportDomain.resignation: 10,
      ReportDomain.recruitment: 9,
      ReportDomain.legal: 8,
      ReportDomain.financial: 7,
      ReportDomain.academic: 6,
      ReportDomain.medical: 5,
      ReportDomain.maintenance: 4,
      ReportDomain.fieldEngineering: 3,
      ReportDomain.government: 2,
      ReportDomain.meetingMinutes: 1,
      ReportDomain.corporate: 0,
    };

    ReportDomain best = ReportDomain.general;
    int maxScore = 0;

    for (final entry in scores.entries) {
      if (entry.value > maxScore) {
        maxScore = entry.value;
        best = entry.key;
      } else if (entry.value == maxScore && maxScore > 0) {
        if ((priority[entry.key] ?? -1) > (priority[best] ?? -1)) {
          best = entry.key;
        }
      }
    }

    return maxScore >= 3 ? best : ReportDomain.general;
  }

  static String _deduplicateProgressiveSpeech(String raw) {
    var text = raw.replaceAll(RegExp(r'\([^)]*لم يتم التقاط[^)]*\)'), ' ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();

    final words = text.split(' ');
    if (words.length < 20) return text;

    const int windowSize = 5;
    int cutIndex = 0;

    for (int i = 0; i < 5 && i + windowSize <= words.length; i++) {
      final firstGram = _normalizeArabic(
        words.sublist(i, i + windowSize).join(' '),
      );
      for (int j = words.length ~/ 2; j <= words.length - windowSize; j++) {
        final candidate = _normalizeArabic(
          words.sublist(j, j + windowSize).join(' '),
        );
        if (firstGram == candidate) {
          cutIndex = j;
          break;
        }
      }
      if (cutIndex > 0) break;
    }

    final remainingAfterCut = words.length - cutIndex;
    if (cutIndex > 0 &&
        cutIndex < (words.length * 3 ~/ 10) &&
        remainingAfterCut >= 15) {
      text = words.sublist(cutIndex).join(' ').trim();
    }

    return text;
  }

  static String _trimSummaryEnd(String s) {
    var t = s.trim();
    final trailingConnectors = RegExp(
      r'[\s،,]+(?:وهذا|وهذه|وذلك|وتلك|ف|و|ثم|بعد\s+ذلك|وهكذا|فما|كما)\s*$',
    );
    for (int i = 0; i < 3; i++) {
      final before = t;
      t = t.replaceAll(trailingConnectors, '').trim();
      if (t == before) break;
    }
    t = t.replaceAll(RegExp(r'[،,.\s]+$'), '').trim();
    return t;
  }

  static _AnalyzedReportSegments _extractIntelligentSegments(
    String raw,
    String lang,
  ) {
    final isEn = lang.toUpperCase() == 'EN';
    var cleaned = _deduplicateProgressiveSpeech(raw);

    // حذف التحيات الافتتاحية
    final greetingStripper = RegExp(
      r'^(?:بسم\s+الله(?:\s+الرحمن\s+الرحيم)?|السلام\s+عليكم(?:\s+ورحم[ةه]\s+الله(?:\s+وبركات[ةه])?)?|صباح\s+الخير|مساء\s+الخير|كيف\s+حالكم(?:\s+يا\s+شباب)?|و?جمع[ةه]\s+مبارك[ةه](?:\s+عليكم\s+جميع[ااً])?|و?[أا]هل[ااً]\s+بكم|مرحب[ااً]|good\s+morning(?:\s+everyone)?|hello|hi)[\s،,!.\-]*',
      caseSensitive: false,
    );
    for (int i = 0; i < 8; i++) {
      cleaned = cleaned.replaceFirst(greetingStripper, '').trim();
    }

    // حذف التحيات الختامية
    final endGreetingStripper = RegExp(
      r'[\s،,.!]*(?:والسلام\s+عليكم(?:\s+ورحم[ةه]\s+الله(?:\s+وبركات[ةه])?)?|السلام\s+عليكم(?:\s+ورحم[ةه]\s+الله(?:\s+وبركات[ةه])?)?)[\s،,.!]*$',
      caseSensitive: false,
    );
    cleaned = cleaned.replaceAll(endGreetingStripper, '').trim();

    // 1. فصل التوصيات
    String bodyPart = cleaned;
    String actionPart = '';

    final actionSplit = RegExp(
      r'(?:وبناء[ً]?\s+عل[ىي]\s+نتائج\s+الفحص(?:\s+الفني)?|'
      r'لذا\s+[نم]وصي|وعلي[هة]\s+[نم]وصي|وعلي[هة]\s+يجب|وعلي[هة]\s+مطلوب|[نم]وصي\s+ب|'
      r'وبناء[ً]?\s+عل[ىي]\s+ما\s+تقدم|'
      r'اعتمد\s+المجلس\s+التوصيات(?:\s+التالية)?|'
      r'التوصيات\s+التالية|'
      r'أوصى\s+المجلس|'
      r'الخلاصة\s+والتوصيات|'
      r'التوصيات\s+الرئيسية|'
      r'therefore,?\s+we\s+recommend|we\s+recommend|recommendations:?)',
      caseSensitive: false,
    ).firstMatch(cleaned);

    if (actionSplit != null) {
      bodyPart = cleaned.substring(0, actionSplit.start).trim();
      actionPart = cleaned.substring(actionSplit.end).trim();
      actionPart = actionPart.replaceFirst(RegExp(r'^[\s:،,.\-]+'), '').trim();
    }

    // حذف ختام الاجتماع
    final closingPattern = RegExp(
      r'\s*(?:و?في\s+ختام\s+(?:الاجتماع|الجلس[ةه]|الزيارة|المقابلة)|'
      r'و?تم\s+رفع\s+الجل[سس][ةه]|'
      r'و?رفعت\s+الجل[سس][ةه]|'
      r'و?في\s+الختام)'
      r'[\s\S]*$',
      caseSensitive: false,
    );
    actionPart = actionPart.replaceAll(closingPattern, '').trim();

    // 2. فصل الملخص عن المناقشات
    String summaryPart = bodyPart;
    String findingsPart = '';

    final findingSplit = RegExp(
      r'(?:و?[أا]ثناء\s+(?:الفحص|المراجعة|المعاينة|التدقيق|الزيارة|الاجتماع)(?:\s+الميداني\s+والتشخيصي|\s+الميداني\s+والتشخيص)?|'
      r'و?تبين(?:\s+(?:بالفحص|من\s+(?:المراجعة|الفحص|التدقيق)))?(?:\s+وجود)?|'
      r'و?قد\s+تبين|'
      r'و?اتضح|'
      r'و?ظهرت\s+المعاين[ةه](?:\s+وجود)?|'
      r'و?أظهر(?:ت)?\s+(?:النتائج|الفحص|التدقيق)|'
      r'خلال\s+(?:مناقشة|المراجعة|الفحص|التدقيق|الاجتماع)|'
      r'بعد\s+نقاش|'
      r'during\s+the\s+(?:session|inspection),?\s+we\s+(?:noticed|detected))',
      caseSensitive: false,
    ).firstMatch(bodyPart);

    if (findingSplit != null) {
      summaryPart = bodyPart.substring(0, findingSplit.start).trim();
      findingsPart = bodyPart.substring(findingSplit.end).trim();
      findingsPart =
          findingsPart.replaceFirst(RegExp(r'^[\s:،,.\-]+'), '').trim();
    }

    // 3. تفكيك المناقشات
    final List<String> findings;
    if (findingsPart.isEmpty) {
      findings = [];
    } else {
      final normFindings = _normalizeArabic(findingsPart);
      final looksLikeMeeting = normFindings.contains('اجتماع') ||
          normFindings.contains('مجلس') ||
          normFindings.contains('مبيعات') ||
          normFindings.contains('ميزانيه');

      if (looksLikeMeeting) {
        findings = findingsPart
            .split(RegExp(r'[.؛\n]+'))
            .map((e) => _cleanBullet(e, isEn))
            .where((e) => e.split(' ').length > 5)
            .toSet()
            .toList();
      } else {
        findings = findingsPart
            .split(RegExp(r'[.،؛\n]+|'
                r'\s+(?=(?:'
                r'و?فما\s+لاحظنا|'
                r'و?كما\s+(?:لاحظنا|تبين)|'
                r'و?بفحص|'
                r'و?سمعنا|'
                r'و(?:تلف|ضعف|ت[آا]كل|انخفاض|ارتفاع|تسريب|ت[أا]خر|تراكم|عدم|نقص|اهتزاز|انسداد|عطل|مخالفة|خطأ|خلل)\s'
                r'))'))
            .map((e) => _cleanBullet(e, isEn))
            .where((e) => e.split(' ').length > 3)
            .toSet()
            .toList();
      }
    }

    // 4. تفكيك التوصيات
    final List<String> actions;
    if (actionPart.isEmpty) {
      actions = [];
    } else {
      actions = (' $actionPart')
          .split(RegExp(r'[.،؛\n]+|'
              r'\s+(?=(?:'
              r'و?[أا]?ول[ا]ً?|'
              r'و?ثاني[ا]ً?|'
              r'و?ثالث[ا]ً?|'
              r'و?رابع[ا]ً?|'
              r'و?خامس[ا]ً?|و?خامز[ا]ً?|'
              r'و?سادس[ا]ً?|'
              r'و?سابع[ا]ً?|'
              r'و?ثامن[ا]ً?|'
              r'و?تاسع[ا]ً?|'
              r'و?عاشر[ا]ً?|'
              r'و?[أا]خير[ا]ً?|'
              r'و?و[إا]عاد[ةه]|'
              r'و?واستبدال|'
              r'و?وتغيير|'
              r'و?و[إا]صلاح|'
              r'و?وتعبئ[ةه]|'
              r'and\s+|finally|then\s+'
              r'))'))
          .map((e) => e.trim())
          .map((e) => _cleanBullet(e, isEn))
          .where((e) => e.split(' ').length > 2)
          .toSet()
          .toList();
    }

    final cleanSummary = _trimSummaryEnd(summaryPart);

    final normAction = _normalizeArabic(actionPart);
    final needsParts = normAction.contains('استبدال') ||
        normAction.contains('تغيير') ||
        normAction.contains('سير') ||
        normAction.contains('حساس') ||
        normAction.contains('replace');

    return _AnalyzedReportSegments(
      cleanSummary: cleanSummary.isNotEmpty ? cleanSummary : cleaned,
      findings: findings.isNotEmpty
          ? findings
          : [
              isEn
                  ? 'No additional findings recorded beyond summary.'
                  : 'لم تُسجّل ملاحظات إضافية خارج الملخص.'
            ],
      actions: actions.isNotEmpty
          ? actions
          : [
              isEn
                  ? 'Continue standard follow-up.'
                  : 'الاستمرار في المتابعة الدورية المعتادة.'
            ],
      needsPartsOrPending: needsParts,
    );
  }

  static String _cleanBullet(String s, bool isEn) {
    var t = s.trim();

    // إزالة "اعتمد المجلس التوصيات"
    t = t.replaceFirst(
      RegExp(
        r'^اعتمد\s+المجلس\s+التوصيات(?:\s+التالية)?\s*:?\s*',
        caseSensitive: false,
      ),
      '',
    );

    // إزالة الأرقام الترتيبية (مع الهمزات والتنوين)
    t = t.replaceFirst(
      RegExp(
        r'^(?:و?)(?:'
        r'[أا]?ول[ا]?ً?|'
        r'ثاني[ا]ً?|'
        r'ثالث[ا]ً?|'
        r'رابع[ا]ً?|'
        r'خامس[ا]ً?|خامز[ا]ً?|'
        r'سادس[ا]ً?|'
        r'سابع[ا]ً?|'
        r'ثامن[ا]ً?|'
        r'تاسع[ا]ً?|'
        r'عاشر[ا]ً?|'
        r'[أا]خير[ا]ً?'
        r')\s*:?\s+',
      ),
      '',
    );

    // إزالة "ب" من بداية الأفعال الشائعة
    t = t.replaceFirst(
      RegExp(
        r'^ب(?=(?:'
        r'تكليف|فتح|إعداد|اعداد|صرف|معالجة|معالجه|استبدال|'
        r'تغيير|إصلاح|اصلاح|تعبئة|تعبئه|إعادة|اعادة|توفير|'
        r'توجيه|اعتماد|تشكيل|تسريع|تحديث|تعيين|تكثيف|'
        r'تأجيل|تاجيل|رفع|مخاطبة|مخاطبه|إجراء|اجراء|'
        r'تحديد|متابعة|متابعه|توسيع|مقارنة|مقارنه|'
        r'إضافة|اضافة|تعديل|تمديد|تخفيض|قبول|بدء|'
        r'تجميد|تجهيز|استخدام|استكمال|اعتبار'
        r'))',
      ),
      '',
    );

    // إزالة "و" من بداية الأفعال الشائعة (بعد التقسيم)
    t = t.replaceFirst(
      RegExp(
        r'^و(?=(?:'
        r'استبدال|تغيير|إصلاح|اصلاح|تعبئة|تعبئه|إعادة|اعادة|'
        r'توفير|توجيه|اعتماد|تشكيل|تسريع|تحديث|تعيين|'
        r'تكثيف|تأجيل|تاجيل|رفع|مخاطبة|مخاطبه|إجراء|'
        r'اجراء|تحديد|متابعة|متابعه|توسيع|مقارنة|مقارنه|'
        r'إضافة|اضافة|تعديل|تمديد|تخفيض|قبول|بدء|'
        r'تجميد|تجهيز|استخدام|استكمال|اعتبار|إصلاح'
        r'))',
      ),
      '',
    );

    // إزالة بادئات أخرى
    final prefixPattern = RegExp(
      r'^(?:'
      r'و?فما\s+لاحظنا\s+|'
      r'و?كما\s+(?:تبين|لاحظنا|استعرض|أشار|أبدى)\s+|'
      r'و?بفحص\s+|'
      r'و?سمعنا\s+|'
      r'بعد\s+نقاش\s+(?:مستفيض[،,]?\s+)?|'
      r'أبدى\s+بعض(?:\s+الأعضاء)?\s+|'
      r'و?قد\s+تم\s+الاتفاق\s+(?:على)?\s+|'
      r'و?قد\s+[أا]شار\s+|'
      r'[أا]شار\s+مدير\s+(?:\S+\s+)?(?:إلى\s+)?|'
      r'استعرض\s+مدير\s+(?:\S+\s+)?|'
      r'وجود\s+|'
      r'و(?=(?:تلف|ضعف|ت[آا]كل|انخفاض|ارتفاع|تسريب|ت[أا]خر|تراكم|عدم|نقص|اهتزاز|انسداد|عطل))\s*'
      r')',
    );
    for (int i = 0; i < 3; i++) {
      final before = t;
      t = t.replaceFirst(prefixPattern, '').trim();
      if (t == before) break;
    }

    // إزالة رموز ترقيم نهائية
    t = t.replaceAll(RegExp(r'[.،,؛:\s]+$'), '').trim();

    if (t.isEmpty) return '';

    if (isEn) {
      return t[0].toUpperCase() + t.substring(1);
    }
    return t;
  }

  static String generateReport({
    required String transcript,
    required String lang,
    required ReportDomain domain,
    required PolishMode mode,
    required UserProfessionalProfile profile,
    String overrideOrg = '',
  }) {
    final isEn = lang.toUpperCase() == 'EN';
    final spec = ReportDomainSpec.byDomain(domain);
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final refNum =
        'SR-${now.year}${now.month.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(8)}';

    final orgName = overrideOrg.trim().isNotEmpty
        ? overrideOrg.trim()
        : (profile.organization.trim().isNotEmpty
            ? profile.organization.trim()
            : (isEn ? spec.titleEn : spec.titleAr));

    final parsed = _extractIntelligentSegments(transcript, lang);

    if (mode == PolishMode.bulletSummary) {
      final buf = StringBuffer()
        ..writeln(isEn
            ? 'Executive Bullet Summary ($dateStr):'
            : 'ملخص النقاط الرئيسية ($dateStr):')
        ..writeln('• ${parsed.cleanSummary}');
      for (final f in parsed.findings) {
        buf.writeln('• ${isEn ? "Finding" : "الملاحظة"}: $f');
      }
      for (final a in parsed.actions) {
        buf.writeln('• ${isEn ? "Action" : "الإجراء"}: $a');
      }
      return buf.toString().trim();
    }

    if (mode == PolishMode.executiveBrief) {
      return isEn
          ? 'Ref: $refNum | Date: $dateStr | Entity: $orgName\n'
              'Status: ${parsed.cleanSummary}.\n'
              'Key Findings: ${parsed.findings.join("; ")}.\n'
              'Recommended Actions: ${parsed.actions.join("; ")}.'
          : 'المرجع: $refNum | التاريخ: $dateStr | الجهة: $orgName\n'
              'الحالة: ${parsed.cleanSummary}.\n'
              'أبرز النتائج: ${parsed.findings.join("، ")}.\n'
              'الإجراءات المطلوبة: ${parsed.actions.join("، ")}.';
    }

    final isMaintenance = domain == ReportDomain.maintenance;
    final isMeetingStyle = domain == ReportDomain.corporate ||
        domain == ReportDomain.meetingMinutes;

    final h1 = isEn
        ? (isMaintenance
            ? '1. Incident & Inspection Summary:'
            : '1. Executive Summary & Subject:')
        : (isMaintenance
            ? '1. ملخص البلاغ والحالة الفنية:'
            : '1. موضوع التقرير والملخص التنفيذي:');

    final h2 = isEn
        ? (isMaintenance
            ? '2. Diagnostic Findings & Detected Faults:'
            : (isMeetingStyle
                ? '2. Discussion & Meeting Notes:'
                : '2. Key Findings & Observations:'))
        : (isMaintenance
            ? '2. نتائج الفحص التشخيصي والأعطال المكتشفة:'
            : (isMeetingStyle
                ? '2. مجريات الاجتماع والمناقشات:'
                : '2. الوقائع والملاحظات المرصودة:'));

    final h3 = isEn
        ? (isMaintenance
            ? '3. Required Maintenance, Parts & Recommendations:'
            : (isMeetingStyle
                ? '3. Decisions & Recommendations:'
                : '3. Recommendations & Required Actions:'))
        : (isMaintenance
            ? '3. أعمال الصيانة المنفذة / قطع الغيار والتوصيات:'
            : (isMeetingStyle
                ? '3. القرارات والتوصيات الصادرة:'
                : '3. التوصيات والإجراءات المقترحة للاعتماد:'));

    final buf = StringBuffer()
      ..writeln(isEn
          ? 'Ref No: $refNum   |   Date: $dateStr'
          : 'الرقم المرجعي: $refNum   |   التاريخ: $dateStr')
      ..writeln(isEn ? 'Track / Entity: $orgName' : 'المسار / الجهة: $orgName')
      ..writeln('----------------------------------------')
      ..writeln(h1)
      ..writeln('   ${parsed.cleanSummary}.')
      ..writeln()
      ..writeln(h2);

    for (final f in parsed.findings) {
      buf.writeln('   - $f.');
    }

    buf
      ..writeln()
      ..writeln(h3);

    for (final a in parsed.actions) {
      buf.writeln('   - $a.');
    }

    if (isMaintenance) {
      buf
        ..writeln()
        ..writeln(isEn
            ? (parsed.needsPartsOrPending
                ? '4. Operational Readiness: [ ] Ready   [X] Awaiting Parts / Repair'
                : '4. Operational Readiness: [X] Ready   [ ] Awaiting Parts / Repair')
            : (parsed.needsPartsOrPending
                ? '4. حالة الجاهزية التشغيلية: [ ] جاهز للتشغيل   [✓] بانتظار قطع غيار / صيانة'
                : '4. حالة الجاهزية التشغيلية: [✓] جاهز للتشغيل   [ ] بانتظار قطع غيار / صيانة'));
    } else {
      buf
        ..writeln()
        ..writeln(isEn
            ? '4. Approval Status: [ ] Approved   [ ] Under Review'
            : '4. حالة الاعتماد: [ ] معتمد للتنفيذ   [ ] قيد المراجعة');
    }

    if (profile.fullName.trim().isNotEmpty) {
      buf
        ..writeln('----------------------------------------')
        ..writeln(isEn
            ? 'Prepared by: ${profile.fullName}${profile.jobTitle.isNotEmpty ? " (${profile.jobTitle})" : ""}'
            : 'إعداد: ${profile.fullName}${profile.jobTitle.isNotEmpty ? " - ${profile.jobTitle}" : ""}');
    }

    return buf.toString().trim();
  }
}
