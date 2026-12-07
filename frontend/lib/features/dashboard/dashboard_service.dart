import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/network/auth_client.dart';
import '../../core/network/api_config.dart';

class RideReportTarget {
  const RideReportTarget(this.email, {required this.isDriver});

  final String email;
  final bool isDriver;

  String get emailField => isDriver ? 'driverEmail' : 'passengerEmail';
  String get role => isDriver ? 'driver' : 'passenger';
}

typedef RideReportDates = ({
  DateTime firstDate,
  DateTime lastDate,
  Set<String> weekdays,
});

typedef RideReportSubmission = ({
  String listingId,
  RideReportTarget target,
  DateTime rideDate,
  String category,
  String description,
  bool incidentConfirmed,
  String requestId,
});

class DashboardService {
  final http.Client _client;

  DashboardService({http.Client? client})
    : _client = client ?? createAuthClient();

  /// Fetches every ride agreement the logged-in user is part of.
  /// The user is identified by the session cookie, so no user id is sent.
  Future<List<Map<String, dynamic>>> fetchAgreements() async {
    

    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/dashboard/agreements');

    final response = await _client.get(
      uri,
      headers: {'Accept': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    }

    throw Exception(
      'Loading ride agreements failed (${response.statusCode}): '
      '${response.body}',
    );
  }

  Future<void> leaveArrangement(String agreementId) async {
    final id = Uri.encodeComponent(agreementId);
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/dashboard/agreements/$id/membership',
    );
    final response = await _client.delete(uri);
    if (response.statusCode != 204) {
      throw http.ClientException(
        'Leaving the ride arrangement failed (${response.statusCode}).',
        uri,
      );
    }
  }

  Future<RideReportDates?> getReportDates({
    required String agreementId,
    required String listingId,
    required RideReportTarget target,
  }) async {
    final id = Uri.encodeComponent(agreementId);
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/dashboard/agreements/$id/report-dates',
    ).replace(queryParameters: {
      'listingId': listingId,
      target.emailField: target.email,
    });
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw http.ClientException(
        'Loading report dates failed (${response.statusCode}).',
        uri,
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final first = data['firstDate'] as String?;
    final last = data['lastDate'] as String?;
    if (first == null || last == null) return null;
    return (
      firstDate: DateTime.parse(first),
      lastDate: DateTime.parse(last),
      weekdays: (data['weekdays'] as List<dynamic>).cast<String>().toSet(),
    );
  }

  Future<void> submitRideReport(
    String agreementId,
    RideReportSubmission report,
  ) async {
    final id = Uri.encodeComponent(agreementId);
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/dashboard/agreements/$id/reports',
    );
    final response = await _client.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'listingId': report.listingId,
        report.target.emailField: report.target.email,
        'rideDate': report.rideDate.toIso8601String().split('T').first,
        'category': report.category,
        'description': report.description.trim(),
        'incidentConfirmed': report.incidentConfirmed,
        'requestId': report.requestId,
      }),
    );
    if (response.statusCode != 201) {
      throw http.ClientException(
        'Submitting ride report failed (${response.statusCode}).',
        uri,
      );
    }
  }
}
