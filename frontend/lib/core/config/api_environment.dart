/// The backend base URL. Override per build with
/// `--dart-define=VELAR_API_BASE_URL=http://10.0.2.2:8000/` (Android emulator)
/// or your LAN address for a device.
const apiBaseUrl = String.fromEnvironment(
  'VELAR_API_BASE_URL',
  defaultValue: 'https://velar.deploy.lokeshrc.me/',
);
