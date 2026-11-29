import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gobison/features/join_rides/join_request_service.dart';
import 'package:gobison/features/join_rides/pending_join_request.dart';

/// Same pattern as FakeDashboardService: a real JoinRequestService with a
/// harmless client, with the methods the dashboard uses replaced.
class FakeJoinRequestService extends JoinRequestService {
  FakeJoinRequestService()
      : super(client: MockClient((_) async => http.Response('[]', 200)));

  Future<List<PendingJoinRequest>> Function() onFetchPending = () async => [];
  Future<void> Function(int joinId)? onAccept;
  Future<void> Function(int joinId)? onReject;

  int fetchCount = 0;
  final accepted = <int>[];
  final rejected = <int>[];

  @override
  Future<List<PendingJoinRequest>> fetchPendingForOwner() {
    fetchCount++;
    return onFetchPending();
  }

  @override
  Future<void> accept(int joinId) {
    accepted.add(joinId);
    return onAccept?.call(joinId) ?? Future.value();
  }

  @override
  Future<void> reject(int joinId) {
    rejected.add(joinId);
    return onReject?.call(joinId) ?? Future.value();
  }
}

PendingJoinRequest pendingRequest({
  int joinId = 1,
  String? offerId,
  String? requestId,
  String userEmail = 'sam@myumanitoba.ca',
  String role = 'PASSENGER',
}) {
  return PendingJoinRequest(
    joinId: joinId,
    offerId: offerId,
    requestId: requestId,
    userEmail: userEmail,
    role: role,
    status: 'PENDING',
    createdAt: DateTime.utc(2026, 11, 28, 12),
  );
}