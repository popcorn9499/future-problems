package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.dashboard.application.LeaveRideArrangementService;
import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.sql.Timestamp;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Runs the join-request SQL against the real database. The service tests mock
 * these repositories, so a wrong column or table name would not show up there.
 * Join rows are deleted before DashboardTestData removes the listings.
 */
@SpringBootTest
@Sql("/ci_ride_agreements_schema.sql")
class JoinRequestIntegrationTest {

    @Autowired private RideAgreementRepository agreements;
    @Autowired private JoinRequestRepository joinRequests;
    @Autowired private UserRepository userRepository;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private LeaveRideArrangementService leaveRideArrangementService;

    private DashboardTestData data;
    private final List<Long> joinIds = new ArrayList<>();

    private String owner;
    private String joiner;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbcTemplate, userRepository);
        owner = data.createUser("Olive", "Owner");
        joiner = data.createUser("Jo", "Joiner");
    }

    @AfterEach
    void cleanUp() {
        for (Long id : joinIds) {
            jdbcTemplate.update("DELETE FROM ride_join_requests WHERE join_id = ?", id);
        }
        data.cleanUp();
    }

    // ---- countMembers ----

    @Test
    void countMembersCountsOnlyTheGivenRole() {
        long agreementId = data.insertAgreementForOffer(data.simpleOffer(owner));
        data.addMember(agreementId, owner, "DRIVER");
        data.addMember(agreementId, joiner, "PASSENGER");
        data.addMember(agreementId, data.createUser("Pat", "Passenger"), "PASSENGER");

        assertEquals(2, agreements.countMembers(agreementId, "PASSENGER"));
        assertEquals(1, agreements.countMembers(agreementId, "DRIVER"));
    }

    @Test
    void countMembersIsZeroForAnAgreementWithNoMembers() {
        long agreementId = data.insertAgreementForOffer(data.simpleOffer(owner));

        assertEquals(0, agreements.countMembers(agreementId, "PASSENGER"));
    }

    @Test
    void leavingAnOfferRemovesOnlyTheMemberReopensCapacityAndClearsJoinRequests() {
        UUID offerId = data.insertOffer(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "FULL", null, DayOfWeek.MONDAY);
        long agreementId = data.insertAgreementForOffer(offerId);
        String otherPassenger = data.createUser("Other", "Passenger");
        String anotherPassenger = data.createUser("Another", "Passenger");
        data.addMember(agreementId, owner, "DRIVER");
        data.addMember(agreementId, joiner, "PASSENGER");
        data.addMember(agreementId, otherPassenger, "PASSENGER");
        data.addMember(agreementId, anotherPassenger, "PASSENGER");
        Long pendingJoinId = insertJoin(offerId, joiner, "PENDING");
        Long acceptedJoinId = insertJoin(offerId, joiner, "ACCEPTED");

        leaveRideArrangementService.leave(agreementId, joiner);

        assertEquals(2, agreements.countMembers(agreementId, "PASSENGER"));
        assertEquals("OPEN", offerStatus(offerId));
        assertEquals(0, joinCount(pendingJoinId));
        assertEquals(0, joinCount(acceptedJoinId));
    }

    @Test
    void leavingARoundTripOfferReopensBothLegsAndClearsRequestsForEitherLeg() {
        UUID roundTripId = UUID.randomUUID();
        UUID arrival = data.insertOffer(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "FULL", roundTripId, DayOfWeek.MONDAY);
        UUID departure = data.insertOffer(owner, "Steinbach", "DEPARTURE",
                null, LocalTime.of(16, 0), "FULL", roundTripId, DayOfWeek.MONDAY);
        long agreementId = data.insertAgreementForOffer(arrival);
        data.addMember(agreementId, joiner, "PASSENGER");
        data.addMember(agreementId, data.createUser("Pat", "Passenger"), "PASSENGER");
        data.addMember(agreementId, data.createUser("Lee", "Passenger"), "PASSENGER");
        Long pendingJoinId = insertJoin(departure, joiner, "PENDING");

        leaveRideArrangementService.leave(agreementId, joiner);

        assertEquals("OPEN", offerStatus(arrival));
        assertEquals("OPEN", offerStatus(departure));
        assertEquals(0, joinCount(pendingJoinId));
    }

    @Test
    void leavingARequestReopensItWhenItsDriverLeaves() {
        UUID requestId = data.insertRequest(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "FULL", null, DayOfWeek.MONDAY);
        long agreementId = data.insertAgreementForRequest(requestId);
        data.addMember(agreementId, joiner, "DRIVER");

        leaveRideArrangementService.leave(agreementId, joiner);

        assertEquals("OPEN", requestStatus(requestId));
    }

    @Test
    void leavingCannotRemoveThePostingOwnerEvenIfTheyHaveAMemberRow() {
        UUID offerId = data.simpleOffer(owner);
        long agreementId = data.insertAgreementForOffer(offerId);
        data.addMember(agreementId, owner, "DRIVER");

        assertFalse(agreements.removeMember(agreementId, owner));
        assertEquals(1, agreements.countMembers(agreementId, "DRIVER"));
    }

    @Test
    void leaveServiceRejectsOwnerAndPreservesTheirMembership() {
        UUID offerId = data.simpleOffer(owner);
        long agreementId = data.insertAgreementForOffer(offerId);
        data.addMember(agreementId, owner, "DRIVER");

        ResponseStatusException error = assertThrows(
                ResponseStatusException.class,
                () -> leaveRideArrangementService.leave(agreementId, owner)
        );

        assertEquals(HttpStatus.NOT_FOUND, error.getStatusCode());
        assertEquals(1, agreements.countMembers(agreementId, "DRIVER"));
    }

    // ---- markOfferFull / markRequestFull ----

    @Test
    void markOfferFullFlipsTheOfferToFull() {
        UUID offerId = data.simpleOffer(owner);

        agreements.markOfferFull(offerId);

        assertEquals("FULL", offerStatus(offerId));
    }

    @Test
    void markOfferFullFlipsBothLegsOfARoundTripAndNothingElse() {
        UUID roundTripId = UUID.randomUUID();
        UUID arrival = data.insertOffer(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departure = data.insertOffer(owner, "Steinbach", "DEPARTURE",
                null, LocalTime.of(16, 0), "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID unrelated = data.simpleOffer(owner);

        agreements.markOfferFull(departure); // either leg works

        assertEquals("FULL", offerStatus(arrival));
        assertEquals("FULL", offerStatus(departure));
        assertEquals("OPEN", offerStatus(unrelated));
    }

    @Test
    void markOfferFullDoesNotReopenOrChangeAnArchivedOffer() {
        UUID archived = data.insertOffer(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "ARCHIVED", null, DayOfWeek.MONDAY);

        agreements.markOfferFull(archived);

        assertEquals("ARCHIVED", offerStatus(archived));
    }

    @Test
    void markRequestFullFlipsBothLegsOfARoundTrip() {
        UUID roundTripId = UUID.randomUUID();
        UUID arrival = data.insertRequest(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departure = data.insertRequest(owner, "Steinbach", "DEPARTURE",
                null, LocalTime.of(16, 0), "OPEN", roundTripId, DayOfWeek.MONDAY);

        agreements.markRequestFull(arrival);

        assertEquals("FULL", requestStatus(arrival));
        assertEquals("FULL", requestStatus(departure));
    }

    // ---- isMemberOf ----

    @Test
    void isMemberOfOfferIsTrueForAMemberAndFalseForAStranger() {
        UUID offerId = data.simpleOffer(owner);
        long agreementId = data.insertAgreementForOffer(offerId);
        data.addMember(agreementId, joiner, "PASSENGER");

        assertTrue(joinRequests.isMemberOfOffer(offerId, joiner));
        assertFalse(joinRequests.isMemberOfOffer(offerId, data.createUser("Sam", "Stranger")));
    }

    @Test
    void isMemberOfOfferIsTrueFromEitherLegOfARoundTrip() {
        UUID roundTripId = UUID.randomUUID();
        UUID arrival = data.insertOffer(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departure = data.insertOffer(owner, "Steinbach", "DEPARTURE",
                null, LocalTime.of(16, 0), "OPEN", roundTripId, DayOfWeek.MONDAY);
        long agreementId = data.insertAgreementForOffer(arrival);
        data.addMember(agreementId, joiner, "PASSENGER");

        assertTrue(joinRequests.isMemberOfOffer(arrival, joiner));
        assertTrue(joinRequests.isMemberOfOffer(departure, joiner));
    }

    @Test
    void isMemberOfRequestIsTrueFromEitherLegOfARoundTrip() {
        UUID roundTripId = UUID.randomUUID();
        UUID arrival = data.insertRequest(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", roundTripId, DayOfWeek.MONDAY);
        UUID departure = data.insertRequest(owner, "Steinbach", "DEPARTURE",
                null, LocalTime.of(16, 0), "OPEN", roundTripId, DayOfWeek.MONDAY);
        long agreementId = data.insertAgreementForRequest(arrival);
        data.addMember(agreementId, joiner, "DRIVER");

        assertTrue(joinRequests.isMemberOfRequest(arrival, joiner));
        assertTrue(joinRequests.isMemberOfRequest(departure, joiner));
        assertFalse(joinRequests.isMemberOfRequest(departure, owner));
    }

    // ---- pending list ----

    @Test
    void pendingListHasOnlyPendingRequestsForTheOwnersPostings() {
        UUID mine = data.simpleOffer(owner);
        String otherOwner = data.createUser("Other", "Owner");
        UUID theirs = data.simpleOffer(otherOwner);

        insertJoin(mine, joiner, "PENDING");
        insertJoin(mine, data.createUser("Acc", "Epted"), "ACCEPTED");
        insertJoin(mine, data.createUser("Dec", "Lined"), "DECLINED");
        insertJoin(theirs, data.createUser("Else", "Where"), "PENDING");

        List<JoinRequest> result = joinRequests.findPendingByPostingOwnerEmail(owner);

        assertEquals(1, result.size());
        assertEquals(joiner, result.get(0).getUserEmail());
        assertEquals(mine, result.get(0).getOfferId());
    }

    @Test
    void pendingListAlsoCoversRideRequestsTheOwnerPosted() {
        UUID request = data.insertRequest(owner, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", null, DayOfWeek.MONDAY);
        insertJoinForRequest(request, joiner, "PENDING");

        List<JoinRequest> result = joinRequests.findPendingByPostingOwnerEmail(owner);

        assertEquals(1, result.size());
        assertEquals(request, result.get(0).getRequestId());
        assertNull(result.get(0).getOfferId());
    }

    // Add this one once you filter the pending query to OPEN postings:
    //
    // @Test
    // void pendingListSkipsPostingsThatAreNoLongerOpen() {
    //     UUID full = data.insertOffer(owner, "Steinbach", "ARRIVAL",
    //             LocalTime.of(8, 30), null, "FULL", null, DayOfWeek.MONDAY);
    //     insertJoin(full, joiner, "PENDING");
    //     assertTrue(joinRequests.findPendingByPostingOwnerEmail(owner).isEmpty());
    // }

    // ---- helpers ----

    private String offerStatus(UUID offerId) {
        return jdbcTemplate.queryForObject(
                "SELECT status FROM ride_offers WHERE offer_id = ?", String.class, offerId);
    }

    private String requestStatus(UUID requestId) {
        return jdbcTemplate.queryForObject(
                "SELECT status FROM ride_requests WHERE request_id = ?", String.class, requestId);
    }

    private Long insertJoin(UUID offerId, String email, String status) {
        return insertRow(offerId, null, email, "PASSENGER", status);
    }

    private void insertJoinForRequest(UUID requestId, String email, String status) {
        insertRow(null, requestId, email, "DRIVER", status);
    }

    private Long insertRow(UUID offerId, UUID requestId, String email, String role, String status) {
        Long id = jdbcTemplate.queryForObject(
                """
                INSERT INTO ride_join_requests (offer_id, request_id, user_email, role, status, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                RETURNING join_id
                """,
                Long.class,
                offerId, requestId, email, role, status, Timestamp.from(Instant.now()));
        joinIds.add(id);
                return id;
    }

    private int joinCount(Long joinId) {
                return jdbcTemplate.queryForObject(
                        "SELECT COUNT(*) FROM ride_join_requests WHERE join_id = ?",
                        Integer.class,
                        joinId
                );
    }
}