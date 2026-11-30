
package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.model.User;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class RetrieveJoinRequestsServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private RideOfferRepository rideOfferRepository;

    @Mock
    private RideRequestRepository rideRequestRepository;

    @Mock
    private JoinRequestRepository joinRequestRepository;

    private RetrieveJoinRequestsService service;

    @BeforeEach
    void setUp() {
        service = new RetrieveJoinRequestsService(
                userRepository,
                rideOfferRepository,
                rideRequestRepository,
                joinRequestRepository
        );
    }

    @Test
    void retrieveApplicantsLooksUpAllUniqueApplicantsInOneBatch() {
        String email1 = "applicant1@myumanitoba.ca";
        String email2 = "applicant2@myumanitoba.ca";

        List<JoinRequest> requests = List.of(
                joinRequest(1L, email1),
                joinRequest(2L, email2)
        );

        User user1 = new User(email1, "password", "Alex", "Smith", true);
        User user2 = new User(email2, "password", "Jamie", "Jones", true);

        Map<String, User> expected = Map.of(
                email1, user1,
                email2, user2
        );

        when(userRepository.findAllByEmail(List.of(email1, email2)))
                .thenReturn(expected);

        Map<String, User> result = service.retrieveApplicants(requests);

        assertEquals(expected, result);
        verify(userRepository).findAllByEmail(List.of(email1, email2));
        verifyNoMoreInteractions(userRepository);
    }

    @Test
    void retrieveApplicantsRemovesDuplicateEmailsBeforeLookup() {
        String email = "applicant@myumanitoba.ca";

        List<JoinRequest> requests = List.of(
                joinRequest(1L, email),
                joinRequest(2L, email)
        );

        User user = new User(email, "password", "Alex", "Smith", true);
        Map<String, User> expected = Map.of(email, user);

        when(userRepository.findAllByEmail(List.of(email)))
                .thenReturn(expected);

        Map<String, User> result = service.retrieveApplicants(requests);

        assertEquals(expected, result);
        verify(userRepository).findAllByEmail(List.of(email));
        verifyNoMoreInteractions(userRepository);
    }

    @Test
    void retrieveApplicantsReturnsEmptyMapWhenThereAreNoRequests() {
        Map<String, User> result = service.retrieveApplicants(List.of());

        assertTrue(result.isEmpty());
        verifyNoInteractions(userRepository);
    }

    private JoinRequest joinRequest(Long id, String email) {
        return new JoinRequest(
                id,
                UUID.randomUUID(),
                null,
                email,
                "PASSENGER",
                "PENDING",
                Instant.parse("2026-11-28T14:00:00Z")
        );
    }
}
