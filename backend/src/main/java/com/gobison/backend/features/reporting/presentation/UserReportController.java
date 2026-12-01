package com.gobison.backend.features.reporting.presentation;

import com.gobison.backend.features.reporting.application.UserReportService;
import com.gobison.backend.features.reporting.domain.ReportRide;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/conversations/{conversationId}")
public class UserReportController {
    private final UserReportService reports;

    public UserReportController(UserReportService reports) {
        this.reports = reports;
    }

    public record SubmitReportRequest(String category, String description, Long agreementId, UUID requestId) {}

    @GetMapping("/report-rides")
    public List<ReportRide> listSharedRides(Authentication auth, @PathVariable String conversationId) {
        return reports.sharedRides(auth.getName(), conversationId);
    }

    @PostMapping("/reports")
    @ResponseStatus(HttpStatus.CREATED)
    public void submit(Authentication auth, @PathVariable String conversationId,
                       @RequestBody SubmitReportRequest request) {
        reports.submit(auth.getName(), conversationId, request.category(), request.description(),
                request.agreementId(), request.requestId());
    }
}
