import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/core/models/ride_agreement.dart';
import 'package:gobison/features/dashboard/dashboard_ride_actions.dart';
import 'package:gobison/features/ride_offer/ride_offer_service.dart';
import 'package:gobison/features/ride_request/ride_request_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const email = 'sam@example.com';

Map<String, dynamic> member(String id) => {'id': id, 'firstName': 'Test'};

RideAgreement agreement({
  Object? id = 1,
  String listingId = 'listing-1',
  String? roundTripId,
  String listingType = 'OFFER',
  String rideType = 'ARRIVAL',
  String status = 'OPEN',
  bool createdByCurrentUser = true,
  List<String> drivers = const [email],
  List<String> passengers = const [],
}) {
  return RideAgreement.fromJson({
    'id': id,
    'listingId': listingId,
    'listingType': listingType,
    'roundTripId': roundTripId,
    'rideType': rideType,
    'origin': 'Winnipeg',
    'destination': 'Campus',
    'daysOfWeek': ['MONDAY'],
    'status': status,
    'createdByCurrentUser': createdByCurrentUser,
    'drivers': [for (final d in drivers) member(d)],
    'passengers': [for (final p in passengers) member(p)],
  });
}

DashboardRideActions buildActions(MockClient client) => DashboardRideActions(
      offers: RideOfferService(client: client),
      requests: RideRequestService(client: client),
    );

