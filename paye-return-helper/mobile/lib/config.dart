// 10.0.2.2 maps to the host machine's localhost from inside an Android emulator.
// Override for a physical phone via: flutter run --dart-define=API_BASE_URL=http://<LAN_IP>:8000
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);
