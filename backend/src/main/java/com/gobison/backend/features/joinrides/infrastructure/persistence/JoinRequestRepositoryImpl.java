package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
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
}