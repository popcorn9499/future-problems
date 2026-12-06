import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gobison/core/network/api_config.dart';
import 'package:gobison/core/models/user_profile.dart';
import 'package:gobison/features/profile/profile_service.dart';

void main() {
  group('ProfileService', () {
    group('deleteAccount', () {
      test('sends DELETE to the current account endpoint', () async {
        late http.Request capturedRequest;
        final client = MockClient((request) async {
          capturedRequest = request;
          return http.Response('', 204);
        });

        await ProfileService(client: client).deleteAccount();

        expect(capturedRequest.method, 'DELETE');
        expect(
          capturedRequest.url,
          Uri.parse('${ApiConfig.baseUrl}/api/v1/users/me'),
        );
        expect(capturedRequest.headers['accept'], 'application/json');
      });

      test('throws when account deletion fails', () async {
        final client = MockClient(
          (_) async => http.Response('{"message":"Unauthorized"}', 401),
        );

        expect(
          () => ProfileService(client: client).deleteAccount(),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Account deletion failed (401)'),
            ),
          ),
        );
      });
    });

    group('updateProfile', () {
      test(
        'sends the correct request and returns the updated profile',
        () async {
          late http.Request capturedRequest;

          final client = MockClient((request) async {
            capturedRequest = request;

            return http.Response(
              jsonEncode({
                'userId': '123',
                'firstName': 'Rebekah',
                'lastName': 'Soneye',
                'age': 22,
                'pronouns': 'She/her',
                'description': 'Updated description',
                'avatarColor': '#E9DFD2',
              }),
              200,
            );
          });

          final service = ProfileService(client: client);

          final result = await service.updateProfile(
            changes: {
              'firstName': 'Rebekah',
              'description': 'Updated description',
            },
          );

          expect(capturedRequest.method, 'PATCH');
          expect(
            capturedRequest.url,
            Uri.parse('${ApiConfig.baseUrl}/api/v1/users/me/profile'),
          );
          expect(capturedRequest.headers['content-type'], 'application/json');
          expect(capturedRequest.headers['accept'], 'application/json');

          expect(jsonDecode(capturedRequest.body), {
            'firstName': 'Rebekah',
            'description': 'Updated description',
          });

          expect(result, isA<UserProfile>());
          expect(result.userId, '123');
          expect(result.firstName, 'Rebekah');
          expect(result.lastName, 'Soneye');
          expect(result.age, 22);
          expect(result.pronouns, 'She/her');
          expect(result.description, 'Updated description');
          expect(result.avatarColor, '#E9DFD2');
        },
      );

      test('throws an exception when profile update fails', () async {
        final client = MockClient(
          (_) async =>
              http.Response('{"message":"Invalid profile details"}', 400),
        );

        final service = ProfileService(client: client);

        expect(
          () => service.updateProfile(changes: {'firstName': ''}),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              allOf(
                contains('Profile update failed (400)'),
                contains('Invalid profile details'),
              ),
            ),
          ),
        );
      });

      test('throws an exception when the session has expired', () async {
        final client = MockClient(
          (_) async => http.Response('{"message":"Unauthorized"}', 401),
        );

        final service = ProfileService(client: client);

        expect(
          () => service.updateProfile(changes: {'firstName': 'Rebekah'}),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Profile update failed (401)'),
            ),
          ),
        );
      });

      test('throws an exception on a server error', () async {
        final client = MockClient(
          (_) async =>
              http.Response('{"message":"Internal server error"}', 500),
        );

        final service = ProfileService(client: client);

        expect(
          () => service.updateProfile(changes: {'firstName': 'Rebekah'}),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Profile update failed (500)'),
            ),
          ),
        );
      });

      test('throws an exception when the response is not 200', () async {
        final client = MockClient(
          (_) async => http.Response('{"message":"Method not allowed"}', 405),
        );

        final service = ProfileService(client: client);

        expect(
          () => service.updateProfile(changes: {'firstName': 'Rebekah'}),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Profile update failed (405)'),
            ),
          ),
        );
      });
    });

    group('submitUserReview', () {
      test('accepts a successful response without parsing its body', () async {
        late http.Request capturedRequest;
        final client = MockClient((request) async {
          capturedRequest = request;
          return http.Response('', 200);
        });

        await ProfileService(client: client).submitUserReview(
          userId: 'ada@myumanitoba.ca',
          rating: 4,
          comment: 'Great ride',
        );

        expect(capturedRequest.method, 'POST');
        expect(
          capturedRequest.url,
          Uri.parse(
            '${ApiConfig.baseUrl}/api/v1/users/ada%40myumanitoba.ca/reviews',
          ),
        );
        expect(capturedRequest.headers['content-type'], 'application/json');
        expect(jsonDecode(capturedRequest.body), {
          'rating': 4,
          'comment': 'Great ride',
        });
      });

      group('getUserReviews', () {
        test('requests the encoded review endpoint and parses the summary', () async {
          late http.Request capturedRequest;
          final client = MockClient((request) async {
            capturedRequest = request;
            return http.Response(
              jsonEncode({
                'averageRating': 4.5,
                'reviewCount': 2,
                'canReview': true,
                'hasReviewed': true,
                'currentUserRating': 5,
                'currentUserComment': 'Great ride',
                'reviews': [
                  {
                    'rating': 4,
                    'comment': 'Kind and punctual',
                    'createdAt': '2026-12-01T18:20:00Z',
                  },
                ],
              }),
              200,
            );
          });

          final result = await ProfileService(client: client)
              .getUserReviews(userId: 'ada@myumanitoba.ca');

          expect(capturedRequest.method, 'GET');
          expect(
            capturedRequest.url,
            Uri.parse(
              '${ApiConfig.baseUrl}/api/v1/users/ada%40myumanitoba.ca/reviews',
            ),
          );
          expect(capturedRequest.headers['accept'], 'application/json');
          expect(result.averageRating, 4.5);
          expect(result.reviewCount, 2);
          expect(result.canReview, isTrue);
          expect(result.hasReviewed, isTrue);
          expect(result.currentUserRating, 5);
          expect(result.currentUserComment, 'Great ride');
          expect(result.reviews.single.comment, 'Kind and punctual');
        });

        test('throws when review lookup fails', () async {
          final service = ProfileService(
            client: MockClient((_) async => http.Response('Unavailable', 503)),
          );

          await expectLater(
            service.getUserReviews(userId: 'ada@myumanitoba.ca'),
            throwsA(
              isA<Exception>().having(
                (error) => error.toString(),
                'message',
                contains('Reviews lookup failed (503)'),
              ),
            ),
          );
        });
      });

      test('throws when review submission fails', () async {
        final service = ProfileService(
          client: MockClient((_) async => http.Response('Server error', 500)),
        );

        expect(
          () =>
              service.submitUserReview(userId: 'ada@myumanitoba.ca', rating: 4),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Review submission failed (500)'),
            ),
          ),
        );
      });
    });

    // new tests for viewing another user's profile
    group('getProfile', () {
      test('sends GET to the encoded public profile endpoint', () async {
        late http.Request capturedRequest;
        final client = MockClient((request) async {
          capturedRequest = request;
          return http.Response(jsonEncode({'firstName': 'Ada'}), 200);
        });

        await ProfileService(client: client)
            .getProfile(userId: 'ada@myumanitoba.ca');

        expect(capturedRequest.method, 'GET');
        expect(
          capturedRequest.url,
          Uri.parse(
            '${ApiConfig.baseUrl}/api/v1/users/ada%40myumanitoba.ca/profile',
          ),
        );
        expect(capturedRequest.headers['accept'], 'application/json');
      });

      test('parses every field and keeps the requested user id', () async {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'userId': 'ada@myumanitoba.ca',
              'firstName': 'Ada',
              'lastName': 'Lovelace',
              'age': 36,
              'gender': 'She/her',
              'description': 'Mathematician',
              'avatarColor': '#123ABC',
            }),
            200,
          ),
        );

        final profile = await ProfileService(client: client)
            .getProfile(userId: 'ada@myumanitoba.ca');

        expect(profile.userId, 'ada@myumanitoba.ca');
        expect(profile.firstName, 'Ada');
        expect(profile.lastName, 'Lovelace');
        expect(profile.age, 36);
        expect(profile.pronouns, 'She/her');
        expect(profile.description, 'Mathematician');
        expect(profile.avatarColor, '#123ABC');
      });

      test('accepts a profile with only a first name', () async {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({'firstName': 'Ada', 'lastName': null}),
            200,
          ),
        );

        final profile = await ProfileService(client: client)
            .getProfile(userId: 'ada@myumanitoba.ca');

        expect(profile.lastName, isNull);
        expect(profile.age, isNull);
        expect(profile.pronouns, isNull);
        expect(profile.description, isNull);
        expect(profile.avatarColor, '#E9DFD2');
      });

      test('throws with the status code when the profile is missing', () async {
        final client = MockClient((_) async => http.Response('', 404));

        expect(
          () =>
              ProfileService(client: client)
                  .getProfile(userId: 'gone@myumanitoba.ca'),
          throwsA(
            isA<Exception>().having(
              (error) => error.toString(),
              'message',
              contains('Profile lookup failed (404)'),
            ),
          ),
        );
      });

      test(
        'getCurrentProfile still reads the signed-in user profile',
        () async {
          late http.Request capturedRequest;
          final client = MockClient((request) async {
            capturedRequest = request;
            return http.Response(jsonEncode({'firstName': 'Ada'}), 200);
          });

          await ProfileService(client: client)
              .getCurrentProfile(userId: 'me-id');

          expect(
            capturedRequest.url,
            Uri.parse('${ApiConfig.baseUrl}/api/v1/users/me/profile'),
          );
        },
      );
    });
  });
}
