

class PendingJoinRequest {
  const PendingJoinRequest({
    required this.joinId,
    required this.userEmail,
    required this.role,
    required this.status,
    required this.createdAt,
    this.offerId,
    this.requestId,
    this.firstName,
    this.lastName,
  });

  final int joinId;
  final String? offerId;
  final String? requestId;
  final String userEmail;
  final String? firstName;
  final String? lastName;
  final String role;
  final String status;
  final DateTime createdAt;

  /// Uses the applicant's name when available, otherwise their email.
  String get displayName {
    final name = [
      firstName,
      lastName,
    ].where((part) => part != null && part.trim().isNotEmpty).join(' ');

    return name.isEmpty ? userEmail : name;
  }

  factory PendingJoinRequest.fromJson(Map<String, dynamic> json) {
    return PendingJoinRequest(
      joinId: json['joinId'] as int,
      offerId: json['offerId'] as String?,
      requestId: json['requestId'] as String?,
      userEmail: json['userEmail'] as String,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      role: json['role'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
