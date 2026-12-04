import 'package:dio/dio.dart';

/// Thin REST client for the NUVIA backend (Express.js + MariaDB, FastAPI for AI).
///
/// Every screen currently reads mock data through the providers in
/// `providers.dart`. When the backend is ready, set [useMockData] to false and
/// fill in the provider bodies with these calls.
const bool useMockData = true;

class ApiClient {
  ApiClient({String baseUrl = 'http://10.0.2.2:3000/api'})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          headers: {'Content-Type': 'application/json'},
        ));

  final Dio _dio;

  /// WebSocket URL for live mattress readings (one JSON packet per second).
  static const liveSocketUrl = 'ws://10.0.2.2:3000/live';

  void setToken(String token) => _dio.options.headers['Authorization'] = 'Bearer $token';

  // ── Module 1: Authentication & devices
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await _dio.post('/auth/login', data: {'email': email, 'password': password});
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> body) async {
    final res = await _dio.post('/auth/register', data: body);
    return res.data as Map<String, dynamic>;
  }

  Future<void> forgotPassword(String email) => _dio.post('/auth/forgot', data: {'email': email});

  Future<Map<String, dynamic>> pairDevice(String serial, String ssid, String wifiPassword) async {
    final res = await _dio.post('/devices/pair', data: {'serial': serial, 'ssid': ssid, 'password': wifiPassword});
    return res.data as Map<String, dynamic>;
  }

  // ── Module 3: History
  Future<List<dynamic>> sleepSessions({int days = 30}) async {
    final res = await _dio.get('/sessions', queryParameters: {'days': days});
    return res.data as List<dynamic>;
  }

  /// Sends a sleep report to the user's doctor. [body] comes from
  /// `reportRequestBody` in shared_reports.dart.
  Future<Map<String, dynamic>> sendReport(Map<String, Object?> body) async {
    final res = await _dio.post('/reports', data: body);
    return (res.data as Map<String, dynamic>?) ?? const {};
  }

  // ── Module 4: Modes
  Future<void> saveMode(String modeId, Map<String, dynamic> prefs) =>
      _dio.put('/users/me/mode', data: {'mode': modeId, ...prefs});

  // ── Module 5: AI & Guardians
  Future<List<dynamic>> alerts() async => (await _dio.get('/alerts')).data as List<dynamic>;
  Future<Map<String, dynamic>> insights() async => (await _dio.get('/ai/insights')).data as Map<String, dynamic>;
}
