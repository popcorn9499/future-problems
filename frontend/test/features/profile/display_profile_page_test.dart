import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gobison/core/models/user.dart';
import 'package:gobison/core/models/user_profile.dart';
import 'package:gobison/features/profile/presentation/display_profile_page.dart';
import 'package:gobison/core/widgets/user_avatar.dart';
import 'package:gobison/features/profile/profile_service.dart';

void main() {
  final user = User(
    id: '123',
    firstName: 'Rebekah',
    lastName: 'Soneye',
    email: 'rebekah123@myumanitoba.ca',
  );

  final profile = UserProfile(
    userId: '123',
    firstName: 'Rebekah',
    lastName: 'Soneye',
    age: 22,
    pronouns: 'She/her',
    description: 'I enjoy building software.',
  );

  Widget createTestWidget({
    User? testUser,
    UserProfile? testProfile,
    String currentUserId = '123',
    VoidCallback? onEdit,
    http.Client? profileClient,
  }) {
    return MaterialApp(
      home: DisplayProfilePage(
        user: testUser ?? user,
        profile: testProfile ?? profile,
        currentUserId: currentUserId,
        onEdit: onEdit,
        profileService: ProfileService(
          client:
              profileClient ??
              MockClient(
                (_) async => http.Response(
                  '{"averageRating":null,"reviewCount":0,"canReview":false,'
                  '"hasReviewed":false,"reviews":[]}',
                  200,
                ),
              ),
        ),
      ),
    );
  }

  group('DisplayProfilePage', () {
    testWidgets('displays the profile name and details', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Rebekah Soneye'), findsOneWidget);
      expect(find.text('About Me'), findsOneWidget);
      expect(find.text('I enjoy building software.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Age'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Age'), findsOneWidget);
      expect(find.text('22'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Pronouns'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pronouns'), findsOneWidget);
      expect(find.text('She/her'), findsOneWidget);
    });

    testWidgets('shows Edit Profile for the current user', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createTestWidget());

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    });

    testWidgets('shows own rating stars before Edit Profile', (
      WidgetTester tester,
    ) async {
      late http.Request reviewsRequest;
      final client = MockClient((request) async {
        reviewsRequest = request;
        return http.Response(
          '{"averageRating":4.5,"reviewCount":2,"canReview":false,'
          '"hasReviewed":false,"reviews":[{"rating":5,"comment":"Great ride",'
          '"createdAt":"2026-01-01T00:00:00Z"}]}',
          200,
        );
      });

      await tester.pumpWidget(createTestWidget(profileClient: client));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('user-rating-stars')), findsOneWidget);
      expect(
        reviewsRequest.url.path,
        '/api/v1/users/rebekah123%40myumanitoba.ca/reviews',
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('user-rating-stars'))).dy,
        lessThan(tester.getTopLeft(find.text('Edit Profile')).dy),
      );

      await tester.tap(find.byTooltip('Read anonymous reviews'));
      await tester.pumpAndSettle();

      expect(find.text('Great ride'), findsOneWidget);
      expect(find.text('All reviews are anonymous.'), findsOneWidget);
    });

    testWidgets('shows clickable empty rating stars for own profile', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('user-rating-stars')), findsOneWidget);
      expect(find.text('No user rating'), findsNothing);

      await tester.tap(find.byTooltip('Read anonymous reviews'));
      await tester.pumpAndSettle();

      expect(find.text('No user rating yet.'), findsOneWidget);
    });

    testWidgets('calls onEdit when Edit Profile is tapped', (
      WidgetTester tester,
    ) async {
      var editCalled = false;

      await tester.pumpWidget(
        createTestWidget(
          onEdit: () {
            editCalled = true;
          },
        ),
      );

      await tester.tap(find.text('Edit Profile'));

      expect(editCalled, isTrue);
    });

    testWidgets('hides Edit Profile when viewing another user', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createTestWidget(currentUserId: '456'));

      expect(find.text('Edit Profile'), findsNothing);
      expect(find.text('Delete Account'), findsNothing);
    });

    testWidgets('asks for confirmation before deleting the current account', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(createTestWidget());

      await tester.tap(find.text('Delete Account'));
      await tester.pumpAndSettle();

      expect(find.text('Delete your account?'), findsOneWidget);
      expect(
        find.text(
          'This action cannot be undone. You will be signed out and cannot sign in or register again with this email.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Delete your account?'), findsNothing);
    });

    testWidgets('hides optional details when they are missing', (
      WidgetTester tester,
    ) async {
      final profileWithoutOptionalDetails = UserProfile(
        userId: '123',
        firstName: 'Rebekah',
        lastName: null,
        age: null,
        pronouns: null,
        description: null,
      );

      await tester.pumpWidget(
        createTestWidget(testProfile: profileWithoutOptionalDetails),
      );

      expect(find.text('Rebekah'), findsOneWidget);
      expect(find.text('About Me'), findsNothing);
      expect(find.text('Age'), findsNothing);
      expect(find.text('Pronouns'), findsNothing);
      expect(find.text('Edit Profile'), findsOneWidget);
    });

    testWidgets('hides blank description and pronouns', (
      WidgetTester tester,
    ) async {
      final profileWithBlankDetails = UserProfile(
        userId: '123',
        firstName: 'Rebekah',
        lastName: 'Soneye',
        age: null,
        pronouns: '   ',
        description: '   ',
      );

      await tester.pumpWidget(
        createTestWidget(testProfile: profileWithBlankDetails),
      );

      expect(find.text('About Me'), findsNothing);
      expect(find.text('Pronouns'), findsNothing);
      expect(find.text('Age'), findsNothing);
    });

    testWidgets('displays the first name when last name is missing', (
      WidgetTester tester,
    ) async {
      final profileWithoutLastName = UserProfile(
        userId: '123',
        firstName: 'Rebekah',
        lastName: null,
        age: 22,
        pronouns: 'She/her',
        description: null,
      );

      await tester.pumpWidget(
        createTestWidget(testProfile: profileWithoutLastName),
      );

      expect(find.text('Rebekah'), findsOneWidget);
      expect(find.text('Rebekah Soneye'), findsNothing);
    });
  });

  testWidgets('displays avatar colors based on saved profile color', (
    WidgetTester tester,
  ) async {
    final pinkProfile = UserProfile(
      userId: '123',
      firstName: 'Kamryn',
      lastName: 'Janke',
      age: 24,
      pronouns: 'She/her',
      description: 'I love pink!',
      avatarColor: '#F8BBD0',
    );

    await tester.pumpWidget(createTestWidget(testProfile: pinkProfile));

    final avatarFinder = find.byType(UserAvatar);
    expect(avatarFinder, findsOneWidget);

    var avatar = tester.widget<UserAvatar>(avatarFinder);

    expect(avatar.backgroundColor, const Color(0xFFF8BBD0));
    expect(avatar.textColor, const Color(0xFF880E4F));

    // Rebuild with a dark color saved to the profile.
    final darkPinkProfile = UserProfile(
      userId: '123',
      firstName: 'Kamryn',
      lastName: 'Janke',
      age: 24,
      pronouns: 'She/her',
      description: 'I love pink!',
      avatarColor: '#C2185B',
    );

    await tester.pumpWidget(createTestWidget(testProfile: darkPinkProfile));

    avatar = tester.widget<UserAvatar>(avatarFinder);

    expect(avatar.backgroundColor, const Color(0xFFC2185B));
    expect(avatar.textColor, Colors.white);
  });
}
