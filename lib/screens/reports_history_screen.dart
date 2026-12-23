import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/report_model.dart';
import '../services/local_report_storage.dart';
import 'report_editor_screen.dart';

class ReportsHistoryScreen extends StatefulWidget {
  const ReportsHistoryScreen({super.key});

  @override
  State<ReportsHistoryScreen> createState() => _ReportsHistoryScreenState();
}

class _ReportsHistoryScreenState extends State<ReportsHistoryScreen> {
  final LocalReportStorage _storage = LocalReportStorage();
  final TextEditingController _searchCtrl = TextEditingController();

  List<LocalReport> _allReports = [];
  List<LocalReport> _filteredReports = [];
  LocalReport? _selectedReport;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
    _searchCtrl.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);
    final items = await _storage.loadAllReports();
    if (!mounted) return;
    setState(() {
      _allReports = items;
      _applyFilter();
      if (_selectedReport != null) {
        final match = items.where((r) => r.id == _selectedReport!.id);
        _selectedReport = match.isNotEmpty
            ? match.first
            : (items.isNotEmpty ? items.first : null);
      } else if (items.isNotEmpty) {
        _selectedReport = items.first;
      }
      _isLoading = false;
    });
  }

  void _applyFilter() {
    final q = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filteredReports = List<LocalReport>.from(_allReports);
      } else {
        _filteredReports = _allReports.where((r) {
          return r.title.toLowerCase().contains(q) ||
              r.categoryOrOrg.toLowerCase().contains(q) ||
              r.reportText.toLowerCase().contains(q) ||
              r.transcript.toLowerCase().contains(q);
        }).toList();
      }
    });
  }

  Future<void> _openEditor({LocalReport? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportEditorScreen(
          storage: _storage,
          existingReport: existing,
        ),
      ),
    );
    if (saved == true) {
      await _loadReports();
    }
  }

  Future<void> _deleteReport(LocalReport report) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف التقرير'),
        content: Text('هل تريد حذف "${report.title}" نهائياً من الجهاز؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await _storage.deleteReport(report.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حذف التقرير من الجهاز')),
    );
    await _loadReports();
  }

  Future<void> _exportTxtLocal(LocalReport report) async {
    final exportedPath = await _storage.exportAsTextFile(report);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم حفظ التقرير كملف TXT محلي:\n$exportedPath')),
    );
  }

  Future<void> _copyReport(LocalReport report) async {
    await Clipboard.setData(ClipboardData(text: report.reportText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ التقرير إلى الحافظة')),
    );
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d  $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 820;

        return Scaffold(
          appBar: AppBar(
            title: const Text('التقارير الصوتية'),
            actions: [
              IconButton(
                tooltip: 'تحديث',
                onPressed: _loadReports,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 8),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add),
            label: const Text('تقرير جديد'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'ابحث بالعنوان أو الجهة أو محتوى التقرير...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => _searchCtrl.clear(),
                          )
                        : null,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    filled: true,
                  ),
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredReports.isEmpty
                        ? _buildEmptyState()
                        : isTablet
                            ? _buildTabletLayout()
                            : _buildMobileList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open_rounded,
                size: 64, color: Colors.grey.shade500),
            const SizedBox(height: 12),
            const Text(
              'لا توجد تقارير محفوظة على الجهاز',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'اضغط على "تقرير جديد" لإنشاء وحفظ أول تقرير محلياً',
              style: TextStyle(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: _filteredReports.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final report = _filteredReports[index];
        return _buildReportCard(
          report,
          isSelected: false,
          onTap: () => _openEditor(existing: report),
        );
      },
    );
  }

  Widget _buildTabletLayout() {
    final active = _selectedReport ?? _filteredReports.first;
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 88),
            itemCount: _filteredReports.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final report = _filteredReports[index];
              return _buildReportCard(
                report,
                isSelected: report.id == active.id,
                onTap: () => setState(() => _selectedReport = report),
              );
            },
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(flex: 6, child: _buildPreviewPane(active)),
      ],
    );
  }

  Widget _buildReportCard(
    LocalReport report, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: isSelected ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey.shade300,
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(
                      label: Text(report.lang),
                      visualDensity: VisualDensity.compact),
                ],
              ),
              if (report.categoryOrOrg.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  report.categoryOrOrg,
                  style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.primary),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                report.reportText.isNotEmpty
                    ? report.reportText
                    : report.transcript,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    _formatDate(report.updatedAt),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'نسخ',
                    onPressed: () => _copyReport(report),
                    icon: const Icon(Icons.copy, size: 20),
                  ),
                  IconButton(
                    tooltip: 'حفظ TXT محلي',
                    onPressed: () => _exportTxtLocal(report),
                    icon: const Icon(Icons.save_alt, size: 20),
                  ),
                  IconButton(
                    tooltip: 'تعديل',
                    onPressed: () => _openEditor(existing: report),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'حذف',
                    onPressed: () => _deleteReport(report),
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: Colors.red.shade700),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewPane(LocalReport report) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 20, 88),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    if (report.categoryOrOrg.trim().isNotEmpty)
                      Text(
                        report.categoryOrOrg,
                        style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.primary),
                      ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(existing: report),
                icon: const Icon(Icons.edit),
                label: const Text('تعديل'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _exportTxtLocal(report),
                icon: const Icon(Icons.save_alt),
                label: const Text('حفظ TXT'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'آخر تحديث: ${_formatDate(report.updatedAt)}  •  اللغة: ${report.lang}',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const Divider(height: 24),
          const Text('التقرير النهائي',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(report.reportText,
                style: const TextStyle(fontSize: 15, height: 1.6)),
          ),
          if (report.transcript.trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('النص المفرغ المرجعي',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(report.transcript,
                  style: const TextStyle(fontSize: 14, height: 1.5)),
            ),
          ],
        ],
      ),
    );
  }
}
