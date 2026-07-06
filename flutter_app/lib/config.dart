/// Base URL of the Flask backend used in Cloud mode.
///
/// Defaults to the deployed cPanel API so Cloud mode works out of the box.
/// Override for local testing against a dev server:
///   flutter run --dart-define=BACKEND_URL=http://10.0.2.2:5000
/// (10.0.2.2 is how the Android emulator reaches the host machine.)
const String backendBaseUrl = String.fromEnvironment(
  'BACKEND_URL',
  defaultValue: 'https://uas-ml.si-project.my.id',
);
