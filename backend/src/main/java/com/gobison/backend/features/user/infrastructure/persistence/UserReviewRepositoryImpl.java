package com.gobison.backend.features.user.infrastructure.persistence;

import com.gobison.backend.features.user.domain.model.AnonymousReview;
import com.gobison.backend.features.user.domain.model.CurrentUserReview;
import com.gobison.backend.features.user.domain.repository.UserReviewRepository;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;

@Repository
public class UserReviewRepositoryImpl implements UserReviewRepository {
    private final JdbcTemplate jdbcTemplate;

    public UserReviewRepositoryImpl(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    public boolean isActiveUser(String email) {
        Boolean active = jdbcTemplate.queryForObject(
                "SELECT EXISTS (SELECT 1 FROM users WHERE lower(email) = lower(?) AND is_deleted IS NOT TRUE)",
                Boolean.class,
                email
        );
        return Boolean.TRUE.equals(active);
    }

    @Override
    public boolean areRidePartners(String firstEmail, String secondEmail) {
        String sql = """
                WITH agreement_users AS (
                    SELECT agreement_id, user_email FROM ride_agreement_members
                    UNION
                    SELECT ra.agreement_id, ro.user_email
                    FROM ride_agreements ra
                    JOIN ride_offers ro ON ro.offer_id = ra.offer_id
                    UNION
                    SELECT ra.agreement_id, rr.user_email
                    FROM ride_agreements ra
                    JOIN ride_requests rr ON rr.request_id = ra.request_id
                )
                SELECT EXISTS (
                    SELECT 1
                    FROM agreement_users first_user
                    JOIN agreement_users second_user
                      ON second_user.agreement_id = first_user.agreement_id
                    WHERE lower(first_user.user_email) = lower(?)
                      AND lower(second_user.user_email) = lower(?)
                      AND lower(first_user.user_email) <> lower(second_user.user_email)
                )
                """;
        Boolean partners = jdbcTemplate.queryForObject(
                sql,
                Boolean.class,
                firstEmail,
                secondEmail
        );
        return Boolean.TRUE.equals(partners);
    }

    @Override
    public Optional<CurrentUserReview> findCurrentUserReview(
            String reviewerEmail,
            String revieweeEmail
    ) {
        return jdbcTemplate.query(
                """
                SELECT rating, comment
                FROM user_reviews
                WHERE lower(reviewer_email) = lower(?)
                  AND lower(reviewee_email) = lower(?)
                ORDER BY created_at DESC, id DESC
                LIMIT 1
                """,
                (rs, rowNum) -> new CurrentUserReview(
                        rs.getInt("rating"),
                        rs.getString("comment")
                ),
                reviewerEmail,
                revieweeEmail
        ).stream().findFirst();
    }

    @Override
    public Double averageRating(String revieweeEmail) {
        return jdbcTemplate.queryForObject(
                "SELECT AVG(rating)::double precision FROM user_reviews WHERE lower(reviewee_email) = lower(?)",
                Double.class,
                revieweeEmail
        );
    }

    @Override
    public long reviewCount(String revieweeEmail) {
        Long count = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM user_reviews WHERE lower(reviewee_email) = lower(?)",
                Long.class,
                revieweeEmail
        );
        return count == null ? 0 : count;
    }

    @Override
    public List<AnonymousReview> findComments(String revieweeEmail) {
        return jdbcTemplate.query(
                """
                SELECT rating, comment, created_at
                FROM user_reviews
                WHERE lower(reviewee_email) = lower(?)
                  AND comment IS NOT NULL
                  AND btrim(comment) <> ''
                ORDER BY created_at DESC
                """,
                (rs, rowNum) -> new AnonymousReview(
                        rs.getInt("rating"),
                        rs.getString("comment"),
                        rs.getTimestamp("created_at").toInstant()
                ),
                revieweeEmail
        );
    }

    @Override
    @Transactional
    public void save(String reviewerEmail, String revieweeEmail, int rating, String comment) {
        int updated = jdbcTemplate.update(
                """
                UPDATE user_reviews
                SET rating = ?,
                    comment = ?,
                    created_at = now()
                WHERE id = (
                    SELECT id
                    FROM user_reviews
                    WHERE lower(reviewer_email) = lower(?)
                      AND lower(reviewee_email) = lower(?)
                    ORDER BY created_at DESC, id DESC
                    LIMIT 1
                )
                """,
                rating,
                comment,
                reviewerEmail,
                revieweeEmail
        );
        if (updated == 0) {
            jdbcTemplate.update(
                    """
                    INSERT INTO user_reviews (reviewer_email, reviewee_email, rating, comment)
                    VALUES (?, ?, ?, ?)
                    """,
                    reviewerEmail,
                    revieweeEmail,
                    rating,
                    comment
            );
        }
    }
}
