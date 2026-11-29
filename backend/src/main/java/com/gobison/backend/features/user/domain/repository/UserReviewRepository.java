package com.gobison.backend.features.user.domain.repository;

import com.gobison.backend.features.user.domain.model.AnonymousReview;
import com.gobison.backend.features.user.domain.model.CurrentUserReview;

import java.util.List;
import java.util.Optional;

public interface UserReviewRepository {
    boolean isActiveUser(String email);
    boolean areRidePartners(String firstEmail, String secondEmail);
    Optional<CurrentUserReview> findCurrentUserReview(String reviewerEmail, String revieweeEmail);
    Double averageRating(String revieweeEmail);
    long reviewCount(String revieweeEmail);
    List<AnonymousReview> findComments(String revieweeEmail);
    void save(String reviewerEmail, String revieweeEmail, int rating, String comment);
}
