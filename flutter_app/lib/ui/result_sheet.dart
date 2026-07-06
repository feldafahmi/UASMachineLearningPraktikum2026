import 'package:flutter/material.dart';

import '../models/risk_result.dart';
import '../theme.dart';
import 'widgets/risk_gauge.dart';

/// Honest, polished result presentation: an animated risk gauge, the label, the
/// decision threshold, the inference source, and a disclaimer. The model is a
/// low-precision screening aid on imbalanced data, so we never present a bare
/// yes/no.
class ResultSheet extends StatelessWidget {
  final RiskResult result;
  final bool viaCloud;

  const ResultSheet({super.key, required this.result, this.viaCloud = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = riskColor(result.probability, result.threshold);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sourceBadge(theme),
          const SizedBox(height: 8),

          Center(
            child: RiskGauge(
              probability: result.probability,
              threshold: result.threshold,
              label: result.label,
              color: color,
            ),
          ),
          const SizedBox(height: 12),

          // Threshold + zone legend.
          Center(
            child: Text(
              'Ambang keputusan ${(result.threshold * 100).toStringAsFixed(1)}% '
              '· ditandai garis pada gauge',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 10),
          _legend(theme),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Alat bantu penilaian, bukan keputusan final. Model memiliki '
                    'presisi rendah pada kelas berisiko sehingga false positive '
                    'mungkin terjadi.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _sourceBadge(ThemeData theme) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(viaCloud ? Icons.cloud_outlined : Icons.smartphone,
                size: 14, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              viaCloud ? 'Dihitung di server (Cloud)' : 'Dihitung di perangkat (Offline)',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(ThemeData theme) {
    Widget item(Color c, String t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(t, style: theme.textTheme.labelSmall),
          ],
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 6,
      children: [
        item(riskSafe, 'Rendah'),
        item(riskWarn, 'Sedang'),
        item(riskDanger, 'Tinggi'),
      ],
    );
  }
}
