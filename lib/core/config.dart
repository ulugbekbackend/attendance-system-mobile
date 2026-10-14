/// Build vaqtida beriladi: `flutter run --dart-define=BASE_URL=http://192.168.1.10:8000`.
const String baseUrl = String.fromEnvironment('BASE_URL', defaultValue: 'http://10.0.2.2:8000');

const String apiPrefix = '/api/v1';
