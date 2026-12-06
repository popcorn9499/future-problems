import '../../core/models/ride_agreement.dart';
import '../ride_offer/ride_offer_service.dart';
import '../ride_request/ride_request_service.dart';

//dashboard logic for grouping round trips, cancelling, and editing rides
class DashboardRideActions {
  DashboardRideActions({
    required RideOfferService offers,
    required RideRequestService requests,
  })  : _offers = offers,
        _requests = requests;

  final RideOfferService _offers;
  final RideRequestService _requests;

  //groups agreements by round trip, arrival legs first
  List<List<RideAgreement>> groupAgreements(List<RideAgreement> agreements) {
    final groups = <String, List<RideAgreement>>{};
    for (final agreement in agreements) {
      final key = agreement.roundTripId != null
          ? 'roundTrip:${agreement.roundTripId}'
          : 'listing:${agreement.listingId}';

      groups.putIfAbsent(key, () => []).add(agreement);
    }

    return groups.values.map((group) {
      group.sort((a, b) {
        if (a.rideType == 'ARRIVAL' && b.rideType != 'ARRIVAL') {
          return -1;
        }
        if (b.rideType == 'ARRIVAL' && a.rideType != 'ARRIVAL') {
          return 1;
        }
        return 0;
      });

      return group;
    }).toList();
  }

  //returns true if the server confirmed the cancellation
  Future<bool> cancelOnServer(RideAgreement ride) async {
    if (ride.listingType == 'OFFER') {
      final result = await _offers.cancelRideOffer(ride.listingId, confirmParticipants: true);
      return result == RideOfferCancellationResult.cancelled;
    }
    final result = await _requests.cancelRideRequest(ride.listingId, confirmParticipants: true);
    return result == RideRequestCancellationResult.cancelled;
  }

  // the legs of RideAgreement ride the current user can edit, or empty if it can't be edited
  List<RideAgreement> editableLegs(
    RideAgreement ride,
    List<RideAgreement> allAgreements,
    String userEmail,
  ) {
    final tripId = ride.roundTripId;
    final legs = tripId == null
        ? [ride]
        : allAgreements.where((leg) => leg.roundTripId == tripId).toList();
    final email = userEmail.toLowerCase();
    for (final leg in legs) {
      if (!leg.createdByCurrentUser || leg.listingType != ride.listingType ||
          leg.status.toUpperCase() == 'CANCELLED' ||
          [...leg.drivers, ...leg.passengers].any((member) => member.id.toLowerCase() != email)) {
        return [];
      }
    }
    final unique = {for (final leg in legs) leg.listingId: leg}.values.toList();
    if (tripId != null && (unique.length != 2 ||
        !unique.any((leg) => leg.rideType == 'ARRIVAL') ||
        !unique.any((leg) => leg.rideType == 'DEPARTURE'))) {
      return [];
    }
    return unique;
  }
  
// for offers, put the ride being edited first: the edit dialog shows and saves the first leg's details (city, seats, offer id).
  List<RideAgreement> legsToEdit(RideAgreement ride, List<RideAgreement> editable) =>
      ride.listingType == 'OFFER'
          ? [ride, ...editable.where((leg) => leg.listingId != ride.listingId)]
          : editable;

  /// Loads the current details for each leg from the right service.
  Future<List<Map<String, dynamic>>> loadDetails(
    RideAgreement ride,
    List<RideAgreement> legs,
  ) {
    final load = ride.listingType == 'OFFER'
        ? _offers.getRideOfferDetails
        : _requests.getRideRequestDetails;
    return Future.wait(legs.map((leg) => load(leg.listingId)));
  }

  /// throws a StateError if the loaded details no longer match the dashboard
  void validateDetails(
    RideAgreement ride,
    List<RideAgreement> legs,
    List<Map<String, dynamic>> details,
  ) {
    final isOffer = ride.listingType == 'OFFER';
    for (var i = 0; i < legs.length; i++) {
      final detail = details[i];
      final type = legs[i].rideType == 'ARRIVAL' ? 'arriving' : 'departing';
      if (detail[isOffer ? 'offerId' : 'requestId'] != legs[i].listingId ||
          detail['roundTripId'] != legs[i].roundTripId ||
          detail['rideType'] != type || detail['status'] == 'CANCELLED') {
        throw StateError('Ride details changed');
      }
      final seats = detail['passengerNum'];
      if (isOffer && (seats is! int || seats < 1 || detail['askingForDrivers'] is! bool)) {
        throw StateError('Incomplete offer details');
      }
    }
  }

  /// Whether the current user may report a member in their agreement
  ///  passengers can report drivers and drivers can report passengers, never themselves
  /// reportsDriver says which of the two it is
  ({bool canReport, bool reportsDriver}) reportEligibility(
    AgreementMember member,
    RideAgreement agreement,
    String userEmail,
  ) {
    final reporterId = userEmail.trim().toLowerCase();
    final reportedId = member.id.trim().toLowerCase();
    final drivers = agreement.drivers.map((driver) => driver.id.trim().toLowerCase()).toSet();
    final passengers = agreement.passengers.map((passenger) => passenger.id.trim().toLowerCase()).toSet();

    final reportsDriver = passengers.contains(reporterId) && drivers.contains(reportedId);
    final reportsPassenger = drivers.contains(reporterId) && passengers.contains(reportedId);
    final canReport = agreement.id?.isNotEmpty == true &&
        agreement.listingId.isNotEmpty &&
        reporterId.isNotEmpty &&
        reportedId.isNotEmpty &&
        reporterId != reportedId &&
        (reportsDriver || reportsPassenger);
    return (canReport: canReport, reportsDriver: reportsDriver);
  }
}
