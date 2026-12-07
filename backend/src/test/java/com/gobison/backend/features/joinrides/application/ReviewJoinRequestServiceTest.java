
package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.model.RideOffer;
import com.gobison.backend.features.rides.domain.model.RideRequest;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.time.LocalTime;
import java.util.List;


import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ReviewJoinRequestServiceTest {

    private static final Long JOIN_ID = 1L;
    private static final Long AGREEMENT_ID = 10L;

    private static final String OWNER_EMAIL = "owner@myumanitoba.ca";
    private static final String JOINER_EMAIL = "joiner@myumanitoba.ca";

    private static final UUID OFFER_ID = UUID.randomUUID();
    private static final UUID REQUEST_ID = UUID.randomUUID();
    private static final UUID ROUND_TRIP_ID = UUID.randomUUID();
    private static final UUID ARRIVAL_LEG_ID = UUID.randomUUID();

    @Mock
    private JoinRequestRepository joinRequestRepository;

    @Mock
    private RideOfferRepository rideOfferRepository;

    @Mock
    private RideRequestRepository rideRequestRepository;

    @Mock
    private RideAgreementRepository rideAgreementRepository;

    private ReviewJoinRequestService service;

    @BeforeEach
    void setUp() {
        service = new ReviewJoinRequestService(
                joinRequestRepository,
                rideOfferRepository,
                rideRequestRepository,
                rideAgreementRepository
        );
    }

    @Test
    void acceptOfferCreatesAgreementAndAddsJoiner() {
        JoinRequest pending = offerJoinRequest("PENDING");
        JoinRequest accepted = offerJoinRequest("ACCEPTED");

        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(pending));

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));

        when(rideAgreementRepository.findIdByOfferId(OFFER_ID))
                .thenReturn(Optional.empty());

        when(rideAgreementRepository.createForOffer(OFFER_ID))
                .thenReturn(AGREEMENT_ID);

        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(accepted));

        JoinRequest result = service.accept(JOIN_ID, OWNER_EMAIL);

        assertEquals("ACCEPTED", result.getStatus());

        verify(rideAgreementRepository).createForOffer(OFFER_ID);
        verify(rideAgreementRepository).addMember(
                AGREEMENT_ID, JOINER_EMAIL, "PASSENGER"
        );
        verify(joinRequestRepository).updateStatus(JOIN_ID, "ACCEPTED");
    }

    @Test
    void acceptRequestCreatesAgreementAndAddsJoiner() {
        JoinRequest pending = requestJoinRequest("PENDING");
        JoinRequest accepted = requestJoinRequest("ACCEPTED");

        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(pending));

        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));

        when(rideAgreementRepository.findIdByRequestId(REQUEST_ID))
                .thenReturn(Optional.empty());

        when(rideAgreementRepository.createForRequest(REQUEST_ID))
                .thenReturn(AGREEMENT_ID);

        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(accepted));

        JoinRequest result = service.accept(JOIN_ID, OWNER_EMAIL);

        assertEquals("ACCEPTED", result.getStatus());

        verify(rideAgreementRepository).createForRequest(REQUEST_ID);
        verify(rideAgreementRepository).addMember(
                AGREEMENT_ID, JOINER_EMAIL, "DRIVER"
        );
        verify(joinRequestRepository).updateStatus(JOIN_ID, "ACCEPTED");
    }

    @Test
    void acceptReusesExistingOfferAgreement() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));

        when(rideAgreementRepository.findIdByOfferId(OFFER_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));

        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));

        service.accept(JOIN_ID, OWNER_EMAIL);

        verify(rideAgreementRepository, never()).createForOffer(any());
        verify(rideAgreementRepository).addMember(
                AGREEMENT_ID, JOINER_EMAIL, "PASSENGER"
        );
    }

    @Test
    void rejectOfferDeclinesJoinRequestWithoutCreatingAgreement() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));

        when(joinRequestRepository.updateStatus(JOIN_ID, "DECLINED"))
                .thenReturn(Optional.of(offerJoinRequest("DECLINED")));

        JoinRequest result = service.reject(JOIN_ID, OWNER_EMAIL);

        assertEquals("DECLINED", result.getStatus());

        verify(joinRequestRepository).updateStatus(JOIN_ID, "DECLINED");
        verifyNoInteractions(rideAgreementRepository);
    }

    @Test
    void acceptFailsWhenJoinRequestDoesNotExist() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.empty());

        assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, OWNER_EMAIL)
        );

        verifyNoInteractions(
                rideOfferRepository,
                rideRequestRepository,
                rideAgreementRepository
        );
    }

        @Test
        void acceptFailsWhenJoinRequestIsNotPending() {
                when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                        .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));
                when(rideOfferRepository.findById(OFFER_ID))
                        .thenReturn(Optional.of(openOffer()));

                assertThrows(
                        JoinRequestException.class,
                        () -> service.accept(JOIN_ID, OWNER_EMAIL)
                );

                verifyNoInteractions(rideAgreementRepository);
                verify(joinRequestRepository, never())
                        .updateStatus(anyLong(), anyString());
        }

    @Test
    void acceptFailsWhenAuthenticatedUserIsNotPostingOwner() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));

        assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, "someone-else@myumanitoba.ca")
        );

        verifyNoInteractions(rideAgreementRepository);
        verify(joinRequestRepository, never())
                .updateStatus(anyLong(), anyString());
    }

    @Test
    void acceptFailsWhenPostingIsClosed() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));

        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(closedOffer()));

        assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, OWNER_EMAIL)
        );

        verifyNoInteractions(rideAgreementRepository);
        verify(joinRequestRepository, never())
                .updateStatus(anyLong(), anyString());
    }

        @Test
    void acceptFailsWithPostingFullWhenTheOfferIsMarkedFull() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(closedOffer())); // status FULL

        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, OWNER_EMAIL)
        );

        assertEquals(JoinRequestException.Reason.POSTING_FULL, exception.getReason());
    }

        // ---- seat limit ----
 
    @Test
    void acceptFailsWithPostingFullWhenAllSeatsAreTaken() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(offerWithSeats(2)));
        when(rideAgreementRepository.findIdByOfferId(OFFER_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));
        when(rideAgreementRepository.countMembers(AGREEMENT_ID, "PASSENGER"))
                .thenReturn(2);
 
        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, OWNER_EMAIL)
        );
 
        assertEquals(JoinRequestException.Reason.POSTING_FULL, exception.getReason());
        verify(rideAgreementRepository, never())
                .addMember(anyLong(), anyString(), anyString());
        verify(joinRequestRepository, never())
                .updateStatus(anyLong(), anyString());
    }
 
    @Test
    void acceptingTheLastSeatMarksTheOfferFull() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(offerWithSeats(2)));
        when(rideAgreementRepository.findIdByOfferId(OFFER_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));
        // one passenger before this accept, two after it
        when(rideAgreementRepository.countMembers(AGREEMENT_ID, "PASSENGER"))
                .thenReturn(1, 2);
        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));
 
        service.accept(JOIN_ID, OWNER_EMAIL);
 
        verify(rideAgreementRepository).addMember(AGREEMENT_ID, JOINER_EMAIL, "PASSENGER");
        verify(rideAgreementRepository).markOfferFull(OFFER_ID);
    }
 
    @Test
    void acceptingDoesNotMarkTheOfferFullWhileSeatsRemain() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer())); // 3 seats
        when(rideAgreementRepository.findIdByOfferId(OFFER_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));
        when(rideAgreementRepository.countMembers(AGREEMENT_ID, "PASSENGER"))
                .thenReturn(0, 1);
        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));
 
        service.accept(JOIN_ID, OWNER_EMAIL);
 
        verify(rideAgreementRepository, never()).markOfferFull(any());
    }
 
    @Test
    void acceptFailsWithPostingFullWhenARideRequestAlreadyHasADriver() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(requestJoinRequest("PENDING")));
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));
        when(rideAgreementRepository.findIdByRequestId(REQUEST_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));
        when(rideAgreementRepository.countMembers(AGREEMENT_ID, "DRIVER"))
                .thenReturn(1);
 
        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, OWNER_EMAIL)
        );
 
        assertEquals(JoinRequestException.Reason.POSTING_FULL, exception.getReason());
        verify(rideAgreementRepository, never())
                .addMember(anyLong(), anyString(), anyString());
    }
 
    @Test
    void acceptingADriverMarksTheRideRequestFull() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(requestJoinRequest("PENDING")));
        when(rideRequestRepository.findById(REQUEST_ID))
                .thenReturn(Optional.of(openRequest()));
        when(rideAgreementRepository.findIdByRequestId(REQUEST_ID))
                .thenReturn(Optional.of(AGREEMENT_ID));
        when(rideAgreementRepository.countMembers(AGREEMENT_ID, "DRIVER"))
                .thenReturn(0, 1);
        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(requestJoinRequest("ACCEPTED")));
 
        service.accept(JOIN_ID, OWNER_EMAIL);
 
        verify(rideAgreementRepository).markRequestFull(REQUEST_ID);
    }
 
    // ---- round trips ----
 
    @Test
    void acceptOnTheDepartureLegAnchorsTheAgreementToTheArrivalLeg() {
        // The join request points at the departure leg (OFFER_ID).
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(departureLegOfRoundTrip()));
        when(rideOfferRepository.findRoundTripLegs(ROUND_TRIP_ID, OWNER_EMAIL))
                .thenReturn(List.of(arrivalLegOfRoundTrip(), departureLegOfRoundTrip()));
        when(rideAgreementRepository.findIdByOfferId(ARRIVAL_LEG_ID))
                .thenReturn(Optional.empty());
        when(rideAgreementRepository.createForOffer(ARRIVAL_LEG_ID))
                .thenReturn(AGREEMENT_ID);
        when(joinRequestRepository.updateStatus(JOIN_ID, "ACCEPTED"))
                .thenReturn(Optional.of(offerJoinRequest("ACCEPTED")));
 
        service.accept(JOIN_ID, OWNER_EMAIL);
 
        verify(rideAgreementRepository).createForOffer(ARRIVAL_LEG_ID);
        verify(rideAgreementRepository, never()).createForOffer(OFFER_ID);
        verify(rideAgreementRepository).addMember(AGREEMENT_ID, JOINER_EMAIL, "PASSENGER");
    }
 
    // ---- reject and ownership ----
 
    @Test
    void rejectStillWorksWhenThePostingIsFull() {
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("PENDING")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(closedOffer())); // status FULL
        when(joinRequestRepository.updateStatus(JOIN_ID, "DECLINED"))
                .thenReturn(Optional.of(offerJoinRequest("DECLINED")));
 
        assertEquals("DECLINED", service.reject(JOIN_ID, OWNER_EMAIL).getStatus());
    }
 
    @Test
    void strangerGetsNotPostingOwnerEvenWhenTheRequestIsAlreadyHandled() {
        // Ownership is checked before status, so a stranger can't probe
        // other people's requests.
        when(joinRequestRepository.findByIdForUpdate(JOIN_ID))
                .thenReturn(Optional.of(offerJoinRequest("DECLINED")));
        when(rideOfferRepository.findById(OFFER_ID))
                .thenReturn(Optional.of(openOffer()));
 
        JoinRequestException exception = assertThrows(
                JoinRequestException.class,
                () -> service.accept(JOIN_ID, "someone-else@myumanitoba.ca")
        );
 
        assertEquals(JoinRequestException.Reason.NOT_POSTING_OWNER, exception.getReason());
    }

    private JoinRequest offerJoinRequest(String status) {
        return new JoinRequest(
                JOIN_ID,
                OFFER_ID,
                null,
                JOINER_EMAIL,
                "PASSENGER",
                status,
                Instant.now()
        );
    }

    private JoinRequest requestJoinRequest(String status) {
        return new JoinRequest(
                JOIN_ID,
                null,
                REQUEST_ID,
                JOINER_EMAIL,
                "DRIVER",
                status,
                Instant.now()
        );
    }

    private RideOffer openOffer() {
        return new RideOffer(
                RideType.ARRIVAL,
                null,
                null,
                OFFER_ID,
                OWNER_EMAIL,
                "Winnipeg",
                "123 Main Street",
                null,
                Set.of(),
                "",
                "OPEN",
                3,
                false
        );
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
                null,
                Set.of(),
                "",
                "FULL",
                3,
                false
        );
    }

    private RideRequest openRequest() {
        return new RideRequest(
                RideType.ARRIVAL,
                null,
                null,
                REQUEST_ID,
                OWNER_EMAIL,
                "Winnipeg",
                "123 Main Street",
                null,
                Set.of(),
                "",
                "OPEN"
        );
    }

    private RideOffer offerWithSeats(int seats) {
        return new RideOffer(
                RideType.ARRIVAL, null, null, OFFER_ID, OWNER_EMAIL,
                "Winnipeg", "123 Main Street", null,
                Set.of(), "", "OPEN", seats, false
        );
    }
 
    private RideOffer departureLegOfRoundTrip() {
        return new RideOffer(
                RideType.DEPARTURE, LocalTime.of(16, 0), ROUND_TRIP_ID, OFFER_ID, OWNER_EMAIL,
                "Winnipeg", "123 Main Street", null,
                Set.of(), "", "OPEN", 3, false
        );
    }
 
    private RideOffer arrivalLegOfRoundTrip() {
        return new RideOffer(
                RideType.ARRIVAL, null, ROUND_TRIP_ID, ARRIVAL_LEG_ID, OWNER_EMAIL,
                "Winnipeg", "123 Main Street", LocalTime.of(8, 30),
                Set.of(), "", "OPEN", 3, false
        );
    }
 
}
