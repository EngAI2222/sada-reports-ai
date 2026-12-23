import 'package:flutter/material.dart';
import '../core/report_domain.dart';

class PersistentDomainBar extends StatelessWidget {
  final ReportDomain? activeDomain;
  final String lang;
  final ValueChanged<ReportDomain> onSelectDomain;

  const PersistentDomainBar({
    super.key,
    required this.activeDomain,
    this.lang = 'AR',
    required this.onSelectDomain,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = lang.toUpperCase() == 'EN';
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF091120),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        scrollDirection: Axis.horizontal,
        itemCount: ReportDomainSpec.all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          final spec = ReportDomainSpec.all[index];
          final isSelected = activeDomain == spec.domain;

          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onSelectDomain(spec.domain),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        colors: [
                          spec.accent.withValues(alpha: 0.28),
                          spec.accent.withValues(alpha: 0.12),
                        ],
                      )
                    : null,
                color: isSelected ? null : const Color(0xFF0F1A2E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? spec.accent
                      : Colors.white.withValues(alpha: 0.09),
                  width: isSelected ? 1.3 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    spec.icon,
                    size: 15,
                    color: isSelected
                        ? spec.accent
                        : spec.accent.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isEn ? spec.titleEn : spec.titleAr,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w600,
                      color:
                          isSelected ? Colors.white : const Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
