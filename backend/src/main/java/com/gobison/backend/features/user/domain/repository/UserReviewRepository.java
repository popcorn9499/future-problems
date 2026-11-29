package com.gobison.backend.features.user.domain.repository;

import com.gobison.backend.features.user.domain.model.AnonymousReview;

import java.util.List;

public interface UserReviewRepository {
    boolean isActiveUser(String email);
    boolean areRidePartners(String firstEmail, String secondEmail);
    boolean hasReviewed(String reviewerEmail, String revieweeEmail);
    Double averageRating(String revieweeEmail);
    long reviewCount(String revieweeEmail);
    List<AnonymousReview> findComments(String revieweeEmail);
    void save(String reviewerEmail, String revieweeEmail, int rating, String comment);
}
