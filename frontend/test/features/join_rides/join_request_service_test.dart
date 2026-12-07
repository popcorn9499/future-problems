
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

   test('fetches the owner\'s pending requests', () async {
      final service = JoinRequestService(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(
            request.url,
            Uri.parse('${ApiConfig.baseUrl}/api/v1/rides/join-requests/pending'),
          );
          return http.Response(
            jsonEncode([
              {
                'joinId': 7,
                'offerId': 'offer-1',
                'requestId': null,
                'userEmail': 'sam@myumanitoba.ca',
                'role': 'PASSENGER',
                'status': 'PENDING',
                'createdAt': '2026-11-28T12:00:00Z',
              },
              {
                'joinId': 8,
                'offerId': null,
                'requestId': 'request-1',
                'userEmail': 'dana@myumanitoba.ca',
                'role': 'DRIVER',
                'status': 'PENDING',
                'createdAt': '2026-11-28T13:00:00Z',
              },
            ]),
            200,
          );
        }),
      );
 
      final result = await service.fetchPendingForOwner();
 
      expect(result.map((r) => r.joinId), [7, 8]);
      expect(result.first.offerId, 'offer-1');
      expect(result.first.requestId, isNull);
      expect(result.first.userEmail, 'sam@myumanitoba.ca');
      expect(result.last.requestId, 'request-1');
      expect(result.last.role, 'DRIVER');
      expect(result.last.createdAt, DateTime.utc(2026, 11, 28, 13));
    });
 
    test('returns an empty list when nobody has asked', () async {
      final service = JoinRequestService(
        client: MockClient((_) async => http.Response('[]', 200)),
      );
 
      expect(await service.fetchPendingForOwner(), isEmpty);
    });
 
    test('fetching pending requests throws with the backend code on failure',
        () async {
      final service = JoinRequestService(
        client: MockClient((_) async => http.Response('', 401)),
      );
 
      await expectLater(
        service.fetchPendingForOwner(),
        throwsA(
          isA<JoinRequestException>()
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });
 
    for (final action in ['accept', 'reject']) {
      test('$action posts to the $action endpoint for that join id', () async {
        late http.Request sent;
        final service = JoinRequestService(
          client: MockClient((request) async {
            sent = request;
            return http.Response('{"joinId":5,"status":"ACCEPTED"}', 200);
          }),
        );
 
        if (action == 'accept') {
          await service.accept(5);
        } else {
          await service.reject(5);
        }
 
        expect(sent.method, 'POST');
        expect(
          sent.url,
          Uri.parse('${ApiConfig.baseUrl}/api/v1/rides/join-requests/5/$action'),
        );
      });
 
      test('$action surfaces the reason code from a 409', () async {
        final service = JoinRequestService(
          client: MockClient(
            (_) async => http.Response('{"code":"POSTING_FULL"}', 409),
          ),
        );
 
        final call = action == 'accept' ? service.accept(5) : service.reject(5);
 
        await expectLater(
          call,
          throwsA(
            isA<JoinRequestException>()
                .having((e) => e.statusCode, 'statusCode', 409)
                .having((e) => e.code, 'code', 'POSTING_FULL'),
          ),
        );
      });
    }
 
    test('accept also treats a 204 as success', () async {
      final service = JoinRequestService(
        client: MockClient((_) async => http.Response('', 204)),
      );
 
      await service.accept(5); // completes without throwing
    });
 
    test('accept with a non-JSON error body still throws, with no code',
        () async {
      final service = JoinRequestService(
        client: MockClient((_) async => http.Response('Bad gateway', 502)),
      );
 
      await expectLater(
        service.accept(5),
        throwsA(
          isA<JoinRequestException>()
              .having((e) => e.statusCode, 'statusCode', 502)
              .having((e) => e.code, 'code', isNull),
        ),
      );
    });
}
