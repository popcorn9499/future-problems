
class PendingJoinRequest {
  const PendingJoinRequest({
    required this.joinId,
    required this.userEmail,
    required this.role,
    required this.status,
    required this.createdAt,
    this.offerId,
    this.requestId,
  });

  final int joinId;
  final String? offerId;
  final String? requestId;
  final String userEmail;
  final String role;
  final String status;
  final DateTime createdAt;

  factory PendingJoinRequest.fromJson(Map<String, dynamic> json) {
    return PendingJoinRequest(
      joinId: json['joinId'] as int,
      offerId: json['offerId'] as String?,
      requestId: json['requestId'] as String?,
      userEmail: json['userEmail'] as String,
      role: json['role'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
