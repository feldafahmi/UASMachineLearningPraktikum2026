import 'package:flutter/material.dart';

import '../models/app_mode.dart';
import '../models/driver_preset.dart';
import '../models/performance.dart';
import 'dataset_screen.dart';
import 'home_screen.dart';
import 'model_screen.dart';

/// Two-tab shell: Prediksi (the form) and Model (performance). An [IndexedStack]
/// keeps each tab's state alive when switching, so form input is never lost.
class RootScaffold extends StatefulWidget {
  final List<AppMode> modes;
  final List<DriverPreset> presets;
  final Performance performance;

  const RootScaffold({
    super.key,
    required this.modes,
    required this.presets,
    required this.performance,
  });

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(modes: widget.modes, presets: widget.presets),
          ModelScreen(performance: widget.performance),
          DatasetScreen(performance: widget.performance),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Prediksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Model',
          ),
          NavigationDestination(
            icon: Icon(Icons.dataset_outlined),
            selectedIcon: Icon(Icons.dataset),
            label: 'Dataset',
          ),
        ],
      ),
    );
  }
}
