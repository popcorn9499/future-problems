
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gobison/core/network/api_config.dart';
import 'package:gobison/features/join_rides/join_request_service.dart';

void main() {
  group('JoinRequestService', () {
    test('submits a join request for an offer using the join-offers endpoint',
        () async {
      final service = JoinRequestService(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url,
            Uri.parse(
              '${ApiConfig.baseUrl}/api/v1/rides/offers/offer-123/join-offers',
            ),
          );

          return http.Response(
            jsonEncode({
              'joinId': 1,
              'offerId': 'offer-123',
              'requestId': null,
              'role': 'PASSENGER',
              'status': 'PENDING',
            }),
            201,
          );
        }),
      );

      final result = await service.submitForOffer('offer-123');

      expect(result['joinId'], 1);
      expect(result['offerId'], 'offer-123');
      expect(result['role'], 'PASSENGER');
      expect(result['status'], 'PENDING');
    });

    test('submits a join request for a ride request using join-requests endpoint',
        () async {
      final service = JoinRequestService(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url,
            Uri.parse(
              '${ApiConfig.baseUrl}/api/v1/rides/requests/request-123/join-requests',
            ),
          );

          return http.Response(
            jsonEncode({
              'joinId': 2,
              'offerId': null,
              'requestId': 'request-123',
              'role': 'DRIVER',
              'status': 'PENDING',
            }),
            201,
          );
        }),
      );

      final result = await service.submitForRequest('request-123');

      expect(result['joinId'], 2);
      expect(result['requestId'], 'request-123');
      expect(result['role'], 'DRIVER');
      expect(result['status'], 'PENDING');
    });

    test('accepts a 200 response as successful', () async {
      final service = JoinRequestService(
        client: MockClient(
          (_) async => http.Response(
            '{"joinId":3,"status":"PENDING"}',
            200,
          ),
        ),
      );

      final result = await service.submitForOffer('offer-123');

      expect(result['joinId'], 3);
    });

    test('throws JoinRequestException with backend error code', () async {
      final service = JoinRequestService(
        client: MockClient(
          (_) async => http.Response(
            '{"code":"ALREADY_REQUESTED"}',
            409,
          ),
        ),
      );

      await expectLater(
        service.submitForOffer('offer-123'),
        throwsA(
          isA<JoinRequestException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having((error) => error.code, 'code', 'ALREADY_REQUESTED'),
        ),
      );
    });

    test('handles an error response that is not JSON', () async {
      final service = JoinRequestService(
        client: MockClient(
          (_) async => http.Response('Server unavailable', 500),
        ),
      );

      await expectLater(
        service.submitForRequest('request-123'),
        throwsA(
          isA<JoinRequestException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having((error) => error.code, 'code', isNull),
        ),
      );
    });

    test('encodes posting IDs in the endpoint path', () async {
      final service = JoinRequestService(
        client: MockClient((request) async {
          expect(
            request.url.path,
            '/api/v1/rides/offers/offer%2F123/join-offers',
          );
          return http.Response('{"status":"PENDING"}', 201);
        }),
      );

      await service.submitForOffer('offer/123');
    });
  });
}
