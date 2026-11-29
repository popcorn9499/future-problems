class AnonymousReview {
  const AnonymousReview({
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final int rating;
  final String comment;
  final DateTime createdAt;

  factory AnonymousReview.fromJson(Map<String, dynamic> json) {
    return AnonymousReview(
      rating: json['rating'] as int,
      comment: json['comment'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class UserReviewSummary {
  const UserReviewSummary({
    required this.averageRating,
    required this.reviewCount,
    required this.canReview,
    required this.hasReviewed,
    required this.currentUserRating,
    required this.currentUserComment,
    required this.reviews,
  });

  final double? averageRating;
  final int reviewCount;
  final bool canReview;
  final bool hasReviewed;
  final int? currentUserRating;
  final String? currentUserComment;
  final List<AnonymousReview> reviews;

  factory UserReviewSummary.fromJson(Map<String, dynamic> json) {
    final rawReviews = json['reviews'];
    return UserReviewSummary(
      averageRating: (json['averageRating'] as num?)?.toDouble(),
      reviewCount: json['reviewCount'] as int? ?? 0,
      canReview: json['canReview'] as bool? ?? false,
      hasReviewed: json['hasReviewed'] as bool? ?? false,
      currentUserRating: json['currentUserRating'] as int?,
      currentUserComment: json['currentUserComment'] as String?,
      reviews: rawReviews is List
          ? rawReviews
                .whereType<Map<String, dynamic>>()
                .map(AnonymousReview.fromJson)
                .toList()
          : const [],
    );
  }
}
