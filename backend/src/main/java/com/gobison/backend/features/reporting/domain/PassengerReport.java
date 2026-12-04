package com.gobison.backend.features.reporting.domain;

import java.time.LocalDate;
import java.util.UUID;

public record PassengerReport(
        UUID requestId, long agreementId, UUID listingId, LocalDate rideDate,
        String reporterEmail, String reportedEmail, String category, String description) {
    public PassengerReport {
        description = description == null ? "" : description.strip();
    }
}
