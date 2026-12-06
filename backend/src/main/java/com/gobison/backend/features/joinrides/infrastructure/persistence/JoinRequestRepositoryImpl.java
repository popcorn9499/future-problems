package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Collection;
import java.util.Optional;
import java.util.UUID;

@Repository
public class JoinRequestRepositoryImpl implements JoinRequestRepository {

    @PersistenceContext
    private EntityManager entityManager;

    @Override
    @Transactional
    public JoinRequest create(JoinRequest joinRequest) {
        var entity = new JoinRequestEntity(joinRequest);
        entityManager.persist(entity);
        entityManager.flush();
        return entity.toDomain();
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<JoinRequest> findById(Long joinId) {
        var entity = entityManager.find(JoinRequestEntity.class, joinId);
        return Optional.ofNullable(entity).map(JoinRequestEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public List<JoinRequest> findByOfferId(UUID offerId) {
        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.offerId = :offerId
                ORDER BY request.createdAt
                """, JoinRequestEntity.class)
                .setParameter("offerId", offerId)
                .getResultList()
                .stream()
                .map(JoinRequestEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<JoinRequest> findByRequestId(UUID requestId) {
        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.requestId = :requestId
                ORDER BY request.createdAt
                """, JoinRequestEntity.class)
                .setParameter("requestId", requestId)
                .getResultList()
                .stream()
                .map(JoinRequestEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<JoinRequest> findByOfferIdAndUserEmail(
            UUID offerId,
            String userEmail) {

        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.offerId = :offerId
                  AND request.userEmail = :userEmail
                ORDER BY request.createdAt DESC
                """, JoinRequestEntity.class)
                .setParameter("offerId", offerId)
                .setParameter("userEmail", userEmail)
                .getResultStream()
                .findFirst()
                .map(JoinRequestEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<JoinRequest> findByRequestIdAndUserEmail(
            UUID requestId,
            String userEmail) {

        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.requestId = :requestId
                  AND request.userEmail = :userEmail
                ORDER BY request.createdAt DESC
                """, JoinRequestEntity.class)
                .setParameter("requestId", requestId)
                .setParameter("userEmail", userEmail)
                .getResultStream()
                .findFirst()
                .map(JoinRequestEntity::toDomain);
    }

    @Override
    @Transactional
    public Optional<JoinRequest> updateStatus(Long joinId, String status) {
        var entity = entityManager.find(JoinRequestEntity.class, joinId);

        if (entity == null) {
            return Optional.empty();
        }

        entity.updateStatus(status);
        entityManager.flush();

        return Optional.of(entity.toDomain());
    }

    @Override
    @Transactional
    public int deleteActiveRequestsForArrangement(Long agreementId, String userEmail) {
        return entityManager.createNativeQuery("""
                DELETE FROM ride_join_requests join_request
                WHERE join_request.user_email = :userEmail
                  AND join_request.status IN ('PENDING', 'ACCEPTED')
                  AND (
                      join_request.offer_id IN (
                          SELECT related.offer_id
                          FROM ride_agreements agreement
                          JOIN ride_offers anchor
                            ON anchor.offer_id = agreement.offer_id
                          JOIN ride_offers related
                            ON related.offer_id = anchor.offer_id
                            OR (anchor.round_trip_id IS NOT NULL
                                AND related.round_trip_id = anchor.round_trip_id)
                          WHERE agreement.agreement_id = :agreementId
                      )
                      OR join_request.request_id IN (
                          SELECT related.request_id
                          FROM ride_agreements agreement
                          JOIN ride_requests anchor
                            ON anchor.request_id = agreement.request_id
                          JOIN ride_requests related
                            ON related.request_id = anchor.request_id
                            OR (anchor.round_trip_id IS NOT NULL
                                AND related.round_trip_id = anchor.round_trip_id)
                          WHERE agreement.agreement_id = :agreementId
                      )
                  )
                """)
                .setParameter("agreementId", agreementId)
                .setParameter("userEmail", userEmail)
                .executeUpdate();
    }

    @Override
    @Transactional
    public Optional<JoinRequest> findByIdForUpdate(Long joinId) {
        var entity = entityManager.find(
                JoinRequestEntity.class, joinId, LockModeType.PESSIMISTIC_WRITE);
        return Optional.ofNullable(entity).map(JoinRequestEntity::toDomain);
    }


        @Override
    @Transactional(readOnly = true)
    public boolean isMemberOfOffer(UUID offerId, String userEmail) {
        Object result = entityManager.createNativeQuery("""
                SELECT EXISTS (
                    SELECT 1
                    FROM ride_agreement_members m
                    JOIN ride_agreements a ON a.agreement_id = m.agreement_id
                    JOIN ride_offers anchor ON anchor.offer_id = a.offer_id
                    JOIN ride_offers target ON target.offer_id = :offerId
                    WHERE m.user_email = :userEmail
                      AND (anchor.offer_id = target.offer_id
                           OR (target.round_trip_id IS NOT NULL
                               AND anchor.round_trip_id = target.round_trip_id))
                )
                """)
                .setParameter("offerId", offerId)
                .setParameter("userEmail", userEmail)
                .getSingleResult();
        return Boolean.TRUE.equals(result);
    }

    @Override
    @Transactional(readOnly = true)
    public boolean isMemberOfRequest(UUID requestId, String userEmail) {
        Object result = entityManager.createNativeQuery("""
                SELECT EXISTS (
                    SELECT 1
                    FROM ride_agreement_members m
                    JOIN ride_agreements a ON a.agreement_id = m.agreement_id
                    JOIN ride_requests anchor ON anchor.request_id = a.request_id
                    JOIN ride_requests target ON target.request_id = :requestId
                    WHERE m.user_email = :userEmail
                      AND (anchor.request_id = target.request_id
                           OR (target.round_trip_id IS NOT NULL
                               AND anchor.round_trip_id = target.round_trip_id))
                )
                """)
                .setParameter("requestId", requestId)
                .setParameter("userEmail", userEmail)
                .getSingleResult();
        return Boolean.TRUE.equals(result);
    }

    @Override
    @Transactional(readOnly = true)
    public List<JoinRequest> findByUserEmailAndOfferId(String userEmail, Collection<UUID> offerIds) {
        if (offerIds.isEmpty()) {
            return List.of();
        }
        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.userEmail = :userEmail
                  AND request.offerId IN :offerIds
                """, JoinRequestEntity.class)
                .setParameter("userEmail", userEmail)
                .setParameter("offerIds", offerIds)
                .getResultList()
                .stream()
                .map(JoinRequestEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<JoinRequest> findByUserEmailAndRequestId(String userEmail, Collection<UUID> requestIds) {
        if (requestIds.isEmpty()) {
            return List.of();
        }
        return entityManager.createQuery("""
                SELECT request FROM JoinRequestEntity request
                WHERE request.userEmail = :userEmail
                  AND request.requestId IN :requestIds
                """, JoinRequestEntity.class)
                .setParameter("userEmail", userEmail)
                .setParameter("requestIds", requestIds)
                .getResultList()
                .stream()
                .map(JoinRequestEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<JoinRequest> findPendingByPostingOwnerEmail(String ownerEmail) {
        return entityManager.createQuery("""
                SELECT jr
                FROM JoinRequestEntity jr
                WHERE jr.status = 'PENDING'
                AND (
                    EXISTS (
                        SELECT o
                        FROM RideOfferEntity o
                        WHERE o.id = jr.offerId
                            AND o.userEmail = :ownerEmail
                    )
                    OR EXISTS (
                        SELECT r
                        FROM RideRequestEntity r
                        WHERE r.id = jr.requestId
                            AND r.userEmail = :ownerEmail
                    )
                )
                ORDER BY jr.createdAt
                """, JoinRequestEntity.class)
                .setParameter("ownerEmail", ownerEmail)
                .getResultList()
                .stream()
                .map(JoinRequestEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional
    public int deletePendingForOffer(UUID offerId, String userEmail) {
        return entityManager.createQuery("""
                DELETE FROM JoinRequestEntity request
                WHERE request.offerId = :offerId
                AND request.userEmail = :userEmail
                AND request.status = 'PENDING'
                """)
                .setParameter("offerId", offerId)
                .setParameter("userEmail", userEmail)
                .executeUpdate();
    }

    @Override
    @Transactional
    public int deletePendingForRequest(UUID requestId, String userEmail) {
        return entityManager.createQuery("""
                DELETE FROM JoinRequestEntity request
                WHERE request.requestId = :requestId
                AND request.userEmail = :userEmail
                AND request.status = 'PENDING'
                """)
                .setParameter("requestId", requestId)
                .setParameter("userEmail", userEmail)
                .executeUpdate();
    }

}