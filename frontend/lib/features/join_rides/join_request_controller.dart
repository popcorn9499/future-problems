
import 'package:flutter/material.dart';

import 'join_request_service.dart';

class JoinRequestController extends ChangeNotifier {
  JoinRequestController(this._joinRequestService);

  final JoinRequestService _joinRequestService;

  bool isLoading = false;
  String? errorMessage;
  Map<String, dynamic>? submittedJoinRequest;

  Future<bool> submitForOffer(String offerId) async {
    return _submit(
      () => _joinRequestService.submitForOffer(offerId),
    );
  }

  Future<bool> submitForRequest(String requestId) async {
    return _submit(
      () => _joinRequestService.submitForRequest(requestId),
    );
  }

  Future<bool> _submit(
    Future<Map<String, dynamic>> Function() submit,
  ) async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    submittedJoinRequest = null;
    notifyListeners();

    try {
      submittedJoinRequest = await submit();
      return true;
    } catch (e) {
      final code = extractErrorCode(e);
      errorMessage = _handleError(code);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  String _handleError(int code) {
    switch (code) {
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'You cannot submit a request for this posting. Make sure your email is verified and that you are not the poster.';
      case 404:
        return 'This ride posting could not be found.';
      case 409:
        return 'You have already requested to join this posting, or it is no longer accepting requests.';
      case 500:
        return 'Something went wrong. Please try again later.';
      default:
        return 'Unable to submit your join request. Please try again.';
    }
  }
}

int extractErrorCode(Object e) {
  final match = RegExp(r'\((\d{3})\)').firstMatch(e.toString());
  return match == null ? -1 : int.parse(match.group(1)!);
}
