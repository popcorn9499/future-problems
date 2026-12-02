package com.gobison.backend.features.reporting.presentation;

import com.gobison.backend.features.reporting.application.UserReportService;
import com.gobison.backend.features.reporting.domain.ReportDates;
import com.gobison.backend.features.reporting.domain.ReportRide;
import com.gobison.backend.features.reporting.domain.PassengerReport;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
public class UserReportController {
    private final UserReportService reports;

    public UserReportController(UserReportService reports) {
        this.reports = reports;
    }

    public record SubmitReportRequest(String category, String description, Long agreementId, UUID requestId) {}

    public record RideReportRequest(String passengerEmail, UUID listingId, LocalDate rideDate, String category,
                                    String description, UUID requestId, Boolean incidentConfirmed) {}

    @GetMapping("/conversations/{conversationId}/report-rides")
    public List<ReportRide> listSharedRides(Authentication auth, @PathVariable String conversationId) {
        return reports.sharedRides(auth.getName(), conversationId);
    }

    @PostMapping("/conversations/{conversationId}/reports")
    @ResponseStatus(HttpStatus.CREATED)
    public void submit(Authentication auth, @PathVariable String conversationId,
                       @RequestBody SubmitReportRequest request) {
        reports.submit(auth.getName(), conversationId, request.category(), request.description(),
                request.agreementId(), request.requestId());
    }

    @GetMapping("/dashboard/agreements/{agreementId}/report-dates")
    public ReportDates reportDates(Authentication auth, @PathVariable long agreementId, @RequestParam UUID listingId,
                                   @RequestParam String passengerEmail) {
        return reports.reportDates(auth.getName(), agreementId, listingId, passengerEmail);
    }

    @PostMapping("/dashboard/agreements/{agreementId}/reports")
    @ResponseStatus(HttpStatus.CREATED)
    public void submitRide(Authentication auth, @PathVariable long agreementId, @RequestBody RideReportRequest request) {
        var report = new PassengerReport(request.requestId(), agreementId, request.listingId(), request.rideDate(),
                auth.getName(), request.passengerEmail(), request.category(), request.description());
        reports.submitRide(report, Boolean.TRUE.equals(request.incidentConfirmed()));
    }
}
