import 'package:app/core/network/api_client.dart';
import 'dart:developer' as developer;

class AdminRepository {
  final ApiClient _apiClient;

  AdminRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  /// Get platform-wide statistics for the admin dashboard.
  /// Throws on failure so callers render an explicit retry state instead of fake zeros.
  Future<Map<String, dynamic>> getPlatformStats() async {
    try {
      final response = await _apiClient.dio.get('/admin/stats');
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      throw Exception('Unexpected response (${response.statusCode}) loading admin stats');
    } catch (e) {
      developer.log('⚠️ Failed to fetch admin stats: $e', name: 'AdminRepository');
      rethrow;
    }
  }
}
