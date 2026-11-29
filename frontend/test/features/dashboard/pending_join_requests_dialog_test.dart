import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gobison/core/models/ride_agreement.dart';
import 'package:gobison/features/dashboard/dashboard_controller.dart';
import 'package:gobison/features/dashboard/dashboard_service.dart';
import 'package:gobison/features/dashboard/presentation/pending_join_requests_dialog.dart';
import 'package:gobison/features/join_rides/join_request_service.dart';

import '../dashboard/fake_join_request_service.dart';

void main() {
  late FakeJoinRequestService joins;
  late DashboardController controller;

  // The dialog only needs the posting it is showing requests for.
  final offer = RideAgreement.fromJson({
    'id': null,
    'listingId': 'offer-1',
    'listingType': 'OFFER',
    'roundTripId': null,
    'rideType': 'ARRIVAL',
    'origin': 'Steinbach',
    'destination': 'University of Manitoba',
    'arrivalTime': '08:30:00',
    'departureTime': null,
    'daysOfWeek': ['MONDAY'],
    'status': 'OPEN',
    'createdByCurrentUser': true,
    'drivers': [
      {'id': 'me@myumanitoba.ca', 'firstName': 'Me', 'lastName': 'Owner'},
    ],
    'passengers': [],
  });

  setUp(() {
    joins = FakeJoinRequestService();
    controller = DashboardController(
      DashboardService(
        client: MockClient((_) async => http.Response('[]', 200)),
      ),
      joinRequestService: joins,
    );
  });

  tearDown(() => controller.dispose());

  Future<void> pumpDialog(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PendingJoinRequestsDialog(
            controller: controller,
            agreements: [offer],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('lists each request with its email, role and both buttons',
      (tester) async {
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1', userEmail: 'sam@myumanitoba.ca'),
    ];

    await pumpDialog(tester);

    expect(find.text('Pending join requests'), findsOneWidget);
    expect(find.text('sam@myumanitoba.ca'), findsOneWidget);
    expect(find.text('passenger'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });

  testWidgets('only shows requests for the posting it was opened for',
      (tester) async {
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1', userEmail: 'mine@myumanitoba.ca'),
      pendingRequest(joinId: 2, offerId: 'other-offer', userEmail: 'other@myumanitoba.ca'),
    ];

    await pumpDialog(tester);

    expect(find.text('mine@myumanitoba.ca'), findsOneWidget);
    expect(find.text('other@myumanitoba.ca'), findsNothing);
  });

  testWidgets('says so when there are no requests', (tester) async {
    await pumpDialog(tester);

    expect(
      find.text('There are no pending join requests for this ride.'),
      findsOneWidget,
    );
  });

  testWidgets('Accept sends that request id and removes it once reloaded',
      (tester) async {
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1', userEmail: 'first@myumanitoba.ca'),
      pendingRequest(joinId: 2, offerId: 'offer-1', userEmail: 'second@myumanitoba.ca'),
    ];
    // After the accept, the server no longer lists the first one.
    joins.onFetchPending = () async => [
          pendingRequest(joinId: 2, offerId: 'offer-1', userEmail: 'second@myumanitoba.ca'),
        ];
    await pumpDialog(tester);

    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();

    expect(joins.accepted, [1]);
    expect(find.text('first@myumanitoba.ca'), findsNothing);
    expect(find.text('second@myumanitoba.ca'), findsOneWidget);
  });

  testWidgets('Decline sends that request id', (tester) async {
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 4, offerId: 'offer-1'),
    ];
    await pumpDialog(tester);

    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();

    expect(joins.rejected, [4]);
    expect(joins.accepted, isEmpty);
  });

  testWidgets('both buttons are disabled while a request is being processed',
      (tester) async {
    final pending = Completer<void>();
    joins.onAccept = (_) => pending.future;
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1'),
    ];
    await pumpDialog(tester);

    await tester.tap(find.text('Accept'));
    await tester.pump();

    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    pending.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('tells the owner when the ride is already full', (tester) async {
    joins.onAccept = (_) async => throw JoinRequestException(
          409,
          '{"code":"POSTING_FULL"}',
          code: 'POSTING_FULL',
        );
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1'),
    ];
    await pumpDialog(tester);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no seats left'), findsOneWidget);
  });

  testWidgets('shows a generic message when accepting fails for another reason',
      (tester) async {
    joins.onAccept = (_) async => throw Exception('offline');
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1'),
    ];
    await pumpDialog(tester);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Unable to accept this request'), findsOneWidget);
    // the buttons come back so they can try again
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('shows a generic message when declining fails', (tester) async {
    joins.onReject = (_) async => throw Exception('offline');
    controller.pendingJoinRequests = [
      pendingRequest(joinId: 1, offerId: 'offer-1'),
    ];
    await pumpDialog(tester);

    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Unable to decline this request'), findsOneWidget);
  });
}