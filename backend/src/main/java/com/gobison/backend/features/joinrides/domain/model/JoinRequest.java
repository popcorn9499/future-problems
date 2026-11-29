
package com.gobison.backend.features.joinrides.domain.model;

import java.time.Instant;
import java.util.UUID;

public class JoinRequest {

    private final Long joinId;
    private final UUID offerId;
    private final UUID requestId;
    private final String userEmail;
    private final String role;
    private final String status;
    private final Instant createdAt;

    public JoinRequest(
            Long joinId,
            UUID offerId,
            UUID requestId,
            String userEmail,
            String role,
            String status,
            Instant createdAt) {

        if ((offerId == null) == (requestId == null)) {
            throw new IllegalArgumentException(
                    "A join request must belong to exactly one posting."
            );
        }

        this.joinId = joinId; //ride_join_request id
        this.offerId = offerId;
        this.requestId = requestId;
        this.userEmail = userEmail;
        this.role = role;
        this.status = status;
        this.createdAt = createdAt;
    }

    public Long getJoinId() {
        return joinId;
    }

    public UUID getOfferId() {
        return offerId;
    }

    public UUID getRequestId() {
        return requestId;
    }

    public String getUserEmail() {
        return userEmail;
    }

    public String getRole() {
        return role;
    }

    public String getStatus() {
        return status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
