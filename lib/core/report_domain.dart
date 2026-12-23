import 'package:flutter/material.dart';

enum ReportDomain {
  government,
  maintenance,
  corporate,
  recruitment,
  resignation,
  fieldEngineering,
  medical,
  legal,
  financial,
  academic,
  meetingMinutes,
  general,
}

class ReportDomainSpec {
  final ReportDomain domain;
  final String code;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final IconData icon;
  final Color accent;

  const ReportDomainSpec({
    required this.domain,
    required this.code,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.icon,
    required this.accent,
  });

  static const List<ReportDomainSpec> all = [
    ReportDomainSpec(
      domain: ReportDomain.government,
      code: 'government',
      titleAr: 'حكومي ومخاطبات',
      titleEn: 'Government & Official',
      subtitleAr: 'الوقائع، المرئيات النظامية، والتوصيات للاعتماد',
      icon: Icons.account_balance_rounded,
      accent: Color(0xFF38BDF8),
    ),
    ReportDomainSpec(
      domain: ReportDomain.maintenance,
      code: 'maintenance',
      titleAr: 'صيانة وفحص فني',
      titleEn: 'Maintenance & Inspection',
      subtitleAr: 'تشخيص الأعطال، قطع الغيار، وحالة الجاهزية',
      icon: Icons.build_circle_outlined,
      accent: Color(0xFFF59E0B),
    ),
    ReportDomainSpec(
      domain: ReportDomain.corporate,
      code: 'corporate',
      titleAr: 'شركات وإدارة',
      titleEn: 'Corporate & Executive',
      subtitleAr: 'مؤشرات الأداء، المخاطر، والقرارات التنفيذية',
      icon: Icons.business_center_rounded,
      accent: Color(0xFF818CF8),
    ),
    ReportDomainSpec(
      domain: ReportDomain.fieldEngineering,
      code: 'field_engineering',
      titleAr: 'ميداني وهندسي',
      titleEn: 'Field & Engineering',
      subtitleAr: 'متابعة المواقع، الإنجاز، والملاحظات الفنية',
      icon: Icons.engineering_rounded,
      accent: Color(0xFFFB923C),
    ),
    ReportDomainSpec(
      domain: ReportDomain.recruitment,
      code: 'recruitment',
      titleAr: 'توظيف ومقابلات',
      titleEn: 'HR & Recruitment',
      subtitleAr: 'تقييم المرشح، الكفاءات، وتوصية التعيين',
      icon: Icons.badge_outlined,
      accent: Color(0xFF34D399),
    ),
    ReportDomainSpec(
      domain: ReportDomain.resignation,
      code: 'resignation',
      titleAr: 'استقالة وإخلاء طرف',
      titleEn: 'Resignation & Handover',
      subtitleAr: 'طلب رسمي، آخر يوم عمل، وخطة تسليم العهدة',
      icon: Icons.assignment_ind_outlined,
      accent: Color(0xFFF472B6),
    ),
    ReportDomainSpec(
      domain: ReportDomain.medical,
      code: 'medical',
      titleAr: 'طبي وعيادات',
      titleEn: 'Medical & Clinical',
      subtitleAr: 'التشخيص المبدئي، الفحوصات، والخطة العلاجية',
      icon: Icons.medical_services_outlined,
      accent: Color(0xFF2DD4BF),
    ),
    ReportDomainSpec(
      domain: ReportDomain.legal,
      code: 'legal',
      titleAr: 'قانوني وعقود',
      titleEn: 'Legal & Compliance',
      subtitleAr: 'المراجعة النظامية، الالتزامات، والرأي القانوني',
      icon: Icons.gavel_rounded,
      accent: Color(0xFFA78BFA),
    ),
    ReportDomainSpec(
      domain: ReportDomain.financial,
      code: 'financial',
      titleAr: 'مالي وتدقيق',
      titleEn: 'Financial & Audit',
      subtitleAr: 'المصروفات، العهد المالية، وملاحظات التدقيق',
      icon: Icons.account_balance_wallet_outlined,
      accent: Color(0xFF4ADE80),
    ),
    ReportDomainSpec(
      domain: ReportDomain.academic,
      code: 'academic',
      titleAr: 'أكاديمي وبحثي',
      titleEn: 'Academic & Research',
      subtitleAr: 'ملخصات المحاضرات، التجارب، والنتائج العلمية',
      icon: Icons.school_outlined,
      accent: Color(0xFF60A5FA),
    ),
    ReportDomainSpec(
      domain: ReportDomain.meetingMinutes,
      code: 'meeting_minutes',
      titleAr: 'محاضر اجتماعات',
      titleEn: 'Meeting Minutes',
      subtitleAr: 'جدول الأعمال، القرارات، وتوزيع المهام',
      icon: Icons.groups_rounded,
      accent: Color(0xFFFBBF24),
    ),
    ReportDomainSpec(
      domain: ReportDomain.general,
      code: 'general',
      titleAr: 'تقرير عام شامل',
      titleEn: 'General Executive Report',
      subtitleAr: 'صياغة احترافية مرنة لجميع الأغراض',
      icon: Icons.auto_awesome_rounded,
      accent: Color(0xFF94A3B8),
    ),
  ];

  static ReportDomainSpec byDomain(ReportDomain domain) {
    return all.firstWhere(
      (e) => e.domain == domain,
      orElse: () => all.last,
    );
  }

  static ReportDomainSpec byCode(String code) {
    return all.firstWhere(
      (e) => e.code == code,
      orElse: () => all.last,
    );
  }
}
