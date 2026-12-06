
package com.gobison.backend.features.joinrides.presentation;

import com.gobison.backend.features.joinrides.application.CancelJoinRequestService;
import com.gobison.backend.features.joinrides.application.RetrieveJoinRequestsService;
import com.gobison.backend.features.joinrides.application.ReviewJoinRequestService;
import com.gobison.backend.features.joinrides.application.SubmitJoinRequestService;
import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.application.JoinRequestException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.hamcrest.Matchers.nullValue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;

@ExtendWith(MockitoExtension.class)
class JoinRequestControllerTest {

    private static final String EMAIL = "joiner@myumanitoba.ca";
    private static final UUID OFFER_ID = UUID.randomUUID();
    private static final UUID REQUEST_ID = UUID.randomUUID();

    @Mock
    private SubmitJoinRequestService submitJoinRequestService;

    @Mock
    private ReviewJoinRequestService reviewJoinRequestService;

    @Mock
    private RetrieveJoinRequestsService retrieveJoinRequestsService;

    @Mock
    private CancelJoinRequestService cancelJoinRequestService;

    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        JoinRequestController controller =
                new JoinRequestController(
                        submitJoinRequestService,
                        reviewJoinRequestService,
                        retrieveJoinRequestsService,
                        cancelJoinRequestService
                );

