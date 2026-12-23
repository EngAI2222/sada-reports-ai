import 'package:flutter/material.dart';
import '../core/user_profile.dart';
import '../services/local_report_storage.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final LocalReportStorage storage;

  const ProfileSettingsScreen({super.key, required this.storage});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _orgCtrl = TextEditingController();
  final _wrongCtrl = TextEditingController();
  final _rightCtrl = TextEditingController();

  Map<String, String> _corrections = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _orgCtrl.dispose();
    _wrongCtrl.dispose();
    _rightCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await widget.storage.loadUserProfile();
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = profile.fullName;
      _titleCtrl.text = profile.jobTitle;
      _orgCtrl.text = profile.organization;
      _corrections = Map<String, String>.from(profile.customCorrections);
      _loading = false;
    });
  }

  void _addCorrection() {
    final w = _wrongCtrl.text.trim();
    final r = _rightCtrl.text.trim();
    if (w.isEmpty || r.isEmpty) return;
    setState(() {
      _corrections[w] = r;
      _wrongCtrl.clear();
      _rightCtrl.clear();
    });
  }

  Future<void> _save() async {
    final updated = UserProfessionalProfile(
      fullName: _nameCtrl.text.trim(),
      jobTitle: _titleCtrl.text.trim(),
      organization: _orgCtrl.text.trim(),
      customCorrections: _corrections,
    );
    await widget.storage.saveUserProfile(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('تم حفظ الملف المهني والقاموس المخصص بأمان')),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const gold = Color(0xFFF59E0B);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الملف المهني والقاموس الذكي',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cyan,
                foregroundColor: const Color(0xFF04101E),
              ),
              onPressed: _save,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('حفظ',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(18),
                          border:
                              Border.all(color: cyan.withValues(alpha: 0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.badge_outlined, color: cyan),
                                SizedBox(width: 8),
                                Text(
                                  'الترويسة والتوقيع التلقائي للتقارير',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'تُدرج هذه البيانات تلقائياً في ترويسة وتذييل تقاريرك الرسمية والمهنية.',
                              style: TextStyle(
                                  fontSize: 12.5, color: Color(0xFF94A3B8)),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الاسم الكامل لمُعدّ التقرير',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _titleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'المسمى الوظيفي / الصفة',
                                hintText:
                                    'مثال: مهندس صيانة / مدير إدارة / باحث إداري',
                                prefixIcon: Icon(Icons.work_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _orgCtrl,
                              decoration: const InputDecoration(
                                labelText:
                                    'اسم الجهة / الوزارة / الشركة / الورشة',
                                prefixIcon:
                                    Icon(Icons.account_balance_outlined),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(18),
                          border:
                              Border.all(color: gold.withValues(alpha: 0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.spellcheck_rounded, color: gold),
                                SizedBox(width: 8),
                                Text(
                                  'قاموس التصحيح التلقائي للمصطلحات',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'أضف الكلمات أو الأسماء التي يلتقطها الميكروفون بشكل مختلف ليصححها النظام تلقائياً.',
                              style: TextStyle(
                                  fontSize: 12.5, color: Color(0xFF94A3B8)),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _wrongCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'النص الملتقط',
                                      hintText: 'مثال: حساس الكرنك',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _rightCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'الصيغة المعتمدة',
                                      hintText:
                                          'مثال: مستشعر عمود المرفق (CKP)',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filled(
                                  onPressed: _addCorrection,
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                            if (_corrections.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _corrections.entries.map((entry) {
                                  return Chip(
                                    label:
                                        Text('${entry.key}  ←${entry.value}'),
                                    onDeleted: () {
                                      setState(() {
                                        _corrections.remove(entry.key);
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
