// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';

/// Visible owner state for /performance when the server confirms there is
/// nothing measurable. Do not use it for a failed or missing response.
class PerformanceKpiEmptyBody extends StatelessWidget {
  const PerformanceKpiEmptyBody({super.key, this.onRefresh});
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    return FinancePageBody(
      eyebrow: t('مركز القيادة', 'Command Center'),
      title: t('مؤشرات الأداء', 'KPI & Performance'),
      description: t(
        'التسليم في الوقت المحدد والمساهمة التشغيلية، مُقاسة من بيانات إنجاز فعلية — وليست استبيانًا ولا تخمينًا.',
        'On-time delivery and operational contribution, measured from real completion data, not a survey or a guess.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: onRefresh,
      children: [
        Center(
          child: Column(
            children: [
              FinanceEyebrow(
                t('لا يوجد عمل مكتمل بعد', 'No completed work yet'),
              ),
              const SizedBox(height: DesktopTokens.space20),
              Text(
                t('لا يوجد شيء قابل للقياس بعد', 'Nothing measurable yet'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge,
              ),
              const SizedBox(height: DesktopTokens.space32),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: Text(
                  t(
                    'التسليم في الوقت بيتقاس من وقت إنجاز المهمة، والوقت ده بيتسجل من ساعة ما الحقل ده اتضاف بس، فالمهام القديمة مفيش لها وقت إنجاز يتقاس.',
                    'On-time delivery is measured from completion time. This is only recorded since the field was added, so older tasks have no completion time to measure.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: DesktopTokens.meta,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
