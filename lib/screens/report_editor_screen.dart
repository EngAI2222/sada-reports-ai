import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/report_domain.dart';
import '../core/user_profile.dart';
import '../models/report_model.dart';
import '../services/audio_file_picker.dart';
import '../services/local_asr_service.dart';
import '../services/local_report_storage.dart';
import '../services/report_exporter.dart';
import '../services/report_formatter_service.dart';
import '../widgets/persistent_domain_bar.dart';

class ReportEditorScreen extends StatefulWidget {
  final LocalReportStorage storage;
  final LocalReport? existingReport;
  final ReportDomain? initialDomain;
  final bool autoPickAudioOnOpen;

  const ReportEditorScreen({
    super.key,
    required this.storage,
    this.existingReport,
    this.initialDomain,
    this.autoPickAudioOnOpen = false,
  });

  @override
  State<ReportEditorScreen> createState() => _ReportEditorScreenState();
}

class _ReportEditorScreenState extends State<ReportEditorScreen> {
  final LocalAsrService _asrService = LocalAsrService();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _orgCtrl;
  late final TextEditingController _transcriptCtrl;
  late final TextEditingController _reportCtrl;

  String _selectedLang = 'AR';
  ReportDomain _selectedDomain = ReportDomain.general;
  ReportDomain? _suggestedDomain;
  PolishMode _polishMode = PolishMode.fullStructured;
  UserProfessionalProfile _profile = const UserProfessionalProfile();

  bool _isSaving = false;
  bool _isRecording = false;
  bool _isTranscribing = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _lastInferenceStats;

