import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/features/map/models/map_models.dart';
import 'package:http/http.dart' as http;

void main() {
  group('MapRideItem.tryParse', () {
    test('reads the location and copies the ride details', () {
      final raw = <String, Object?>{
        'city': 'Winnipeg',
        'location': {'latitude': 49, 'longitude': -97.5},
      };

      final item = MapRideItem.tryParse(raw, isOffer: true)!;

      expect(item.point.latitude, 49.0);
      expect(item.point.longitude, -97.5);
      expect(item.isOffer, isTrue);
      expect(item.details['city'], 'Winnipeg');

      // Details are a copy, so updating a join status leaves the API data alone
      item.details['city'] = 'Brandon';
      expect(raw['city'], 'Winnipeg');
    });

    for (final location in <Object?>[
      null,
      'Winnipeg',
      {'latitude': 49.9},
      {'longitude': -97.1},
      {'latitude': '49.9', 'longitude': -97.1},
    ]) {
      test('returns null for location $location', () {
        expect(
          MapRideItem.tryParse({'location': location}, isOffer: false),
          isNull,
        );
      });
    }

    test('exposes the ride type and keeps only text days', () {
      final item = MapRideItem.tryParse({
        'rideType': 'arriving',
        'daysOfWeek': ['MONDAY', 3, null, 'MONDAY', 'FRIDAY'],
        'location': {'latitude': 49.9, 'longitude': -97.1},
      }, isOffer: false)!;

      expect(item.rideType, 'arriving');
      expect(item.daysOfWeek, {'MONDAY', 'FRIDAY'});
    });

    test('has no days when the field is missing or not a list', () {
      for (final days in [null, 'MONDAY']) {
        final item = MapRideItem.tryParse({
          'daysOfWeek': days,
          'location': {'latitude': 49.9, 'longitude': -97.1},
        }, isOffer: false)!;
        expect(item.daysOfWeek, isEmpty);
      }
    });
  });

  group('MapFilters', () {
    test('defaults to no filters', () {
      const filters = MapFilters();

      expect(filters.hasActiveFilters, isFalse);
      expect(filters.cityParam, isNull);
      expect(filters.daysOfWeekParam, isNull);
      expect(filters.arrivalTimeParam, isNull);
      expect(filters.departureTimeParam, isNull);
      expect(filters.includesRequests, isTrue);
      expect(filters.includesOffers, isTrue);
      expect(filters.showsArrivalTime, isTrue);
      expect(filters.showsDepartureTime, isTrue);
    });

    test('counts every kind of filter as active', () {
      const time = TimeOfDay(hour: 8, minute: 0);
      for (final filters in const [
        MapFilters(city: 'Winnipeg'),
        MapFilters(daysOfWeek: ['MONDAY']),
        MapFilters(rideType: 'arriving'),
        MapFilters(arrivalTime: time),
        MapFilters(departureTime: time),
        MapFilters(listingView: ListingView.offers),
        MapFilters(onlyOffersLookingForDrivers: true),
      ]) {
        expect(filters.hasActiveFilters, isTrue);
      }
      expect(const MapFilters(city: '').hasActiveFilters, isFalse);
    });

    test('builds API parameters', () {
      const filters = MapFilters(
        city: '  Winnipeg ',
        daysOfWeek: ['FRIDAY', 'MONDAY', 'WEDNESDAY'],
        arrivalTime: TimeOfDay(hour: 7, minute: 5),
        departureTime: TimeOfDay(hour: 16, minute: 30),
      );

      expect(filters.cityParam, 'Winnipeg');
      expect(filters.orderedDaysOfWeek, ['MONDAY', 'WEDNESDAY', 'FRIDAY']);
      expect(filters.daysOfWeekParam, 'MONDAY,WEDNESDAY,FRIDAY');
      expect(filters.arrivalTimeParam, '07:05');
      expect(filters.departureTimeParam, '16:30');
    });

    test('includes sources for the listing view', () {
      const requests = MapFilters(listingView: ListingView.requests);
      const offers = MapFilters(listingView: ListingView.offers);

      expect(requests.includesRequests, isTrue);
      expect(requests.includesOffers, isFalse);
      expect(offers.includesRequests, isFalse);
      expect(offers.includesOffers, isTrue);
    });

    test('shows only the times that apply to the ride type', () {
      const arriving = MapFilters(rideType: 'arriving');
      const departing = MapFilters(rideType: 'departing');
      const roundTrip = MapFilters(rideType: 'roundTrip');

      expect(arriving.showsArrivalTime, isTrue);
      expect(arriving.showsDepartureTime, isFalse);
      expect(departing.showsArrivalTime, isFalse);
      expect(departing.showsDepartureTime, isTrue);
      expect(roundTrip.showsArrivalTime, isTrue);
      expect(roundTrip.showsDepartureTime, isTrue);
    });

    test('matches rides on ride type', () {
      const filters = MapFilters(rideType: 'arriving');

      expect(filters.matches({'rideType': 'arriving'}, isOffer: false), isTrue);
      expect(filters.matches({'rideType': 'departing'}, isOffer: true), isFalse);
      expect(const MapFilters().matches({}, isOffer: true), isTrue);
    });

    test('applies the drivers filter to offers only', () {
      const filters = MapFilters(onlyOffersLookingForDrivers: true);

      expect(filters.matches({'askingForDrivers': true}, isOffer: true), isTrue);
      expect(filters.matches({'askingForDrivers': false}, isOffer: true), isFalse);
      expect(filters.matches({}, isOffer: true), isFalse);
      expect(filters.matches({}, isOffer: false), isTrue);
    });

    test('copyWith keeps omitted values and clears with a null getter', () {
      const time = TimeOfDay(hour: 9, minute: 0);
      const filters = MapFilters(
        city: 'Winnipeg',
        daysOfWeek: ['MONDAY'],
        rideType: 'roundTrip',
        arrivalTime: time,
        departureTime: time,
        listingView: ListingView.offers,
        onlyOffersLookingForDrivers: true,
      );

      final same = filters.copyWith();
      expect(same.city, 'Winnipeg');
      expect(same.daysOfWeek, ['MONDAY']);
      expect(same.rideType, 'roundTrip');
      expect(same.arrivalTime, time);
      expect(same.departureTime, time);
      expect(same.listingView, ListingView.offers);
      expect(same.onlyOffersLookingForDrivers, isTrue);

      final cleared = filters.copyWith(
        city: () => null,
        rideType: () => null,
        arrivalTime: () => null,
        departureTime: () => null,
        daysOfWeek: [],
        listingView: ListingView.all,
        onlyOffersLookingForDrivers: false,
      );
      expect(cleared.hasActiveFilters, isFalse);
    });

    test('copyWith stores days as a list that cannot be changed', () {
      final days = ['MONDAY'];
      final filters = const MapFilters().copyWith(daysOfWeek: days);

      days.add('FRIDAY');
      expect(filters.daysOfWeek, ['MONDAY']);
      expect(() => filters.daysOfWeek.add('SUNDAY'), throwsUnsupportedError);
    });
  });

  group('MapLoadError.fromException', () {
    Exception serviceError(int status) => Exception(
      'Retrieving ride offers failed ($status): {"message":"details"}',
    );

    test('marks a 401 as an expired session', () {
      final error = MapLoadError.fromException(serviceError(401), 'Ride offers');

      expect(error.sessionExpired, isTrue);
      expect(error.detail, isEmpty);
      expect(error.source, 'Ride offers');
    });

    for (final (status, detail) in [
      (400, 'Check your filters and try again.'),
      (403, 'You don’t have permission to view these rides.'),
      (500, 'The server is having trouble. Please try again later.'),
      (503, 'The server is having trouble. Please try again later.'),
      (404, 'Please try again.'),
    ]) {
      test('describes status $status', () {
        final error = MapLoadError.fromException(serviceError(status), 'Rides');

        expect(error.sessionExpired, isFalse);
        expect(error.detail, detail);
      });
    }

    test('describes a lost connection', () {
      final error = MapLoadError.fromException(
        http.ClientException('Connection closed'),
        'Rides',
      );

      expect(error.detail, 'Check your connection and try again.');
    });

    test('only reads the status at the start of a ride service error', () {
      final error = MapLoadError.fromException(
        Exception('Something else: Retrieving ride offers failed (401):'),
        'Rides',
      );

      expect(error.sessionExpired, isFalse);
      expect(error.detail, 'Please try again.');
    });
  });

  group('ride formatting', () {
    test('colours offers orange and requests blue', () {
      expect(rideColor(isOffer: true), Colors.orange);
      expect(rideColor(isOffer: false), Colors.blue);
    });

    test('labels ride types', () {
      expect(rideTypeLabel('arriving'), 'To campus');
      expect(rideTypeLabel('departing'), 'From campus');
      expect(rideTypeLabel('roundTrip'), 'Round trip');
      expect(rideTypeLabel('carpool'), 'carpool');
      expect(rideTypeLabel(null), '');
    });

    test('describes what the poster wants', () {
      expect(
        rideIntentLabel(isOffer: true, rideType: 'arriving'),
        'Offering a ride to campus',
      );
      expect(
        rideIntentLabel(isOffer: false, rideType: 'departing'),
        'Seeking a ride from campus',
      );
      expect(
        rideIntentLabel(isOffer: false, rideType: 'roundTrip'),
        'Seeking a round-trip ride',
      );
      expect(rideIntentLabel(isOffer: true), 'Offering a ride');
    });

    test('formats detail values', () {
      expect(formatDetailValue(null), '');
      expect(formatDetailValue(['MONDAY', 'FRIDAY']), 'MONDAY, FRIDAY');
      expect(formatDetailValue(true), 'Yes');
      expect(formatDetailValue(false), 'No');
      expect(formatDetailValue(3), '3');
    });

    testWidgets('formats API times for the locale', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(formatRideTime(context, '08:30'), '8:30 AM');
      expect(formatRideTime(context, '16:30:00'), '4:30 PM');
      // Anything that isn't a valid time is shown as-is
      for (final value in ['soon', '25:00', '12:60', '-1:00', 'ab:cd']) {
        expect(formatRideTime(context, value), value);
      }
      expect(formatRideTime(context, null), '');
      expect(formatRideTime(context, 830), '');
    });
  });
}
