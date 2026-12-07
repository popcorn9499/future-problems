package com.gobison.backend.features.dashboard.presentation;

import com.gobison.backend.features.dashboard.application.LeaveRideArrangementService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/dashboard/agreements")
public class RideArrangementController {

    private final LeaveRideArrangementService leaveRideArrangementService;

    public RideArrangementController(
            LeaveRideArrangementService leaveRideArrangementService) {
        this.leaveRideArrangementService = leaveRideArrangementService;
    }

    @DeleteMapping("/{agreementId}/membership")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void leave(
            Authentication authentication,
            @PathVariable Long agreementId) {
        leaveRideArrangementService.leave(
                agreementId,
                authentication.getName()
        );
    }
}
