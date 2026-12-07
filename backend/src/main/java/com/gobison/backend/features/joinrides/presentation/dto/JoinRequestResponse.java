package com.gobison.backend.features.joinrides.presentation.dto;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.user.domain.model.User;

import java.time.Instant;
import java.util.UUID;

public record JoinRequestResponse(
        Long joinId,
        UUID offerId,
        UUID requestId,
        String userEmail,
        String firstName,
        String lastName,
        String role,
        String status,
        Instant createdAt) {

    public static JoinRequestResponse from(JoinRequest joinRequest) {
        return from(joinRequest, null);
    }

    public static JoinRequestResponse from(JoinRequest joinRequest, User user) {
        return new JoinRequestResponse(
                joinRequest.getJoinId(),
                joinRequest.getOfferId(),
                joinRequest.getRequestId(),
                joinRequest.getUserEmail(),
                user != null ? user.getFirstName() : null,
                user != null ? user.getLastName() : null,
                joinRequest.getRole(),
                joinRequest.getStatus(),
                joinRequest.getCreatedAt()
        );
    }
}