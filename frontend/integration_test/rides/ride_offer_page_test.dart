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
    for (var attempt = 0; attempt < 50 && finder.evaluate().isEmpty; attempt++) {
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

  Future<void> fillValidForm(WidgetTester tester, {String? street}) async {
    await fillAddress(tester, street: street);
    await pickArrivalTime(tester);
    await pickSeats(tester, 2);
    await tapVisible(tester, find.text('Mon'));
  }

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

    // Pick only the arrival time (first "Select time").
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

  testWidgets('Valid form creates a ride offer and resets the form', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.enterText(textFields().at(2), 'integration-test offer');
    await fillValidForm(tester);

    await tapVisible(tester, find.text('Submit Ride Offer'));

    final success = find.text('Ride offer created successfully!');
    await waitFor(tester, success);

    expect(success, findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(
        tester.widget<TextFormField>(textFields().at(i)).controller!.text,
        isEmpty,
        reason: 'Field $i should be cleared after a successful submit',
      );
    }
  });

  testWidgets('Unknown address shows the invalid address dialog', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillValidForm(tester, street: 'zzzzzz 99999 not a real street');

    await tapVisible(tester, find.text('Submit Ride Offer'));

    await waitFor(tester, find.byType(AlertDialog));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Ride offer created successfully!'), findsNothing);
  });
}