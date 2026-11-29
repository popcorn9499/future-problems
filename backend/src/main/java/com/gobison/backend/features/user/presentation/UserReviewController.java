package com.gobison.backend.features.user.presentation;

import com.gobison.backend.features.user.application.UserReviewService;
import com.gobison.backend.features.user.domain.model.UserReviewSummary;
import com.gobison.backend.features.user.presentation.dto.SubmitUserReviewRequest;
import jakarta.validation.Valid;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/users/{userId}/reviews")
public class UserReviewController {
    private final UserReviewService reviews;

    public UserReviewController(UserReviewService reviews) {
        this.reviews = reviews;
    }

    @GetMapping
    public UserReviewSummary getReviews(
            Authentication authentication,
            @PathVariable String userId
    ) {
        return reviews.getReviews(authentication.getName(), userId);
    }

    @PostMapping
    public UserReviewSummary submitReview(
            Authentication authentication,
            @PathVariable String userId,
            @Valid @RequestBody SubmitUserReviewRequest request
    ) {
        return reviews.submitReview(
                authentication.getName(),
                userId,
                request.rating(),
                request.comment()
        );
    }
}
