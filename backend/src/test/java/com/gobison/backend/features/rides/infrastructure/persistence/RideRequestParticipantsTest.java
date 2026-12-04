package com.gobison.backend.features.rides.infrastructure.persistence;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest
@Transactional
@Sql("/ci_ride_agreements_schema.sql")
class RideRequestParticipantsTest {

    @Autowired
    private RideRequestRepository requests;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private UserRepository users;

    @PersistenceContext
    private EntityManager entityManager;

    private DashboardTestData data;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbc, users);
    }

    @Test
    void roundTripFilterReturnsBothLegsAndSkipsOneWayRequests() {
        String owner = data.createUser("Ride", "Owner");
        entityManager.flush();

        UUID trip = UUID.randomUUID();
        String city = "Filter-" + trip;
        UUID arrival = data.insertRequest(owner, city, "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", trip, DayOfWeek.MONDAY);
        UUID departure = data.insertRequest(owner, city, "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", trip, DayOfWeek.MONDAY);
        data.insertRequest(owner, city, "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", null, DayOfWeek.MONDAY);

        var results = requests.findFiltered(null, city, List.of(), RideType.ROUND_TRIP,
                null, null, "OPEN");

        assertThat(results).extracting(ride -> ride.getRequestId())
                .containsExactlyInAnyOrder(arrival, departure);
    }

    @Test
    void ownerAloneDoesNotCountAsAnotherParticipant() {
        String owner = data.createUser("Ride", "Owner");
        entityManager.flush();
        UUID requestId = data.insertRequest(
                owner, "Winnipeg", "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", null, DayOfWeek.MONDAY);

        assertFalse(requests.hasOtherParticipants(requestId));

        long agreementId = data.insertAgreementForRequest(requestId);
        data.addMember(agreementId, owner, "PASSENGER");

        assertFalse(requests.hasOtherParticipants(requestId));
    }

    @Test
    void memberOnReturnLegIsDetectedFromEitherLeg() {
        String owner = data.createUser("Ride", "Owner");
        String driver = data.createUser("Other", "Driver");
        entityManager.flush();
        UUID roundTripId = UUID.randomUUID();

        UUID arrivalId = data.insertRequest(
                owner, "Winnipeg", "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departureId = data.insertRequest(
                owner, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", roundTripId, DayOfWeek.MONDAY);

        long agreementId = data.insertAgreementForRequest(departureId);
        data.addMember(agreementId, driver, "DRIVER");

        assertTrue(requests.hasOtherParticipants(arrivalId));
        assertTrue(requests.hasOtherParticipants(departureId));
    }

    @Test
    void managementLockSeesCancelledPairAfterOpenLegsWereLoaded() {
        String owner = data.createUser("Ride", "Owner");
        entityManager.flush();
        UUID trip = UUID.randomUUID();
        UUID arrival = data.insertRequest(owner, "Winnipeg", "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", trip, DayOfWeek.MONDAY);
        UUID departure = data.insertRequest(owner, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", trip, DayOfWeek.MONDAY);
        var ids = Set.of(arrival, departure);

        var legs = requests.findRoundTripLegs(trip, owner);
        assertThat(legs).extracting(leg -> leg.getStatus()).containsExactly("OPEN", "OPEN");
        assertThat(requests.lockForManagement(owner, ids)).isEmpty();
        assertThat(jdbc.update("UPDATE ride_requests SET status = 'CANCELLED' WHERE round_trip_id = ?", trip))
                .isEqualTo(2);

        assertThat(requests.lockForManagement(owner, ids))
                .contains(RideRequestRepository.ManagementConflict.CANCELLED);
    }

    @Test
    void findsOnlyTheOwnersRequestsForTheSelectedRoundTrip() {
        String owner = data.createUser("Ride", "Owner");
        String other = data.createUser("Other", "User");
        entityManager.flush();

        UUID roundTripId = UUID.randomUUID();
        UUID arrivalId = data.insertRequest(
                owner, "Winnipeg", "ARRIVAL", LocalTime.of(8, 0), null,
                "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departureId = data.insertRequest(
                owner, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", roundTripId, DayOfWeek.MONDAY);
        data.insertRequest(
                owner, "Winnipeg", "ARRIVAL", LocalTime.of(9, 0), null,
                "OPEN", UUID.randomUUID(), DayOfWeek.FRIDAY);

        var legs = requests.findRoundTripLegs(roundTripId, owner);

        assertThat(legs)
                .extracting(ride -> ride.getRequestId())
                .containsExactlyInAnyOrder(arrivalId, departureId);
        assertThat(requests.findRoundTripLegs(roundTripId, other)).isEmpty();
    }
}