import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/network/api_config.dart';
import '../../core/network/auth_client.dart';

class JoinRequestException implements Exception {
  JoinRequestException(this.statusCode, this.body, {this.code});

  final int statusCode;
  final String body;

  /// Reason code from the backend, e.g. ALREADY_REQUESTED.
  final String? code;

  @override
  String toString() => 'Submitting join request failed ($statusCode): $body';
}

class JoinRequestService {
  JoinRequestService({http.Client? client})
    : _client = client ?? createAuthClient();

  final http.Client _client;

  Future<Map<String, dynamic>> submitForOffer(String offerId) {
    return _post(
      '/api/v1/rides/offers/${Uri.encodeComponent(offerId)}/join-offers',
    );
  }

  Future<Map<String, dynamic>> submitForRequest(String requestId) {
    return _post(
      '/api/v1/rides/requests/${Uri.encodeComponent(requestId)}/join-requests',
    );
  }

  Future<Map<String, dynamic>> _post(String path) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }

    String? code;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['code'] is String) {
        code = decoded['code'] as String;
      }
    } catch (_) {
      // Body wasn't JSON; fall back to the status code alone.
    }

    throw JoinRequestException(response.statusCode, response.body, code: code);
  }
}