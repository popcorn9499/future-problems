package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "ride_join_requests")
public class JoinRequestEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "join_id")
    private Long joinId;

    @Column(name = "offer_id")
    private UUID offerId;

    @Column(name = "request_id")
    private UUID requestId;

    @Column(name = "user_email", nullable = false)
    private String userEmail;

    @Column(name = "role", nullable = false)
    private String role;

    @Column(name = "status", nullable = false)
    private String status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected JoinRequestEntity() {
    }

    public JoinRequestEntity(JoinRequest joinRequest) {
        this.joinId = joinRequest.getJoinId();
        this.offerId = joinRequest.getOfferId();
        this.requestId = joinRequest.getRequestId();
        this.userEmail = joinRequest.getUserEmail();
        this.role = joinRequest.getRole();
        this.status = joinRequest.getStatus();
        this.createdAt = joinRequest.getCreatedAt();
    }

    public JoinRequest toDomain() {
        return new JoinRequest(
                joinId,
                offerId,
                requestId,
                userEmail,
                role,
                status,
                createdAt
        );
    }

    public void updateStatus(String status) {
    this.status = status;
}
}