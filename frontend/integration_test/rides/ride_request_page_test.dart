import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:gobison/features/ride_request/presentation/ride_request_page.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: RideRequestPage(userId: 'test-user')),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapThenPump(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Finder textFields() => find.byType(TextFormField);

  Future<void> fillAddress(WidgetTester tester) async {
    await tester.enterText(textFields().at(0), 'Winnipeg');
    await tester.enterText(textFields().at(1), '66 Chancellors Circle');
    await tester.pumpAndSettle();
  }

  Future<void> pickArrivalTime(WidgetTester tester) async {
    await tapVisible(tester, find.text('Select time').first);
    await tapVisible(tester, find.text('OK'));
  }

  Future<void> selectRideType(
    WidgetTester tester,
    String label, {
    String from = 'To campus',
  }) async {
    await tapVisible(tester, find.text(from));
    await tapVisible(tester, find.text(label));
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  String fieldText(WidgetTester tester, int index) =>
      tester.widget<TextFormField>(textFields().at(index)).controller!.text;

  Future<void> fillValidForm(WidgetTester tester, String description) async {
    await fillAddress(tester);
    await tester.enterText(textFields().at(2), description);
    await tester.pumpAndSettle();

    await pickArrivalTime(tester);
    await tapVisible(tester, find.text('Mon'));
  }

  testWidgets('Shows the request form', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text('Request a Ride'), findsOneWidget);
    expect(find.text('Submit Ride Request'), findsOneWidget);
    expect(find.text('Select number of available seats'), findsNothing);
    expect(
      find.text('I am looking for other drivers to rideshare with.'),
      findsNothing,
    );
  });

  testWidgets('Submitting an empty form shows required field errors', (
    tester,
  ) async {
    await pumpPage(tester);

    await tapVisible(tester, find.text('Submit Ride Request'));

    expect(find.text('Please enter City'), findsOneWidget);
    expect(find.text('Please enter Street Address'), findsOneWidget);
    expect(find.text('Ride request created successfully!'), findsNothing);
  });

  testWidgets('Missing arrival time shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);

    await tapThenPump(tester, find.text('Submit Ride Request'));

    expect(
      find.text('Choose when you need to arrive at campus.'),
      findsOneWidget,
    );
  });

  testWidgets('Missing departure time shows a snackbar for From campus', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await selectRideType(tester, 'From campus');

    await tapThenPump(tester, find.text('Submit Ride Request'));

    expect(
      find.text('Choose when you want to leave campus.'),
      findsOneWidget,
    );
  });

  testWidgets('Missing day shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await pickArrivalTime(tester);

    await tapThenPump(tester, find.text('Submit Ride Request'));

    expect(find.text('Please select at least one day.'), findsOneWidget);
  });

  testWidgets('To campus shows only the arrival selector', (tester) async {
    await pumpPage(tester);

    expect(find.text('Arrive at campus by *'), findsOneWidget);
    expect(find.text('Leave campus at *'), findsNothing);
  });

  testWidgets('From campus shows only the departure selector', (tester) async {
    await pumpPage(tester);

    await selectRideType(tester, 'From campus');

    expect(find.text('Leave campus at *'), findsOneWidget);
    expect(find.text('Arrive at campus by *'), findsNothing);
  });

  testWidgets('Round trip shows both time selectors', (tester) async {
    await pumpPage(tester);

    await selectRideType(tester, 'Round trip');

    expect(find.text('Arrive at campus by *'), findsOneWidget);
    expect(find.text('Leave campus at *'), findsOneWidget);
  });

  testWidgets('Round trip requires a departure time after picking arrival', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await selectRideType(tester, 'Round trip');

    await pickArrivalTime(tester);

    await tapThenPump(tester, find.text('Submit Ride Request'));

    expect(
      find.text('Choose when you want to leave campus.'),
      findsOneWidget,
    );
  });

  testWidgets('Switching ride type clears the time that no longer applies', (
    tester,
  ) async {
    await pumpPage(tester);

    await pickArrivalTime(tester);
    expect(find.text('Select time'), findsNothing);
    await selectRideType(tester, 'From campus');
    await selectRideType(tester, 'To campus', from: 'From campus');

    expect(find.text('Select time'), findsOneWidget);
  });

  testWidgets('Day chips toggle on and off', (tester) async {
    await pumpPage(tester);

    FilterChip chip(String label) =>
        tester.widget<FilterChip>(find.widgetWithText(FilterChip, label));

    expect(chip('Mon').selected, isFalse);

    await tapVisible(tester, find.text('Mon'));
    expect(chip('Mon').selected, isTrue);

    await tapVisible(tester, find.text('Mon'));
    expect(chip('Mon').selected, isFalse);
  });

  testWidgets('Reset clears the form and shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await tapVisible(tester, find.text('Mon'));

    await tapThenPump(tester, find.text('Reset'));

    expect(find.text('Form has been reset.'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(textFields().at(0)).controller!.text,
      isEmpty,
    );
    expect(
      tester.widget<TextFormField>(textFields().at(1)).controller!.text,
      isEmpty,
    );
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Mon')).selected,
      isFalse,
    );
  });

    testWidgets('Valid form is sent correctly and the form resets', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, 'integration-test request');

    await tapThenPump(tester, find.text('Submit Ride Request'));
    final success = find.text('Ride request created successfully!');
    await waitFor(tester, success);

    expect(success, findsOneWidget);
    expect(fieldText(tester, 0), isEmpty);
    expect(fieldText(tester, 1), isEmpty);
    expect(fieldText(tester, 2), isEmpty);
    expect(find.text('Select time'), findsOneWidget);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Mon')).selected,
      isFalse,
    );
  });

  testWidgets('A server error keeps the form filled and shows no success', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, 'mock-server-error');

    await tapThenPump(tester, find.text('Submit Ride Request'));
    await waitFor(tester, find.text('Submit Ride Request'));
    await tester.pumpAndSettle();

    expect(find.text('Ride request created successfully!'), findsNothing);
    expect(fieldText(tester, 0), 'Winnipeg');
    expect(fieldText(tester, 1), '66 Chancellors Circle');
    expect(fieldText(tester, 2), 'mock-server-error');
  });
}