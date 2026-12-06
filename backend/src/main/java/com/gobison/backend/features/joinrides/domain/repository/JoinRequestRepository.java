
package com.gobison.backend.features.joinrides.domain.repository;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;

import java.util.List;
import java.util.Collection;
import java.util.Optional;
import java.util.UUID;

public interface JoinRequestRepository {

    JoinRequest create(JoinRequest joinRequest);

    Optional<JoinRequest> findById(Long joinId);

    List<JoinRequest> findByOfferId(UUID offerId);

    List<JoinRequest> findByRequestId(UUID requestId);

    Optional<JoinRequest> findByOfferIdAndUserEmail(
            UUID offerId,
            String userEmail
    );

    Optional<JoinRequest> findByRequestIdAndUserEmail(
            UUID requestId,
            String userEmail
    );

    Optional<JoinRequest> updateStatus(Long joinId, String status);

    int deleteActiveRequestsForArrangement(Long agreementId, String userEmail);

    boolean isMemberOfOffer(UUID offerId, String userEmail);
    
    Optional<JoinRequest> findByIdForUpdate(Long joinId);

    boolean isMemberOfRequest(UUID requestId, String userEmail);

    List<JoinRequest> findByUserEmailAndOfferId(String userEmail, Collection<UUID> offerIds);

    List<JoinRequest> findByUserEmailAndRequestId(String userEmail, Collection<UUID> requestIds);
    
    List<JoinRequest> findPendingByPostingOwnerEmail(String ownerEmail);

    int deletePendingForOffer(UUID offerId, String userEmail);

    int deletePendingForRequest(UUID requestId, String userEmail);
}
