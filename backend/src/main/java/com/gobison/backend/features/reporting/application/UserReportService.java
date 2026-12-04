package com.gobison.backend.features.reporting.application;

import com.gobison.backend.features.reporting.domain.ReportDates;
import com.gobison.backend.features.reporting.domain.ReportRide;
import com.gobison.backend.features.reporting.domain.RideReport;
import com.gobison.backend.features.reporting.domain.UserReport;
import com.gobison.backend.features.reporting.infrastructure.persistence.UserReportRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
public class UserReportService {
    private static final Set<String> CATEGORIES = Set.of("HARASSMENT", "UNSAFE_BEHAVIOR", "SPAM", "OTHER");
    private static final Set<String> RIDE_CATEGORIES = Set.of("NO_SHOW", "INAPPROPRIATE_BEHAVIOR", "OTHER");
    private final UserReportRepository reports;

    public UserReportService(UserReportRepository reports) {
        this.reports = reports;
    }

    @Transactional(readOnly = true)
    public List<ReportRide> sharedRides(String reporter, String conversationId) {
        return reports.sharedRides(reporter, otherParticipant(reporter, conversationId));
    }

    @Transactional
    public void submit(String reporter, String conversationId, String category, String description,
                       Long agreementId, UUID requestId) {
        String reported = otherParticipant(reporter, conversationId);
        if (category == null || !CATEGORIES.contains(category)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose a report category.");
        }
        String details = description == null ? "" : description.strip();
        validateDescription(details);

        var report = new UserReport(requestId == null ? UUID.randomUUID() : requestId,
                conversationId, reporter, reported, category, details, agreementId);
        if (reports.insertIfEligible(report)) {
            return;
        }

        boolean sameSubmission = reports.matchesExistingRequest(report).orElseThrow(() ->
                new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose a ride shared by both chat participants."));
        if (!sameSubmission) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "This request ID has already been used.");
        }
    }

    private String otherParticipant(String reporter, String conversationId) {
        return reports.otherParticipant(reporter, conversationId).orElseThrow(() ->
                new ResponseStatusException(HttpStatus.NOT_FOUND, "Conversation unavailable."));
    }

    @Transactional(readOnly = true)
    public ReportDates reportDates(long agreementId, UUID listingId, RideReport.Participants people) {
        return reports.reportDates(agreementId, listingId, people).orElseThrow(() ->
                new ResponseStatusException(HttpStatus.NOT_FOUND, "Ride unavailable."));
    }

    @Transactional
    public void submitRide(RideReport report, boolean incidentConfirmed) {
        var people = report.participants();
        if (report.requestId() == null || report.listingId() == null || report.rideDate() == null
                || people.reported() == null || people.reported().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Missing ride report information.");
        }
        boolean unsafeDriving = people.reportsDriver() && "UNSAFE_DRIVING".equals(report.category());
        if (report.category() == null || (!RIDE_CATEGORIES.contains(report.category()) && !unsafeDriving)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose a ride report category.");
        }
        if (!incidentConfirmed) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Confirm the ride took place or the other person did not show up.");
        }
        validateDescription(report.description());
        if (reports.insertRideIfEligible(report)) {
            return;
        }
        var existing = reports.matchesExistingRideRequest(report);
        if (existing.isPresent()) {
            if (existing.get()) {
                return;
            }
            throw new ResponseStatusException(HttpStatus.CONFLICT, "This request ID has already been used.");
        }
        if (!reports.hasDriverAndPassenger(report.agreementId(), people.driver(), people.passenger())) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Ride unavailable.");
        }
        throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose a past ride you shared on that date.");
    }

    private void validateDescription(String details) {
        if (details.codePointCount(0, details.length()) > 1000) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Use 1,000 characters or fewer.");
        }
    }
}
