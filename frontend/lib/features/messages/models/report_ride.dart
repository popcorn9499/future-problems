class ReportRide {
  const ReportRide({required this.agreementId, required this.label});

  final int agreementId;
  final String label;

  factory ReportRide.fromJson(Map<String, dynamic> json) {
    return ReportRide(
      agreementId: json['agreementId'] as int,
      label: json['label'] as String,
    );
  }
}
