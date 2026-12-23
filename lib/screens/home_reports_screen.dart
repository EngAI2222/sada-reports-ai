import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/report_domain.dart';
import '../models/report_model.dart';
import '../services/local_report_storage.dart';
import '../services/report_exporter.dart';
import '../widgets/persistent_domain_bar.dart';
import 'profile_settings_screen.dart';
import 'report_editor_screen.dart';

class HomeReportsScreen extends StatefulWidget {
  final LocalReportStorage storage;

  const HomeReportsScreen({super.key, required this.storage});

  @override
  State<HomeReportsScreen> createState() => _HomeReportsScreenState();
}

class _HomeReportsScreenState extends State<HomeReportsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  List<LocalReport> _allReports = [];
  List<LocalReport> _filtered = [];
  String _selectedFilter = 'ALL';
  ReportDomain? _selectedDomainFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    setState(() => _loading = true);
    final items = await widget.storage.loadAllReports();
    if (!mounted) return;
    setState(() {
      _allReports = items;
      _loading = false;
    });
    _applyFilters();
  }

  void _applyFilters() {
    final q = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filtered = _allReports.where((r) {
        final matchLang =
            _selectedFilter == 'ALL' || r.lang.toUpperCase() == _selectedFilter;
        if (!matchLang) return false;

        if (_selectedDomainFilter != null) {
          final targetCode =
              ReportDomainSpec.byDomain(_selectedDomainFilter!).code;
          if (r.domainCode != targetCode) return false;
        }

        if (q.isEmpty) return true;
        return r.title.toLowerCase().contains(q) ||
            r.categoryOrOrg.toLowerCase().contains(q) ||
            r.reportText.toLowerCase().contains(q) ||
            r.transcript.toLowerCase().contains(q);
      }).toList();
    });
  }

  int get _totalWords {
    int count = 0;
    for (final r in _allReports) {
      final words =
          r.reportText.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      count += words.length;
    }
    return count;
  }

  Future<void> _openEditor({
    LocalReport? report,
    ReportDomain? initialDomain,
    bool autoPickAudio = false,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportEditorScreen(
          storage: widget.storage,
          existingReport: report,
          initialDomain: initialDomain ?? _selectedDomainFilter,
          autoPickAudioOnOpen: autoPickAudio,
        ),
      ),
    );
    if (saved == true) {
      await _loadReports();
    }
  }

  Future<void> _handleExport(LocalReport report, ExportFormat format) async {
    final msg = await ReportExporter.exportReport(report, format);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(msg),
      ),
    );
  }

  Future<void> _deleteReport(LocalReport report) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text('حذف التقرير'),
        content: Text('هل تريد حذف "${report.title}" نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.storage.deleteReport(report.id);
      await _loadReports();
    }
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d • $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const indigo = Color(0xFF6366F1);
    const gold = Color(0xFFF59E0B);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // شريط التخصصات الـ 12 المثبت دائماً في أعلى الشاشة
            PersistentDomainBar(
              activeDomain: _selectedDomainFilter,
              onSelectDomain: (domain) {
                _openEditor(initialDomain: domain);
              },
            ),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // الشريط العلوي للهوية
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  gradient: const LinearGradient(
                                    colors: [cyan, indigo],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: const Icon(Icons.graphic_eq_rounded,
                                    color: Colors.white, size: 24),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'صدى التقارير AI',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      'منصة الصياغة الذكية للتقارير المؤسسية والهندسية والطبية',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton.filledTonal(
                                tooltip: 'الملف المهني والختم الرسمي',
                                onPressed: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ProfileSettingsScreen(
                                        storage: widget.storage,
                                      ),
                                    ),
                                  );
                                },
                                icon:
                                    const Icon(Icons.manage_accounts_outlined),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // لوحة القيادة التنفيذية (Executive Hero Banner)
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF0E2442),
                                  Color(0xFF151E38),
                                  Color(0xFF0B1324),
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              border: Border.all(
                                color: cyan.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: cyan.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.auto_awesome_rounded,
                                              size: 13, color: cyan),
                                          SizedBox(width: 5),
                                          Text(
                                            '12 مساراً تخصصياً • تصدير Word / PDF / MD',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: cyan,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'أنشئ تقريرك الصوتي أو ارفع تسجيلاً ليُفرَّغ ويُصاغ تلقائياً',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: cyan,
                                        foregroundColor:
                                            const Color(0xFF04101E),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () => _openEditor(),
                                      icon: const Icon(Icons.mic_rounded,
                                          size: 19),
                                      label: const Text(
                                        'تسجيل صوتي مباشر',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: BorderSide(
                                            color: cyan.withValues(alpha: 0.5)),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _openEditor(autoPickAudio: true),
                                      icon: const Icon(
                                          Icons.audio_file_outlined,
                                          color: gold,
                                          size: 19),
                                      label: const Text(
                                        'إضافة صوت من الجهاز',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // لوحة الإحصائيات
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.folder_special_outlined,
                                  label: 'التقارير المؤمّنة',
                                  value: '${_allReports.length}',
                                  accent: cyan,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.text_snippet_outlined,
                                  label: 'إجمالي الكلمات',
                                  value: '$_totalWords',
                                  accent: gold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: _StatTile(
                                  icon: Icons.layers_outlined,
                                  label: 'التخصصات',
                                  value: '12 مسار',
                                  accent: Color(0xFF34D399),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // البحث والتصفية
                          TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              isDense: true,
                              hintText:
                                  'ابحث في العناوين، الجهات، أو محتوى التقارير...',
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 18),
                                      onPressed: () => _searchCtrl.clear(),
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _FilterChipBtn(
                                label: 'الكل (${_allReports.length})',
                                selected: _selectedFilter == 'ALL',
                                onTap: () {
                                  _selectedFilter = 'ALL';
                                  _applyFilters();
                                },
                              ),
                              const SizedBox(width: 6),
                              _FilterChipBtn(
                                label: 'عربي (AR)',
                                selected: _selectedFilter == 'AR',
                                onTap: () {
                                  _selectedFilter = 'AR';
                                  _applyFilters();
                                },
                              ),
                              const SizedBox(width: 6),
                              _FilterChipBtn(
                                label: 'إنجليزي (EN)',
                                selected: _selectedFilter == 'EN',
                                onTap: () {
                                  _selectedFilter = 'EN';
                                  _applyFilters();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // قائمة التقارير مع أزرار التصدير المتعددة
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_awesome_outlined,
                                  size: 44,
                                  color: cyan.withValues(alpha: 0.45)),
                              const SizedBox(height: 10),
                              const Text(
                                'لا توجد تقارير محفوظة بعد',
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'اختر أي تخصص من الشريط العلوي أعلاه لإنشاء تقرير جديد',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12.5, color: Color(0xFF94A3B8)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                      sliver: SliverList.separated(
                        itemCount: _filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final r = _filtered[index];
                          final spec = ReportDomainSpec.byCode(r.domainCode);
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _openEditor(report: r),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: spec.accent
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(spec.icon,
                                                  size: 13, color: spec.accent),
                                              const SizedBox(width: 5),
                                              Text(
                                                '${spec.titleAr} • ${r.lang.toUpperCase()}',
                                                style: TextStyle(
                                                  color: spec.accent,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          _formatDate(r.updatedAt),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF94A3B8),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      r.title,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      r.reportText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFFCBD5E1),
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Divider(
                                        height: 1,
                                        color: Colors.white
                                            .withValues(alpha: 0.08)),
                                    Row(
                                      children: [
                                        TextButton.icon(
                                          onPressed: () {
                                            Clipboard.setData(ClipboardData(
                                                text: r.reportText));
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                  content: Text(
                                                      'تم نسخ نص التقرير')),
                                            );
                                          },
                                          icon: const Icon(Icons.copy_rounded,
                                              size: 16),
                                          label: const Text('نسخ',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                        PopupMenuButton<ExportFormat>(
                                          tooltip: 'تصدير التقرير بصيغ متعددة',
                                          onSelected: (fmt) =>
                                              _handleExport(r, fmt),
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                              value: ExportFormat.wordDoc,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                      Icons
                                                          .description_outlined,
                                                      color: Color(0xFF38BDF8),
                                                      size: 18),
                                                  SizedBox(width: 8),
                                                  Text('تصدير Word (.doc)'),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: ExportFormat.pdfPrint,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                      Icons
                                                          .picture_as_pdf_outlined,
                                                      color: Colors.redAccent,
                                                      size: 18),
                                                  SizedBox(width: 8),
                                                  Text('طباعة / حفظ PDF'),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: ExportFormat.markdown,
                                              child: Row(
                                                children: [
                                                  Icon(Icons.code_rounded,
                                                      color: Color(0xFF34D399),
                                                      size: 18),
                                                  SizedBox(width: 8),
                                                  Text('تصدير Markdown (.md)'),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: ExportFormat.plainText,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                      Icons
                                                          .text_snippet_outlined,
                                                      color: Color(0xFFF59E0B),
                                                      size: 18),
                                                  SizedBox(width: 8),
                                                  Text('تصدير نصي (.txt)'),
                                                ],
                                              ),
                                            ),
                                          ],
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.ios_share_rounded,
                                                    size: 16, color: cyan),
                                                SizedBox(width: 5),
                                                Text(
                                                  'تصدير الملف',
                                                  style: TextStyle(
                                                    color: cyan,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: 'حذف',
                                          onPressed: () => _deleteReport(r),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.redAccent,
                                            size: 19,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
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

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              selected ? cyan.withValues(alpha: 0.18) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? cyan : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cyan : const Color(0xFFCBD5E1),
          ),
        ),
      ),
    );
  }
}
