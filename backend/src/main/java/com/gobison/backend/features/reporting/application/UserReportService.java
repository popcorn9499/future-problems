package com.gobison.backend.features.reporting.application;

import com.gobison.backend.features.reporting.domain.ReportRide;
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
        if (details.isEmpty() || details.codePointCount(0, details.length()) > 1000) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Enter 1 to 1000 characters of detail.");
        }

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
}
