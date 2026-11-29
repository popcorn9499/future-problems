package com.gobison.backend.features.user.application;

import com.gobison.backend.features.user.domain.model.AnonymousReview;
import com.gobison.backend.features.user.domain.model.CurrentUserReview;
import com.gobison.backend.features.user.domain.repository.UserReviewRepository;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class UserReviewServiceTest {
    private final UserReviewRepository repository = mock(UserReviewRepository.class);
    private final UserReviewService service = new UserReviewService(repository);

    @Test
    void returnsAggregateAndAnonymousCommentsForRidePartner() {
        when(repository.isActiveUser("target@example.com")).thenReturn(true);
        when(repository.areRidePartners("reviewer@example.com", "target@example.com"))
                .thenReturn(true);
        when(repository.averageRating("target@example.com")).thenReturn(4.5);
        when(repository.reviewCount("target@example.com")).thenReturn(2L);
        when(repository.findCurrentUserReview("reviewer@example.com", "target@example.com"))
                .thenReturn(Optional.empty());
        when(repository.findComments("target@example.com")).thenReturn(List.of(
                new AnonymousReview(5, "Kind and punctual", Instant.parse("2026-01-01T00:00:00Z"))
        ));

        var result = service.getReviews("Reviewer@Example.com", "Target@Example.com");

        assertEquals(4.5, result.averageRating());
        assertEquals(2, result.reviewCount());
        assertTrue(result.canReview());
        assertFalse(result.hasReviewed());
        assertEquals("Kind and punctual", result.reviews().getFirst().comment());
    }

    @Test
    void showsExistingRatingsForDeletedUserButDoesNotAllowReviews() {
        when(repository.isActiveUser("target@example.com")).thenReturn(false);
        when(repository.averageRating("target@example.com")).thenReturn(4.5);
        when(repository.reviewCount("target@example.com")).thenReturn(2L);
        when(repository.findCurrentUserReview("reviewer@example.com", "target@example.com"))
                .thenReturn(Optional.empty());
        when(repository.findComments("target@example.com")).thenReturn(List.of(
                new AnonymousReview(5, "Kind and punctual", Instant.parse("2026-01-01T00:00:00Z"))
        ));

        var result = service.getReviews("reviewer@example.com", "target@example.com");

        assertEquals(4.5, result.averageRating());
        assertEquals(2, result.reviewCount());
        assertFalse(result.canReview());
        assertFalse(result.hasReviewed());
        assertEquals("Kind and punctual", result.reviews().getFirst().comment());
        verify(repository, never()).areRidePartners("reviewer@example.com", "target@example.com");
    }

    @Test
    void returnsEmptySummaryWhenTargetHasNoReviews() {
        when(repository.isActiveUser("target@example.com")).thenReturn(true);
        when(repository.areRidePartners("reviewer@example.com", "target@example.com"))
                .thenReturn(false);
        when(repository.averageRating("target@example.com")).thenReturn(null);
        when(repository.findCurrentUserReview("reviewer@example.com", "target@example.com"))
                .thenReturn(Optional.empty());
        when(repository.findComments("target@example.com")).thenReturn(List.of());

        var result = service.getReviews("reviewer@example.com", "target@example.com");

        assertNull(result.averageRating());
        assertEquals(0, result.reviewCount());
        assertFalse(result.canReview());
        assertFalse(result.hasReviewed());
        assertTrue(result.reviews().isEmpty());
    }

    @Test
    void allowsOnlyUsersWhoShareARideAgreementToSubmit() {
        when(repository.isActiveUser("target@example.com")).thenReturn(true);
        when(repository.areRidePartners("reviewer@example.com", "target@example.com"))
                .thenReturn(false);

        assertThrows(
                ResponseStatusException.class,
                () -> service.submitReview(
                        "reviewer@example.com",
                        "target@example.com",
                        5,
                        "Great ride"
                )
        );

        verify(repository, never()).save(
                "reviewer@example.com",
                "target@example.com",
                5,
                "Great ride"
        );
    }

    @Test
    void doesNotAllowReviewsForDeletedUsers() {
        when(repository.isActiveUser("target@example.com")).thenReturn(false);

        assertThrows(
                ResponseStatusException.class,
                () -> service.submitReview(
                        "reviewer@example.com",
                        "target@example.com",
                        5,
                        "Great ride"
                )
        );

        verify(repository, never()).save(
                "reviewer@example.com",
                "target@example.com",
                5,
                "Great ride"
        );
    }

    @Test
    void savesReviewWithoutPersistingReviewerInPublicCommentData() {
        when(repository.isActiveUser("target@example.com")).thenReturn(true);
        when(repository.areRidePartners("reviewer@example.com", "target@example.com"))
                .thenReturn(true);
        when(repository.averageRating("target@example.com")).thenReturn(5.0);
        when(repository.reviewCount("target@example.com")).thenReturn(1L);
        when(repository.findCurrentUserReview("reviewer@example.com", "target@example.com"))
                .thenReturn(Optional.of(new CurrentUserReview(5, "Great ride")));
        when(repository.findComments("target@example.com")).thenReturn(List.of());

        var result = service.submitReview(
                "reviewer@example.com",
                "target@example.com",
                5,
                "  Great ride  "
        );

        verify(repository).save(
                "reviewer@example.com",
                "target@example.com",
                5,
                "Great ride"
        );
        assertTrue(result.hasReviewed());
        assertEquals(5, result.currentUserRating());
        assertEquals("Great ride", result.currentUserComment());
        assertEquals(1, result.reviewCount());
    }

    @Test
    void includesCurrentUsersReviewEvenWhenViewingTheirOwnProfile() {
        when(repository.isActiveUser("reviewer@example.com")).thenReturn(true);
        when(repository.averageRating("reviewer@example.com")).thenReturn(4.0);
        when(repository.reviewCount("reviewer@example.com")).thenReturn(1L);
        when(repository.findCurrentUserReview("reviewer@example.com", "reviewer@example.com"))
                .thenReturn(Optional.of(new CurrentUserReview(4, "A good ride")));
        when(repository.findComments("reviewer@example.com")).thenReturn(List.of());

        var result = service.getReviews("reviewer@example.com", "reviewer@example.com");

        assertFalse(result.canReview());
        assertFalse(result.hasReviewed());
        assertEquals(4, result.currentUserRating());
        assertEquals("A good ride", result.currentUserComment());
    }
}
