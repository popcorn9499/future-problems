import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gobison/core/models/ride_agreement.dart';
import 'package:gobison/features/profile/presentation/profile_popup.dart';
import 'package:gobison/features/profile/profile_service.dart';
import 'package:gobison/features/messages/messaging_service.dart';
import 'package:gobison/features/messages/presentation/chat_page.dart';

void main() {
  const member = AgreementMember(
    id: 'ada@myumanitoba.ca',
    firstName: 'Ada',
    lastName: 'Lovelace',
  );

  Future<void> openPopup(
    WidgetTester tester,
    http.Client client, {
    Size size = const Size(1000, 800),
    String currentUserId = 'current-user@myumanitoba.ca',
    http.Client? messagingClient,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showProfilePopup(
                  context,
                  member: member,
                  currentUserId: currentUserId,
                  service: ProfileService(client: client),
                  messagingService: MessagingService(
                    client:
                        messagingClient ??
                        MockClient((_) async {
                          return http.Response('', 500);
                        }),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
  }

  testWidgets('shows the name and a spinner while loading', (tester) async {
    final completer = Completer<http.Response>();
    await openPopup(tester, MockClient((_) => completer.future));

    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    completer.complete(http.Response('{"firstName":"Ada"}', 200));
    await tester.pumpAndSettle();
  });

  testWidgets('loads the profile by email and shows its details', (
    tester,
  ) async {
    late Uri requested;
    await openPopup(
      tester,
      MockClient((request) async {
        if (request.url.path.endsWith('/profile')) {
          requested = request.url;
        }
        return http.Response(
          '{"firstName":"Ada","lastName":"Lovelace","age":36,'
          '"pronouns":"she/her","description":"Likes maths",'
          '"avatarColor":"#E9DFD2"}',
          200,
        );
      }),
    );
    await tester.pumpAndSettle();

    expect(requested.path, endsWith('/users/ada%40myumanitoba.ca/profile'));
    expect(find.text('she/her'), findsOneWidget);
    expect(find.text('Age 36'), findsOneWidget);
    expect(find.text('Likes maths'), findsOneWidget);
  });

  testWidgets('says so when the user has no details', (tester) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining("hasn't added any profile details"),
      findsOneWidget,
    );
  });

  testWidgets('shows a retry button when loading fails, then recovers', (
    tester,
  ) async {
    var calls = 0;
    await openPopup(
      tester,
      MockClient((_) async {
        calls++;
        return calls == 1
            ? http.Response('boom', 500)
            : http.Response('{"firstName":"Ada","pronouns":"she/her"}', 200);
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text("We couldn't load this profile."), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('she/her'), findsOneWidget);
  });

  testWidgets('a deleted or missing user shows no retry button', (
    tester,
  ) async {
    await openPopup(tester, MockClient((_) async => http.Response('', 404)));
    await tester.pumpAndSettle();

    expect(find.text('This profile is no longer available.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('Close dismisses the popup', (tester) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Close'), findsNothing);
  });

  testWidgets('opens as a dialog on a wide screen', (tester) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('opens as a bottom sheet on a phone-sized screen', (
    tester,
  ) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
      size: const Size(400, 800),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('shows a message button when viewing another user', (
    tester,
  ) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Message'), findsOneWidget);
  });

  testWidgets('Message opens a chat with the selected user', (tester) async {
    final requests = <http.Request>[];

    final messagingClient = MockClient((request) async {
      requests.add(request);

      if (request.method == 'POST' &&
          request.url.path.endsWith('/api/v1/conversation')) {
        return http.Response('{"conversationId":"conversation-123"}', 201);
      }

      if (request.method == 'GET' &&
          request.url.path.endsWith('/api/v1/conversations')) {
        return http.Response(
          jsonEncode({
            'conversations': [
              {
                'conversationId': 'conversation-123',
                'participant': {
                  'userId': 'ada@myumanitoba.ca',
                  'firstName': 'Ada',
                  'lastName': 'Lovelace',
                },
                'lastMessage': '',
                'lastMessageAt': null,
                'unreadCount': 0,
              },
            ],
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/messages')) {
        return http.Response('{"messages":[]}', 200);
      }

      if (request.method == 'PATCH') {
        return http.Response('{}', 200);
      }

      return http.Response('Not found', 404);
    });

    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
      messagingClient: messagingClient,
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    // Verify the conversation creation request.
    final createRequest = requests.firstWhere(
      (request) =>
          request.method == 'POST' &&
          request.url.path.endsWith('/api/v1/conversation'),
    );

    expect(
      jsonDecode(createRequest.body)['participantId'],
      'ada@myumanitoba.ca',
    );

    // Verify the conversation was retrieved from the inbox.
    expect(
      requests.any(
        (request) => request.url.path.endsWith('/api/v1/conversations'),
      ),
      isTrue,
    );

    // verify navigation to the correct chat
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });

  testWidgets('does not show Message when viewing your own profile', (
    tester,
  ) async {
    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
      currentUserId: 'ada@myumanitoba.ca',
    );

    await tester.pumpAndSettle();

    expect(find.text('Message'), findsNothing);
  });

  testWidgets('empty rating stars open a sheet that says no user rating', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"firstName":"Ada"}', 200);
      }
      if (request.url.path.endsWith('/reviews')) {
        return http.Response(
          '{"averageRating":null,"reviewCount":0,"canReview":false,'
          '"hasReviewed":false,"reviews":[]}',
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    await openPopup(tester, client);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('user-rating-stars')), findsOneWidget);
    expect(find.byTooltip('Read anonymous reviews'), findsOneWidget);
    expect(find.text('Leave a review'), findsNothing);

    await tester.tap(find.byTooltip('Read anonymous reviews'));
    await tester.pumpAndSettle();

    expect(find.text('No user rating yet.'), findsOneWidget);
    expect(find.text('No written comments yet.'), findsNothing);
  });

  testWidgets(
    'rating stars open a no-comments sheet when comments are absent',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/profile')) {
          return http.Response('{"firstName":"Ada"}', 200);
        }
        if (request.url.path.endsWith('/reviews')) {
          return http.Response(
            '{"averageRating":4.5,"reviewCount":2,"canReview":true,'
            '"hasReviewed":false,"reviews":[]}',
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      await openPopup(tester, client);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('user-rating-stars')), findsOneWidget);
      expect(find.text('Leave a review'), findsOneWidget);
      expect(find.text('Update your review'), findsNothing);

      await tester.tap(find.byTooltip('Read anonymous reviews'));
      await tester.pumpAndSettle();

      expect(find.text('No written comments yet.'), findsOneWidget);
      expect(find.text('No user rating yet.'), findsNothing);
    },
  );

  testWidgets('shows the refreshed review after a successful 200 response', (
    tester,
  ) async {
    var reviewGets = 0;
    http.Request? submission;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"firstName":"Ada"}', 200);
      }
      if (request.url.path.endsWith('/reviews') && request.method == 'GET') {
        reviewGets++;
        return http.Response(
          reviewGets == 1
              ? '{"averageRating":null,"reviewCount":0,"canReview":true,'
                    '"hasReviewed":false,"reviews":[]}'
              : '{"averageRating":4.5,"reviewCount":2,"canReview":true,'
                    '"hasReviewed":true,"currentUserRating":3,'
                    '"currentUserComment":"Previously saved comment",'
                    '"reviews":[]}',
          200,
        );
      }
      if (request.url.path.endsWith('/reviews') && request.method == 'POST') {
        submission = request;
        return http.Response('', 200);
      }
      return http.Response('Not found', 404);
    });

    await openPopup(tester, client);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('user-rating-stars')), findsOneWidget);
    await tester.tap(find.text('Leave a review'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 stars'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(submission, isNotNull);
    expect(jsonDecode(submission!.body), {'rating': 4, 'comment': null});
    expect(reviewGets, 2);
    expect(
      find.text('Could not save your review. Please try again.'),
      findsNothing,
    );
    expect(find.text('Review saved successfully.'), findsOneWidget);
    expect(find.text('Update your review'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(const Key('user-rating-stars'))).label,
      '4.5 out of 5 stars, 2 reviews',
    );
    expect(find.byKey(const Key('user-rating-pill')), findsNothing);
    expect(find.byKey(const Key('review-action')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Message')).dy -
          tester.getBottomLeft(find.text('Update your review')).dy,
      greaterThan(16),
    );

    await tester.tap(find.text('Update your review'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Previously saved comment',
    );
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.byTooltip('3 stars')),
      findsOneWidget,
    );
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('review dialog is wider on desktop and fits a narrow screen', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"firstName":"Ada"}', 200);
      }
      if (request.url.path.endsWith('/reviews')) {
        return http.Response(
          '{"averageRating":4.5,"reviewCount":2,"canReview":true,'
          '"hasReviewed":true,"reviews":[]}',
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    await openPopup(tester, client);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update your review'));
    await tester.pumpAndSettle();

    final dialogMaterial = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Material),
    );
    final desktopDialogWidth = tester.getSize(dialogMaterial.first).width;
    expect(desktopDialogWidth, greaterThan(400));
    expect(desktopDialogWidth, lessThanOrEqualTo(480));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await openPopup(tester, client, size: const Size(400, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update your review'));
    await tester.pumpAndSettle();

    final phoneDialogWidth = tester.getSize(dialogMaterial.first).width;
    expect(phoneDialogWidth, lessThanOrEqualTo(360));
    expect(phoneDialogWidth, greaterThan(250));
  });

  testWidgets('shows a generic error when review submission fails', (
    tester,
  ) async {
    http.Request? submission;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"firstName":"Ada"}', 200);
      }
      if (request.url.path.endsWith('/reviews') && request.method == 'GET') {
        return http.Response(
          '{"averageRating":null,"reviewCount":0,"canReview":true,'
          '"hasReviewed":false,"reviews":[]}',
          200,
        );
      }
      if (request.url.path.endsWith('/reviews') && request.method == 'POST') {
        submission = request;
        return http.Response(
          '{"timestamp":"2026-11-29T00:49:25.071Z","status":404,'
          '"error":"Not Found","path":"/api/v1/users/ada%40myumanitoba.ca/reviews"}',
          404,
        );
      }
      return http.Response('Not found', 404);
    });

    await openPopup(tester, client);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Leave a review'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('1 star'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(submission, isNotNull);
    expect(jsonDecode(submission!.body), {'rating': 1, 'comment': null});
    expect(
      find.text('Could not save your review. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('Review submission failed'), findsNothing);
  });

  testWidgets('shows an error when messaging fails and allows retry', (
    tester,
  ) async {
    var calls = 0;

    final messagingClient = MockClient((request) async {
      if (request.method == 'POST') {
        calls++;

        if (calls == 1) {
          return http.Response('Server error', 500);
        }

        return http.Response('{"conversationId":"conversation-123"}', 201);
      }

      if (request.url.path.endsWith('/api/v1/conversations')) {
        return http.Response(
          jsonEncode({
            'conversations': [
              {
                'conversationId': 'conversation-123',
                'participant': {
                  'userId': 'ada@myumanitoba.ca',
                  'firstName': 'Ada',
                  'lastName': 'Lovelace',
                },
                'lastMessage': '',
                'lastMessageAt': null,
                'unreadCount': 0,
              },
            ],
          }),
          200,
        );
      }

      if (request.url.path.endsWith('/messages')) {
        return http.Response('{"messages":[]}', 200);
      }

      if (request.method == 'PATCH') {
        return http.Response('{}', 200);
      }

      return http.Response('Not found', 404);
    });

    await openPopup(
      tester,
      MockClient((_) async => http.Response('{"firstName":"Ada"}', 200)),
      messagingClient: messagingClient,
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    expect(find.text('Could not open the chat. Try again.'), findsOneWidget);

    // Retry opening the conversation.
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.byType(ChatPage), findsOneWidget);
  });
}