  @override
  void initState() {
    super.initState();
    final r = widget.existingReport;
    _titleCtrl = TextEditingController(text: r?.title ?? '');
    _orgCtrl = TextEditingController(text: r?.categoryOrOrg ?? '');
    _transcriptCtrl = TextEditingController(text: r?.transcript ?? '');
    _reportCtrl = TextEditingController(text: r?.reportText ?? '');
    _selectedLang = r?.lang ?? 'AR';

    if (widget.initialDomain != null) {
      _selectedDomain = widget.initialDomain!;
    } else if (r != null) {
      _selectedDomain = ReportDomainSpec.byCode(r.domainCode).domain;
    }

    _transcriptCtrl.addListener(_checkAutoDomainSuggestion);
    _loadProfile();

    if (widget.autoPickAudioOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickAndTranscribeAudioFile();
      });
    }
  }

  Future<void> _loadProfile() async {
    final p = await widget.storage.loadUserProfile();
    if (!mounted) return;
    setState(() {
      _profile = p;
      if (_orgCtrl.text.trim().isEmpty && p.organization.isNotEmpty) {
        _orgCtrl.text = p.organization;
      }
    });
  }

  void _checkAutoDomainSuggestion() {
    final text = _transcriptCtrl.text.trim();
    if (text.length < 15) {
      if (_suggestedDomain != null) setState(() => _suggestedDomain = null);
      return;
    }
    final detected = ReportFormatterService.detectDomain(text);
    if (detected != ReportDomain.general && detected != _selectedDomain) {
      if (_suggestedDomain != detected) {
        setState(() => _suggestedDomain = detected);
      }
    } else if (_suggestedDomain != null) {
      setState(() => _suggestedDomain = null);
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _titleCtrl.dispose();
    _orgCtrl.dispose();
    _transcriptCtrl.dispose();
    _reportCtrl.dispose();
    super.dispose();
  }

  String get _formattedTimer {
    final m = (_recordSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_recordSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _toggleMicRecording() async {
    try {
      if (!_isRecording) {
        await _asrService.startRecording();
        if (!mounted) return;
        setState(() {
          _isRecording = true;
          _recordSeconds = 0;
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
          _lastInferenceStats =
              'تم التفريغ (${res.lang}) • مدة الصوت ${res.durationSeconds}ث';
          if (res.text.isNotEmpty && !res.text.startsWith('(')) {
            _generateStructure(silent: true);
          }
        });
      }
    } catch (e) {
      _recordTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _isTranscribing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _pickAndTranscribeAudioFile() async {
    try {
      final picked = await AudioFilePicker.pickAudioFile();
      if (picked == null) return;

      setState(() {
        _isTranscribing = true;
        _lastInferenceStats = 'جاري معالجة الملف: ${picked.name}...';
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
        _lastInferenceStats =
            'ملف (${picked.name}) • المدة ${res.durationSeconds}ث';
        if (res.text.isNotEmpty && !res.text.startsWith('(')) {
          _generateStructure(silent: true);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTranscribing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر معالجة الملف الصوتي: $e')),
      );
    }
  }

  void _generateStructure({bool silent = false}) {
    final raw = _transcriptCtrl.text.trim();
    if (raw.isEmpty) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أدخل أو سجّل النص المفرغ أولاً')),
        );
      }
      return;
    }

    final spec = ReportDomainSpec.byDomain(_selectedDomain);
    setState(() {
      _reportCtrl.text = ReportFormatterService.generateReport(
        transcript: raw,
        lang: _selectedLang,
        domain: _selectedDomain,
        mode: _polishMode,
        profile: _profile,
        overrideOrg: _orgCtrl.text.trim(),
      );
      if (_titleCtrl.text.trim().isEmpty) {
        _titleCtrl.text = _selectedLang == 'EN' ? spec.titleEn : spec.titleAr;
      }
    });
  }

  LocalReport _buildCurrentReportObject() {
    final spec = ReportDomainSpec.byDomain(_selectedDomain);
    final now = DateTime.now();
    final transcript = _transcriptCtrl.text.trim();
    final reportText = _reportCtrl.text.trim().isNotEmpty
        ? _reportCtrl.text.trim()
        : transcript;
    final autoTitle =
        '${spec.titleAr} • ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    return LocalReport(
      id: widget.existingReport?.id ?? now.millisecondsSinceEpoch.toString(),
      title: _titleCtrl.text.trim().isNotEmpty
          ? _titleCtrl.text.trim()
          : autoTitle,
      categoryOrOrg: _orgCtrl.text.trim(),
      lang: _selectedLang,
      domainCode: spec.code,
      transcript: transcript,
      reportText: reportText,
      createdAt: widget.existingReport?.createdAt ?? now,
      updatedAt: now,
    );
  }

  Future<void> _exportCurrent(ExportFormat format) async {
    final draft = _buildCurrentReportObject();
    if (draft.reportText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب أو ولّد التقرير أولاً قبل التصدير')),
      );
      return;
    }
    final msg = await ReportExporter.exportReport(draft, format);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    final item = _buildCurrentReportObject();
    if (item.reportText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن حفظ تقرير فارغ')),
      );
      return;
    }

    setState(() => _isSaving = true);
    await widget.storage.saveReport(item);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const gold = Color(0xFFF59E0B);
    final currentSpec = ReportDomainSpec.byDomain(_selectedDomain);
    final isEdit = widget.existingReport != null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 50,
        title: Text(
          isEdit ? 'تعديل التقرير' : 'استوديو التقارير',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
        ),
        actions: [
          PopupMenuButton<ExportFormat>(
            tooltip: 'تصدير التقرير بصيغ متعددة',
            onSelected: _exportCurrent,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ExportFormat.wordDoc,
                child: Row(
                  children: [
                    Icon(Icons.description_outlined,
                        color: Color(0xFF38BDF8), size: 18),
                    SizedBox(width: 8),
                    Text('تصدير Word (.doc)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ExportFormat.pdfPrint,
                child: Row(
                  children: [
                    Icon(Icons.picture_as_pdf_outlined,
                        color: Colors.redAccent, size: 18),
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
                        color: Color(0xFF34D399), size: 18),
                    SizedBox(width: 8),
                    Text('تصدير Markdown (.md)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ExportFormat.plainText,
                child: Row(
                  children: [
                    Icon(Icons.text_snippet_outlined,
                        color: Color(0xFFF59E0B), size: 18),
                    SizedBox(width: 8),
                    Text('تصدير نصي (.txt)'),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(Icons.ios_share_rounded,
                      size: 18, color: currentSpec.accent),
                  const SizedBox(width: 4),
                  Text(
                    'تصدير',
                    style: TextStyle(
                      color: currentSpec.accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cyan,
                foregroundColor: const Color(0xFF04101E),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.verified_user_outlined, size: 16),
              label: const Text(
                'حفظ',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // نفس شريط التخصصات الـ 12 مثبت في أعلى المحرر ولا يختفي أبداً
          PersistentDomainBar(
            activeDomain: _selectedDomain,
            lang: _selectedLang,
            onSelectDomain: (domain) {
              setState(() {
                _selectedDomain = domain;
                _suggestedDomain = null;
              });
              if (_transcriptCtrl.text.trim().isNotEmpty) {
                _generateStructure(silent: true);
              }
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // استوديو التسجيل الصوتي
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: _isRecording
                              ? const Color(0xFF3B0D18)
                              : const Color(0xFF0F2038),
                          border: Border.all(
                            color: _isRecording
                                ? Colors.redAccent.withValues(alpha: 0.65)
                                : currentSpec.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Icon(
                                        _isRecording
                                            ? Icons.fiber_manual_record_rounded
                                            : currentSpec.icon,
                                        color: _isRecording
                                            ? Colors.redAccent
                                            : currentSpec.accent,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _isRecording
                                              ? 'جاري الالتقاط الصوتي...'
                                              : 'المسار النشط: ${currentSpec.titleAr}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SegmentedButton<String>(
                                  style: const ButtonStyle(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  segments: const [
                                    ButtonSegment(
                                        value: 'AR', label: Text('عربي')),
                                    ButtonSegment(
                                        value: 'EN', label: Text('EN')),
                                  ],
                                  selected: {_selectedLang},
                                  onSelectionChanged: _isRecording ||
                                          _isTranscribing
                                      ? null
                                      : (s) {
                                          setState(
                                              () => _selectedLang = s.first);
                                          if (_transcriptCtrl.text
                                              .trim()
                                              .isNotEmpty) {
                                            _generateStructure(silent: true);
                                          }
                                        },
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: _isTranscribing
                                      ? null
                                      : _toggleMicRecording,
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: _isRecording
                                            ? [
                                                Colors.redAccent,
                                                const Color(0xFF991B1B)
                                              ]
                                            : [
                                                currentSpec.accent,
                                                const Color(0xFF0284C7)
                                              ],
                                      ),
                                    ),
                                    child: Icon(
                                      _isRecording
                                          ? Icons.stop_rounded
                                          : Icons.mic_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: currentSpec.accent
                                        .withValues(alpha: 0.16),
                                    foregroundColor: currentSpec.accent,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 11),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: currentSpec.accent
                                            .withValues(alpha: 0.4),
                                      ),
                                    ),
                                  ),
                                  onPressed: (_isRecording || _isTranscribing)
                                      ? null
                                      : _pickAndTranscribeAudioFile,
                                  icon: const Icon(Icons.audio_file_rounded,
                                      size: 18),
                                  label: const Text(
                                    'إضافة صوت من الجهاز',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _isRecording
                                  ? _formattedTimer
                                  : (_isTranscribing
                                      ? 'جاري التحليل والتفريغ...'
                                      : 'اضغط الميكروفون للتحدث أو أضف ملفاً صوتياً من جهازك'),
                              style: TextStyle(
                                fontSize: _isRecording ? 17 : 11.5,
                                fontWeight: _isRecording
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: _isRecording
                                    ? Colors.redAccent
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                            if (_isTranscribing) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child:
                                    const LinearProgressIndicator(minHeight: 4),
                              ),
                            ],
                            if (_lastInferenceStats != null &&
                                !_isTranscribing) ...[
                              const SizedBox(height: 4),
                              Text(
                                _lastInferenceStats!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF34D399),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (_suggestedDomain != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border:
                                Border.all(color: gold.withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.tips_and_updates_rounded,
                                  color: gold, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'النص يناسب قالب "${ReportDomainSpec.byDomain(_suggestedDomain!).titleAr}"',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedDomain = _suggestedDomain!;
                                    _suggestedDomain = null;
                                  });
                                  _generateStructure(silent: true);
                                },
                                child: const Text('تطبيق',
                                    style: TextStyle(
                                        color: gold,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _titleCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'عنوان التقرير',
                                prefixIcon: Icon(Icons.title_rounded, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _orgCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'الجهة / الشركة / الورشة',
                                prefixIcon: Icon(Icons.business_center_outlined,
                                    size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      TextField(
                        controller: _transcriptCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'النص المفرغ أو المسودة الصوتية',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 8),

                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: const Text('تقرير كامل'),
                            selected: _polishMode == PolishMode.fullStructured,
                            onSelected: (_) {
                              setState(() =>
                                  _polishMode = PolishMode.fullStructured);
                              _generateStructure(silent: true);
                            },
                          ),
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: const Text('ملخص تنفيذي'),
                            selected: _polishMode == PolishMode.executiveBrief,
                            onSelected: (_) {
                              setState(() =>
                                  _polishMode = PolishMode.executiveBrief);
                              _generateStructure(silent: true);
                            },
                          ),
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: const Text('نقاط مركزة'),
                            selected: _polishMode == PolishMode.bulletSummary,
                            onSelected: (_) {
                              setState(
                                  () => _polishMode = PolishMode.bulletSummary);
                              _generateStructure(silent: true);
                            },
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: currentSpec.accent,
                              foregroundColor: const Color(0xFF04101E),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _generateStructure(),
                            icon: const Icon(Icons.auto_awesome_rounded,
                                size: 16),
                            label: const Text('توليد التقرير',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      TextField(
                        controller: _reportCtrl,
                        maxLines: 12,
                        decoration: InputDecoration(
                          labelText:
                              'التقرير النهائي المنسّق (${currentSpec.titleAr})',
                          alignLabelWithHint: true,
                          suffixIcon: IconButton(
                            tooltip: 'نسخ التقرير',
                            icon: const Icon(Icons.copy_rounded, size: 19),
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: _reportCtrl.text));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم نسخ التقرير')),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
