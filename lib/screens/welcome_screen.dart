import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../main.dart';
import '../services/local_report_storage.dart';
import 'help_guide_screen.dart';
import 'main_workspace_screen.dart';

class WelcomeScreen extends StatefulWidget {
  final LocalReportStorage storage;

  const WelcomeScreen({super.key, required this.storage});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  String _userName = 'المستخدم';
  String _userOrg = '';
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _loadSavedUser();
  }

  Future<void> _loadSavedUser() async {
    final p = await widget.storage.loadUserProfile();
    if (!mounted) return;
    if (p.fullName.trim().isNotEmpty) {
      setState(() {
        _userName = p.fullName.trim();
        _userOrg = p.organization.trim();
        _isLoggedIn = true;
      });
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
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

  Future<void> _showQuickLoginDialog() async {
    final nameCtrl = TextEditingController(text: _isLoggedIn ? _userName : '');
    final orgCtrl = TextEditingController(text: _userOrg);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الدخول المحلي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'الاسم الكامل',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: orgCtrl,
              decoration: const InputDecoration(
                labelText: 'الجهة / الشركة (اختياري)',
                prefixIcon: Icon(Icons.business_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('دخول وتوثيق محلي'),
          ),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty && mounted) {
      setState(() {
        _userName = nameCtrl.text.trim();
        _userOrg = orgCtrl.text.trim();
        _isLoggedIn = true;
      });
    }
  }

  void _enterWorkspace() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MainWorkspaceScreen(
          storage: widget.storage,
          activeUserName: _userName,
          activeUserOrg: _userOrg,
          showFirstTimeGuide: true,
        ),
      ),
    );
  }

  Widget _buildSidebarCard(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const emerald = Color(0xFF34D399);

    return Container(
      width: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cyan.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'اللوحة الجانبية',
            style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _showQuickLoginDialog,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cyan.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cyan.withValues(alpha: 0.28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'تسجيل دخول المستخدم',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 17,
                        backgroundColor: Color(0xFF1E293B),
                        child:
                            Icon(Icons.person_rounded, color: cyan, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مرحباً، $_userName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: emerald,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _isLoggedIn
                                      ? 'متصل محلياً • حساب موثق'
                                      : 'اضغط لتسجيل اسمك',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: emerald,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpGuideScreen()),
              );
            },
            icon: const Icon(Icons.menu_book_rounded, color: cyan, size: 19),
            label: const Text(
              'دليل الاستخدام (اضغط للاطلاع)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedHero(BuildContext context) {
    const cyan = Color(0xFF38BDF8);
    const indigo = Color(0xFF6366F1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF11223A), Color(0xFF0E1729)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border.all(color: cyan.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) {
              final t = _pulseCtrl.value;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // موجات صوتية متحركة يمين
                  ...List.generate(5, (i) {
                    final h = 14 +
                        26 *
                            (0.5 + 0.5 * math.sin((t * math.pi * 2) + i * 0.8));
                    return Container(
                      width: 4,
                      height: h,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: cyan.withValues(alpha: 0.45 + 0.4 * t),
                      ),
                    );
                  }),
                  const SizedBox(width: 14),
                  // أيقونة التطبيق النابضة
                  Transform.scale(
                    scale: 0.96 + 0.08 * t,
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(
                          colors: [cyan, indigo],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: cyan.withValues(alpha: 0.35 + 0.25 * t),
                            blurRadius: 24 + 10 * t,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // موجات صوتية متحركة يسار
                  ...List.generate(5, (i) {
                    final h = 14 +
                        26 *
                            (0.5 + 0.5 * math.cos((t * math.pi * 2) + i * 0.8));
                    return Container(
                      width: 4,
                      height: h,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: indigo.withValues(alpha: 0.45 + 0.4 * t),
                      ),
                    );
                  }),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          const Text(
            'صدى التقارير AI',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'صوتك، تقريرك الرسمي في ثوانٍ',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 26),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: cyan,
              foregroundColor: const Color(0xFF04101E),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _enterWorkspace,
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            label: const Text(
              'ابدأ الآن',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 780;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.graphic_eq_rounded, color: Color(0xFF38BDF8), size: 22),
            SizedBox(width: 8),
            Text('صدى التقارير AI',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ActionChip(
                  avatar: Icon(icon, size: 16, color: const Color(0xFF38BDF8)),
                  label: Text(label,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                  onPressed: _cycleThemeMode,
                ),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildSidebarCard(context),
                      const SizedBox(width: 20),
                      Expanded(child: _buildAnimatedHero(context)),
                    ],
                  )
                : Column(
                    children: [
                      _buildAnimatedHero(context),
                      const SizedBox(height: 16),
                      _buildSidebarCard(context),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
