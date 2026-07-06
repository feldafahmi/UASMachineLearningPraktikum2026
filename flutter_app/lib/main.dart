import 'package:flutter/material.dart';

import 'data/mode_repository.dart';
import 'data/performance_repository.dart';
import 'data/preset_repository.dart';
import 'models/app_mode.dart';
import 'models/driver_preset.dart';
import 'models/performance.dart';
import 'theme.dart';
import 'ui/root_scaffold.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DriverRiskApp());
}

class DriverRiskApp extends StatelessWidget {
  const DriverRiskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Klasifikasi Risiko Klaim Pengemudi',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const _Bootstrap(),
    );
  }
}

/// Bundle of everything the app needs, loaded once at startup.
class _AppData {
  final List<AppMode> modes;
  final List<DriverPreset> presets;
  final Performance performance;
  const _AppData(this.modes, this.presets, this.performance);
}

/// Loads the deployment modes + presets once. Shows a spinner while loading and
/// a readable error if an asset is missing.
class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  late final Future<_AppData> _future = _load();

  Future<_AppData> _load() async {
    final modes = await ModeRepository.load();
    final presets = await PresetRepository.load();
    final performance = await PerformanceRepository.load();
    return _AppData(modes, presets, performance);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AppData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Gagal memuat model:\n${snapshot.error}',
                    textAlign: TextAlign.center),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data!;
        return RootScaffold(
          modes: data.modes,
          presets: data.presets,
          performance: data.performance,
        );
      },
    );
  }
}
