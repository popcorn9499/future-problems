import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/features/map/map_controller.dart';
import 'package:gobison/features/map/models/map_models.dart';
import 'package:gobison/features/messages/messaging_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

typedef Respond = FutureOr<http.Response> Function(http.Request request);

Respond ok(String body) =>
    (_) => http.Response(body, 200);
Respond status(int code, [String body = '']) =>
    (_) => http.Response(body, code);

String ride(double lat, double lng, [Map<String, Object?> extra = const {}]) =>
    jsonEncode({
      ...extra,
      'location': {'latitude': lat, 'longitude': lng},
    });

String rides(String key, List<String> items) =>
    '{"$key":[${items.join(',')}]}';

/// Answers the ride and join endpoints and records every request.
class FakeApi {
  FakeApi({Respond? requests, Respond? offers, this.other})
    : requests = requests ?? ok('{}'),
      offers = offers ?? ok('{}');

  Respond requests;
  Respond offers;
  Respond? other;
  final calls = <http.Request>[];

  /// "requests" / "offers" for each ride list fetched, in order.
  List<String> get rideSources => [
    for (final call in calls)
      if (_isRideList(call)) call.url.pathSegments.last,
  ];

  Map<String, String> get lastRideQuery =>
      calls.lastWhere(_isRideList).url.queryParameters;

  static bool _isRideList(http.Request request) =>
      request.method == 'GET' &&
      (request.url.path == '/api/v1/rides/requests' ||
          request.url.path == '/api/v1/rides/offers');

  Future<http.Response> handle(http.Request request) async {
    calls.add(request);
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/rides/requests') {
      return requests(request);
    }
    if (request.method == 'GET' && request.url.path == '/api/v1/rides/offers') {
      return offers(request);
    }
    return other == null ? http.Response('', 404) : other!(request);
  }
}

/// Runs [body] with a controller whose services talk to [api].
Future<void> withController(
  FakeApi api,
  Future<void> Function(CarpoolMapController controller) body,
) {
  return http.runWithClient(() async {
    final controller = CarpoolMapController();
    try {
      await body(controller);
    } finally {
      controller.dispose();
    }
  }, () => MockClient(api.handle));
}

