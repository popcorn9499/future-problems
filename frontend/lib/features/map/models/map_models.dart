import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// A ride request or offer prepared for display on the map.
class MapRideItem {
  const MapRideItem({
    required this.point,
    required this.isOffer,
    required this.details,
  });

  /// Builds an item from a ride returned by the API, or returns null when the
  /// ride has no usable location.
  static MapRideItem? tryParse(
    Map<dynamic, dynamic> ride, {
    required bool isOffer,
  }) {
    final location = ride['location'];
    if (location is! Map) return null;

    final lat = location['latitude'];
    final lng = location['longitude'];
    if (lat is! num || lng is! num) return null;

    return MapRideItem(
      point: LatLng(lat.toDouble(), lng.toDouble()),
      isOffer: isOffer,
      details: Map<String, dynamic>.from(ride),
    );
  }

  /// Approximate pickup point from the API (not the exact address).
  final LatLng point;

  /// true = offer (orange), false = request (blue).
  final bool isOffer;

  /// Raw fields from the API. Kept mutable so the join request status can be
  /// updated in place after the user joins or cancels.
  final Map<String, dynamic> details;

  dynamic get rideType => details['rideType'];

  Set<String> get daysOfWeek {
    final days = details['daysOfWeek'];
    return days is List ? days.whereType<String>().toSet() : <String>{};
  }
}

/// Which kinds of listings the map shows.
enum ListingView { all, requests, offers }

/// The active map filters. Null or empty values are left out of API requests.
@immutable
class MapFilters {
  const MapFilters({
    this.city,
    this.daysOfWeek = const [],
    this.rideType,
    this.departureTime,
    this.arrivalTime,
    this.listingView = ListingView.all,
    this.onlyOffersLookingForDrivers = false,
  });

