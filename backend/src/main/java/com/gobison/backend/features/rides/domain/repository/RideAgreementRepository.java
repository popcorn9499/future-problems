package com.gobison.backend.features.rides.domain.repository;

import java.util.Optional;
import java.util.UUID;

public interface RideAgreementRepository {

    Optional<Long> findIdByOfferId(UUID offerId);

    Optional<Long> findIdByRequestId(UUID requestId);

    Long createForOffer(UUID offerId);

    Long createForRequest(UUID requestId);

    void addMember(Long agreementId, String userEmail, String role);
}