/// Waits for a load that has already started to finish.
Future<void> loaded(CarpoolMapController controller) async {
  for (var i = 0; i < 200 && controller.isLoading; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(controller.isLoading, isFalse, reason: 'load did not finish');
}

MapRideItem offer(Map<String, dynamic> details) => MapRideItem(
  point: const LatLng(49.8951, -97.1384),
  isOffer: true,
  details: details,
);

MapRideItem request(Map<String, dynamic> details) => MapRideItem(
  point: const LatLng(49.8951, -97.1384),
  isOffer: false,
  details: details,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('initial state', () {
    test('starts loading with no filters or rides', () async {
      await withController(FakeApi(), (c) async {
        expect(c.isLoading, isTrue);
        expect(c.rideItems, isEmpty);
        expect(c.filters.hasActiveFilters, isFalse);
        expect(c.mapCenter, CarpoolMapController.defaultCenter);
        expect(c.hasLoadError, isFalse);
        expect(c.sessionExpired, isFalse);
        expect(c.errorMessage, isNull);
        expect(c.loadGeneration, 0);
      });
    });
  });

  group('loading rides', () {
    test('loads requests and offers and centers on the last request', () async {
      final api = FakeApi(
        requests: ok(rides('requests', [ride(50, -97), ride(51, -98)])),
        offers: ok(rides('offers', [ride(55, -99)])),
      );

      await withController(api, (c) async {
        var notifications = 0;
        c.addListener(() => notifications++);

        await c.loadRides();

        expect(api.rideSources, ['requests', 'offers']);
        expect(c.isLoading, isFalse);
        expect(c.rideItems, hasLength(3));
        expect(c.rideItems.where((r) => r.isOffer), hasLength(1));
        expect(c.mapCenter, const LatLng(51, -98));
        expect(c.hasLoadError, isFalse);
        expect(c.loadGeneration, 1);
        expect(notifications, 2); // loading started, loading finished
        expect(() => c.rideItems.clear(), throwsUnsupportedError);
      });
    });

    test('keeps the default center when there are only offers', () async {
      final api = FakeApi(offers: ok(rides('offers', [ride(55, -99)])));

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.mapCenter, CarpoolMapController.defaultCenter);
      });
    });

    test('reads the "data" key and skips rides it cannot place', () async {
      final api = FakeApi(
        requests: ok(
          '{"requests":[{"city":"No location"},"not a ride",'
          '{"location":{"latitude":"49","longitude":-97}},'
          '${ride(50, -97)}]}',
        ),
        offers: ok(rides('data', [ride(55, -99)])),
      );

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.rideItems.map((r) => r.isOffer), [false, true]);
      });
    });

    test('treats a response without a list as no rides', () async {
      final api = FakeApi(requests: ok('{"requests":{"oops":true}}'));

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.rideItems, isEmpty);
        expect(c.hasLoadError, isFalse);
      });
    });

    test('ignores results from a load that a newer load replaced', () async {
      final firstResponse = Completer<http.Response>();
      var requestCalls = 0;
      final api = FakeApi(
        requests: (_) {
          requestCalls++;
          if (requestCalls == 1) return firstResponse.future;
          return http.Response(rides('requests', [ride(50, -97)]), 200);
        },
      );

      await withController(api, (c) async {
        final stale = c.loadRides();
        await c.loadRides();
        expect(c.rideItems.single.point.latitude, 50);

        firstResponse.complete(
          http.Response(rides('requests', [ride(60, -97)]), 200),
        );
        await stale;
        expect(c.rideItems.single.point.latitude, 50);
        expect(c.isLoading, isFalse);
      });
    });

    test('ignores errors from a load that a newer load replaced', () async {
      final firstResponse = Completer<http.Response>();
      var requestCalls = 0;
      final api = FakeApi(
        requests: (_) {
          requestCalls++;
          if (requestCalls == 1) return firstResponse.future;
          return http.Response('{}', 200);
        },
      );

      await withController(api, (c) async {
        final stale = c.loadRides();
        await c.loadRides();
        firstResponse.complete(http.Response('', 500));
        await stale;
        expect(c.errorMessage, isNull);
      });
    });
  });

  group('load errors', () {
    test('shows one message when both sources fail the same way', () async {
      final api = FakeApi(requests: status(500), offers: status(503));

      await withController(api, (c) async {
        await c.loadRides();
        expect(
          c.errorMessage,
          'The server is having trouble. Please try again later.',
        );
        expect(c.hasLoadError, isTrue);
        expect(c.isLoading, isFalse);
      });
    });

    test('names each source when they fail differently', () async {
      final api = FakeApi(requests: status(400), offers: status(403));

      await withController(api, (c) async {
        await c.loadRides();
        expect(
          c.errorMessage,
          'Ride requests couldn’t load. Check your filters and try again.'
          '\n\n'
          'Ride offers couldn’t load. You don’t have permission to view '
          'these rides.',
        );
      });
    });

    test('keeps the rides that did load', () async {
      final api = FakeApi(
        requests: ok(rides('requests', [ride(50, -97)])),
        offers: status(500),
      );

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.rideItems, hasLength(1));
        expect(
          c.errorMessage,
          'Ride offers couldn’t load. The server is having trouble. '
          'Please try again later.',
        );
      });
    });

    test('stops at the first unauthorized response', () async {
      final api = FakeApi(requests: status(401));

      await withController(api, (c) async {
        await c.loadRides();

        expect(api.rideSources, ['requests']);
        expect(c.sessionExpired, isTrue);
        expect(c.errorMessage, isNull);
        expect(c.hasLoadError, isTrue);
        expect(c.isLoading, isFalse);

        // Nothing loads once the session has ended
        final generation = c.loadGeneration;
        await c.loadRides();
        c.submitCity('Winnipeg');
        expect(api.rideSources, ['requests']);
        expect(c.loadGeneration, generation);
      });
    });

    test('an unauthorized offers response also ends the session', () async {
      final api = FakeApi(offers: status(401));

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.sessionExpired, isTrue);
        expect(c.errorMessage, isNull);
      });
    });

    test('acknowledging the current error clears it', () async {
      final api = FakeApi(requests: status(500), offers: status(500));

      await withController(api, (c) async {
        await c.loadRides();
        final generation = c.loadGeneration;

        c.acknowledgeError(generation - 1);
        expect(c.errorMessage, isNotNull);

        c.acknowledgeError(generation);
        expect(c.errorMessage, isNull);
        expect(api.rideSources, hasLength(2));
      });
    });

    test('acknowledging with retry loads again', () async {
      var failures = 2;
      Respond failOnce() =>
          (_) => failures-- > 0
          ? http.Response('', 500)
          : http.Response('{}', 200);
      final api = FakeApi(requests: failOnce(), offers: failOnce());

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.hasLoadError, isTrue);

        c.acknowledgeError(c.loadGeneration, retry: true);
        await loaded(c);

        expect(api.rideSources, hasLength(4));
        expect(c.hasLoadError, isFalse);
      });
    });
  });

  group('filters', () {
    test('sends the filters the API supports', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        c.submitCity('  Winnipeg  ');
        c.setDaysOfWeek(['FRIDAY', 'MONDAY']);
        c.setArrivalTime(const TimeOfDay(hour: 7, minute: 5));
        c.setDepartureTime(const TimeOfDay(hour: 16, minute: 30));
        c.setRideType('roundTrip');
        await loaded(c);

        final query = api.lastRideQuery;
        expect(query['city'], 'Winnipeg');
        expect(query['daysOfWeek'], 'MONDAY,FRIDAY');
        expect(query['arrivalTime'], '07:05');
        expect(query['departureTime'], '16:30');
        expect(query.containsKey('rideType'), isFalse);
        expect(c.filters.hasActiveFilters, isTrue);

        c.clearAllFilters();
        await loaded(c);
        for (final key in [
          'city',
          'daysOfWeek',
          'arrivalTime',
          'departureTime',
        ]) {
          expect(api.lastRideQuery.containsKey(key), isFalse, reason: key);
        }
        expect(c.filters.hasActiveFilters, isFalse);
      });
    });

    test('notifies listeners as soon as a filter changes', () async {
      await withController(FakeApi(), (c) async {
        var notifications = 0;
        c.addListener(() => notifications++);

        c.setDaysOfWeek(['MONDAY']);

        expect(c.filters.daysOfWeek, ['MONDAY']);
        expect(c.isLoading, isTrue);
        expect(notifications, greaterThan(0));
        await loaded(c);
      });
    });

    test('waits for typing to pause before loading a city', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        c.updateCity('W');
        c.updateCity('Wi');
        c.updateCity(' Win ');
        expect(c.filters.city, 'Win');

        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(api.rideSources, isEmpty);

        await Future<void>.delayed(const Duration(milliseconds: 400));
        await loaded(c);
        expect(api.rideSources, ['requests', 'offers']);
        expect(api.lastRideQuery['city'], 'Win');

        c.updateCity('   ');
        expect(c.filters.city, isNull);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        await loaded(c);
      });
    });

    test('submitting the city loads straight away', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        c.updateCity('Win');
        c.submitCity('Winnipeg');
        await loaded(c);
        // The pending typing load was cancelled
        await Future<void>.delayed(const Duration(milliseconds: 400));

        expect(api.rideSources, ['requests', 'offers']);
        expect(api.lastRideQuery['city'], 'Winnipeg');
      });
    });

    test('clears the city and days', () async {
      await withController(FakeApi(), (c) async {
        c.submitCity('Winnipeg');
        c.setDaysOfWeek(['MONDAY']);
        await loaded(c);

        c.clearCity();
        c.clearDaysOfWeek();
        await loaded(c);

        expect(c.filters.city, isNull);
        expect(c.filters.daysOfWeek, isEmpty);
        expect(c.filters.hasActiveFilters, isFalse);
      });
    });

    test('choosing a ride type clears the time that no longer applies', () async {
      const arrival = TimeOfDay(hour: 8, minute: 0);
      const departure = TimeOfDay(hour: 17, minute: 0);

      await withController(FakeApi(), (c) async {
        void setBothTimes() {
          c.setArrivalTime(arrival);
          c.setDepartureTime(departure);
        }

        setBothTimes();
        c.setRideType('arriving');
        expect(c.filters.arrivalTime, arrival);
        expect(c.filters.departureTime, isNull);

        setBothTimes();
        c.setRideType('departing');
        expect(c.filters.arrivalTime, isNull);
        expect(c.filters.departureTime, departure);

        setBothTimes();
        c.setRideType('roundTrip');
        c.setRideType(null);
        expect(c.filters.arrivalTime, arrival);
        expect(c.filters.departureTime, departure);
        expect(c.filters.rideType, isNull);

        c.setArrivalTime(null);
        expect(c.filters.arrivalTime, isNull);
        await loaded(c);
      });
    });

    test('filters ride type and drivers in the app', () async {
      final api = FakeApi(
        requests: ok(
          rides('requests', [
            ride(50, -97, {'rideType': 'arriving'}),
            ride(50, -97, {'rideType': 'departing'}),
          ]),
        ),
        offers: ok(
          rides('offers', [
            ride(50, -97, {'rideType': 'arriving', 'askingForDrivers': true}),
            ride(50, -97, {'rideType': 'arriving', 'askingForDrivers': false}),
            ride(50, -97, {'rideType': 'departing', 'askingForDrivers': true}),
          ]),
        ),
      );

      await withController(api, (c) async {
        await c.loadRides();
        expect(c.rideItems, hasLength(5));

        c.setRideType('arriving');
        await loaded(c);
        expect(c.rideItems, hasLength(3));

        c.setOnlyOffersLookingForDrivers(true);
        await loaded(c);
        expect(c.rideItems.map((r) => r.isOffer), [false, true]);
      });
    });

    test('loads only the sources in the listing view', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        c.setListingView(ListingView.requests);
        await loaded(c);
        expect(api.rideSources, ['requests']);

        api.calls.clear();
        c.setListingView(ListingView.offers);
        await loaded(c);
        expect(api.rideSources, ['offers']);

        api.calls.clear();
        c.setListingView(ListingView.all);
        await loaded(c);
        expect(api.rideSources, ['requests', 'offers']);
      });
    });

    test('choosing the current listing view does nothing', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        var notifications = 0;
        c.addListener(() => notifications++);

        c.setListingView(ListingView.all);

        expect(notifications, 0);
        expect(api.calls, isEmpty);
        expect(c.loadGeneration, 0);
      });
    });

    test('showing only requests turns off the drivers filter', () async {
      await withController(FakeApi(), (c) async {
        c.setOnlyOffersLookingForDrivers(true);
        c.setListingView(ListingView.offers);
        expect(c.filters.onlyOffersLookingForDrivers, isTrue);

        c.setListingView(ListingView.all);
        expect(c.filters.onlyOffersLookingForDrivers, isTrue);

        c.setListingView(ListingView.requests);
        expect(c.filters.onlyOffersLookingForDrivers, isFalse);
        await loaded(c);
      });
    });
  });

  group('joining rides', () {
    test('submits a join request for an offer', () async {
      final api = FakeApi(
        other: (_) => http.Response('{"joinId":1,"status":"PENDING"}', 201),
      );

      await withController(api, (c) async {
        final item = offer({'offerId': 'offer-1', 'arrivalId': 'arrival-1'});

        final outcome = await c.submitJoinRequest(item);

        expect(outcome.updated, isTrue);
        expect(outcome.status, 'PENDING');
        expect(outcome.error, isNull);
        expect(item.details['joinRequestStatus'], 'PENDING');
        expect(api.calls.single.method, 'POST');
        expect(
          api.calls.single.url.path,
          '/api/v1/rides/offers/offer-1/join-offers',
        );
      });
    });

    for (final (name, details, id) in [
      ('a request', {'requestId': 'request-1'}, 'request-1'),
      ('a round trip', {'arrivalId': 'arrival-1', 'departureId': 'dep-1'}, 'arrival-1'),
      ('a departure', {'departureId': 'dep-1'}, 'dep-1'),
    ]) {
      test('uses the right ID to join $name', () async {
        final api = FakeApi(other: status(201, '{"status":"PENDING"}'));

        await withController(api, (c) async {
          await c.submitJoinRequest(
            request(Map<String, dynamic>.of(details)),
          );
          expect(
            api.calls.single.url.path,
            '/api/v1/rides/requests/$id/join-requests',
          );
        });
      });
    }

    test('treats ALREADY_REQUESTED as pending', () async {
      final api = FakeApi(other: status(409, '{"code":"ALREADY_REQUESTED"}'));

      await withController(api, (c) async {
        final item = offer({'offerId': 'offer-1'});
        final outcome = await c.submitJoinRequest(item);

        expect(outcome.updated, isTrue);
        expect(outcome.status, 'PENDING');
        expect(item.details['joinRequestStatus'], 'PENDING');
      });
    });

    test('returns the error when joining fails', () async {
      final api = FakeApi(other: status(409, '{"code":"ALREADY_JOINED"}'));

      await withController(api, (c) async {
        final item = offer({'offerId': 'offer-1'});
        final outcome = await c.submitJoinRequest(item);

        expect(outcome.updated, isFalse);
        expect(outcome.error, 'You are already part of this ride.');
        expect(item.details.containsKey('joinRequestStatus'), isFalse);
      });
    });

    test('fails without calling the API when the ride has no ID', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        for (final item in [offer({'offerId': ''}), request({})]) {
          final outcome = await c.submitJoinRequest(item);
          expect(outcome.updated, isFalse);
          expect(
            outcome.error,
            'Unable to submit your join request. Please try again.',
          );
        }
        expect(api.calls, isEmpty);
      });
    });

    test('cancels a pending join request', () async {
      final api = FakeApi(other: status(204));

      await withController(api, (c) async {
        final item = offer({
          'offerId': 'offer-1',
          'joinRequestStatus': 'PENDING',
        });

        final outcome = await c.cancelJoinRequest(item);

        expect(outcome.updated, isTrue);
        expect(outcome.status, isNull);
        expect(item.details['joinRequestStatus'], isNull);
        expect(api.calls.single.method, 'DELETE');
        expect(
          api.calls.single.url.path,
          '/api/v1/rides/offers/offer-1/join-offers',
        );
      });
    });

    test('cancels a join request on a ride request', () async {
      final api = FakeApi(other: status(204));

      await withController(api, (c) async {
        await c.cancelJoinRequest(request({'requestId': 'request-1'}));
        expect(
          api.calls.single.url.path,
          '/api/v1/rides/requests/request-1/join-requests',
        );
      });
    });

    test('reloads the map when the poster already answered', () async {
      final api = FakeApi(
        other: status(409, '{"code":"JOIN_REQUEST_NOT_PENDING"}'),
      );

      await withController(api, (c) async {
        final item = offer({
          'offerId': 'offer-1',
          'joinRequestStatus': 'PENDING',
        });

        final outcome = await c.cancelJoinRequest(item);
        await loaded(c);

        expect(outcome.updated, isFalse);
        expect(
          outcome.error,
          "This request has already been answered, so it can't be cancelled.",
        );
        expect(item.details['joinRequestStatus'], 'PENDING');
        expect(api.rideSources, ['requests', 'offers']);
      });
    });

    test('cancelling without an ID changes nothing', () async {
      final api = FakeApi();

      await withController(api, (c) async {
        final outcome = await c.cancelJoinRequest(offer({}));

        expect(outcome.updated, isFalse);
        expect(api.calls, isEmpty);
      });
    });
  });

  group('lifecycle', () {
    test('creates chat controllers for the caller to dispose', () async {
      await withController(FakeApi(), (c) async {
        final chat = c.createMessagingController();
        expect(chat, isA<MessagingController>());
        chat.dispose();
      });
    });

    test('ignores a load that finishes after dispose', () async {
      final pending = Completer<http.Response>();

      await http.runWithClient(
        () async {
          final c = CarpoolMapController();
          final load = c.loadRides();
          var notifications = 0;
          c.addListener(() => notifications++);

          c.dispose();
          pending.complete(
            http.Response(rides('requests', [ride(50, -97)]), 200),
          );
          await load;
          await c.loadRides();

          expect(notifications, 0);
          expect(c.rideItems, isEmpty);
        },
        () => MockClient(
          (request) => request.url.path.endsWith('/requests')
              ? pending.future
              : Future.value(http.Response('{}', 200)),
        ),
      );
    });

    test('dispose cancels a pending city load', () async {
      final api = FakeApi();

      await http.runWithClient(() async {
        final c = CarpoolMapController()..updateCity('Winnipeg');
        c.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(api.calls, isEmpty);
      }, () => MockClient(api.handle));
    });
  });
}