  static const List<String> daysOfWeekOptions = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];

  static const List<String> rideTypeOptions = [
    'arriving',
    'departing',
    'roundTrip',
  ];

  final String? city;
  final List<String> daysOfWeek;
  final String? rideType;
  final TimeOfDay? departureTime;
  final TimeOfDay? arrivalTime;
  final ListingView listingView;
  final bool onlyOffersLookingForDrivers;

  bool get hasActiveFilters =>
      (city?.isNotEmpty ?? false) ||
      daysOfWeek.isNotEmpty ||
      rideType != null ||
      departureTime != null ||
      arrivalTime != null ||
      listingView != ListingView.all ||
      onlyOffersLookingForDrivers;

  bool get includesRequests => listingView != ListingView.offers;
  bool get includesOffers => listingView != ListingView.requests;

  /// A "from campus" ride has no arrival time, a "to campus" ride no departure.
  bool get showsArrivalTime => rideType != 'departing';
  bool get showsDepartureTime => rideType != 'arriving';

  /// Selected days in calendar order.
  List<String> get orderedDaysOfWeek =>
      daysOfWeekOptions.where(daysOfWeek.contains).toList();

  // ---------------------------- API parameters ----------------------------

  String? get cityParam => city?.trim();

  /// e.g. "MONDAY,TUESDAY,THURSDAY"
  String? get daysOfWeekParam =>
      daysOfWeek.isEmpty ? null : orderedDaysOfWeek.join(',');

  String? get departureTimeParam => _formatTime(departureTime);
  String? get arrivalTimeParam => _formatTime(arrivalTime);

  /// Checks the filters the API can't apply itself.
  bool matches(Map<dynamic, dynamic> ride, {required bool isOffer}) {
    if (isOffer &&
        onlyOffersLookingForDrivers &&
        ride['askingForDrivers'] != true) {
      return false;
    }
    // TODO: send rideType to the API once it supports it, then drop this.
    if (rideType != null && ride['rideType'] != rideType) return false;
    return true;
  }

  /// Nullable fields take a getter so they can be cleared:
  /// `copyWith(city: () => null)`.
  MapFilters copyWith({
    ValueGetter<String?>? city,
    List<String>? daysOfWeek,
    ValueGetter<String?>? rideType,
    ValueGetter<TimeOfDay?>? departureTime,
    ValueGetter<TimeOfDay?>? arrivalTime,
    ListingView? listingView,
    bool? onlyOffersLookingForDrivers,
  }) {
    return MapFilters(
      city: city != null ? city() : this.city,
      daysOfWeek: daysOfWeek != null
          ? List.unmodifiable(daysOfWeek)
          : this.daysOfWeek,
      rideType: rideType != null ? rideType() : this.rideType,
      departureTime: departureTime != null
          ? departureTime()
          : this.departureTime,
      arrivalTime: arrivalTime != null ? arrivalTime() : this.arrivalTime,
      listingView: listingView ?? this.listingView,
      onlyOffersLookingForDrivers:
          onlyOffersLookingForDrivers ?? this.onlyOffersLookingForDrivers,
    );
  }

  /// HH:mm, 24-hour.
  static String? _formatTime(TimeOfDay? time) {
    if (time == null) return null;
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// Why one source of rides (requests or offers) couldn't be loaded.
class MapLoadError {
  const MapLoadError({
    required this.source,
    required this.detail,
    this.sessionExpired = false,
  });

  /// Turns an exception thrown by a ride service into a user-facing error.
  factory MapLoadError.fromException(Object error, String source) {
    // The ride services include the status before the response body.
    final status = int.tryParse(
      _statusPattern.firstMatch(error.toString())?.group(1) ?? '',
    );
    if (status == 401) {
      return MapLoadError(source: source, detail: '', sessionExpired: true);
    }

    final detail = switch (status) {
      400 => 'Check your filters and try again.',
      403 => 'You don’t have permission to view these rides.',
      final int code when code >= 500 =>
        'The server is having trouble. Please try again later.',
      _ when error is http.ClientException =>
        'Check your connection and try again.',
      _ => 'Please try again.',
    };
    return MapLoadError(source: source, detail: detail);
  }

  static final _statusPattern = RegExp(
    r'^Exception: Retrieving ride (?:requests|offers) failed \(([45]\d\d)\):',
  );

  /// Which list failed, e.g. "Ride requests".
  final String source;

  /// What the user can do about it. Empty when the session expired.
  final String detail;

  final bool sessionExpired;
}

/// Orange for offers, blue for requests.
MaterialColor rideColor({required bool isOffer}) =>
    isOffer ? Colors.orange : Colors.blue;

/// Short label for a ride type, e.g. "To campus".
String rideTypeLabel(dynamic rideType) {
  return switch (rideType) {
    'arriving' => 'To campus',
    'departing' => 'From campus',
    'roundTrip' => 'Round trip',
    _ => formatDetailValue(rideType),
  };
}

/// e.g. "Offering a ride to campus".
String rideIntentLabel({required bool isOffer, dynamic rideType}) {
  final action = isOffer ? 'Offering' : 'Seeking';
  final ride = switch (rideType) {
    'arriving' => 'a ride to campus',
    'departing' => 'a ride from campus',
    'roundTrip' => 'a round-trip ride',
    _ => 'a ride',
  };
  return '$action $ride';
}

/// Formats an API time ("HH:mm" or "HH:mm:ss") in the user's locale.
/// Returns anything it can't parse unchanged, and '' for non-strings.
String formatRideTime(BuildContext context, Object? value) {
  if (value is! String) return '';
  final parts = value.split(':');
  if (parts.length < 2) return value;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null ||
      hour < 0 ||
      hour > 23 ||
      minute == null ||
      minute < 0 ||
      minute > 59) {
    return value;
  }
  return TimeOfDay(hour: hour, minute: minute).format(context);
}

/// null/missing -> '', lists -> "MONDAY, FRIDAY", booleans -> Yes/No
String formatDetailValue(dynamic value) {
  if (value == null) return '';
  if (value is List) return value.join(', ');
  if (value is bool) return value ? 'Yes' : 'No';
  return value.toString();
}