void main() {
  final actions = buildActions(
    MockClient((_) async => http.Response('{}', 200)),
  );

  group('groupAgreements', () {
    test('puts both legs of a round trip in one group', () {
      final groups = actions.groupAgreements([
        agreement(listingId: 'a', roundTripId: 'trip'),
        agreement(listingId: 'b', roundTripId: 'trip', rideType: 'DEPARTURE'),
      ]);

      expect(groups, hasLength(1));
      expect(groups.single, hasLength(2));
    });

    test('keeps separate listings in separate groups', () {
      final groups = actions.groupAgreements([
        agreement(listingId: 'a'),
        agreement(listingId: 'b'),
      ]);

      expect(groups, hasLength(2));
    });

    test('puts the arrival leg first', () {
      final groups = actions.groupAgreements([
        agreement(listingId: 'b', roundTripId: 'trip', rideType: 'DEPARTURE'),
        agreement(listingId: 'a', roundTripId: 'trip', rideType: 'ARRIVAL'),
      ]);

      expect(groups.single.map((leg) => leg.listingId), ['a', 'b']);
    });

    test('returns no groups for no agreements', () {
      expect(actions.groupAgreements([]), isEmpty);
    });
  });

  group('editableLegs', () {
    test('allows a one-way ride the user created and is alone in', () {
      final ride = agreement();

      expect(actions.editableLegs(ride, [ride], email), [ride]);
    });

    test('compares the email case-insensitively', () {
      final ride = agreement(drivers: ['SAM@Example.com']);

      expect(actions.editableLegs(ride, [ride], email), [ride]);
    });

    test('rejects a ride the user did not create', () {
      final ride = agreement(createdByCurrentUser: false);

      expect(actions.editableLegs(ride, [ride], email), isEmpty);
    });

    test('rejects a cancelled ride', () {
      final ride = agreement(status: 'cancelled');

      expect(actions.editableLegs(ride, [ride], email), isEmpty);
    });

    test('rejects a ride other people have joined', () {
      final ride = agreement(passengers: ['other@example.com']);

      expect(actions.editableLegs(ride, [ride], email), isEmpty);
    });

    test('allows a complete round trip and returns both legs', () {
      final arrival = agreement(listingId: 'a', roundTripId: 'trip');
      final departure = agreement(
        listingId: 'b',
        roundTripId: 'trip',
        rideType: 'DEPARTURE',
      );

      final legs = actions.editableLegs(arrival, [arrival, departure], email);

      expect(legs.map((leg) => leg.listingId), ['a', 'b']);
    });

    test('rejects a round trip with only one leg on the dashboard', () {
      final arrival = agreement(listingId: 'a', roundTripId: 'trip');

      expect(actions.editableLegs(arrival, [arrival], email), isEmpty);
    });

    test('rejects a round trip if one leg has been cancelled', () {
      final arrival = agreement(listingId: 'a', roundTripId: 'trip');
      final departure = agreement(
        listingId: 'b',
        roundTripId: 'trip',
        rideType: 'DEPARTURE',
        status: 'CANCELLED',
      );

      expect(actions.editableLegs(arrival, [arrival, departure], email), isEmpty);
    });

    test('rejects a round trip whose legs are the same ride type', () {
      final first = agreement(listingId: 'a', roundTripId: 'trip');
      final second = agreement(listingId: 'b', roundTripId: 'trip');

      expect(actions.editableLegs(first, [first, second], email), isEmpty);
    });

    test('ignores agreements from other trips', () {
      final arrival = agreement(listingId: 'a', roundTripId: 'trip');
      final departure = agreement(
        listingId: 'b',
        roundTripId: 'trip',
        rideType: 'DEPARTURE',
      );
      final other = agreement(listingId: 'c', roundTripId: 'other-trip');

      final legs = actions.editableLegs(arrival, [arrival, departure, other], email);

      expect(legs.map((leg) => leg.listingId), ['a', 'b']);
    });
  });

  group('legsToEdit', () {
    final arrival = agreement(listingId: 'a', roundTripId: 'trip');
    final departure = agreement(
      listingId: 'b',
      roundTripId: 'trip',
      rideType: 'DEPARTURE',
    );

    test('puts the ride being edited first for offers', () {
      final legs = actions.legsToEdit(departure, [arrival, departure]);

      expect(legs.map((leg) => leg.listingId), ['b', 'a']);
    });

    test('leaves the order alone for requests', () {
      final requestArrival = agreement(
        listingId: 'a',
        roundTripId: 'trip',
        listingType: 'REQUEST',
      );
      final requestDeparture = agreement(
        listingId: 'b',
        roundTripId: 'trip',
        listingType: 'REQUEST',
        rideType: 'DEPARTURE',
      );

      final legs = actions.legsToEdit(
        requestDeparture,
        [requestArrival, requestDeparture],
      );

      expect(legs.map((leg) => leg.listingId), ['a', 'b']);
    });
  });

  group('loadDetails', () {
    test('loads offer details in the order of the legs', () async {
      final gets = <String>[];
      final client = MockClient((request) async {
        final id = request.url.pathSegments.last;
        gets.add(request.url.path);
        return http.Response(jsonEncode({'offerId': id}), 200);
      });
      final ride = agreement(listingId: 'b');
      final legs = [ride, agreement(listingId: 'a')];

      final details = await buildActions(client).loadDetails(ride, legs);

      expect(details.map((detail) => detail['offerId']), ['b', 'a']);
      expect(gets, everyElement(startsWith('/api/v1/rides/offers/')));
    });
  });

  group('validateDetails', () {
    Map<String, dynamic> offerDetail({
      String id = 'a',
      String rideType = 'arriving',
      String status = 'OPEN',
      Object? seats = 3,
      Object? askingForDrivers = true,
    }) => {
      'offerId': id,
      'roundTripId': null,
      'rideType': rideType,
      'status': status,
      'passengerNum': seats,
      'askingForDrivers': askingForDrivers,
    };

    final ride = agreement(listingId: 'a');

    test('accepts details that match the dashboard', () {
      expect(
        () => actions.validateDetails(ride, [ride], [offerDetail()]),
        returnsNormally,
      );
    });

    test('rejects details for a different listing', () {
      expect(
        () => actions.validateDetails(ride, [ride], [offerDetail(id: 'zzz')]),
        throwsStateError,
      );
    });

    test('rejects a ride type that no longer matches', () {
      expect(
        () => actions.validateDetails(ride, [ride], [offerDetail(rideType: 'departing')]),
        throwsStateError,
      );
    });

    test('rejects a ride that was cancelled in the meantime', () {
      expect(
        () => actions.validateDetails(ride, [ride], [offerDetail(status: 'CANCELLED')]),
        throwsStateError,
      );
    });

    test('rejects an offer with missing or invalid seats', () {
      for (final seats in [null, 0, 'three']) {
        expect(
          () => actions.validateDetails(ride, [ride], [offerDetail(seats: seats)]),
          throwsStateError,
        );
      }
    });

    test('rejects an offer without askingForDrivers', () {
      expect(
        () => actions.validateDetails(ride, [ride], [offerDetail(askingForDrivers: null)]),
        throwsStateError,
      );
    });

    test('does not require seats for requests', () {
      final request = agreement(listingId: 'r', listingType: 'REQUEST');
      final detail = {
        'requestId': 'r',
        'roundTripId': null,
        'rideType': 'arriving',
        'status': 'OPEN',
      };

      expect(
        () => actions.validateDetails(request, [request], [detail]),
        returnsNormally,
      );
    });
  });

  group('reportEligibility', () {
    AgreementMember memberOf(RideAgreement ride, String id) =>
        [...ride.drivers, ...ride.passengers].firstWhere((m) => m.id == id);

    test('a passenger can report the driver', () {
      final ride = agreement(drivers: ['driver@example.com'], passengers: [email]);

      final result = actions.reportEligibility(
        memberOf(ride, 'driver@example.com'),
        ride,
        email,
      );

      expect(result.canReport, isTrue);
      expect(result.reportsDriver, isTrue);
    });

    test('a driver can report a passenger', () {
      final ride = agreement(drivers: [email], passengers: ['rider@example.com']);

      final result = actions.reportEligibility(
        memberOf(ride, 'rider@example.com'),
        ride,
        email,
      );

      expect(result.canReport, isTrue);
      expect(result.reportsDriver, isFalse);
    });

    test('a user cannot report themselves', () {
      final ride = agreement(drivers: [email], passengers: ['rider@example.com']);

      final result = actions.reportEligibility(memberOf(ride, email), ride, email);

      expect(result.canReport, isFalse);
    });

    test('two passengers cannot report each other', () {
      final ride = agreement(
        drivers: ['driver@example.com'],
        passengers: [email, 'rider@example.com'],
      );

      final result = actions.reportEligibility(
        memberOf(ride, 'rider@example.com'),
        ride,
        email,
      );

      expect(result.canReport, isFalse);
    });

    test('cannot report when the agreement has no id', () {
      final ride = agreement(
        id: null,
        drivers: ['driver@example.com'],
        passengers: [email],
      );

      final result = actions.reportEligibility(
        memberOf(ride, 'driver@example.com'),
        ride,
        email,
      );

      expect(result.canReport, isFalse);
    });

    test('ignores case and spaces in the user email', () {
      final ride = agreement(drivers: ['driver@example.com'], passengers: [email]);

      final result = actions.reportEligibility(
        memberOf(ride, 'driver@example.com'),
        ride,
        '  SAM@Example.com ',
      );

      expect(result.canReport, isTrue);
    });
  });
}