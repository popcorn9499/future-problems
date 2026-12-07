package com.gobison.backend.features.rides.domain.repository;

import java.util.Optional;
import java.util.UUID;

public interface RideAgreementRepository {

    Optional<Long> findIdByOfferId(UUID offerId);

    Optional<Long> findIdByRequestId(UUID requestId);

    Long createForOffer(UUID offerId);

    Long createForRequest(UUID requestId);

    void addMember(Long agreementId, String userEmail, String role);

    boolean removeMember(Long agreementId, String userEmail);

    void reopenOfferIfCapacityAvailable(Long agreementId);

    void reopenRequestIfCapacityAvailable(Long agreementId);

    /** How many members of the agreement have this role (DRIVER or PASSENGER). */
    int countMembers(Long agreementId, String role);

    /** Sets the offer, and the other leg if it is a round trip, to FULL. */
    void markOfferFull(UUID offerId);

    /** Sets the request, and the other leg if it is a round trip, to FULL. */
    void markRequestFull(UUID requestId);
}
