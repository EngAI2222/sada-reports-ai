import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/report_domain.dart';
import '../core/user_profile.dart';
import '../main.dart';
import '../models/report_model.dart';
import '../services/audio_file_picker.dart';
import '../services/local_asr_service.dart';
import '../services/local_report_storage.dart';
import '../services/report_exporter.dart';
import '../services/report_formatter_service.dart';
import 'help_guide_screen.dart';
import 'profile_settings_screen.dart';

class MainWorkspaceScreen extends StatefulWidget {
  final LocalReportStorage storage;
  final String activeUserName;
  final String activeUserOrg;
  final bool showFirstTimeGuide;

  const MainWorkspaceScreen({
    super.key,
    required this.storage,
    this.activeUserName = 'المستخدم',
    this.activeUserOrg = '',
    this.showFirstTimeGuide = false,
  });

  @override
  State<MainWorkspaceScreen> createState() => _MainWorkspaceScreenState();
}

class _MainWorkspaceScreenState extends State<MainWorkspaceScreen> {
  final LocalAsrService _asrService = LocalAsrService();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _orgCtrl = TextEditingController();
  final TextEditingController _transcriptCtrl = TextEditingController();
  final TextEditingController _reportCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();

  int _activeTab = 0; // 0: الاستوديو | 1: التقرير النهائي | 2: مجلد التقارير
  ReportDomain? _selectedDomain; // null = تحديد تلقائي بواسطة النموذج
  bool _manualDomainSelected = false;
  String _selectedLang = 'AR';
  PolishMode _polishMode = PolishMode.fullStructured;

  List<LocalReport> _allReports = [];
  LocalReport? _currentEditing;
  UserProfessionalProfile _profile = const UserProfessionalProfile();

  bool _isRecording = false;
  bool _isTranscribing = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _statusMessage;
  String? _lastSavedVirtualPath;

  static const String _localFolderPath = '/Documents/SadaReports/';

  bool get _isEn => _selectedLang.toUpperCase() == 'EN';

