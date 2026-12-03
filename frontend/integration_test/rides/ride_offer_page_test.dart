import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:gobison/core/services/session_service.dart';
import 'package:gobison/features/auth/auth_service.dart';
import 'package:gobison/features/ride_offer/presentation/ride_offer_page.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const email = 'integrationtest@myumanitoba.ca';
  const password = 'TestPass123';

  late String userId;

  setUp(() async {
    await SessionService.clearSession();

    await AuthService().login(email: email, password: password);
    final user = await AuthService().currentUser();
    expect(user!['verified'], isTrue);
    userId = user['id'] as String;
  });

  tearDown(SessionService.clearSession);

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: RideOfferPage(userId: userId)),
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

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder textFields() => find.byType(TextFormField);

  Future<void> fillAddress(WidgetTester tester, {String? street}) async {
    await tester.enterText(textFields().at(0), 'Winnipeg');
    await tester.enterText(
      textFields().at(1),
      street ?? '66 Chancellors Circle',
    );
    await tester.pumpAndSettle();
  }

  Future<void> pickArrivalTime(WidgetTester tester) async {
    await tapVisible(tester, find.text('Select time'));
    await tapVisible(tester, find.text('OK'));
  }

  Future<void> pickSeats(WidgetTester tester, int seats) async {
    await tapVisible(tester, find.text('Select number of available seats'));
    await tapVisible(tester, find.text('$seats').last);
  }

  Future<void> fillValidForm(WidgetTester tester, String description) async {
    await fillAddress(tester);
    await tester.enterText(textFields().at(2), description);
    await tester.pumpAndSettle();

    await pickArrivalTime(tester); // default 07:15
    await pickSeats(tester, 2);
    await tapVisible(tester, find.text('Mon'));
  }

  String fieldText(WidgetTester tester, int index) =>
    tester.widget<TextFormField>(textFields().at(index)).controller!.text;



  testWidgets('Submitting an empty form shows required field errors', (
    tester,
  ) async {
    await pumpPage(tester);

    await tapVisible(tester, find.text('Submit Ride Offer'));

    expect(find.text('Please enter City'), findsOneWidget);
    expect(find.text('Please enter Street Address'), findsOneWidget);
    expect(find.text('Ride offer created successfully!'), findsNothing);
  });

  testWidgets('Missing arrival time shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);

    await tapThenPump(tester, find.text('Submit Ride Offer'));

    expect(
      find.text('Choose when you need to arrive at campus.'),
      findsOneWidget,
    );
  });

  testWidgets('Missing seat count shows the passenger seat error', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await pickArrivalTime(tester);

    await tapVisible(tester, find.text('Submit Ride Offer'));

    expect(
      find.text('Please select the number of available seats'),
      findsOneWidget,
    );
    expect(find.text('Ride offer created successfully!'), findsNothing);
  });

  testWidgets('Missing day shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);
    await pickArrivalTime(tester);
    await pickSeats(tester, 2);

    await tapThenPump(tester, find.text('Submit Ride Offer'));

    expect(find.text('Please select at least one day.'), findsOneWidget);
  });

  testWidgets('Round trip shows both time selectors', (tester) async {
    await pumpPage(tester);

    expect(find.text('Arrive at campus by *'), findsOneWidget);
    expect(find.text('Leave campus at *'), findsNothing);

    await tapVisible(tester, find.text('To campus'));
    await tapVisible(tester, find.text('Round trip'));

    expect(find.text('Arrive at campus by *'), findsOneWidget);
    expect(find.text('Leave campus at *'), findsOneWidget);
  });

  testWidgets('From campus shows only the departure selector', (tester) async {
    await pumpPage(tester);

    await tapVisible(tester, find.text('To campus'));
    await tapVisible(tester, find.text('From campus'));

    expect(find.text('Leave campus at *'), findsOneWidget);
    expect(find.text('Arrive at campus by *'), findsNothing);
  });

  testWidgets('Round trip requires a departure time after picking arrival', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillAddress(tester);

    await tapVisible(tester, find.text('To campus'));
    await tapVisible(tester, find.text('Round trip'));
    await tapVisible(tester, find.text('Select time').first);
    await tapVisible(tester, find.text('OK'));

    await tapThenPump(tester, find.text('Submit Ride Offer'));

    expect(
      find.text('Choose when you want to leave campus.'),
      findsOneWidget,
    );
  });

  testWidgets('Reset clears the form and shows a snackbar', (tester) async {
    await pumpPage(tester);
    await fillAddress(tester);

    await tapThenPump(tester, find.text('Reset'));

    expect(find.text('Form has been reset.'), findsOneWidget);
    expect(tester.widget<TextFormField>(textFields().at(0)).controller!.text,
        isEmpty);
    expect(tester.widget<TextFormField>(textFields().at(1)).controller!.text,
        isEmpty);
  });

  testWidgets('Valid form is sent correctly and the form resets', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, 'integration-test offer');

    await tapThenPump(tester, find.text('Submit Ride Offer'));
    final success = find.text('Ride offer created successfully!');
    await waitFor(tester, success);

    expect(success, findsOneWidget);
    expect(fieldText(tester, 0), isEmpty);
    expect(fieldText(tester, 1), isEmpty);
    expect(fieldText(tester, 2), isEmpty);
    expect(find.text('Select time'), findsOneWidget);
    expect(find.text('Select number of available seats'), findsOneWidget);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Mon')).selected,
      isFalse,
    );
  });

  testWidgets('Ticking "looking for other drivers" is sent to the backend', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, 'integration-test offer with drivers');

    await tapVisible(
      tester,
      find.text('I am looking for other drivers to rideshare with.'),
    );
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );

    await tapThenPump(tester, find.text('Submit Ride Offer'));
    final success = find.text('Ride offer created successfully!');
    await waitFor(tester, success);

    expect(success, findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
  });

  testWidgets('A server error keeps the form filled and shows no success', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, 'mock-server-error');

    await tapThenPump(tester, find.text('Submit Ride Offer'));
    await waitFor(tester, find.text('Submit Ride Offer'));
    await tester.pumpAndSettle();

    expect(find.text('Ride offer created successfully!'), findsNothing);
    expect(fieldText(tester, 0), 'Winnipeg');
    expect(fieldText(tester, 1), '66 Chancellors Circle');
    expect(fieldText(tester, 2), 'mock-server-error');
  });
}