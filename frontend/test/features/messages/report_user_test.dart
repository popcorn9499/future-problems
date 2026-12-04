import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/features/messages/messaging_controller.dart';
import 'package:gobison/features/messages/messaging_service.dart';
import 'package:gobison/features/messages/presentation/chat_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'messaging_test_helpers.dart';

Future<void> openReport(
  WidgetTester tester,
  http.Response Function(Map<String, dynamic>) onReport,
) async {
  await tester.binding.setSurfaceSize(const Size(900, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  const thread = '/api/v1/conversations/conversation-1';
  final service = MessagingService(
    client: MockClient((request) async {
      switch ((request.method, request.url.path)) {
        case ('GET', '$thread/messages'):
          return http.Response('{"messages":[]}', 200);
        case ('PATCH', '$thread/read'):
          return http.Response('{}', 200);
        case ('GET', '$thread/report-rides'):
          return http.Response(
            '[{"agreementId":41,"label":"Campus ride"}]',
            200,
          );
        case ('POST', '$thread/reports'):
          return onReport(jsonDecode(request.body) as Map<String, dynamic>);
        default:
          return http.Response('', 404);
      }
    }),
  );
  final controller = MessagingController(messagingService: service);
  addTearDown(service.close);
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: ChatPage(
        conversation: testConversation(),
        currentUserId: 'current-user',
        controller: controller,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Report user'));
  await tester.pumpAndSettle();
  expect(find.text('Report Jane Doe'), findsOneWidget);
}

Future<void> choose(WidgetTester tester, String label, String option) async {
  final field = find.byWidgetPredicate(
    (widget) =>
        widget is InputDecorator && widget.decoration.labelText == label,
  );
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a category is enough to submit a chat report', (tester) async {
    final reports = <Map<String, dynamic>>[];
    await openReport(tester, (body) {
      reports.add(body);
      return http.Response('', 201);
    });

    final submit = find.text('Submit report');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Choose a category.'), findsOneWidget);
    expect(reports, isEmpty);

    await choose(tester, 'Category', 'Spam');
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(reports.single['category'], 'SPAM');
    expect(reports.single['description'], '');
    expect(reports.single['agreementId'], isNull);
    expect(find.text('Report Jane Doe'), findsNothing);
    expect(find.text('Report submitted.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('retrying keeps the report details and request ID', (
    tester,
  ) async {
    final reports = <Map<String, dynamic>>[];
    await openReport(tester, (body) {
      reports.add(body);
      return http.Response('', reports.length == 1 ? 503 : 201);
    });

    await choose(tester, 'Category', 'Spam');
    await choose(tester, 'Related ride (optional)', 'Campus ride');
    await tester.enterText(find.byType(TextFormField), '  Repeated ads  ');
    final submit = find.text('Submit report');
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final first = reports.single;
    expect(
      first['requestId'],
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(first['category'], 'SPAM');
    expect(first['description'], 'Repeated ads');
    expect(first['agreementId'], 41);
    expect(find.textContaining('Could not confirm submission'), findsOneWidget);
    expect(find.text('Report submitted.'), findsNothing);

    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(reports, [first, first]);
    expect(find.text('Report submitted.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
