import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../data/proportions.dart';
import '../data/remote_classifier.dart';
import '../data/telematics_import.dart';
import '../ml/risk_classifier.dart';
import '../models/app_mode.dart';
import '../models/driver_input.dart';
import '../models/driver_preset.dart';
import '../models/risk_result.dart';
import 'feature_meta.dart';
import 'result_sheet.dart';

/// Data-entry form for a two-mode deployment. A mode toggle switches between the
/// full 56-feature model ("Lengkap") and the lean 28-feature model ("Cepat");
/// the visible form follows the active model's contract. Human profile/policy
/// fields are typed; device-measured telematics arrive via preset or import.
///
/// Controllers are built once over the UNION of both modes' features so values
/// persist across mode switches; each model only reads the features it needs.
class HomeScreen extends StatefulWidget {
  final List<AppMode> modes;
  final List<DriverPreset> presets;

  const HomeScreen({super.key, required this.modes, required this.presets});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _numControllers;
  late Map<String, String> _categorical;
  final _remote = RemoteClassifier(backendBaseUrl);
  int _modeIdx = 0;
  bool _useCloud = false;
  bool _busy = false;
  String _telematicsSource = 'Default (rata-rata)';

  AppMode get _mode => widget.modes[_modeIdx];
  RiskClassifier get _clf => _mode.classifier;

  @override
  void initState() {
    super.initState();
    // Union of features across every mode so no value is lost when switching.
    final numericKeys = <String>{
      for (final m in widget.modes) ...m.classifier.contract.numericFeatures,
    };
    final catCols = <String>{
      for (final m in widget.modes) ...m.classifier.contract.categoricalColumns,
    };
    _numControllers = {
      for (final k in numericKeys)
        k: TextEditingController(text: _fmt(_defaultNumeric(k))),
    };
    _categorical = {for (final c in catCols) c: _defaultCategory(c)};
  }

