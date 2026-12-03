
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/network/api_config.dart';
import '../../core/network/auth_client.dart';
import 'pending_join_request.dart';

class JoinRequestException implements Exception {
  JoinRequestException(this.statusCode, this.body, {this.code});

  final int statusCode;
  final String body;
  final String? code;

  @override
  String toString() => 'Join request operation failed ($statusCode): $body';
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

  Future<List<PendingJoinRequest>> fetchPendingForOwner() async {
    final response = await _client.get(
      Uri.parse(
        '${ApiConfig.baseUrl}/api/v1/rides/join-requests/pending',
      ),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes))
          as List<dynamic>;

      return decoded
          .map(
            (item) => PendingJoinRequest.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    }

    throw _createException(response);
  }

  Future<void> accept(int joinId) {
    return _postAction(
      '/api/v1/rides/join-requests/$joinId/accept',
    );
  }

  Future<void> reject(int joinId) {
    return _postAction(
      '/api/v1/rides/join-requests/$joinId/reject',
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

    throw _createException(response);
  }

  Future<void> _postAction(String path) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return;
    }

    throw _createException(response);
  }

  Future<void> cancelForOffer(String offerId) => _delete(
      '/api/v1/rides/offers/${Uri.encodeComponent(offerId)}/join-offers',
    );

  Future<void> cancelForRequest(String requestId) => _delete(
        '/api/v1/rides/requests/${Uri.encodeComponent(requestId)}/join-requests',
      );

  Future<void> _delete(String path) async {
    final response = await _client.delete(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode == 200 || response.statusCode == 204) return;

    throw _createException(response);
  }

  JoinRequestException _createException(http.Response response) {
    String? code;

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['code'] is String) {
        code = decoded['code'] as String;
      }
    } catch (_) {
      // The response body wasn't JSON.
    }

    return JoinRequestException(
      response.statusCode,
      response.body,
      code: code,
    );
  }
}
