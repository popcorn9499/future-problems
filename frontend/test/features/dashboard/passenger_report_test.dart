import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/core/models/user.dart';
import 'package:gobison/features/dashboard/dashboard_service.dart';
import 'package:gobison/features/dashboard/presentation/dashboard_page.dart';
import 'package:gobison/features/profile/profile_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fake_join_request_service.dart';

const driver = 'driver@myumanitoba.ca';
const passenger = 'passenger@myumanitoba.ca';
const returnLeg = 'eb063bb5-d8ca-4433-a07d-81dcb874e6b6';

Map<String, dynamic> leg({
  required String listingId,
  bool returning = false,
  int? agreementId = 41,
}) => {
  'id': agreementId,
  'listingId': listingId,
  'listingType': 'REQUEST',
  'roundTripId': 'round-trip',
  'rideType': returning ? 'DEPARTURE' : 'ARRIVAL',
  'origin': returning ? 'Campus' : 'Pembina',
  'destination': returning ? 'Pembina' : 'Campus',
  'arrivalTime': returning ? null : '08:30',
  'departureTime': returning ? '16:00' : null,
  'daysOfWeek': [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ],
  'drivers': [
    {'id': driver, 'firstName': 'Lee', 'lastName': 'Driver'},
  ],
  'passengers': [
    {'id': passenger, 'firstName': 'Sam', 'lastName': 'Rider'},
  ],
  'status': 'OPEN',
  'createdByCurrentUser': false,
};