  @override
  void dispose() {
    for (final c in _numControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _defaultNumeric(String key) {
    for (final m in widget.modes) {
      final mean = m.classifier.contract.scalerMean[key];
      if (mean != null) return mean;
    }
    return 0.0;
  }

  String _defaultCategory(String col) {
    for (final m in widget.modes) {
      final vals = m.classifier.contract.categoricalValues[col];
      if (vals != null && vals.isNotEmpty) return vals.first;
    }
    return '';
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(4);

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  int _applyValues(Map<String, String> raw) {
    var applied = 0;
    final catValues = _clf.contract.categoricalValues;
    raw.forEach((k, v) {
      final ctrl = _numControllers[k];
      if (ctrl != null) {
        final d = double.tryParse(v);
        if (d != null) {
          ctrl.text = _fmt(d);
          applied++;
        }
      } else if (_categorical.containsKey(k) &&
          (catValues[k]?.contains(v) ?? false)) {
        _categorical[k] = v;
        applied++;
      }
    });
    return applied;
  }

  /// Clamps and rescales each proportion group to sum to 1. Returns the labels
  /// of groups actually adjusted.
  List<String> _normalizeProportions() {
    final changed = <String>[];
    for (final group in proportionGroups) {
      final ctrls = [for (final k in group.keys) _numControllers[k]];
      if (ctrls.any((c) => c == null)) continue;
      final values = [
        for (final c in ctrls) double.tryParse(c!.text.trim()) ?? 0.0,
      ];
      if (!needsNormalization(values)) continue;
      final normalized = normalizeProportions(values);
      if (normalized == null) continue;
      for (var i = 0; i < ctrls.length; i++) {
        ctrls[i]!.text = _fmt(normalized[i]);
      }
      changed.add(group.label);
    }
    if (changed.isNotEmpty) setState(() {});
    return changed;
  }

  void _onNormalizePressed() {
    final changed = _normalizeProportions();
    _snack(changed.isEmpty
        ? 'Proporsi sudah normal (total = 1).'
        : 'Dinormalisasi: ${changed.join(' & ')} (total = 1).');
  }

  void _applyPreset(DriverPreset preset) {
    setState(() {
      preset.input.numeric.forEach((k, v) => _numControllers[k]?.text = _fmt(v));
      _categorical = {..._categorical, ...preset.input.categorical};
      _telematicsSource = preset.name;
    });
  }

  void _resetDefaults() {
    setState(() {
      for (final entry in _numControllers.entries) {
        entry.value.text = _fmt(_defaultNumeric(entry.key));
      }
      _categorical = {
        for (final c in _categorical.keys) c: _defaultCategory(c),
      };
      _telematicsSource = 'Default (rata-rata)';
    });
  }

  Future<void> _importTelematics() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'csv'],
        withData: true,
      );
      if (result == null) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        _snack('Tidak dapat membaca isi file.');
        return;
      }
      final parsed =
          TelematicsImport.parse(utf8.decode(bytes), extension: file.extension);
      if (!mounted) return;
      var applied = 0;
      setState(() => applied = _applyValues(parsed.values));
      if (applied == 0) {
        _snack('Tidak ada fitur yang dikenali di file tersebut.');
      } else {
        setState(() => _telematicsSource = 'Impor: ${file.name}');
        _snack('$applied nilai diterapkan dari ${file.name}.');
      }
    } on FormatException catch (e) {
      _snack('Format tidak valid: ${e.message}');
    } catch (e) {
      _snack('Gagal mengimpor: $e');
    }
  }

  Future<void> _predict() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) {
      _snack('Periksa isian yang belum valid.');
      return;
    }
    _normalizeProportions(); // guardrail: keep proportions on the simplex
    final numeric = {
      for (final e in _numControllers.entries)
        e.key: double.tryParse(e.value.text.trim()) ?? 0.0,
    };
    final input = DriverInput(numeric: numeric, categorical: _categorical);

    RiskResult result;
    if (_useCloud) {
      setState(() => _busy = true);
      try {
        result = await _remote.predict(mode: _mode.id, input: input);
      } catch (e) {
        if (mounted) _snack('Cloud gagal ($e). Coba mode Offline.');
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } else {
      result = _clf.predict(input);
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ResultSheet(result: result, viaCloud: _useCloud),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _clf.contract;
    final all = {...active.numericFeatures, ...active.categoricalValues.keys};
    final humanSections = groupFeatures(all.intersection(humanInputKeys));
    final telematicsSections = groupFeatures(all.difference(humanInputKeys));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: const Center(
          child: Icon(Icons.directions_car_filled_outlined),
        ),
        title: const Text('Risiko Klaim Pengemudi'),
        actions: [
          IconButton(
            tooltip: 'Reset ke nilai default',
            onPressed: _resetDefaults,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            _ModeSelector(
              modes: widget.modes,
              selectedIndex: _modeIdx,
              onChanged: (i) => setState(() => _modeIdx = i),
              useCloud: _useCloud,
              onSourceChanged: (v) => setState(() => _useCloud = v),
            ),
            if (widget.presets.isNotEmpty)
              _PresetBar(
                presets: widget.presets,
                onSelected: _applyPreset,
                scoreOf: (input) => _clf.predict(input).probability,
              ),
            for (final section in humanSections)
              _SectionCard(section: section, buildField: _buildField),
            _TelematicsHeader(
              source: _telematicsSource,
              onImport: _importTelematics,
              onNormalize: _onNormalizePressed,
            ),
            for (final section in telematicsSections)
              _SectionCard(section: section, buildField: _buildField),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _predict,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.analytics_outlined),
        label: Text(_busy ? 'Menghubungi server…' : 'Prediksi Risiko'),
      ),
    );
  }

  Widget _buildField(String key) {
    final active = _clf.contract;
    if (active.categoricalValues.containsKey(key)) {
      final options = active.categoricalValues[key]!;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: DropdownButtonFormField<String>(
          initialValue: _categorical[key],
          decoration: InputDecoration(labelText: featureLabel(key)),
          items: [
            for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: (v) =>
              v == null ? null : setState(() => _categorical[key] = v),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: _numControllers[key],
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        decoration: InputDecoration(
          labelText: featureLabel(key),
          suffixText: featureUnit(key),
        ),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return 'Wajib diisi';
          if (double.tryParse(v.trim()) == null) return 'Angka tidak valid';
          return null;
        },
      ),
    );
  }
}