  @override
  void initState() {
    super.initState();
    _orgCtrl.text = widget.activeUserOrg;
    _loadData();
    _searchCtrl.addListener(() => setState(() {}));

    if (widget.showFirstTimeGuide) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showFirstTimeStorageGuide();
      });
    }
  }

  Future<void> _loadData() async {
    final reports = await widget.storage.loadAllReports();
    final p = await widget.storage.loadUserProfile();
    if (!mounted) return;
    setState(() {
      _allReports = reports;
      _profile = UserProfessionalProfile(
        fullName: p.fullName.isNotEmpty ? p.fullName : widget.activeUserName,
        jobTitle: p.jobTitle,
        organization:
            p.organization.isNotEmpty ? p.organization : widget.activeUserOrg,
      );
      if (_orgCtrl.text.trim().isEmpty && _profile.organization.isNotEmpty) {
        _orgCtrl.text = _profile.organization;
      }
    });
  }

  void _showFirstTimeStorageGuide() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.folder_special_rounded, color: Color(0xFF38BDF8)),
            SizedBox(width: 8),
            Expanded(child: Text('مكان حفظ تقاريرك تلقائياً')),
          ],
        ),
        content: const Text(
          'عند إنشاء أو تعديل أي تقرير يتم حفظه تلقائياً وبأمان محلياً على جهازك داخل مجلد:\n\n'
          '$_localFolderPath\n\n'
          'يمكنك العودة لكل تقاريرك في أي وقت من تبويب «مجلد التقارير»، أو تصديرها فوراً بصيغة Word وPDF.',
          style: TextStyle(height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpGuideScreen()),
              );
            },
            child: const Text('فتح دليل الاستخدام'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('فهمت، لنبدأ'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _titleCtrl.dispose();
    _orgCtrl.dispose();
    _transcriptCtrl.dispose();
    _reportCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _formattedTimer {
    final h = (_recordSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((_recordSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (_recordSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  int _countForDomain(ReportDomain d) {
    final code = ReportDomainSpec.byDomain(d).code;
    return _allReports.where((r) => r.domainCode == code).length;
  }

  void _cycleThemeMode() {
    final current = appThemeMode.value;
    if (current == ThemeMode.system) {
      appThemeMode.value = ThemeMode.dark;
    } else if (current == ThemeMode.dark) {
      appThemeMode.value = ThemeMode.light;
    } else {
      appThemeMode.value = ThemeMode.system;
    }
  }

  void _onLanguageChanged(String newLang) {
    setState(() {
      _selectedLang = newLang;
      if (_titleCtrl.text.trim().isNotEmpty) {
        final now = DateTime.now();
        final dateStr =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final spec = ReportDomainSpec.byDomain(
          _selectedDomain ?? ReportDomain.general,
        );
        _titleCtrl.text = newLang == 'EN'
            ? '${spec.titleEn} • $dateStr'
            : '${spec.titleAr} • $dateStr';
      }
    });
    if (_transcriptCtrl.text.trim().isNotEmpty) {
      _generateAndAutoSave(switchToReportTab: false);
    }
  }

  Future<void> _toggleMicRecording() async {
    try {
      if (!_isRecording) {
        await _asrService.startRecording(lang: _selectedLang);
        if (!mounted) return;
        setState(() {
          _isRecording = true;
          _recordSeconds = 0;
          _statusMessage = _isEn
              ? 'Recording audio in English...'
              : 'جاري الالتقاط الصوتي...';
        });
        _recordTimer?.cancel();
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() => _recordSeconds++);
        });
      } else {
        _recordTimer?.cancel();
        setState(() {
          _isRecording = false;
          _isTranscribing = true;
          _statusMessage =
              _isEn ? 'Transcribing audio...' : 'جاري التفريغ الصوتي...';
        });
        final wavPath = await _asrService.stopRecording();
        final res = await _asrService.transcribeWavFile(
          wavPath: wavPath,
          lang: _selectedLang,
        );
        if (!mounted) return;
        final existing = _transcriptCtrl.text.trim();
        final combined = existing.isEmpty ? res.text : '$existing\n${res.text}';
        setState(() {
          _transcriptCtrl.text = combined;
          _isTranscribing = false;
          _statusMessage = _isEn
              ? 'Transcribed (${res.lang}) • Duration ${res.durationSeconds}s — Click "Format & Save Report" to proceed'
              : 'تم التفريغ (${res.lang}) • مدة الصوت ${res.durationSeconds}ث — اضغط «صياغة وحفظ التقرير» للمتابعة';
        });
      }
    } catch (e) {
      _recordTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _isTranscribing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _pickAndTranscribeAudioFile() async {
    try {
      final picked = await AudioFilePicker.pickAudioFile();
      if (picked == null) return;
      setState(() {
        _isTranscribing = true;
        _statusMessage = _isEn
            ? 'Transcribing file: ${picked.name}...'
            : 'جاري تفريغ الملف: ${picked.name}...';
      });
      final res = await _asrService.transcribeWavFile(
        wavPath: picked.path,
        lang: _selectedLang,
      );
      if (!mounted) return;
      final existing = _transcriptCtrl.text.trim();
      final combined = existing.isEmpty ? res.text : '$existing\n${res.text}';
      setState(() {
        _transcriptCtrl.text = combined;
        _isTranscribing = false;
        _statusMessage = _isEn
            ? 'File (${picked.name}) • Duration ${res.durationSeconds}s — Click "Format & Save Report" to proceed'
            : 'ملف (${picked.name}) • المدة ${res.durationSeconds}ث — اضغط «صياغة وحفظ التقرير» للمتابعة';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTranscribing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر معالجة الملف: $e')),
      );
    }
  }

  Future<void> _generateAndAutoSave({bool switchToReportTab = false}) async {
    final raw = _transcriptCtrl.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEn
                ? 'Please record audio or enter text first'
                : 'سجّل صوتاً أو أدخل نصاً أولاً',
          ),
        ),
      );
      return;
    }

    if (!_manualDomainSelected || _selectedDomain == null) {
      _selectedDomain = ReportFormatterService.detectDomain(raw);
    }

    final activeDomain = _selectedDomain ?? ReportDomain.general;
    final spec = ReportDomainSpec.byDomain(activeDomain);
    final formatted = ReportFormatterService.generateReport(
      transcript: raw,
      lang: _selectedLang,
      domain: activeDomain,
      mode: _polishMode,
      profile: _profile,
      overrideOrg: _orgCtrl.text.trim(),
    );

    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final domainLabel = _isEn ? spec.titleEn : spec.titleAr;
    final autoTitle = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : '$domainLabel • $dateStr';

    final item = LocalReport(
      id: _currentEditing?.id ?? now.millisecondsSinceEpoch.toString(),
      title: autoTitle,
      categoryOrOrg: _orgCtrl.text.trim(),
      lang: _selectedLang,
      domainCode: spec.code,
      transcript: raw,
      reportText: formatted,
      createdAt: _currentEditing?.createdAt ?? now,
      updatedAt: now,
    );

    await widget.storage.saveReport(item);
    final updatedList = await widget.storage.loadAllReports();
    if (!mounted) return;

    setState(() {
      _currentEditing = item;
      _titleCtrl.text = autoTitle;
      _reportCtrl.text = formatted;
      _allReports = updatedList;
      _lastSavedVirtualPath =
          '${_localFolderPath}SR-${item.id.substring(item.id.length - 6)}.doc';
      if (switchToReportTab) _activeTab = 1;
    });
  }

  Future<void> _exportReport(LocalReport report, ExportFormat format) async {
    final msg = await ReportExporter.exportReport(report, format);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openSavedReport(LocalReport r) {
    setState(() {
      _currentEditing = r;
      _titleCtrl.text = r.title;
      _orgCtrl.text = r.categoryOrOrg;
      _transcriptCtrl.text = r.transcript;
      _reportCtrl.text = r.reportText;
      _selectedLang = r.lang;
      _selectedDomain = ReportDomainSpec.byCode(r.domainCode).domain;
      _manualDomainSelected = true;
      _lastSavedVirtualPath =
          '${_localFolderPath}SR-${r.id.substring(r.id.length - 6)}.doc';
      _activeTab = 1;
    });
  }

  Future<void> _deleteSavedReport(LocalReport r) async {
    await widget.storage.deleteReport(r.id);
    final updated = await widget.storage.loadAllReports();
    if (!mounted) return;
    setState(() => _allReports = updated);
  }

  Future<void> _discardCurrentReport() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('مسح التقرير الحالي'),
          ],
        ),
        content: const Text(
          'هل تريد مسح هذا التقرير وحذفه من المحفوظات للبدء بتقرير جديد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، امسح التقرير'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (_currentEditing != null) {
      await widget.storage.deleteReport(_currentEditing!.id);
    }
    final updated = await widget.storage.loadAllReports();
    if (!mounted) return;

    setState(() {
      _currentEditing = null;
      _titleCtrl.clear();
      _transcriptCtrl.clear();
      _reportCtrl.clear();
      _lastSavedVirtualPath = null;
      _statusMessage = null;
      _selectedDomain = null;
      _manualDomainSelected = false;
      _allReports = updated;
      _activeTab = 0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('تم مسح التقرير بنجاح، يمكنك البدء من جديد')),
    );
  }

  Widget _buildDomainsSidePanel({bool isDrawer = false}) {
    return Container(
      width: 245,
      decoration: BoxDecoration(
        color: Theme.of(context).appBarTheme.backgroundColor,
        border: Border(
          left: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
            child: Row(
              children: [
                const Icon(Icons.layers_rounded,
                    color: Color(0xFF38BDF8), size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'التخصصات والتصنيفات',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
                Text(
                  '(${ReportDomainSpec.all.length})',
                  style:
                      const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              itemCount: ReportDomainSpec.all.length,
              itemBuilder: (context, index) {
                final spec = ReportDomainSpec.all[index];
                final selected = _selectedDomain == spec.domain;
                final count = _countForDomain(spec.domain);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: ListTile(
                    dense: true,
                    visualDensity: const VisualDensity(vertical: -2),
                    selected: selected,
                    selectedTileColor: spec.accent.withValues(alpha: 0.16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: selected
                            ? spec.accent.withValues(alpha: 0.7)
                            : Colors.transparent,
                      ),
                    ),
                    leading: Icon(spec.icon, color: spec.accent, size: 18),
                    title: Text(
                      _isEn ? spec.titleEn : spec.titleAr,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    trailing: Text(
                      '($count)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    onTap: () {
                      setState(() {
                        if (_manualDomainSelected &&
                            _selectedDomain == spec.domain) {
                          _selectedDomain = null;
                          _manualDomainSelected = false;
                        } else {
                          _selectedDomain = spec.domain;
                          _manualDomainSelected = true;
                        }
                      });
                      if (_transcriptCtrl.text.trim().isNotEmpty) {
                        _generateAndAutoSave();
                      }
                      if (isDrawer) Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudioTab() {
    final spec = _selectedDomain != null
        ? ReportDomainSpec.byDomain(_selectedDomain!)
        : null;
    const cyan = Color(0xFF38BDF8);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Chip(
                            avatar: Icon(
                              spec?.icon ?? Icons.auto_awesome_rounded,
                              size: 16,
                              color: spec?.accent ?? cyan,
                            ),
                            label: Text(
                              spec != null
                                  ? (_manualDomainSelected
                                      ? (_isEn ? spec.titleEn : spec.titleAr)
                                      : (_isEn
                                          ? '${spec.titleEn} (Auto)'
                                          : '${spec.titleAr} (تلقائي)'))
                                  : (_isEn
                                      ? 'Auto Domain (AI)'
                                      : 'تصنيف تلقائي (AI)'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                          ),
                          SegmentedButton<String>(
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                            segments: const [
                              ButtonSegment(value: 'AR', label: Text('عربي')),
                              ButtonSegment(value: 'EN', label: Text('EN')),
                            ],
                            selected: {_selectedLang},
                            onSelectionChanged: _isRecording || _isTranscribing
                                ? null
                                : (s) => _onLanguageChanged(s.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      GestureDetector(
                        onTap: _isTranscribing ? null : _toggleMicRecording,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: _isRecording
                                  ? [Colors.redAccent, const Color(0xFF991B1B)]
                                  : [cyan, const Color(0xFF6366F1)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (_isRecording ? Colors.redAccent : cyan)
                                    .withValues(alpha: 0.4),
                                blurRadius: _isRecording ? 28 : 18,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Icon(
                            _isRecording
                                ? Icons.stop_rounded
                                : Icons.mic_rounded,
                            color: Colors.white,
                            size: 42,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _formattedTimer,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          color: _isRecording ? Colors.redAccent : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_isRecording || _isTranscribing)
                            ? null
                            : _pickAndTranscribeAudioFile,
                        icon: const Icon(Icons.upload_file_rounded,
                            color: cyan, size: 19),
                        label: Text(
                          _isEn
                              ? 'Upload Audio File (WAV / MP3 / M4A)'
                              : 'إضافة ملف صوتي من الجهاز (WAV / MP3 / M4A)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_isTranscribing) ...[
                        const SizedBox(height: 14),
                        const LinearProgressIndicator(minHeight: 4),
                      ],
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF34D399),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _transcriptCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: _isEn
                              ? 'Transcript or paste sample text for testing'
                              : 'النص المفرّغ أو الصق نصاً للاختبار المباشر',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cyan,
                          foregroundColor: const Color(0xFF04101E),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () =>
                            _generateAndAutoSave(switchToReportTab: true),
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: Text(
                          _isEn
                              ? 'Format & Save Report Automatically'
                              : 'صياغة وحفظ التقرير تلقائياً',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportTab() {
    const cyan = Color(0xFF38BDF8);
    const emerald = Color(0xFF34D399);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.article_outlined,
                              color: cyan, size: 20),
                          const SizedBox(width: 6),
                          Text(
                            _isEn
                                ? 'Formatted Final Report'
                                : 'التقرير النهائي المنسّق',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      if (_lastSavedVirtualPath != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: emerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _isEn
                                ? 'Auto-saved to: $_lastSavedVirtualPath'
                                : 'تم الحفظ تلقائياً في: $_lastSavedVirtualPath',
                            style: const TextStyle(
                              fontSize: 11,
                              color: emerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: _reportCtrl.text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_isEn ? 'Copied' : 'تم نسخ النص'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(_isEn ? 'Copy Text' : 'نسخ النص'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _currentEditing == null
                            ? null
                            : () => _exportReport(
                                _currentEditing!, ExportFormat.pdfPrint),
                        icon: const Icon(Icons.picture_as_pdf_outlined,
                            color: Colors.redAccent, size: 17),
                        label: Text(
                            _isEn ? 'Save / Print PDF' : 'حفظ / طباعة PDF'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cyan,
                          foregroundColor: const Color(0xFF04101E),
                        ),
                        onPressed: _currentEditing == null
                            ? null
                            : () => _exportReport(
                                _currentEditing!, ExportFormat.wordDoc),
                        icon: const Icon(Icons.description_outlined, size: 17),
                        label: Text(
                          _isEn ? 'Export Word (.doc)' : 'تصدير Word (.doc)',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.6),
                          ),
                        ),
                        onPressed: (_reportCtrl.text.trim().isEmpty &&
                                _currentEditing == null)
                            ? null
                            : _discardCurrentReport,
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 17),
                        label: Text(
                          _isEn ? 'Discard Report' : 'مسح التقرير',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _titleCtrl,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: _isEn ? 'Report Title' : 'عنوان التقرير',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _orgCtrl,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText:
                                _isEn ? 'Department / Entity' : 'الجهة / القسم',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text(_isEn ? 'Full Report' : 'تقرير كامل'),
                        selected: _polishMode == PolishMode.fullStructured,
                        onSelected: (_) {
                          _polishMode = PolishMode.fullStructured;
                          _generateAndAutoSave();
                        },
                      ),
                      ChoiceChip(
                        label: Text(_isEn ? 'Executive Brief' : 'ملخص تنفيذي'),
                        selected: _polishMode == PolishMode.executiveBrief,
                        onSelected: (_) {
                          _polishMode = PolishMode.executiveBrief;
                          _generateAndAutoSave();
                        },
                      ),
                      ChoiceChip(
                        label: Text(_isEn ? 'Bullet Summary' : 'نقاط مركزة'),
                        selected: _polishMode == PolishMode.bulletSummary,
                        onSelected: (_) {
                          _polishMode = PolishMode.bulletSummary;
                          _generateAndAutoSave();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _reportCtrl,
                    maxLines: 15,
                    decoration: InputDecoration(
                      alignLabelWithHint: true,
                      hintText: _isEn
                          ? 'Formatted report will appear here...'
                          : 'سيظهر التقرير المنسّق هنا تلقائياً...',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFolderTab() {
    const cyan = Color(0xFF38BDF8);
    const emerald = Color(0xFF34D399);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _allReports.where((r) {
      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          r.reportText.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.folder_rounded, color: cyan, size: 34),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مجلد الحفظ: $_localFolderPath',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              '✓ الحفظ تلقائي وآمن محلياً على جهازك',
                              style: TextStyle(
                                fontSize: 12,
                                color: emerald,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${_allReports.length} ملف',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cyan,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'بحث في التقارير المحفوظة...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد تقارير محفوظة في المجلد بعد.',
                          style: TextStyle(color: Color(0xFF94A3B8)),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final r = filtered[index];
                          final spec = ReportDomainSpec.byCode(r.domainCode);
                          return Card(
                            child: ListTile(
                              onTap: () => _openSavedReport(r),
                              leading: CircleAvatar(
                                backgroundColor:
                                    spec.accent.withValues(alpha: 0.16),
                                child: Icon(spec.icon,
                                    color: spec.accent, size: 20),
                              ),
                              title: Text(
                                r.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14),
                              ),
                              subtitle: Text(
                                '${r.lang == 'EN' ? spec.titleEn : spec.titleAr} • ${r.updatedAt.toString().substring(0, 16)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'word') {
                                    _exportReport(r, ExportFormat.wordDoc);
                                  } else if (action == 'pdf') {
                                    _exportReport(r, ExportFormat.pdfPrint);
                                  } else if (action == 'delete') {
                                    _deleteSavedReport(r);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'word',
                                    child: Text('تصدير Word (.doc)'),
                                  ),
                                  PopupMenuItem(
                                    value: 'pdf',
                                    child: Text('حفظ / طباعة PDF'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('حذف التقرير',
                                        style:
                                            TextStyle(color: Colors.redAccent)),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 860;
    const cyan = Color(0xFF38BDF8);

    return Scaffold(
      drawer:
          isWide ? null : Drawer(child: _buildDomainsSidePanel(isDrawer: true)),
      appBar: AppBar(
        title: Row(
          children: [
            IconButton(
              tooltip: 'الصفحة السابقة',
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
              onPressed:
                  _activeTab > 0 ? () => setState(() => _activeTab--) : null,
            ),
            IconButton(
              tooltip: 'الصفحة التالية',
              icon: const Icon(Icons.arrow_back_ios_rounded, size: 18),
              onPressed:
                  _activeTab < 2 ? () => setState(() => _activeTab++) : null,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _activeTab == 0
                    ? (_isEn ? 'Recording Studio' : 'استوديو التسجيل')
                    : (_activeTab == 1
                        ? (_isEn ? 'Final Report' : 'التقرير النهائي')
                        : (_isEn ? 'Reports Folder' : 'مجلد التقارير')),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                ),
              ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: appThemeMode,
            builder: (context, mode, _) {
              final label = mode == ThemeMode.system
                  ? 'تلقائي'
                  : (mode == ThemeMode.dark ? 'داكن' : 'فاتح');
              final icon = mode == ThemeMode.system
                  ? Icons.brightness_auto_rounded
                  : (mode == ThemeMode.dark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded);
              return ActionChip(
                avatar: Icon(icon, size: 15, color: cyan),
                label: Text(label, style: const TextStyle(fontSize: 11.5)),
                onPressed: _cycleThemeMode,
              );
            },
          ),
          IconButton(
            tooltip: 'دليل الاستخدام',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpGuideScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'الملف المهني',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ProfileSettingsScreen(storage: widget.storage),
                ),
              );
              await _loadData();
            },
          ),
        ],
      ),
      body: Row(
        children: [
          if (isWide) _buildDomainsSidePanel(),
          Expanded(
            child: IndexedStack(
              index: _activeTab,
              children: [
                _buildStudioTab(),
                _buildReportTab(),
                _buildFolderTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _activeTab,
        onDestinationSelected: (idx) => setState(() => _activeTab = idx),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.mic_none_rounded),
            selectedIcon: const Icon(Icons.mic_rounded),
            label: _isEn ? 'Studio' : 'استوديو التسجيل',
          ),
          NavigationDestination(
            icon: const Icon(Icons.article_outlined),
            selectedIcon: const Icon(Icons.article_rounded),
            label: _isEn ? 'Report' : 'التقرير النهائي',
          ),
          NavigationDestination(
            icon: Badge(
              label: Text('${_allReports.length}'),
              child: const Icon(Icons.folder_outlined),
            ),
            selectedIcon: Badge(
              label: Text('${_allReports.length}'),
              child: const Icon(Icons.folder_rounded),
            ),
            label: _isEn ? 'Folder' : 'مجلد التقارير',
          ),
        ],
      ),
    );
  }
}
