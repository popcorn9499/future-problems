import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/core/models/user.dart';
import 'package:gobison/features/map/presentation/map_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Covers the filter bar, ride sheet and page paths that
/// map_page_test.dart doesn't reach.
void main() {
  const testUser = User(
    id: 'usr_test',
    firstName: 'Test',
    lastName: 'User',
    email: 'testuser@myumanitoba.ca',
    verified: true,
  );
  const location = '"location":{"latitude":49.8951,"longitude":-97.1384}';

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> pumpMapPage(
    WidgetTester tester, {
    Future<http.Response> Function(http.Request)? respond,
  }) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: CarpoolMultiSourceMapPage(user: testUser)),
        );
        await settle(tester);
      },
      () => MockClient((request) async {
        if (!request.url.path.startsWith('/api/v1/rides/')) {
          return http.Response('', 404);
        }
        return respond == null ? http.Response('{}', 200) : respond(request);
      }),
    );
  }

  /// Serves [offers] (a JSON list body) and records each ride list query.
  Future<List<Map<String, String>>> pumpWithOffers(
    WidgetTester tester, [
    String offers = '[]',
  ]) async {
    final queries = <Map<String, String>>[];
    await pumpMapPage(
      tester,
      respond: (request) async {
        queries.add(request.url.queryParameters);
        return request.url.path.endsWith('/offers')
            ? http.Response('{"offers":$offers}', 200)
            : http.Response('{}', 200);
      },
    );
    return queries;
  }

  List<Marker> markers(WidgetTester tester) =>
      tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;

  Future<void> openFirstMarker(WidgetTester tester) async {
    await tester.tap(find.byWidget(markers(tester).first.child));
    await settle(tester);
  }

  Finder chipFor(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

  group('MapFilterBar', () {
    testWidgets('the clear icon empties the city and reloads', (tester) async {
      final queries = await pumpWithOffers(tester);

      await tester.enterText(find.byType(TextField), 'Winnipeg');
      await settle(tester);
      expect(queries.last['city'], 'Winnipeg');
      expect(find.text('Clear Filters'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byIcon(Icons.clear),
        ),
      );
      await settle(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(queries.last.containsKey('city'), isFalse);
      expect(find.text('Clear Filters'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byIcon(Icons.clear),
        ),
        findsNothing,
      );
    });

    testWidgets('submitting the city loads without waiting', (tester) async {
      final queries = await pumpWithOffers(tester);
      final before = queries.length;

      await tester.enterText(find.byType(TextField), 'Brandon');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 50));

      expect(queries.length, greaterThan(before));
      expect(queries.last['city'], 'Brandon');
      await settle(tester);
    });

    testWidgets('Clear Filters also empties the city field', (tester) async {
      await pumpWithOffers(tester);

      await tester.enterText(find.byType(TextField), 'Winnipeg');
      await settle(tester);
      await tester.tap(find.text('Clear Filters'));
      await settle(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('sends the chosen days and clears them from the button', (
      tester,
    ) async {
      final queries = await pumpWithOffers(tester);

      await tester.tap(find.text('Days of Week'));
      await settle(tester);
      await tester.tap(find.text('Friday'));
      await tester.tap(find.text('Monday'));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await settle(tester);
      expect(queries.last['daysOfWeek'], 'MONDAY,FRIDAY');

      await tester.tap(
        find.descendant(
          of: chipFor('MON, FRI'),
          matching: find.byIcon(Icons.close),
        ),
      );
      await settle(tester);

      expect(find.text('Days of Week'), findsOneWidget);
      expect(queries.last.containsKey('daysOfWeek'), isFalse);
    });

    testWidgets('the dialog Clear button unticks every day', (tester) async {
      await pumpWithOffers(tester);

      await tester.tap(find.text('Days of Week'));
      await settle(tester);
      await tester.tap(find.text('Tuesday'));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await settle(tester);
      expect(find.text('TUE'), findsOneWidget);

      // Reopening starts from the current selection
      await tester.tap(find.text('TUE'));
      await settle(tester);
      bool ticked(String day) => tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, day),
          )
          .value!;
      expect(ticked('Tuesday'), isTrue);

      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(ticked('Tuesday'), isFalse);

      await tester.tap(find.text('Apply'));
      await settle(tester);
      expect(find.text('Days of Week'), findsOneWidget);
    });

    testWidgets('cancelling the time picker changes nothing', (tester) async {
      final queries = await pumpWithOffers(tester);
      final before = queries.length;

      await tester.tap(find.text('Leave campus at'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect(queries, hasLength(before));
      expect(find.text('Leave campus at'), findsOneWidget);
      expect(find.text('Clear Filters'), findsNothing);
    });

    testWidgets('choosing Any again clears the ride type', (tester) async {
      await pumpWithOffers(tester);

      await tester.tap(find.byType(DropdownButton<String?>));
      await settle(tester);
      await tester.tap(find.text('Round trip').last);
      await settle(tester);
      expect(find.text('Clear Filters'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<String?>));
      await settle(tester);
      await tester.tap(find.text('Any').last);
      await settle(tester);

      expect(
        tester
            .widget<DropdownButton<String?>>(
              find.byType(DropdownButton<String?>),
            )
            .value,
        isNull,
      );
      expect(find.text('Clear Filters'), findsNothing);
    });
  });

  group('ride details sheet', () {
    testWidgets('hides both actions on your own posting', (tester) async {
      // IDs are compared without case
      await pumpWithOffers(
        tester,
        '[{"rideType":"departing","userId":"USR_TEST",'
        '"poster":{"firstName":"Test","lastName":"User"},$location}]',
      );
      await openFirstMarker(tester);

      expect(find.text('Posted by'), findsOneWidget);
      expect(find.text('Message'), findsNothing);
      expect(find.text('Ask to Join Ride'), findsNothing);
    });

    testWidgets('a posting without an owner can be joined but not messaged', (
      tester,
    ) async {
      await pumpWithOffers(
        tester,
        '[{"rideType":"departing",'
        '"poster":{"firstName":"Jordan","lastName":"Lee"},$location}]',
      );
      await openFirstMarker(tester);

      expect(find.text('Message'), findsNothing);
      expect(find.text('Ask to Join Ride'), findsOneWidget);

      // With no ID there is no profile to open
      await tester.tap(find.text('Jordan Lee'));
      await settle(tester);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('shows only the direction when the ride has no details', (
      tester,
    ) async {
      await pumpMapPage(
        tester,
        respond: (request) async => request.url.path.endsWith('/requests')
            ? http.Response(
                '{"requests":[{"rideType":"carpool","description":"  ",'
                '"poster":{"firstName":" "},$location}]}',
                200,
              )
            : http.Response('{}', 200),
      );
      await openFirstMarker(tester);

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Seeking a ride')),
        findsOneWidget,
      );
      expect(find.text('Days'), findsNothing);
      expect(find.text('Ride notes'), findsNothing);
      expect(find.text('Posted by'), findsNothing);
      expect(find.byType(Chip), findsNothing);
      expect(find.textContaining('campus by:'), findsNothing);
    });

    testWidgets('shows a time it cannot read as written', (tester) async {
      await pumpWithOffers(
        tester,
        '[{"rideType":"arriving","arrivalTime":"soon",$location}]',
      );
      await openFirstMarker(tester);

      expect(find.text('Arrive at campus by:'), findsOneWidget);
      expect(find.text('soon'), findsOneWidget);
    });

    testWidgets('the close button dismisses the sheet', (tester) async {
      await pumpWithOffers(tester, '[{"rideType":"departing",$location}]');
      await openFirstMarker(tester);
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(Icons.close),
        ),
      );
      await settle(tester);

      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('marks the active days', (tester) async {
      await pumpWithOffers(
        tester,
        '[{"rideType":"departing","daysOfWeek":["SUNDAY"],$location}]',
      );
      await openFirstMarker(tester);

      expect(find.text('Su'), findsOneWidget);
      expect(find.text('Sa'), findsNothing);
      // Desktop width uses the larger bubbles
      final bubble = find
          .ancestor(of: find.text('Su'), matching: find.byType(Container))
          .first;
      expect(tester.getSize(bubble), const Size(32, 32));
    });
  });

  group('cluster picker sheet', () {
    testWidgets('lists rides without a city and closes', (tester) async {
      await pumpWithOffers(
        tester,
        '[{"rideType":"departing",$location},{"rideType":"departing",$location}]',
      );
      await openFirstMarker(tester);

      expect(find.text('2 offers · 0 requests'), findsOneWidget);
      expect(find.text('Location unavailable'), findsNWidgets(2));
      expect(find.text('Ride requests (0)'), findsNothing);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(Icons.close),
        ),
      );
      await settle(tester);
      expect(find.text('Rides in this area'), findsNothing);
    });

    testWidgets('opening a ride from the list shows its details', (
      tester,
    ) async {
      await pumpWithOffers(
        tester,
        '[{"rideType":"departing","city":"Selkirk",$location},'
        '{"rideType":"arriving","city":"Steinbach",$location}]',
      );
      await openFirstMarker(tester);

      await tester.tap(find.text('Steinbach'));
      await settle(tester);

      expect(find.text('Rides in this area'), findsNothing);
      expect(find.text('Offering a ride to campus'), findsOneWidget);
    });
  });

  group('map', () {
    testWidgets('a pickup area grows on hover', (tester) async {
      await pumpWithOffers(tester, '[{"rideType":"departing",$location}]');
      final area = find.descendant(
        of: find.byWidget(markers(tester).single.child),
        matching: find.byType(AnimatedScale),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(area));
      await settle(tester);

      expect(tester.widget<AnimatedScale>(area).scale, 1.08);
      final decoration =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: area,
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect((decoration.border! as Border).top.color, Colors.orange.shade700);
    });

    testWidgets('closing the page during a load does not throw', (
      tester,
    ) async {
      final response = Completer<http.Response>();
      await pumpMapPage(tester, respond: (_) => response.future);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      response.complete(http.Response('', 500));
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
