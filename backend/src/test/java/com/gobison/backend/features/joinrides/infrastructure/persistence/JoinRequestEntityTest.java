
package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

class JoinRequestEntityTest {

    @Test
    void mapsOfferJoinRequestToEntityAndBack() {
        UUID offerId = UUID.randomUUID();
        Instant createdAt = Instant.parse("2026-11-28T12:00:00Z");

        JoinRequest original = new JoinRequest(
                5L,
                offerId,
                null,
                "joiner@myumanitoba.ca",
                "PASSENGER",
                "PENDING",
                createdAt);

        JoinRequestEntity entity = new JoinRequestEntity(original);
        JoinRequest result = entity.toDomain();

        assertEquals(original.getJoinId(), result.getJoinId());
        assertEquals(original.getOfferId(), result.getOfferId());
        assertNull(result.getRequestId());
        assertEquals(original.getUserEmail(), result.getUserEmail());
        assertEquals(original.getRole(), result.getRole());
        assertEquals(original.getStatus(), result.getStatus());
        assertEquals(original.getCreatedAt(), result.getCreatedAt());
    }

    @Test
    void mapsRideRequestJoinRequestToEntityAndBack() {
        UUID requestId = UUID.randomUUID();
        Instant createdAt = Instant.parse("2026-11-28T13:00:00Z");

        JoinRequest original = new JoinRequest(
                6L,
                null,
                requestId,
                "driver@myumanitoba.ca",
                "DRIVER",
                "PENDING",
                createdAt);

        JoinRequestEntity entity = new JoinRequestEntity(original);
        JoinRequest result = entity.toDomain();

        assertEquals(original.getJoinId(), result.getJoinId());
        assertNull(result.getOfferId());
        assertEquals(original.getRequestId(), result.getRequestId());
        assertEquals(original.getUserEmail(), result.getUserEmail());
        assertEquals(original.getRole(), result.getRole());
        assertEquals(original.getStatus(), result.getStatus());
        assertEquals(original.getCreatedAt(), result.getCreatedAt());
    }

    @Test
    void domainModelRejectsJoinRequestWithBothPostingIds() {
        assertThrows(
                IllegalArgumentException.class,
                () -> new JoinRequest(
                        7L,
                        UUID.randomUUID(),
                        UUID.randomUUID(),
                        "joiner@myumanitoba.ca",
                        "PASSENGER",
                        "PENDING",
                        Instant.now()));
    }

    @Test
    void domainModelRejectsJoinRequestWithNeitherPostingId() {
        assertThrows(
                IllegalArgumentException.class,
                () -> new JoinRequest(
                        8L,
                        null,
                        null,
                        "joiner@myumanitoba.ca",
                        "PASSENGER",
                        "PENDING",
                        Instant.now()));
    }
}
