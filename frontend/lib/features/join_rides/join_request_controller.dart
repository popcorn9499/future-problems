import 'package:flutter/material.dart';

import 'join_request_service.dart';

class JoinRequestController extends ChangeNotifier {
  JoinRequestController(this._joinRequestService);

  final JoinRequestService _joinRequestService;

  bool isLoading = false;
  String? errorMessage;

  /// Reason code of the last failure, e.g. ALREADY_REQUESTED.
  String? errorCode;
  Map<String, dynamic>? submittedJoinRequest;

  Future<bool> submitForOffer(String offerId) {
    return _submit(() => _joinRequestService.submitForOffer(offerId));
  }

  Future<bool> submitForRequest(String requestId) {
    return _submit(() => _joinRequestService.submitForRequest(requestId));
  }

  Future<bool> _submit(Future<Map<String, dynamic>> Function() submit) async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    errorCode = null;
    submittedJoinRequest = null;
    notifyListeners();

    try {
      submittedJoinRequest = await submit();
      return true;
    } catch (e) {
      errorCode = e is JoinRequestException ? e.code : null;
      errorMessage = _handleError(extractErrorCode(e), errorCode);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  String _handleError(int status, String? reason) {
    switch (reason) {
      case 'ALREADY_REQUESTED':
        return 'You have already asked to join this posting.';
      case 'ALREADY_JOINED':
        return 'You are already part of this ride.';
      case 'POSTING_CLOSED':
        return 'This posting is no longer accepting requests.';
      case 'OWN_POSTING':
        return "You can't join your own posting.";
      case 'POSTING_NOT_FOUND':
        return 'This ride posting could not be found.';
    }

    switch (status) {
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'Make sure your email is verified before asking to join.';
      case 500:
        return 'Something went wrong. Please try again later.';
      default:
        return 'Unable to submit your join request. Please try again.';
    }
  }

  Future<bool> cancelForOffer(String offerId) =>
    _cancel(() => _joinRequestService.cancelForOffer(offerId));

  Future<bool> cancelForRequest(String requestId) =>
      _cancel(() => _joinRequestService.cancelForRequest(requestId));

  Future<bool> _cancel(Future<void> Function() cancel) async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    errorCode = null;
    notifyListeners();

    try {
      await cancel();
      return true;
    } catch (e) {
      errorCode = e is JoinRequestException ? e.code : null;
      errorMessage = _handleCancelError(extractErrorCode(e), errorCode);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  String _handleCancelError(int status, String? reason) {
    switch (reason) {
      case 'JOIN_REQUEST_NOT_PENDING':
        return "This request has already been answered, so it can't be cancelled.";
      case 'JOIN_REQUEST_NOT_FOUND':
        return 'This join request no longer exists.';
    }
    switch (status) {
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 500:
        return 'Something went wrong. Please try again later.';
      default:
        return 'Unable to cancel your join request. Please try again.';
    }
  }
}

int extractErrorCode(Object e) {
  final match = RegExp(r'\((\d{3})\)').firstMatch(e.toString());
  return match == null ? -1 : int.parse(match.group(1)!);
}