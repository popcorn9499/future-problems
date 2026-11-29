package com.gobison.backend.features.user.domain.model;

import java.util.List;

public record UserReviewSummary(
        Double averageRating,
        long reviewCount,
        boolean canReview,
        boolean hasReviewed,
        List<AnonymousReview> reviews
) {}
