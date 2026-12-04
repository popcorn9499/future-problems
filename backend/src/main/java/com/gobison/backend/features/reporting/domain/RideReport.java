package com.gobison.backend.features.reporting.domain;

import java.time.LocalDate;
import java.util.UUID;

public record RideReport(
        UUID requestId, long agreementId, UUID listingId, LocalDate rideDate,
        Participants participants, String category, String description) {
    public RideReport {
        description = description == null ? "" : description.strip();
    }

    public record Participants(String reporter, String reported, boolean reportsDriver) {
        public String driver() {
            return reportsDriver ? reported : reporter;
        }

        public String passenger() {
            return reportsDriver ? reporter : reported;
        }
    }
}