Future<void> openReview(
  WidgetTester tester, {
  required String signedInAs,
  required String member,
  required List<Map<String, dynamic>> agreements,
  required List<http.Request> reports,
  http.Response? reviewResponse,
  bool enterReview = true,
  http.Response Function()? loadDates,
  int? reportStatus,
}) async {
  await tester.binding.setSurfaceSize(const Size(1050, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final client = MockClient((request) async {
    if (request.method == 'GET') {
      if (request.url.path == '/api/v1/dashboard/agreements') {
        return http.Response(jsonEncode(agreements), 200);
      }
      if (request.url.path == '/api/v1/dashboard/agreements/41/report-dates') {
        expect(request.url.queryParameters, {
          'listingId': returnLeg,
          if (signedInAs == passenger) 'driverEmail': driver else 'passengerEmail': passenger,
        });
        return loadDates?.call() ??
            http.Response(
              '{"firstDate":"2024-01-08","lastDate":"2024-01-17","weekdays":["MONDAY","WEDNESDAY"]}',
              200,
            );
      }
      if (request.url.path.endsWith('/profile')) {
        return http.Response(
          jsonEncode({'firstName': member.split(' ').first}),
          200,
        );
      }
      if (request.url.path.endsWith('/reviews')) {
        return reviewResponse ?? http.Response('{"canReview":true}', 200);
      }
    }
    if (request.method == 'POST' && request.url.path.endsWith('/reports')) {
      reports.add(request);
      return http.Response(
        '',
        reportStatus ?? (reports.length == 1 ? 503 : 201),
      );
    }
    fail('Unexpected request: ${request.method} ${request.url.path}');
  });
  addTearDown(client.close);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DashboardPage(
          user: User(id: signedInAs, firstName: 'Member', email: signedInAs),
          dashboardService: DashboardService(client: client),
          profileService: ProfileService(client: client),
          joinRequestService: FakeJoinRequestService(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, find.text(member).last);
  if (enterReview) await tap(tester, find.text('Leave a review'));
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'driver reports a passenger from the selected return-leg review',
    (tester) async {
      final reports = <http.Request>[];
      await openReview(
        tester,
        signedInAs: driver,
        member: 'Sam Rider',
        reports: reports,
        agreements: [
          leg(listingId: 'a7247296-92c1-4be2-bcd2-49c576288a41'),
          leg(listingId: returnLeg, returning: true),
        ],
      );
      await tester.enterText(find.byType(TextField), 'Review draft');
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Report passenger'),
        ),
      );
      expect(find.text('Report Sam Rider'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, 'Submit report');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);

      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.text('No-show').last);
      await tap(tester, find.text('Choose ride date'));
      final calendar = find.byType(CalendarDatePicker);
      final picker = tester.widget<CalendarDatePicker>(calendar);
      final date = picker.lastDate;
      expect(picker.firstDate, DateTime(2024, 1, 8));
      expect(date, DateTime(2024, 1, 17));
      expect(picker.selectableDayPredicate!(DateTime(2024, 1, 9)), isFalse);
      expect(picker.selectableDayPredicate!(DateTime(2024, 1, 10)), isTrue);
      await tap(
        tester,
        find.descendant(of: calendar, matching: find.text('${date.day}')),
      );
      await tap(tester, find.text('OK'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(tester, find.byType(CheckboxListTile));
      await tap(tester, submit);

      expect(
        find.text('Could not confirm submission. Please try again.'),
        findsOneWidget,
      );
      final first = reports.single;
      expect(first.url.path, '/api/v1/dashboard/agreements/41/reports');
      final body = jsonDecode(first.body) as Map<String, dynamic>;
      expect(body['requestId'], matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(body, {
        'passengerEmail': passenger,
        'listingId': returnLeg,
        'rideDate': date.toIso8601String().split('T').first,
        'category': 'NO_SHOW',
        'description': '',
        'incidentConfirmed': true,
        'requestId': body['requestId'],
      });

      await tap(tester, submit);
      expect(reports, hasLength(2));
      expect(jsonDecode(reports.last.body), body);
      expect(find.text('Report submitted.'), findsOneWidget);
      expect(find.text('Review draft'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'ride dates can be retried and an empty range prevents submission',
    (tester) async {
      var calls = 0;
      await openReview(
        tester,
        signedInAs: driver,
        member: 'Sam Rider',
        reports: [],
        agreements: [leg(listingId: returnLeg)],
        loadDates: () => ++calls == 1
            ? http.Response('', 503)
            : http.Response(
                '{"firstDate":null,"lastDate":null,"weekdays":[]}',
                200,
              ),
      );
      await tap(
        tester,
        find.widgetWithText(TextButton, 'Report passenger').hitTestable(),
      );
      final retry = find.text('Could not load ride dates. Tap to retry.');
      expect(retry, findsOneWidget);
      await tap(tester, retry);
      expect(calls, 2);
      expect(
        find.text('There are no eligible ride dates for this passenger.'),
        findsOneWidget,
      );
      expect(find.text('Choose ride date'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Submit report'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('reloads eligible dates if the selected ride is rejected', (
    tester,
  ) async {
    var calls = 0;
    final reports = <http.Request>[];
    await openReview(
      tester,
      signedInAs: driver,
      member: 'Sam Rider',
      reports: reports,
      agreements: [leg(listingId: returnLeg)],
      reportStatus: 400,
      loadDates: () => http.Response(
        ++calls == 1
            ? '{"firstDate":"2024-01-08","lastDate":"2024-01-08","weekdays":["MONDAY"]}'
            : '{"firstDate":null,"lastDate":null,"weekdays":[]}',
        200,
      ),
    );
    await tap(
      tester,
      find.widgetWithText(TextButton, 'Report passenger').hitTestable(),
    );
    await tap(tester, find.text('Choose ride date'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byType(DropdownButtonFormField<String>));
    await tap(tester, find.text('No-show').last);
    await tap(tester, find.byType(CheckboxListTile));
    final submit = find.widgetWithText(FilledButton, 'Submit report');
    await tap(tester, submit);
    expect(reports, hasLength(1));
    expect(calls, 2);
    expect(
      find.text('There are no eligible ride dates for this passenger.'),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
  });

  for (final scenario in [
    (status: 200, name: 'reviews are disabled'),
    (status: 503, name: 'ratings fail to load'),
  ]) {
    testWidgets('driver can report from profile when ${scenario.name}', (
      tester,
    ) async {
      final reports = <http.Request>[];
      await openReview(
        tester,
        signedInAs: driver,
        member: 'Sam Rider',
        agreements: [leg(listingId: returnLeg)],
        reports: reports,
        reviewResponse: http.Response('{"canReview":false}', scenario.status),
        enterReview: false,
      );

      expect(find.text('Leave a review'), findsNothing);
      await tap(tester, find.text('Report passenger'));
      expect(find.text('Report Sam Rider'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(find.text('Report passenger'), findsOneWidget);
      expect(reports, isEmpty);
    });
  }

  testWidgets('passenger reports their driver for unsafe driving', (tester) async {
    final reports = <http.Request>[];
    await openReview(
      tester,
      signedInAs: passenger,
      member: 'Lee Driver',
      agreements: [leg(listingId: returnLeg)],
      reports: reports,
      reportStatus: 201,
      enterReview: false,
    );

    expect(find.text('Report passenger'), findsNothing);
    await tap(tester, find.text('Report driver'));
    expect(find.text('Report Lee Driver'), findsOneWidget);
    await tap(tester, find.text('Choose ride date'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byType(DropdownButtonFormField<String>));
    await tap(tester, find.text('Unsafe driving').last);
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, find.widgetWithText(FilledButton, 'Submit report'));

    final request = reports.single;
    expect(request.url.path, '/api/v1/dashboard/agreements/41/reports');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body['driverEmail'], driver);
    expect(body.containsKey('passengerEmail'), isFalse);
    expect(body['listingId'], returnLeg);
    expect(body['rideDate'], '2024-01-17');
    expect(body['category'], 'UNSAFE_DRIVING');
    expect(body['incidentConfirmed'], isTrue);
    expect(find.text('Report submitted.'), findsOneWidget);
  });

  for (final scenario in [
    (
      name: 'user outside the agreement',
      user: 'outside@myumanitoba.ca',
      member: 'Sam Rider',
      id: 41,
    ),
    (
      name: 'posting without an agreement',
      user: driver,
      member: 'Sam Rider',
      id: null,
    ),
  ]) {
    testWidgets('hides passenger reporting for a ${scenario.name}', (
      tester,
    ) async {
      final reports = <http.Request>[];
      await openReview(
        tester,
        signedInAs: scenario.user,
        member: scenario.member,
        reports: reports,
        agreements: [leg(listingId: returnLeg, agreementId: scenario.id)],
        enterReview: false,
      );
      expect(find.text('Report passenger'), findsNothing);
      await tap(tester, find.text('Leave a review'));
      expect(find.text('How was your ride together?'), findsOneWidget);
      expect(find.text('Report passenger'), findsNothing);
      expect(reports, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
