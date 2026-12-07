import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/services/session_service.dart';
import '../join_rides/join_request_controller.dart';
import '../join_rides/join_request_service.dart';
import '../map/models/map_models.dart';
import '../messages/messaging_controller.dart';
import '../messages/messaging_service.dart';
import '../messages/models/conversation.dart';
import '../ride_offer/ride_offer_service.dart';
import '../ride_request/ride_request_service.dart';

/// What happened when the user asked to join a ride or cancel that request.
class JoinRequestOutcome {
  const JoinRequestOutcome.updated(this.status) : updated = true, error = null;
  const JoinRequestOutcome.failed(this.error) : updated = false, status = null;

  /// Whether the join request status changed.
  final bool updated;

  /// The new status when [updated]: PENDING, or null after a cancel.
  final String? status;

  /// Message to show when the action failed. May be null.
  final String? error;
}

/// Logic behind the carpool map: holds the filters, loads rides, tracks the
/// loading and error state, and runs the actions offered on a ride (joining,
/// cancelling, messaging).
///
/// The controller owns the services it is given and closes them in [dispose].
class CarpoolMapController extends ChangeNotifier {
  CarpoolMapController({
    RideOfferService? rideOfferService,
    RideRequestService? rideRequestService,
    JoinRequestController? joinRequestController,
    MessagingService? messagingService,
  }) : _rideOfferService = rideOfferService ?? RideOfferService(),
       _rideRequestService = rideRequestService ?? RideRequestService(),
       _joinRequestController =
           joinRequestController ?? JoinRequestController(JoinRequestService()),
       _messagingService = messagingService ?? MessagingService();

  /// Winnipeg, used until a ride request gives a better center.
  static const LatLng defaultCenter = LatLng(49.8951, -97.1384);

  static const Duration _cityDebounce = Duration(milliseconds: 350);

  final RideOfferService _rideOfferService;
  final RideRequestService _rideRequestService;
  final JoinRequestController _joinRequestController;
  final MessagingService _messagingService;

  final List<MapRideItem> _rideItems = [];
  MapFilters _filters = const MapFilters();
  LatLng _mapCenter = defaultCenter;
  bool _isLoading = true;
  String? _errorMessage;
  bool _sessionExpired = false;
  int _loadGeneration = 0;
  Timer? _cityDebounceTimer;
  bool _disposed = false;

  // ================================ State ================================

  UnmodifiableListView<MapRideItem> get rideItems =>
      UnmodifiableListView(_rideItems);
  MapFilters get filters => _filters;
  LatLng get mapCenter => _mapCenter;
  bool get isLoading => _isLoading;

  /// Message for a load that failed for a reason other than an expired session.
  String? get errorMessage => _errorMessage;
  bool get sessionExpired => _sessionExpired;
  bool get hasLoadError => _sessionExpired || _errorMessage != null;

  /// Increases with every load, so stale results and errors can be ignored.
  int get loadGeneration => _loadGeneration;

  // =============================== Filters ===============================

  /// While the user types: updates the city now, reloads after a short pause.
  void updateCity(String value) {
    _setFilters(_filters.copyWith(city: () => _normalizeCity(value)));
    _cityDebounceTimer?.cancel();
    _cityDebounceTimer = Timer(_cityDebounce, loadRides);
  }

  /// When the user submits the city field: reloads straight away.
  void submitCity(String value) {
    _setFilters(_filters.copyWith(city: () => _normalizeCity(value)));
    loadRides();
  }

  void clearCity() {
    _setFilters(_filters.copyWith(city: () => null));
    loadRides();
  }

  void setDaysOfWeek(List<String> days) {
    _setFilters(_filters.copyWith(daysOfWeek: days));
    loadRides();
  }

  void clearDaysOfWeek() => setDaysOfWeek(const []);

  /// Also clears the time that doesn't apply to the chosen ride type.
  void setRideType(String? rideType) {
    _setFilters(
      _filters.copyWith(
        rideType: () => rideType,
        departureTime: rideType == 'arriving' ? () => null : null,
        arrivalTime: rideType == 'departing' ? () => null : null,
      ),
    );
    loadRides();
  }

  void setArrivalTime(TimeOfDay? time) {
    _setFilters(_filters.copyWith(arrivalTime: () => time));
    loadRides();
  }

  void setDepartureTime(TimeOfDay? time) {
    _setFilters(_filters.copyWith(departureTime: () => time));
    loadRides();
  }

  void setListingView(ListingView view) {
    if (view == _filters.listingView) return;
    _setFilters(
      _filters.copyWith(
        listingView: view,
        // The drivers filter only applies to offers.
        onlyOffersLookingForDrivers: view == ListingView.requests
            ? false
            : null,
      ),
    );
    loadRides();
  }

  void setOnlyOffersLookingForDrivers(bool value) {
    _setFilters(_filters.copyWith(onlyOffersLookingForDrivers: value));
    loadRides();
  }

  void clearAllFilters() {
    _setFilters(const MapFilters());
    loadRides();
  }

  void _setFilters(MapFilters filters) {
    _filters = filters;
    _notify();
  }

  static String? _normalizeCity(String value) =>
      value.trim().isEmpty ? null : value.trim();

  // =============================== Loading ===============================

