
package com.gobison.backend.features.joinrides.presentation;

import com.gobison.backend.features.joinrides.application.ReviewJoinRequestService;
import com.gobison.backend.features.joinrides.application.SubmitJoinRequestService;
import com.gobison.backend.features.joinrides.presentation.dto.JoinRequestResponse;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/rides")
public class JoinRequestController {

    private final SubmitJoinRequestService submitJoinRequestService;
    private final ReviewJoinRequestService reviewJoinRequestService;

    public JoinRequestController(
            SubmitJoinRequestService submitJoinRequestService,
            ReviewJoinRequestService reviewJoinRequestService) {
        this.submitJoinRequestService = submitJoinRequestService;
        this.reviewJoinRequestService = reviewJoinRequestService;
    }

    @PostMapping("/offers/{offerId}/join-offers")
    @ResponseStatus(HttpStatus.CREATED)
    public JoinRequestResponse submitForOffer(
            Authentication authentication,
            @PathVariable UUID offerId) {

        return JoinRequestResponse.from(
                submitJoinRequestService.submitForOffer(
                        authentication.getName(),
                        offerId
                )
        );
    }

    @PostMapping("/requests/{requestId}/join-requests")
    @ResponseStatus(HttpStatus.CREATED)
    public JoinRequestResponse submitForRequest(
            Authentication authentication,
            @PathVariable UUID requestId) {

        return JoinRequestResponse.from(
                submitJoinRequestService.submitForRequest(
                        authentication.getName(),
                        requestId
                )
        );
    }

    @PostMapping("/join-requests/{joinId}/accept")
    public JoinRequestResponse accept(
            Authentication authentication,
            @PathVariable Long joinId) {

        return JoinRequestResponse.from(
                reviewJoinRequestService.accept(
                        joinId,
                        authentication.getName()
                )
        );
    }

    @PostMapping("/join-requests/{joinId}/reject")
    public JoinRequestResponse reject(
            Authentication authentication,
            @PathVariable Long joinId) {

        return JoinRequestResponse.from(
                reviewJoinRequestService.reject(
                        joinId,
                        authentication.getName()
                )
        );
    }
}
