
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gobison/features/join_rides/join_request_controller.dart';
import 'package:gobison/features/join_rides/join_request_service.dart';

void main() {
  group('JoinRequestController', () {
    test('sets submitted request after successful offer submission', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'joinId': 1,
                'offerId': 'offer-123',
                'role': 'PASSENGER',
                'status': 'PENDING',
              }),
              201,
            ),
          ),
        ),
      );
      addTearDown(controller.dispose);

      final result = await controller.submitForOffer('offer-123');

      expect(result, isTrue);
      expect(controller.submittedJoinRequest?['joinId'], 1);
      expect(controller.submittedJoinRequest?['status'], 'PENDING');
      expect(controller.errorMessage, isNull);
      expect(controller.errorCode, isNull);
      expect(controller.isLoading, isFalse);
    });

    test('submits a ride request successfully', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response(
              '{"joinId":2,"requestId":"request-123","role":"DRIVER","status":"PENDING"}',
              201,
            ),
          ),
        ),
      );
      addTearDown(controller.dispose);

      final result = await controller.submitForRequest('request-123');

      expect(result, isTrue);
      expect(controller.submittedJoinRequest?['requestId'], 'request-123');
      expect(controller.submittedJoinRequest?['role'], 'DRIVER');
    });

    test('maps ALREADY_REQUESTED to a friendly error message', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response(
              '{"code":"ALREADY_REQUESTED"}',
              409,
            ),
          ),
        ),
      );
      addTearDown(controller.dispose);

      final result = await controller.submitForOffer('offer-123');

      expect(result, isFalse);
      expect(controller.errorCode, 'ALREADY_REQUESTED');
      expect(
        controller.errorMessage,
        'You have already asked to join this posting.',
      );
      expect(controller.submittedJoinRequest, isNull);
      expect(controller.isLoading, isFalse);
    });

    test('maps ALREADY_JOINED to a friendly error message', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response('{"code":"ALREADY_JOINED"}', 409),
          ),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForRequest('request-123');

      expect(controller.errorCode, 'ALREADY_JOINED');
      expect(controller.errorMessage, 'You are already part of this ride.');
    });

    test('maps POSTING_CLOSED to a friendly error message', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response('{"code":"POSTING_CLOSED"}', 409),
          ),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForOffer('offer-123');

      expect(controller.errorCode, 'POSTING_CLOSED');
      expect(
        controller.errorMessage,
        'This posting is no longer accepting requests.',
      );
    });

    test('maps OWN_POSTING to a friendly error message', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response('{"code":"OWN_POSTING"}', 403),
          ),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForOffer('offer-123');

      expect(controller.errorCode, 'OWN_POSTING');
      expect(controller.errorMessage, "You can't join your own posting.");
    });

    test('maps POSTING_NOT_FOUND to a friendly error message', () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response('{"code":"POSTING_NOT_FOUND"}', 404),
          ),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForRequest('request-123');

      expect(controller.errorCode, 'POSTING_NOT_FOUND');
      expect(
        controller.errorMessage,
        'This ride posting could not be found.',
      );
    });

    test('maps an unverified user response to a friendly error message',
        () async {
      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient(
            (_) async => http.Response('Email verification required', 403),
          ),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForRequest('request-123');

      expect(controller.errorMessage,
          'Make sure your email is verified before asking to join.');
    });

    test('clears previous error state when a new submission starts',
        () async {
      var callCount = 0;

      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient((_) async {
            callCount++;
            if (callCount == 1) {
              return http.Response('{"code":"POSTING_CLOSED"}', 409);
            }
            return http.Response('{"joinId":3,"status":"PENDING"}', 201);
          }),
        ),
      );
      addTearDown(controller.dispose);

      await controller.submitForOffer('offer-123');
      expect(controller.errorCode, 'POSTING_CLOSED');

      await controller.submitForOffer('offer-456');

      expect(controller.errorMessage, isNull);
      expect(controller.errorCode, isNull);
      expect(controller.submittedJoinRequest?['joinId'], 3);
    });

    test('prevents a second submission while one is in progress', () async {
      final response = Completer<http.Response>();

      final controller = JoinRequestController(
        JoinRequestService(
          client: MockClient((_) => response.future),
        ),
      );
      addTearDown(controller.dispose);

      final firstSubmission = controller.submitForOffer('offer-123');

      expect(controller.isLoading, isTrue);

      final secondResult =
          await controller.submitForRequest('request-123');

      expect(secondResult, isFalse);

      response.complete(
        http.Response('{"joinId":4,"status":"PENDING"}', 201),
      );

      final firstResult = await firstSubmission;

      expect(firstResult, isTrue);
      expect(controller.isLoading, isFalse);
      expect(controller.submittedJoinRequest?['joinId'], 4);
    });
  });
}