  /// Fetches requests and offers for the current filters.
  Future<void> loadRides() async {
    _cityDebounceTimer?.cancel();
    if (_sessionExpired || _disposed) return;

    final generation = ++_loadGeneration;
    final filters = _filters;
    _isLoading = true;
    _rideItems.clear();
    _errorMessage = null;
    _notify();

    final errors = <MapLoadError>[];
    try {
      final rides = await _fetchRides(filters, errors);
      if (_disposed || _sessionExpired) return;
      final expired = errors.any((error) => error.sessionExpired);
      if (!expired && generation != _loadGeneration) return;

      final lastRequest = rides.where((ride) => !ride.isOffer).lastOrNull;
      if (lastRequest != null) _mapCenter = lastRequest.point;

      _rideItems.addAll(rides);
      _isLoading = false;
      _sessionExpired = expired;
      if (errors.isNotEmpty && !expired) _errorMessage = _combine(errors);
      _notify();
    } catch (e) {
      if (_disposed || _sessionExpired) return;
      final error = MapLoadError.fromException(e, 'Rides');
      if (!error.sessionExpired && generation != _loadGeneration) return;

      _isLoading = false;
      _sessionExpired = error.sessionExpired;
      _errorMessage = error.sessionExpired ? null : error.detail;
      _notify();
    }
  }

  /// Call when the error dialog for [generation] closes. Clears the error and
  /// reloads if [retry], unless a newer load has started since.
  void acknowledgeError(int generation, {bool retry = false}) {
    if (_disposed || generation != _loadGeneration) return;
    _errorMessage = null;
    _notify();
    if (retry) loadRides();
  }

  Future<void> clearSession() => SessionService.clearSession();

  Future<List<MapRideItem>> _fetchRides(
    MapFilters filters,
    List<MapLoadError> errors,
  ) async {
    final rides = <MapRideItem>[];

    if (filters.includesRequests) {
      try {
        final data = await _rideRequestService.retrieveRideRequests(
          city: filters.cityParam,
          daysOfWeek: filters.daysOfWeekParam,
          // rideType isn't supported by the API yet; MapFilters.matches
          // filters on it instead.
          departureTime: filters.departureTimeParam,
          arrivalTime: filters.arrivalTimeParam,
        );
        rides.addAll(_parseRides(data, 'requests', filters, isOffer: false));
      } catch (e) {
        final error = MapLoadError.fromException(e, 'Ride requests');
        errors.add(error);
        if (error.sessionExpired) return rides;
      }
    }

    if (filters.includesOffers) {
      try {
        final data = await _rideOfferService.retrieveRideOffers(
          city: filters.cityParam,
          daysOfWeek: filters.daysOfWeekParam,
          // See above: rideType is filtered client-side for now.
          departureTime: filters.departureTimeParam,
          arrivalTime: filters.arrivalTimeParam,
        );
        rides.addAll(_parseRides(data, 'offers', filters, isOffer: true));
      } catch (e) {
        errors.add(MapLoadError.fromException(e, 'Ride offers'));
      }
    }

    return rides;
  }

  /// Reads the list under [key] (or "data") and keeps rides that pass the
  /// client-side filters and have a location.
  static List<MapRideItem> _parseRides(
    dynamic data,
    String key,
    MapFilters filters, {
    required bool isOffer,
  }) {
    final list = data is List ? data : (data[key] ?? data['data']);
    if (list is! List) return const [];

    final rides = <MapRideItem>[];
    for (final ride in list) {
      if (ride is! Map || !filters.matches(ride, isOffer: isOffer)) continue;
      final item = MapRideItem.tryParse(ride, isOffer: isOffer);
      if (item != null) rides.add(item);
    }
    return rides;
  }

  static String _combine(List<MapLoadError> errors) {
    final sameDetail =
        errors.length > 1 &&
        errors.every((error) => error.detail == errors.first.detail);
    if (sameDetail) return errors.first.detail;
    return errors
        .map((error) => '${error.source} couldn’t load. ${error.detail}')
        .join('\n\n');
  }

  // ============================ Ride actions =============================

  Future<JoinRequestOutcome> submitJoinRequest(MapRideItem item) async {
    final id = _joinTargetId(item);
    var success = false;
    if (id != null) {
      success = item.isOffer
          ? await _joinRequestController.submitForOffer(id)
          : await _joinRequestController.submitForRequest(id);
    }

    if (success || _joinRequestController.errorCode == 'ALREADY_REQUESTED') {
      item.details['joinRequestStatus'] = 'PENDING';
      return const JoinRequestOutcome.updated('PENDING');
    }
    return JoinRequestOutcome.failed(
      _joinRequestController.errorMessage ??
          'Unable to submit your join request. Please try again.',
    );
  }

  Future<JoinRequestOutcome> cancelJoinRequest(MapRideItem item) async {
    final id = _joinTargetId(item);
    var success = false;
    if (id != null) {
      success = item.isOffer
          ? await _joinRequestController.cancelForOffer(id)
          : await _joinRequestController.cancelForRequest(id);
    }

    final errorCode = _joinRequestController.errorCode;
    // The poster already answered, so the map data is out of date.
    if (errorCode == 'JOIN_REQUEST_NOT_PENDING') unawaited(loadRides());

    if (success || errorCode == 'JOIN_REQUEST_NOT_FOUND') {
      item.details['joinRequestStatus'] = null;
      return const JoinRequestOutcome.updated(null);
    }
    return JoinRequestOutcome.failed(_joinRequestController.errorMessage);
  }

  /// A full round trip has no offerId/requestId, only arrivalId/departureId.
  static String? _joinTargetId(MapRideItem item) {
    final details = item.details;
    final id =
        details[item.isOffer ? 'offerId' : 'requestId'] ??
        details['arrivalId'] ??
        details['departureId'];
    return id is String && id.isNotEmpty ? id : null;
  }

  Future<Conversation> startConversation(String recipientId) =>
      _messagingService.startConversation(recipientId);

  /// A controller for a chat page. The caller disposes it.
  MessagingController createMessagingController() =>
      MessagingController(messagingService: _messagingService);

  // ============================== Lifecycle ==============================

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cityDebounceTimer?.cancel();
    _messagingService.close();
    _joinRequestController.dispose();
    super.dispose();
  }
}
