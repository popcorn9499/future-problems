package com.gobison.backend.features.user.infrastructure.persistence;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.user.application.UserReviewService;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest
@Sql({"/ci_ride_agreements_schema.sql", "/ci_user_reviews_schema.sql"})
class UserReviewIntegrationTest {

    @Autowired private UserReviewService reviewService;
    @Autowired private UserRepository userRepository;
    @Autowired private JdbcTemplate jdbcTemplate;

    private DashboardTestData data;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbcTemplate, userRepository);
    }

    @AfterEach
    void cleanUp() {
        data.cleanUp();
    }

    @Test
    void savesAndUpdatesReviewAndReturnsAggregateAndAnonymousComments() {
        String target = data.createUser("Ride", "Owner");
        String reviewer = data.createUser("Review", "One");
        String otherReviewer = data.createUser("Review", "Two");
        long agreementId = data.insertAgreementForOffer(data.simpleOffer(target));
        data.addMember(agreementId, reviewer, "PASSENGER");
        data.addMember(agreementId, otherReviewer, "PASSENGER");

        reviewService.submitReview(reviewer, target, 3, "  First comment  ");
        reviewService.submitReview(otherReviewer, target, 5, "Another comment");
        var result = reviewService.submitReview(reviewer, target, 4, "  Updated comment  ");

        assertEquals(4.5, result.averageRating());
        assertEquals(2, result.reviewCount());
        assertTrue(result.canReview());
        assertTrue(result.hasReviewed());
        assertEquals(4, result.currentUserRating());
        assertEquals("Updated comment", result.currentUserComment());
        assertEquals(2, result.reviews().size());
        assertTrue(result.reviews().stream().anyMatch(
                review -> "Updated comment".equals(review.comment())));
        assertTrue(result.reviews().stream().anyMatch(
                review -> "Another comment".equals(review.comment())));
        assertEquals(1, jdbcTemplate.queryForObject(
                """
                SELECT COUNT(*)
                FROM user_reviews
                WHERE reviewer_email = ? AND reviewee_email = ?
                """,
                Integer.class,
                reviewer,
                target
        ));
    }

    @Test
    void clearingCommentKeepsRatingInAggregateButRemovesItFromCommentFeed() {
        String target = data.createUser("Ride", "Owner");
        String reviewer = data.createUser("Review", "One");
        long agreementId = data.insertAgreementForOffer(data.simpleOffer(target));
        data.addMember(agreementId, reviewer, "PASSENGER");

        reviewService.submitReview(reviewer, target, 4, "Comment to clear");
        var result = reviewService.submitReview(reviewer, target, 4, null);

        assertEquals(4.0, result.averageRating());
        assertEquals(1, result.reviewCount());
        assertEquals(4, result.currentUserRating());
        assertNull(result.currentUserComment());
        assertTrue(result.reviews().isEmpty());
        assertNull(jdbcTemplate.queryForObject(
                "SELECT comment FROM user_reviews WHERE reviewer_email = ? AND reviewee_email = ?",
                String.class,
                reviewer,
                target
        ));
    }

    @Test
    void usersWithoutSharedAgreementCannotCreateReview() {
        String target = data.createUser("Ride", "Owner");
        String reviewer = data.createUser("No", "Agreement");

        var result = reviewService.getReviews(reviewer, target);

        assertFalse(result.canReview());
        assertFalse(result.hasReviewed());
        assertTrue(result.reviews().isEmpty());
        assertEquals(0, result.reviewCount());
        assertNull(result.averageRating());
        assertThrows(
                org.springframework.web.server.ResponseStatusException.class,
                () -> reviewService.submitReview(reviewer, target, 5, "Not allowed")
        );
        assertEquals(0, jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM user_reviews WHERE reviewee_email = ?",
                Integer.class,
                target
        ));
    }
}
