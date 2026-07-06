import 'package:flutter/material.dart';

import '../models/performance.dart';
import '../theme.dart';

/// "Model / Performa" tab: brings the ML results into the app — the MLP vs
/// TabNet-Inspired comparison, deployment modes, top feature importances, and
/// honest methodology notes. Read-only, driven entirely by bundled
/// `performance.json` (no classifier), which keeps it unit-testable.
class ModelScreen extends StatelessWidget {
  final Performance performance;

  const ModelScreen({super.key, required this.performance});

  static const _metricLabels = {
    'accuracy': 'Akurasi',
    'precision': 'Presisi',
    'recall': 'Recall',
    'f1': 'F1',
    'auc': 'AUC',
    'mcc': 'MCC',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: const Center(child: Icon(Icons.insights_outlined)),
        title: const Text('Performa Model'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          _classBalanceCard(context),
          const SizedBox(height: 12),
          _comparisonCard(context),
          const SizedBox(height: 12),
          _modesCard(context),
          const SizedBox(height: 12),
          _featuresCard(context),
          const SizedBox(height: 12),
          _notesCard(context),
        ],
      ),
    );
  }

  // ---- class balance ----
  Widget _classBalanceCard(BuildContext context) {
    final theme = Theme.of(context);
    final pct = performance.positivePct * 100;
    return _card(
      context,
      icon: Icons.pie_chart_outline,
      title: 'Distribusi Kelas',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${pct.toStringAsFixed(2)}%',
                  style: theme.textTheme.displaySmall?.copyWith(
                      color: riskDanger, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('pengemudi berisiko',
                    style: theme.textTheme.bodyMedium),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _miniBar(context, performance.positivePct, riskDanger),
          const SizedBox(height: 8),
          Text(
            '${_fmtInt(performance.positive)} dari ${_fmtInt(performance.total)} '
            'sampel. Data sangat tidak seimbang, jadi akurasi menyesatkan — '
            'evaluasi difokuskan ke F1, AUC, dan MCC.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // ---- MLP vs TabNet comparison ----
  Widget _comparisonCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = seriesColors(theme.brightness);
    final names = performance.models.keys.toList(); // [MLP, TabNet]

    return _card(
      context,
      icon: Icons.compare_arrows,
      title: 'Perbandingan Metode',
      trailing: _bestBadge(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Legend (identity is never color-alone: legend + labeled values).
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (var i = 0; i < names.length; i++)
                _legendDot(context, colors[i % colors.length],
                    performance.displayName(names[i])),
            ],
          ),
          const SizedBox(height: 14),
          for (final key in performance.metricKeys)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _metricRow(context, key, names, colors),
            ),
        ],
      ),
    );
  }

  Widget _metricRow(BuildContext context, String key, List<String> names,
      List<Color> colors) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_metricLabels[key] ?? key.toUpperCase(),
            style: theme.textTheme.labelMedium
                ?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        for (var i = 0; i < names.length; i++) ...[
          if (i > 0) const SizedBox(height: 3), // 2–3px surface gap between bars
          _valueBar(context, performance.models[names[i]]![key]!,
              colors[i % colors.length]),
        ],
      ],
    );
  }

  // ---- deployment modes ----
  Widget _modesCard(BuildContext context) {
    return _card(
      context,
      icon: Icons.tune,
      title: 'Mode Deployment',
      child: Column(
        children: [
          for (var i = 0; i < performance.modes.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _modeTile(context, performance.modes[i]),
          ],
        ],
      ),
    );
  }

  Widget _modeTile(BuildContext context, ModeInfo m) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.label,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Text('${m.nFeatures} fitur · ${m.description}',
                    style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('F1', style: theme.textTheme.labelSmall),
              Text(m.f1.toStringAsFixed(3),
                  style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }

  // ---- feature importance (single series → one hue, no legend) ----
  Widget _featuresCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return _card(
      context,
      icon: Icons.leaderboard_outlined,
      title: 'Fitur Paling Berpengaruh',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ranking gabungan Mutual Information + ANOVA F (skala 0–1).',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          for (final f in performance.topFeatures)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.name, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 3),
                  _valueBar(context, f.score, primary, decimals: 2),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---- methodology ----
  Widget _notesCard(BuildContext context) {
    const notes = [
      'Threshold klasifikasi dipilih di data validasi (maksimalkan F1), bukan di test.',
      'SMOTE hanya di data latih; validasi & test tetap distribusi asli.',
      'Outlier telematik dipertahankan (sinyal risiko, bukan noise).',
      'Model terbaik = MLP, di-deploy ke mobile & backend.',
      'Seleksi fitur menurunkan F1 sedikit demi input lebih ringkas (Mode Cepat).',
    ];
    final theme = Theme.of(context);
    return _card(
      context,
      icon: Icons.science_outlined,
      title: 'Catatan Metodologi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_outline,
                      size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(n, style: theme.textTheme.bodySmall)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---- shared pieces ----
  Widget _card(BuildContext context,
      {required IconData icon,
      required String title,
      Widget? trailing,
      required Widget child}) {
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
                Expanded(
                  child: Text(title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  /// Thin value bar (magnitude), 0..1, 4px rounded end, value labeled in ink.
  Widget _valueBar(BuildContext context, double value, Color color,
      {int decimals = 2}) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Stack(
            children: [
              Container(
                height: 14,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 40,
          child: Text(value.toStringAsFixed(decimals),
              textAlign: TextAlign.right,
              style: theme.textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _miniBar(BuildContext context, double value, Color color) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Stack(
        children: [
          Container(height: 10, color: theme.colorScheme.surfaceContainerHighest),
          FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(height: 10, color: color),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(BuildContext context, Color color, String label) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.labelMedium),
      ],
    );
  }

  Widget _bestBadge(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 13, color: theme.colorScheme.onPrimaryContainer),
          const SizedBox(width: 4),
          Text('Terbaik: ${performance.displayName(performance.best)}',
              style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600)),
        ],
      ),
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
