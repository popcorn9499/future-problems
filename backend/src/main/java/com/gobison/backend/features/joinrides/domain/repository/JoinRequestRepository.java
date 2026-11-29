
package com.gobison.backend.features.joinrides.domain.repository;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;

import java.util.List;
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
}
