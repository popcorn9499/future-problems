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

    @Override
    @Transactional
    public boolean removeMember(Long agreementId, String userEmail) {
        int removed = jdbcTemplate.update(
                """
                DELETE FROM ride_agreement_members member
                USING ride_agreements agreement
                WHERE member.agreement_id = agreement.agreement_id
                  AND agreement.agreement_id = ?
                  AND member.user_email = ?
                  AND NOT EXISTS (
                      SELECT 1
                      FROM ride_offers offer
                      WHERE offer.offer_id = agreement.offer_id
                        AND offer.user_email = member.user_email
                  )
                  AND NOT EXISTS (
                      SELECT 1
                      FROM ride_requests request
                      WHERE request.request_id = agreement.request_id
                        AND request.user_email = member.user_email
                  )
                """,
                agreementId,
                userEmail
        );
        return removed > 0;
    }

    @Override
    @Transactional
    public void reopenOfferIfCapacityAvailable(Long agreementId) {
        jdbcTemplate.update(
                """
                UPDATE ride_offers listing
                SET status = 'OPEN'
                FROM ride_agreements agreement
                WHERE agreement.agreement_id = ?
                  AND agreement.offer_id IS NOT NULL
                  AND listing.status = 'FULL'
                  AND (
                      listing.offer_id = agreement.offer_id
                      OR (
                          listing.round_trip_id IS NOT NULL
                          AND listing.round_trip_id = (
                              SELECT anchor.round_trip_id
                              FROM ride_offers anchor
                              WHERE anchor.offer_id = agreement.offer_id
                          )
                      )
                  )
                  AND (
                      SELECT COUNT(*)
                      FROM ride_agreement_members member
                      WHERE member.agreement_id = agreement.agreement_id
                        AND member.role = 'PASSENGER'
                  ) < listing.passenger_num
                """,
                agreementId
        );
    }

    @Override
    @Transactional
    public void reopenRequestIfCapacityAvailable(Long agreementId) {
        jdbcTemplate.update(
                """
                UPDATE ride_requests listing
                SET status = 'OPEN'
                FROM ride_agreements agreement
                WHERE agreement.agreement_id = ?
                  AND agreement.request_id IS NOT NULL
                  AND listing.status = 'FULL'
                  AND (
                      listing.request_id = agreement.request_id
                      OR (
                          listing.round_trip_id IS NOT NULL
                          AND listing.round_trip_id = (
                              SELECT anchor.round_trip_id
                              FROM ride_requests anchor
                              WHERE anchor.request_id = agreement.request_id
                          )
                      )
                  )
                  AND (
                      SELECT COUNT(*)
                      FROM ride_agreement_members member
                      WHERE member.agreement_id = agreement.agreement_id
                        AND member.role = 'DRIVER'
                  ) < 1
                """,
                agreementId
        );
    }

    @Override
    @Transactional(readOnly = true)
    public int countMembers(Long agreementId, String role) {
        Integer count = jdbcTemplate.queryForObject(
                """
                SELECT COUNT(*)
                FROM ride_agreement_members
                WHERE agreement_id = ?
                  AND role = ?
                """,
                Integer.class,
                agreementId,
                role
        );
        return count == null ? 0 : count;
    }

    @Override
    @Transactional
    public void markOfferFull(UUID offerId) {
        jdbcTemplate.update(
                """
                UPDATE ride_offers
                SET status = 'FULL'
                WHERE status = 'OPEN'
                  AND (offer_id = ?
                       OR (round_trip_id IS NOT NULL
                           AND round_trip_id = (
                               SELECT round_trip_id FROM ride_offers WHERE offer_id = ?)))
                """,
                offerId,
                offerId
        );
    }

    @Override
    @Transactional
    public void markRequestFull(UUID requestId) {
        jdbcTemplate.update(
                """
                UPDATE ride_requests
                SET status = 'FULL'
                WHERE status = 'OPEN'
                  AND (request_id = ?
                       OR (round_trip_id IS NOT NULL
                           AND round_trip_id = (
                               SELECT round_trip_id FROM ride_requests WHERE request_id = ?)))
                """,
                requestId,
                requestId
        );
    }
}