/// Model mode (Cepat / Lengkap) + inference source (Offline / Cloud) selectors.
class _ModeSelector extends StatelessWidget {
  final List<AppMode> modes;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool useCloud;
  final ValueChanged<bool> onSourceChanged;

  const _ModeSelector({
    required this.modes,
    required this.selectedIndex,
    required this.onChanged,
    required this.useCloud,
    required this.onSourceChanged,
  });

  Widget _sectionLabel(ThemeData theme, IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(text,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = modes[selectedIndex];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel(theme, Icons.tune, 'Mode Prediksi'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: [
                  for (var i = 0; i < modes.length; i++)
                    ButtonSegment(value: i, label: Text(modes[i].label)),
                ],
                selected: {selectedIndex},
                onSelectionChanged: (s) => onChanged(s.first),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${active.description} · ${active.nFeatures} fitur · '
              'F1 ${active.f1.toStringAsFixed(3)}',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(),
            _sectionLabel(theme, Icons.dns_outlined, 'Sumber Inferensi'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: false,
                      label: Text('Offline'),
                      icon: Icon(Icons.smartphone)),
                  ButtonSegment(
                      value: true,
                      label: Text('Cloud'),
                      icon: Icon(Icons.cloud_outlined)),
                ],
                selected: {useCloud},
                onSelectionChanged: (s) => onSourceChanged(s.first),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              useCloud
                  ? 'Prediksi dihitung di server (butuh internet).'
                  : 'Prediksi dihitung di perangkat (offline).',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal strip of example-driver chips.
class _PresetBar extends StatelessWidget {
  final List<DriverPreset> presets;
  final ValueChanged<DriverPreset> onSelected;

  /// Live probability from the active model, so the score follows mode changes.
  final double Function(DriverInput) scoreOf;

  const _PresetBar({
    required this.presets,
    required this.onSelected,
    required this.scoreOf,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_outlined, size: 18),
                const SizedBox(width: 6),
                Text('Muat contoh cepat', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in presets)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar:
                            const Icon(Icons.person_pin_circle_outlined, size: 18),
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name.replaceFirst('Contoh: ', ''),
                                style: theme.textTheme.labelLarge),
                            Text('Skor ~${(scoreOf(p.input) * 100).toStringAsFixed(1)}%',
                                style: theme.textTheme.labelSmall),
                          ],
                        ),
                        onPressed: () => onSelected(p),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Explains the telematics block and offers file import + normalisation.
class _TelematicsHeader extends StatelessWidget {
  final String source;
  final VoidCallback onImport;
  final VoidCallback onNormalize;

  const _TelematicsHeader({
    required this.source,
    required this.onImport,
    required this.onNormalize,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sensors_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Data Telematik',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ),
                OutlinedButton.icon(
                  onPressed: onImport,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('Impor'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Fitur ini biasanya berasal dari perangkat telematik, bukan diisi '
              'manual. Muat lewat contoh di atas, impor file JSON/CSV, atau edit '
              'manual di bawah bila perlu.',
              style: theme.textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onNormalize,
                icon: const Icon(Icons.balance, size: 18),
                label: const Text('Normalisasi proporsi'),
              ),
            ),
            Row(
              children: [
                Icon(Icons.info_outline,
                    size: 15, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('Sumber: $source',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: theme.colorScheme.primary)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One collapsible section of related fields.
class _SectionCard extends StatelessWidget {
  final FeatureSection section;
  final Widget Function(String key) buildField;

  const _SectionCard({required this.section, required this.buildField});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: section.expandedByDefault,
        leading: Icon(section.icon),
        title: Text(section.title,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${section.keys.length} isian'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [for (final key in section.keys) buildField(key)],
      ),
    );
  }
}
