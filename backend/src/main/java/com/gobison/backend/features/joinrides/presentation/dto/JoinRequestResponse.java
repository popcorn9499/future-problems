package com.gobison.backend.features.joinrides.presentation.dto;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;

import java.time.Instant;
import java.util.UUID;

public record JoinRequestResponse(
        Long joinId,
        UUID offerId,
        UUID requestId,
        String userEmail,
        String role,
        String status,
        Instant createdAt) {

    public static JoinRequestResponse from(JoinRequest joinRequest) {
        return new JoinRequestResponse(
                joinRequest.getJoinId(),
                joinRequest.getOfferId(),
                joinRequest.getRequestId(),
                joinRequest.getUserEmail(),
                joinRequest.getRole(),
                joinRequest.getStatus(),
                joinRequest.getCreatedAt()
        );
    }
}