
import 'package:flutter/material.dart';

import '../../core/models/ride_agreement.dart';
import '../auth/auth_controller.dart' show extractErrorCode;
import '../join_rides/join_request_service.dart';
import '../join_rides/pending_join_request.dart';

import 'dashboard_response_handler.dart';
import 'dashboard_service.dart';

enum TicketFilter { all, agreements, waitingOffers, waitingRequests }

class DashboardController extends ChangeNotifier {
  DashboardController(
    this._dashboardService, {
    JoinRequestService? joinRequestService,
  }) : _joinRequestService = joinRequestService ?? JoinRequestService();

  final DashboardService _dashboardService;
  final JoinRequestService _joinRequestService;

  bool isLoading = false;
  String? errorMessage;
  List<RideAgreement> agreements = [];

  bool isLoadingPendingJoinRequests = false;
  String? pendingJoinRequestsError;
  List<PendingJoinRequest> pendingJoinRequests = [];

  Future<RideReportDates?> getReportDates({
    required String agreementId,
    required String listingId,
    required RideReportTarget target,
  }) => _dashboardService.getReportDates(
    agreementId: agreementId,
    listingId: listingId,
    target: target,
  );

  Future<void> submitRideReport(
    String agreementId,
    RideReportSubmission report,
  ) => _dashboardService.submitRideReport(agreementId, report);

  Future<void> leaveArrangement(String agreementId) async {
    await _dashboardService.leaveArrangement(agreementId);
    await loadAgreements();
  }

  List<RideAgreement> getFilteredAgreements(
    Set<String> selectedDays, {
    TicketFilter kind = TicketFilter.all,
  }) {
    return agreements.where((agreement) {
      final waiting =
          agreement.id == null &&
          agreement.status.toUpperCase() != 'CANCELLED';

      final matchesKind = switch (kind) {
        TicketFilter.all => true,
        TicketFilter.agreements => agreement.id != null,
        TicketFilter.waitingOffers =>
          waiting && agreement.drivers.isNotEmpty,
        TicketFilter.waitingRequests =>
          waiting && agreement.passengers.isNotEmpty,
      };

      final matchesDays =
          selectedDays.isEmpty ||
          agreement.daysOfWeek.any(selectedDays.contains);

      return matchesKind && matchesDays;
    }).toList();
  }

  /// Returns pending applications belonging to the supplied posting legs.
  ///
  /// Passing both legs of a round trip includes applications associated with
  /// either leg.
  List<PendingJoinRequest> getPendingRequestsFor(
    Iterable<RideAgreement> rides,
  ) {
    final offerIds = <String>{};
    final requestIds = <String>{};

    for (final ride in rides) {
      if (ride.listingType == 'OFFER') {
        offerIds.add(ride.listingId);
      } else if (ride.listingType == 'REQUEST') {
        requestIds.add(ride.listingId);
      }
    }

    return pendingJoinRequests.where((request) {
      return (request.offerId != null &&
              offerIds.contains(request.offerId)) ||
          (request.requestId != null &&
              requestIds.contains(request.requestId));
    }).toList();
  }

  Future<void> loadAgreements() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final data = await _dashboardService.fetchAgreements();
      agreements = data.map(RideAgreement.fromJson).toList();
    } catch (e) {
      errorMessage = DashboardResponseHandler.handleLoadError(
        extractErrorCode(e),
      );
    } finally {
      isLoading = false;
      if (hasListeners) notifyListeners();
    }
  }

  Future<void> loadPendingJoinRequests() async {
    isLoadingPendingJoinRequests = true;
    pendingJoinRequestsError = null;
    notifyListeners();

    try {
      pendingJoinRequests =
          await _joinRequestService.fetchPendingForOwner();
    } catch (e) {
      pendingJoinRequestsError = e.toString();
    } finally {
      isLoadingPendingJoinRequests = false;
      if (hasListeners) notifyListeners();
    }
  }

  Future<void> acceptJoinRequest(int joinId) async {
    await _joinRequestService.accept(joinId);
    await _refreshAfterReview();
  }

  Future<void> rejectJoinRequest(int joinId) async {
    await _joinRequestService.reject(joinId);
    await _refreshAfterReview();
  }

  Future<void> _refreshAfterReview() async {
    await Future.wait([
      loadPendingJoinRequests(),
      loadAgreements(),
    ]);
  }
}
