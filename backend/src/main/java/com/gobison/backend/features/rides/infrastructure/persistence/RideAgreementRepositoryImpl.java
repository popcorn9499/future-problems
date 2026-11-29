
package com.gobison.backend.features.rides.infrastructure.persistence;

import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import java.util.UUID;

@Repository
public class RideAgreementRepositoryImpl implements RideAgreementRepository {

    private final JdbcTemplate jdbcTemplate;

    public RideAgreementRepositoryImpl(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Long> findIdByOfferId(UUID offerId) {
        String sql = """
            SELECT agreement_id
            FROM ride_agreements
            WHERE offer_id = ?
            """;

        return jdbcTemplate.query(
                sql,
                (rs, rowNum) -> rs.getLong("agreement_id"),
                offerId
        ).stream().findFirst();
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Long> findIdByRequestId(UUID requestId) {
        String sql = """
            SELECT agreement_id
            FROM ride_agreements
            WHERE request_id = ?
            """;

        return jdbcTemplate.query(
                sql,
                (rs, rowNum) -> rs.getLong("agreement_id"),
                requestId
        ).stream().findFirst();
    }

    @Override
    @Transactional
    public Long createForOffer(UUID offerId) {
        /*
         * If an agreement already exists for this offer,
         * return its ID instead of creating another one.
         */
        String sql = """
            INSERT INTO ride_agreements (offer_id)
            VALUES (?)
            ON CONFLICT (offer_id)
            DO UPDATE SET offer_id = EXCLUDED.offer_id
            RETURNING agreement_id
            """;

        return jdbcTemplate.queryForObject(
                sql,
                Long.class,
                offerId
        );
    }

    @Override
    @Transactional
    public Long createForRequest(UUID requestId) {
        /*
         * If an agreement already exists for this request,
         * return its ID instead of creating another one.
         */
        String sql = """
            INSERT INTO ride_agreements (request_id)
            VALUES (?)
            ON CONFLICT (request_id)
            DO UPDATE SET request_id = EXCLUDED.request_id
            RETURNING agreement_id
            """;

        return jdbcTemplate.queryForObject(
                sql,
                Long.class,
                requestId
        );
    }

    @Override
    @Transactional
    public void addMember(Long agreementId, String userEmail, String role) {
        String sql = """
            INSERT INTO ride_agreement_members (
                agreement_id,
                user_email,
                role
            )
            VALUES (?, ?, ?)
            ON CONFLICT (agreement_id, user_email)
            DO NOTHING
            """;

        jdbcTemplate.update(
                sql,
                agreementId,
                userEmail,
                role
        );
    }
}
