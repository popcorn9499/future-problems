package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class CancelJoinRequestServiceTest {

    private static final String USER_EMAIL = "joiner@myumanitoba.ca";

    private static final UUID OFFER_ID = UUID.randomUUID();
    private static final UUID REQUEST_ID = UUID.randomUUID();

    @Mock
    private JoinRequestRepository joinRequestRepository;

    private CancelJoinRequestService service;

    @BeforeEach
    void setUp() {
        service = new CancelJoinRequestService(joinRequestRepository);
    }

    // ---------- cancelForOffer ----------

    @Test
    void cancellingPendingOfferJoinRequestDeletesIt() {
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(1);

        assertDoesNotThrow(() -> service.cancelForOffer(USER_EMAIL, OFFER_ID));

        verify(joinRequestRepository).deletePendingForOffer(OFFER_ID, USER_EMAIL);
        // Success path must not need the follow-up lookup.
        verify(joinRequestRepository, never())
                .findByOfferIdAndUserEmail(any(), any());
    }

    @Test
    void cancellingOfferJoinRequestThatIsNoLongerPendingIsRejected() {
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(0);
        when(joinRequestRepository.findByOfferIdAndUserEmail(OFFER_ID, USER_EMAIL))
                .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING,
                exception.getReason());
    }

    @Test
    void cancellingMissingOfferJoinRequestIsRejected() {
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(0);
        when(joinRequestRepository.findByOfferIdAndUserEmail(OFFER_ID, USER_EMAIL))
                .thenReturn(Optional.empty());

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND,
                exception.getReason());
    }

    @Test
    void cancellingOfferJoinRequestTwiceFailsTheSecondTime() {
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(1)
                .thenReturn(0);
        when(joinRequestRepository.findByOfferIdAndUserEmail(OFFER_ID, USER_EMAIL))
                .thenReturn(Optional.empty());

        assertDoesNotThrow(() -> service.cancelForOffer(USER_EMAIL, OFFER_ID));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND,
                exception.getReason());
    }

    @Test
    void cancellingOfferJoinRequestNeverTouchesRequestSideOfTheRepository() {
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(1);

        service.cancelForOffer(USER_EMAIL, OFFER_ID);

        verify(joinRequestRepository, never())
                .deletePendingForRequest(any(), any());
        verify(joinRequestRepository, never())
                .findByRequestIdAndUserEmail(any(), any());
    }

    // ---------- cancelForRequest ----------

    @Test
    void cancellingPendingRequestJoinRequestDeletesIt() {
        when(joinRequestRepository.deletePendingForRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(1);

        assertDoesNotThrow(() -> service.cancelForRequest(USER_EMAIL, REQUEST_ID));

        verify(joinRequestRepository).deletePendingForRequest(REQUEST_ID, USER_EMAIL);
        verify(joinRequestRepository, never())
                .findByRequestIdAndUserEmail(any(), any());
    }

    @Test
    void cancellingRequestJoinRequestThatIsNoLongerPendingIsRejected() {
        when(joinRequestRepository.deletePendingForRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(0);
        when(joinRequestRepository.findByRequestIdAndUserEmail(REQUEST_ID, USER_EMAIL))
                .thenReturn(Optional.of(requestJoinRequest("ACCEPTED")));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING,
                exception.getReason());
    }

    @Test
    void cancellingDeclinedRequestJoinRequestIsRejectedAsNotPending() {
        when(joinRequestRepository.deletePendingForRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(0);
        when(joinRequestRepository.findByRequestIdAndUserEmail(REQUEST_ID, USER_EMAIL))
                .thenReturn(Optional.of(requestJoinRequest("DECLINED")));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING,
                exception.getReason());
    }

    @Test
    void cancellingMissingRequestJoinRequestIsRejected() {
        when(joinRequestRepository.deletePendingForRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(0);
        when(joinRequestRepository.findByRequestIdAndUserEmail(REQUEST_ID, USER_EMAIL))
                .thenReturn(Optional.empty());

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND,
                exception.getReason());
    }

    @Test
    void cancellingRequestJoinRequestNeverTouchesOfferSideOfTheRepository() {
        when(joinRequestRepository.deletePendingForRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(1);

        service.cancelForRequest(USER_EMAIL, REQUEST_ID);

        verify(joinRequestRepository, never())
                .deletePendingForOffer(any(), any());
        verify(joinRequestRepository, never())
                .findByOfferIdAndUserEmail(any(), any());
    }

    @Test
    void cancelOnlyEverTargetsTheCallersOwnEmail() {
        String otherEmail = "someoneelse@myumanitoba.ca";
        when(joinRequestRepository.deletePendingForOffer(OFFER_ID, otherEmail))
                .thenReturn(0);
        when(joinRequestRepository.findByOfferIdAndUserEmail(OFFER_ID, otherEmail))
                .thenReturn(Optional.empty());

        // Someone else's pending request is invisible to this caller: 404.
        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.cancelForOffer(otherEmail, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND,
                exception.getReason());
        verify(joinRequestRepository).deletePendingForOffer(OFFER_ID, otherEmail);
        verify(joinRequestRepository, never())
                .deletePendingForOffer(OFFER_ID, USER_EMAIL);
    }

    private JoinRequest offerJoinRequest(String status) {
        return new JoinRequest(
                1L, OFFER_ID, null, USER_EMAIL,
                "PASSENGER", status, Instant.now());
    }

    private JoinRequest requestJoinRequest(String status) {
        return new JoinRequest(
                2L, null, REQUEST_ID, USER_EMAIL,
                "DRIVER", status, Instant.now());
    }
}