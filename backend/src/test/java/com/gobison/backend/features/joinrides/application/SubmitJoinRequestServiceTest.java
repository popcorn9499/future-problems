
package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.model.RideOffer;
import com.gobison.backend.features.rides.domain.model.RideRequest;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.model.User;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class SubmitJoinRequestServiceTest {

    private static final String USER_EMAIL = "joiner@myumanitoba.ca";
    private static final String OWNER_EMAIL = "owner@myumanitoba.ca";

    private static final UUID OFFER_ID = UUID.randomUUID();
    private static final UUID REQUEST_ID = UUID.randomUUID();

    @Mock
    private UserRepository userRepository;

    @Mock
    private RideOfferRepository rideOfferRepository;

    @Mock
    private RideRequestRepository rideRequestRepository;

    @Mock
    private JoinRequestRepository joinRequestRepository;

    private SubmitJoinRequestService service;

    @BeforeEach
    void setUp() {
        service = new SubmitJoinRequestService(
                userRepository,
                rideOfferRepository,
                rideRequestRepository,
                joinRequestRepository);
    }

    @Test
    void submittingForOfferCreatesPendingPassengerRequest() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));

        when(joinRequestRepository.create(any(JoinRequest.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        JoinRequest result = service.submitForOffer(USER_EMAIL, OFFER_ID);

        assertEquals(OFFER_ID, result.getOfferId());
        assertNull(result.getRequestId());
        assertEquals(USER_EMAIL, result.getUserEmail());
        assertEquals("PASSENGER", result.getRole());
        assertEquals("PENDING", result.getStatus());
        assertNotNull(result.getCreatedAt());

        verify(joinRequestRepository).create(any(JoinRequest.class));
    }

    @Test
    void submittingForOfferUsesPassengerRoleEvenWhenOfferAsksForDrivers() {
        givenVerifiedUser();

        RideOffer offer = new RideOffer(
                RideType.ARRIVAL,
                null,
                null,
                OFFER_ID,
                OWNER_EMAIL,
                "Winnipeg",
                "123 Main Street",
                LocalTime.of(8, 30),
                Set.of(DayOfWeek.MONDAY),
                "Looking for other drivers",
                "OPEN",
                2,
                true);

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(offer));
        when(joinRequestRepository.create(any(JoinRequest.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        JoinRequest result = service.submitForOffer(USER_EMAIL, OFFER_ID);

        assertEquals("PASSENGER", result.getRole());
    }

    @Test
    void submittingForRequestCreatesPendingDriverRequest() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));

        when(joinRequestRepository.create(any(JoinRequest.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        JoinRequest result = service.submitForRequest(USER_EMAIL, REQUEST_ID);

        assertNull(result.getOfferId());
        assertEquals(REQUEST_ID, result.getRequestId());
        assertEquals(USER_EMAIL, result.getUserEmail());
        assertEquals("DRIVER", result.getRole());
        assertEquals("PENDING", result.getStatus());
        assertNotNull(result.getCreatedAt());

        verify(joinRequestRepository).create(any(JoinRequest.class));
    }

    @Test
    void unknownUserIsRejected() {
        when(userRepository.findByEmail(USER_EMAIL))
                .thenReturn(Optional.empty());

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(HttpStatus.UNAUTHORIZED, exception.getStatusCode());
        verifyNoInteractions(rideOfferRepository, rideRequestRepository,
                joinRequestRepository);
    }

    @Test
    void unverifiedUserIsRejected() {
        givenUser(false);

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(HttpStatus.FORBIDDEN, exception.getStatusCode());
        verifyNoInteractions(rideOfferRepository, rideRequestRepository,
                joinRequestRepository);
    }

    @Test
    void missingOfferIsRejected() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.empty());

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.POSTING_NOT_FOUND,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void missingRequestIsRejected() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.empty());

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.POSTING_NOT_FOUND,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userCannotSubmitJoinRequestForOwnOffer() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(offerOwnedBy(USER_EMAIL)));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.OWN_POSTING,
                exception.getReason());
        verifyNoInteractions(joinRequestRepository);
    }

    @Test
    void userCannotSubmitJoinRequestForOwnRequest() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(requestOwnedBy(USER_EMAIL)));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.OWN_POSTING,
                exception.getReason());
        verifyNoInteractions(joinRequestRepository);
    }

    @Test
    void userCannotSubmitJoinRequestForClosedOffer() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(closedOffer()));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.POSTING_CLOSED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userCannotSubmitJoinRequestForClosedRequest() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(closedRequest()));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.POSTING_CLOSED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userCannotSubmitDuplicateOfferJoinRequest() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));
        when(joinRequestRepository.findByOfferIdAndUserEmail(
                OFFER_ID, USER_EMAIL))
                .thenReturn(Optional.of(new JoinRequest(
                        1L, OFFER_ID, null, USER_EMAIL,
                        "PASSENGER", "PENDING", java.time.Instant.now())));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.ALREADY_REQUESTED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userCannotSubmitDuplicateRequestJoinRequest() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));
        when(joinRequestRepository.findByRequestIdAndUserEmail(
                REQUEST_ID, USER_EMAIL))
                .thenReturn(Optional.of(new JoinRequest(
                        1L, null, REQUEST_ID, USER_EMAIL,
                        "DRIVER", "PENDING", java.time.Instant.now())));

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.ALREADY_REQUESTED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userAlreadyInOfferAgreementCannotSubmitAnotherRequest() {
        givenVerifiedUser();
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));
        when(joinRequestRepository.isMemberOfOffer(OFFER_ID, USER_EMAIL))
                .thenReturn(true);

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForOffer(USER_EMAIL, OFFER_ID));

        assertEquals(
                JoinRequestException.Reason.ALREADY_JOINED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    @Test
    void userAlreadyInRequestAgreementCannotSubmitAnotherRequest() {
        givenVerifiedUser();
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));
        when(joinRequestRepository.isMemberOfRequest(REQUEST_ID, USER_EMAIL))
                .thenReturn(true);

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.submitForRequest(USER_EMAIL, REQUEST_ID));

        assertEquals(
                JoinRequestException.Reason.ALREADY_JOINED,
                exception.getReason());
        verify(joinRequestRepository, never()).create(any());
    }

    private void givenVerifiedUser() {
        givenUser(true);
    }

    private void givenUser(boolean verified) {
        when(userRepository.findByEmail(USER_EMAIL))
                .thenReturn(Optional.of(new User(
                        USER_EMAIL, "password", "Test", "User", verified)));
    }

    private RideOffer openOffer() {
        return offerOwnedBy(OWNER_EMAIL);
    }

    private RideOffer offerOwnedBy(String ownerEmail) {
        return new RideOffer(
                RideType.ARRIVAL,
                null,
                null,
                OFFER_ID,
                ownerEmail,
                "Winnipeg",
                "123 Main Street",
                LocalTime.of(8, 30),
                Set.of(DayOfWeek.MONDAY),
                "Test offer",
                "OPEN",
                2,
                false);
    }

    private RideOffer closedOffer() {
        return new RideOffer(
                RideType.ARRIVAL,
                null,
                null,
                OFFER_ID,
                OWNER_EMAIL,
                "Winnipeg",
                "123 Main Street",
                LocalTime.of(8, 30),
                Set.of(DayOfWeek.MONDAY),
                "Test offer",
                "FULL",
                2,
                false);
    }

    private RideRequest openRequest() {
        return requestOwnedBy(OWNER_EMAIL);
    }

    private RideRequest requestOwnedBy(String ownerEmail) {
        return new RideRequest(
                RideType.ARRIVAL,
                null,
                null,
                REQUEST_ID,
                ownerEmail,
                "Winnipeg",
                "123 Main Street",
                LocalTime.of(8, 30),
                Set.of(DayOfWeek.MONDAY),
                "Test request",
                "OPEN");
    }

    private RideRequest closedRequest() {
        return new RideRequest(
                RideType.ARRIVAL,
                null,
                null,
                REQUEST_ID,
                OWNER_EMAIL,
                "Winnipeg",
                "123 Main Street",
                LocalTime.of(8, 30),
                Set.of(DayOfWeek.MONDAY),
                "Test request",
                "CANCELLED");
    }
}
