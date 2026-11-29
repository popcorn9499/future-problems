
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
}
