
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/network/api_config.dart';
import '../../core/network/auth_client.dart';

class JoinRequestService {
  JoinRequestService({http.Client? client})
    : _client = client ?? createAuthClient();

  final http.Client _client;

  Future<Map<String, dynamic>> submitForOffer(String offerId) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/rides/offers/'
      '${Uri.encodeComponent(offerId)}/join-offers',
    );

    final response = await _client.post(
      uri,
      headers: {'Accept': 'application/json'},
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }

    throw Exception(
      'Submitting join request failed '
      '(${response.statusCode}): ${response.body}',
    );
  }

  Future<Map<String, dynamic>> submitForRequest(String requestId) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/rides/requests/'
      '${Uri.encodeComponent(requestId)}/join-requests',
    );

    final response = await _client.post(
      uri,
      headers: {'Accept': 'application/json'},
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }

    throw Exception(
      'Submitting join request failed '
      '(${response.statusCode}): ${response.body}',
    );
  }
}
