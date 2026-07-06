import 'package:flutter/material.dart';

import '../models/performance.dart';
import '../theme.dart';

/// "Dataset" tab: context about the training data — source, scale, target
/// definition, feature makeup, split, and preprocessing. Read-only, driven by
/// bundled `performance.json` so the numbers stay truthful.
class DatasetScreen extends StatelessWidget {
  final Performance performance;

  const DatasetScreen({super.key, required this.performance});

  DatasetInfo get d => performance.dataset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: const Center(child: Icon(Icons.dataset_outlined)),
        title: const Text('Dataset'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          _sourceCard(context),
          const SizedBox(height: 12),
          _targetCard(context),
          const SizedBox(height: 12),
          _featuresCard(context),
          const SizedBox(height: 12),
          _splitCard(context),
          const SizedBox(height: 12),
          _stepsCard(context),
        ],
      ),
    );
  }

  Widget _sourceCard(BuildContext context) {
    final theme = Theme.of(context);
    return _card(
      context,
      icon: Icons.storage_outlined,
      title: 'Sumber & Skala',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _stat(context, _fmtInt(d.rows), 'Baris')),
              const SizedBox(width: 8),
              Expanded(child: _stat(context, '${d.nFeatures}', 'Fitur')),
              const SizedBox(width: 8),
              Expanded(child: _stat(
                  context,
                  '${(performance.positivePct * 100).toStringAsFixed(2)}%',
                  'Berisiko',
                  color: riskDanger)),
            ],
          ),
          const SizedBox(height: 12),
          Text(d.source, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _targetCard(BuildContext context) {
    final theme = Theme.of(context);
    return _card(
      context,
      icon: Icons.my_location_outlined,
      title: 'Target & Kebocoran',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(d.target, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          Text('Kolom dibuang (cegah kebocoran):',
              style: theme.textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [for (final c in d.leakageDropped) _chip(context, c, danger: true)],
          ),
        ],
      ),
    );
  }

  Widget _featuresCard(BuildContext context) {
    final theme = Theme.of(context);
    return _card(
      context,
      icon: Icons.view_column_outlined,
      title: 'Komposisi Fitur',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _stat(context, '${d.nNumeric}', 'Numerik')),
              const SizedBox(width: 8),
              Expanded(child: _stat(context, '${d.nOnehot}', 'One-hot')),
              const SizedBox(width: 8),
              Expanded(child: _stat(context, '${d.categoricalCols.length}', 'Kategorikal')),
            ],
          ),
          const SizedBox(height: 12),
          Text('Kolom kategorikal:',
              style: theme.textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [for (final c in d.categoricalCols) _chip(context, c)],
          ),
        ],
      ),
    );
  }

  Widget _splitCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    // Parts of a whole → tints of one hue (sequential), not categorical colors.
    final segments = [
      (0.70, 'Latih 70%', primary),
      (0.15, 'Validasi 15%', primary.withValues(alpha: 0.6)),
      (0.15, 'Test 15%', primary.withValues(alpha: 0.35)),
    ];
    return _card(
      context,
      icon: Icons.call_split,
      title: 'Pembagian Data',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                for (var i = 0; i < segments.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: (segments[i].$1 * 100).round(),
                    child: Container(height: 16, color: segments[i].$3),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final s in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 11,
                        height: 11,
                        decoration:
                            BoxDecoration(color: s.$3, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(s.$2, style: theme.textTheme.labelMedium),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Stratified — proporsi kelas dijaga di tiap bagian.',
              style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _stepsCard(BuildContext context) {
    final theme = Theme.of(context);
    return _card(
      context,
      icon: Icons.timeline_outlined,
      title: 'Langkah Preprocessing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < d.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text('${i + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(d.steps[i], style: theme.textTheme.bodySmall)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---- shared ----
  Widget _card(BuildContext context,
      {required IconData icon, required String title, required Widget child}) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label, {Color? color}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: theme.textTheme.titleLarge?.copyWith(
                    color: color ?? theme.colorScheme.primary,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String text, {bool danger = false}) {
    final theme = Theme.of(context);
    final c = danger ? riskDanger : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: theme.textTheme.labelMedium
              ?.copyWith(color: c, fontWeight: FontWeight.w600)),
    );
  }

  String _fmtInt(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }
}
