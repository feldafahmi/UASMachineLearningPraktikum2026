import 'driver_input.dart';

/// A ready-made example driver the user can load with one tap, so the form is
/// demonstrable without manual entry. The displayed score is computed live from
/// the active model (not stored) so it stays correct across mode switches.
class DriverPreset {
  final String name;
  final DriverInput input;

  const DriverPreset({required this.name, required this.input});
}