        mvc = MockMvcBuilders.standaloneSetup(controller)
                .setControllerAdvice(new JoinRequestExceptionHandler())
                .build();
    }

    @Test
    void submittingForOfferReturnsCreatedJoinRequest() throws Exception {
        Instant createdAt = Instant.parse("2026-11-28T12:00:00Z");

        when(submitJoinRequestService.submitForOffer(EMAIL, OFFER_ID))
                .thenReturn(new JoinRequest(
                        10L,
                        OFFER_ID,
                        null,
                        EMAIL,
                        "PASSENGER",
                        "PENDING",
                        createdAt));

        mvc.perform(post(
                        "/api/v1/rides/offers/{offerId}/join-offers",
                        OFFER_ID)
                        .principal(new UsernamePasswordAuthenticationToken(
                                EMAIL, "")))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.joinId").value(10))
                .andExpect(jsonPath("$.offerId").value(OFFER_ID.toString()))
                .andExpect(jsonPath("$.requestId").value(nullValue()))
                .andExpect(jsonPath("$.role").value("PASSENGER"))
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andExpect(jsonPath("$.createdAt").value(createdAt.toString()));

        verify(submitJoinRequestService).submitForOffer(EMAIL, OFFER_ID);
        verify(submitJoinRequestService, never())
                .submitForRequest(anyString(), any());
    }

    @Test
    void submittingForRequestReturnsCreatedJoinRequest() throws Exception {
        Instant createdAt = Instant.parse("2026-11-28T13:00:00Z");

        when(submitJoinRequestService.submitForRequest(EMAIL, REQUEST_ID))
                .thenReturn(new JoinRequest(
                        11L,
                        null,
                        REQUEST_ID,
                        EMAIL,
                        "DRIVER",
                        "PENDING",
                        createdAt));

        mvc.perform(post(
                        "/api/v1/rides/requests/{requestId}/join-requests",
                        REQUEST_ID)
                        .principal(new UsernamePasswordAuthenticationToken(
                                EMAIL, "")))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.joinId").value(11))
                .andExpect(jsonPath("$.offerId").value(nullValue()))
                .andExpect(jsonPath("$.requestId").value(REQUEST_ID.toString()))
                .andExpect(jsonPath("$.role").value("DRIVER"))
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andExpect(jsonPath("$.createdAt").value(createdAt.toString()));

        verify(submitJoinRequestService).submitForRequest(EMAIL, REQUEST_ID);
        verify(submitJoinRequestService, never())
                .submitForOffer(anyString(), any());
    }

    @Test
        void retrievingPendingRequestsReturnsOwnersPendingRequests() throws Exception {
        Instant createdAt = Instant.parse("2026-11-28T14:00:00Z");
        String applicantEmail = "applicant@myumanitoba.ca";

        JoinRequest request = new JoinRequest(
                12L,
                OFFER_ID,
                null,
                applicantEmail,
                "PASSENGER",
                "PENDING",
                createdAt
        );

        when(retrieveJoinRequestsService.retrievePendingForOwner(EMAIL))
                .thenReturn(List.of(request));

        when(retrieveJoinRequestsService.retrieveApplicants(anyList()))
                .thenReturn(java.util.Map.of(
                        applicantEmail,
                        new com.gobison.backend.features.user.domain.model.User(
                                applicantEmail,
                                "password",
                                "Alex",
                                "Smith",
                                true
                        )
                ));

        mvc.perform(get("/api/v1/rides/join-requests/pending")
                        .principal(new UsernamePasswordAuthenticationToken(
                                EMAIL, "")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].joinId").value(12))
                .andExpect(jsonPath("$[0].offerId").value(OFFER_ID.toString()))
                .andExpect(jsonPath("$[0].userEmail").value(applicantEmail))
                .andExpect(jsonPath("$[0].firstName").value("Alex"))
                .andExpect(jsonPath("$[0].lastName").value("Smith"))
                .andExpect(jsonPath("$[0].role").value("PASSENGER"))
                .andExpect(jsonPath("$[0].status").value("PENDING"))
                .andExpect(jsonPath("$[0].createdAt").value(createdAt.toString()));

        verify(retrieveJoinRequestsService).retrievePendingForOwner(EMAIL);
        verify(retrieveJoinRequestsService).retrieveApplicants(anyList());
        }

        @Test
        void cancellingOfferJoinRequestReturnsNoContent() throws Exception {
                mvc.perform(delete(
                                "/api/v1/rides/offers/{offerId}/join-offers",
                                OFFER_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isNoContent())
                        .andExpect(content().string(""));

                verify(cancelJoinRequestService).cancelForOffer(EMAIL, OFFER_ID);
                verify(cancelJoinRequestService, never())
                        .cancelForRequest(anyString(), any());
        }

        @Test
        void cancellingRequestJoinRequestReturnsNoContent() throws Exception {
                mvc.perform(delete(
                                "/api/v1/rides/requests/{requestId}/join-requests",
                                REQUEST_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isNoContent());

                verify(cancelJoinRequestService).cancelForRequest(EMAIL, REQUEST_ID);
                verify(cancelJoinRequestService, never())
                        .cancelForOffer(anyString(), any());
        }

        @Test
        void cancellingMissingOfferJoinRequestReturnsNotFound() throws Exception {
                doThrow(new JoinRequestException(
                        JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND))
                        .when(cancelJoinRequestService).cancelForOffer(EMAIL, OFFER_ID);

                mvc.perform(delete(
                                "/api/v1/rides/offers/{offerId}/join-offers",
                                OFFER_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isNotFound())
                        .andExpect(jsonPath("$.code").value("JOIN_REQUEST_NOT_FOUND"));
        }

        @Test
        void cancellingOfferJoinRequestThatIsNotPendingReturnsConflict() throws Exception {
                doThrow(new JoinRequestException(
                        JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING))
                        .when(cancelJoinRequestService).cancelForOffer(EMAIL, OFFER_ID);

                mvc.perform(delete(
                                "/api/v1/rides/offers/{offerId}/join-offers",
                                OFFER_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isConflict())
                        .andExpect(jsonPath("$.code").value("JOIN_REQUEST_NOT_PENDING"));
        }

        @Test
        void cancellingMissingRequestJoinRequestReturnsNotFound() throws Exception {
                doThrow(new JoinRequestException(
                        JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND))
                        .when(cancelJoinRequestService).cancelForRequest(EMAIL, REQUEST_ID);

                mvc.perform(delete(
                                "/api/v1/rides/requests/{requestId}/join-requests",
                                REQUEST_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isNotFound())
                        .andExpect(jsonPath("$.code").value("JOIN_REQUEST_NOT_FOUND"));
        }

        @Test
        void cancellingRequestJoinRequestThatIsNotPendingReturnsConflict() throws Exception {
                doThrow(new JoinRequestException(
                        JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING))
                        .when(cancelJoinRequestService).cancelForRequest(EMAIL, REQUEST_ID);

                mvc.perform(delete(
                                "/api/v1/rides/requests/{requestId}/join-requests",
                                REQUEST_ID)
                                .principal(new UsernamePasswordAuthenticationToken(
                                        EMAIL, "")))
                        .andExpect(status().isConflict())
                        .andExpect(jsonPath("$.code").value("JOIN_REQUEST_NOT_PENDING"));
        }
}
