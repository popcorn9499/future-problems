package com.gobison.backend.features.user.presentation;

import com.gobison.backend.features.user.application.UserReviewService;
import com.gobison.backend.features.user.domain.model.AnonymousReview;
import com.gobison.backend.features.user.domain.model.UserReviewSummary;
import com.gobison.backend.security.SecurityConfiguration;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.List;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = UserReviewController.class, properties = "spring.config.import=")
@Import(SecurityConfiguration.class)
class UserReviewControllerTest {
    private static final String ENDPOINT = "/api/v1/users/ride-partner@example.com/reviews";

    @Autowired
    private MockMvc mvc;

    @MockitoBean
    private UserReviewService reviews;

    @Test
    void requiresAuthentication() throws Exception {
        mvc.perform(get(ENDPOINT)).andExpect(status().isUnauthorized());
        mvc.perform(post(ENDPOINT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"rating\":5,\"comment\":\"A review\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void returnsAnonymousReviewCommentsAndRatingSummary() throws Exception {
        when(reviews.getReviews("viewer@example.com", "ride-partner@example.com"))
                .thenReturn(new UserReviewSummary(
                        4.5,
                        2,
                        true,
                        false,
                        null,
                        null,
                        List.of(new AnonymousReview(
                                5,
                                "Kind and punctual",
                                Instant.parse("2026-01-01T00:00:00Z")
                        ))
                ));

        mvc.perform(get(ENDPOINT).with(user("viewer@example.com")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.averageRating").value(4.5))
                .andExpect(jsonPath("$.reviewCount").value(2))
                .andExpect(jsonPath("$.canReview").value(true))
                .andExpect(jsonPath("$.currentUserRating").doesNotExist())
                .andExpect(jsonPath("$.reviews[0].comment").value("Kind and punctual"))
                .andExpect(jsonPath("$.reviews[0].reviewerEmail").doesNotExist());

        verify(reviews).getReviews("viewer@example.com", "ride-partner@example.com");
    }

    @Test
    void submitsRatingAndCommentForAuthenticatedReviewer() throws Exception {
        when(reviews.submitReview(
                "viewer@example.com",
                "ride-partner@example.com",
                5,
                "Kind and punctual"
        )).thenReturn(new UserReviewSummary(
                5.0,
                1,
                true,
                true,
                5,
                "Kind and punctual",
                List.of()
        ));

        mvc.perform(post(ENDPOINT)
                        .with(user("viewer@example.com"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"rating\":5,\"comment\":\"Kind and punctual\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.averageRating").value(5.0))
                .andExpect(jsonPath("$.hasReviewed").value(true))
                .andExpect(jsonPath("$.currentUserRating").value(5))
                .andExpect(jsonPath("$.currentUserComment").value("Kind and punctual"));

        verify(reviews).submitReview(
                "viewer@example.com",
                "ride-partner@example.com",
                5,
                "Kind and punctual"
        );
    }

    @Test
    void rejectsRatingsOutsideOneToFive() throws Exception {
        mvc.perform(post(ENDPOINT)
                        .with(user("viewer@example.com"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"rating\":6,\"comment\":\"Too good\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsCommentsLongerThanOneThousandCharacters() throws Exception {
        String content = "{\"rating\":5,\"comment\":\"" + "x".repeat(1001) + "\"}";

        mvc.perform(post(ENDPOINT)
                        .with(user("viewer@example.com"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(content))
                .andExpect(status().isBadRequest());
    }
}
