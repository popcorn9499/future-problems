package com.gobison.backend.features.joinrides.presentation;

import com.gobison.backend.features.joinrides.application.RetrieveJoinRequestsService;
import com.gobison.backend.features.joinrides.application.ReviewJoinRequestService;
import com.gobison.backend.features.joinrides.application.SubmitJoinRequestService;
import com.gobison.backend.features.joinrides.presentation.dto.JoinRequestResponse;
import com.gobison.backend.features.joinrides.application.CancelJoinRequestService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/rides")
public class JoinRequestController {

    private final SubmitJoinRequestService submitJoinRequestService;
    private final ReviewJoinRequestService reviewJoinRequestService;
    private final RetrieveJoinRequestsService retrieveJoinRequestsService;
    private final CancelJoinRequestService cancelJoinRequestService;

    public JoinRequestController(
            SubmitJoinRequestService submitJoinRequestService,
            ReviewJoinRequestService reviewJoinRequestService,
            RetrieveJoinRequestsService retrieveJoinRequestsService,
            CancelJoinRequestService cancelJoinRequestService) {
        this.submitJoinRequestService = submitJoinRequestService;
        this.reviewJoinRequestService = reviewJoinRequestService;
        this.retrieveJoinRequestsService = retrieveJoinRequestsService;
        this.cancelJoinRequestService = cancelJoinRequestService;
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

    @GetMapping("/join-requests/pending")
    public List<JoinRequestResponse> retrievePending(
                Authentication authentication) {

        var requests = retrieveJoinRequestsService
                .retrievePendingForOwner(authentication.getName());

        var applicants = retrieveJoinRequestsService
                .retrieveApplicants(requests);

        return requests.stream()
                .map(request -> JoinRequestResponse.from(
                        request,
                        applicants.get(request.getUserEmail())
                ))
                .toList();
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

    @DeleteMapping("/offers/{offerId}/join-offers")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cancelForOffer(
        Authentication authentication,
        @PathVariable UUID offerId) {
                cancelJoinRequestService.cancelForOffer(
                        authentication.getName(),
                        offerId
                );
        }

    @DeleteMapping("/requests/{requestId}/join-requests")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cancelForRequest(
        Authentication authentication,
        @PathVariable UUID requestId) {
                cancelJoinRequestService.cancelForRequest(
                        authentication.getName(),
                        requestId
                );
        }
}