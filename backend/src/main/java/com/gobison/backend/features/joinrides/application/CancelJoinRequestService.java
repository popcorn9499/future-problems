package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING;

@Service
public class CancelJoinRequestService {

    private final JoinRequestRepository joinRequestRepository;

    public CancelJoinRequestService(JoinRequestRepository joinRequestRepository) {
        this.joinRequestRepository = joinRequestRepository;
    }

    @Transactional
    public void cancelForOffer(String email, UUID offerId) {
        // Atomic: only deletes the row if it is still PENDING.
        if (joinRequestRepository.deletePendingForOffer(offerId, email) > 0) {
            return;
        }

        // Nothing deleted: either the row isn't pending, or it doesn't exist.
        if (joinRequestRepository.findByOfferIdAndUserEmail(offerId, email).isPresent()) {
            throw new JoinRequestException(JOIN_REQUEST_NOT_PENDING);
        }
        throw new JoinRequestException(JOIN_REQUEST_NOT_FOUND);
    }

    @Transactional
    public void cancelForRequest(String email, UUID requestId) {
        if (joinRequestRepository.deletePendingForRequest(requestId, email) > 0) {
            return;
        }

        if (joinRequestRepository.findByRequestIdAndUserEmail(requestId, email).isPresent()) {
            throw new JoinRequestException(JOIN_REQUEST_NOT_PENDING);
        }
        throw new JoinRequestException(JOIN_REQUEST_NOT_FOUND);
    }
}