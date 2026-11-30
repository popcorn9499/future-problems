package com.gobison.backend.features.user.application;

import com.gobison.backend.features.user.domain.model.UserReviewSummary;
import com.gobison.backend.features.user.domain.repository.UserReviewRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import java.util.Locale;

@Service
public class UserReviewService {
    private final UserReviewRepository reviews;

    public UserReviewService(UserReviewRepository reviews) {
        this.reviews = reviews;
    }

    public UserReviewSummary getReviews(String reviewerEmail, String revieweeEmail) {
        String reviewer = normalize(reviewerEmail);
        String reviewee = normalize(revieweeEmail);

        boolean canReview = reviews.isActiveUser(reviewee)
                && !reviewer.equals(reviewee)
                && reviews.areRidePartners(reviewer, reviewee);
        var currentUserReview = reviews.findCurrentUserReview(reviewer, reviewee);
        return new UserReviewSummary(
                reviews.averageRating(reviewee),
                reviews.reviewCount(reviewee),
                canReview,
                canReview && currentUserReview.isPresent(),
                currentUserReview.map(review -> review.rating()).orElse(null),
                currentUserReview.map(review -> review.comment()).orElse(null),
                reviews.findComments(reviewee)
        );
    }

    public UserReviewSummary submitReview(
            String reviewerEmail,
            String revieweeEmail,
            int rating,
            String comment
    ) {
        String reviewer = normalize(reviewerEmail);
        String reviewee = normalize(revieweeEmail);
        requireActiveTarget(reviewee);
        if (reviewer.equals(reviewee) || !reviews.areRidePartners(reviewer, reviewee)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "You can only review a user you have shared a ride agreement with"
            );
        }

        String normalizedComment = comment == null || comment.isBlank()
                ? null
                : comment.trim();
        reviews.save(reviewer, reviewee, rating, normalizedComment);
        return getReviews(reviewer, reviewee);
    }

    private void requireActiveTarget(String reviewee) {
        if (!reviews.isActiveUser(reviewee)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }
    }

    private String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }
}
