package com.gobison.backend.features.joinrides.infrastructure.persistence;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;

import java.sql.Timestamp;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Runs every JoinRequestRepositoryImpl method against the real database. The
 * join request service tests mock the repository, so without this class most of
 * the persistence code (queries, status updates, pending-only deletes) never
 * runs in a test. Join rows are deleted before DashboardTestData removes the
 * listings they point at.
 */
@SpringBootTest
@Sql("/ci_ride_agreements_schema.sql")
class JoinRequestRepositoryImplTest {

    private static final long MISSING_ID = -1L;

    @Autowired private JoinRequestRepository joinRequests;
    @Autowired private UserRepository userRepository;
    @Autowired private JdbcTemplate jdbcTemplate;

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


    @Test
    void createSavesAnOfferJoinRequestAndAssignsAnId() {
        UUID offerId = data.simpleOffer(owner);

        JoinRequest saved = joinRequests.create(new JoinRequest(
                null, offerId, null, joiner, "PASSENGER", "PENDING", Instant.now()));
        joinIds.add(saved.getJoinId());

        assertNotNull(saved.getJoinId());
        assertEquals(offerId, saved.getOfferId());
        assertNull(saved.getRequestId());
        assertEquals(joiner, saved.getUserEmail());
        assertEquals("PASSENGER", saved.getRole());
        assertEquals("PENDING", saved.getStatus());
        assertEquals(1, countOfferJoins(offerId, joiner));
    }

    @Test
    void createSavesARideRequestJoinRequest() {
        UUID requestId = simpleRequest(owner);

        JoinRequest saved = joinRequests.create(new JoinRequest(
                null, null, requestId, joiner, "DRIVER", "PENDING", Instant.now()));
        joinIds.add(saved.getJoinId());

        assertNotNull(saved.getJoinId());
        assertNull(saved.getOfferId());
        assertEquals(requestId, saved.getRequestId());
        assertEquals("DRIVER", saved.getRole());
        assertEquals(1, countRequestJoins(requestId, joiner));
    }

    @Test
    void findByIdReturnsTheSavedRow() {
        UUID offerId = data.simpleOffer(owner);
        long id = insertJoin(offerId, joiner, "PENDING");

        Optional<JoinRequest> found = joinRequests.findById(id);

        assertTrue(found.isPresent());
        assertEquals(id, found.get().getJoinId());
        assertEquals(offerId, found.get().getOfferId());
        assertEquals(joiner, found.get().getUserEmail());
    }

    @Test
    void findByIdIsEmptyForAMissingId() {
        assertTrue(joinRequests.findById(MISSING_ID).isEmpty());
    }

    @Test
    void findByIdForUpdateReturnsTheRow() {
        long id = insertJoin(data.simpleOffer(owner), joiner, "PENDING");

        Optional<JoinRequest> found = joinRequests.findByIdForUpdate(id);

        assertTrue(found.isPresent());
        assertEquals(id, found.get().getJoinId());
    }

    @Test
    void findByIdForUpdateIsEmptyForAMissingId() {
        assertTrue(joinRequests.findByIdForUpdate(MISSING_ID).isEmpty());
    }

    //updateStatus

    @Test
    void updateStatusChangesTheStoredStatus() {
        long id = insertJoin(data.simpleOffer(owner), joiner, "PENDING");

        Optional<JoinRequest> updated = joinRequests.updateStatus(id, "ACCEPTED");

        assertTrue(updated.isPresent());
        assertEquals("ACCEPTED", updated.get().getStatus());
        assertEquals("ACCEPTED", storedStatus(id));
    }

    @Test
    void updateStatusIsEmptyForAMissingId() {
        assertTrue(joinRequests.updateStatus(MISSING_ID, "ACCEPTED").isEmpty());
    }

    //find by posting

    @Test
    void findByOfferIdReturnsOnlyThatOffersRequestsOldestFirst() {
        UUID offerId = data.simpleOffer(owner);
        UUID otherOffer = data.simpleOffer(owner);
        String second = data.createUser("Sec", "Ond");
        Instant now = Instant.now();

        insertRowAt(offerId, null, second, "PASSENGER", "PENDING", now);
        insertRowAt(offerId, null, joiner, "PASSENGER", "PENDING", now.minusSeconds(60));
        insertJoin(otherOffer, joiner, "PENDING");

        List<JoinRequest> result = joinRequests.findByOfferId(offerId);

        assertEquals(List.of(joiner, second),
                result.stream().map(JoinRequest::getUserEmail).toList());
    }

    @Test
    void findByOfferIdIsEmptyWhenNobodyHasAsked() {
        assertTrue(joinRequests.findByOfferId(data.simpleOffer(owner)).isEmpty());
    }

    @Test
    void findByRequestIdReturnsOnlyThatRequestsRowsOldestFirst() {
        UUID requestId = simpleRequest(owner);
        UUID otherRequest = simpleRequest(owner);
        String second = data.createUser("Sec", "Ond");
        Instant now = Instant.now();

        insertRowAt(null, requestId, second, "DRIVER", "PENDING", now);
        insertRowAt(null, requestId, joiner, "DRIVER", "PENDING", now.minusSeconds(60));
        insertJoinForRequest(otherRequest, joiner, "PENDING");

        List<JoinRequest> result = joinRequests.findByRequestId(requestId);

        assertEquals(List.of(joiner, second),
                result.stream().map(JoinRequest::getUserEmail).toList());
    }

    @Test
    void findByRequestIdIsEmptyWhenNobodyHasAsked() {
        assertTrue(joinRequests.findByRequestId(simpleRequest(owner)).isEmpty());
    }

    //find by posting and user

    @Test
    void findByOfferIdAndUserEmailFindsOnlyThatUsersRow() {
        UUID offerId = data.simpleOffer(owner);
        insertJoin(offerId, joiner, "PENDING");

        assertTrue(joinRequests.findByOfferIdAndUserEmail(offerId, joiner).isPresent());
        assertTrue(joinRequests.findByOfferIdAndUserEmail(
                offerId, data.createUser("No", "Request")).isEmpty());
        assertTrue(joinRequests.findByOfferIdAndUserEmail(
                data.simpleOffer(owner), joiner).isEmpty());
    }

    @Test
    void findByRequestIdAndUserEmailFindsOnlyThatUsersRow() {
        UUID requestId = simpleRequest(owner);
        insertJoinForRequest(requestId, joiner, "PENDING");

        assertTrue(joinRequests.findByRequestIdAndUserEmail(requestId, joiner).isPresent());
        assertTrue(joinRequests.findByRequestIdAndUserEmail(
                requestId, data.createUser("No", "Request")).isEmpty());
        assertTrue(joinRequests.findByRequestIdAndUserEmail(
                simpleRequest(owner), joiner).isEmpty());
    }

    //find by user across several postings

    @Test
    void findByUserEmailAndOfferIdIsEmptyForAnEmptyList() {
        insertJoin(data.simpleOffer(owner), joiner, "PENDING");

        assertTrue(joinRequests.findByUserEmailAndOfferId(joiner, List.of()).isEmpty());
    }

    @Test
    void findByUserEmailAndOfferIdReturnsOnlyThatUsersRowsForTheGivenOffers() {
        UUID first = data.simpleOffer(owner);
        UUID second = data.simpleOffer(owner);
        UUID notAsked = data.simpleOffer(owner);
        insertJoin(first, joiner, "PENDING");
        insertJoin(second, joiner, "ACCEPTED");
        insertJoin(notAsked, joiner, "PENDING");
        insertJoin(first, data.createUser("Else", "Where"), "PENDING");

        List<JoinRequest> result =
                joinRequests.findByUserEmailAndOfferId(joiner, List.of(first, second));

        assertEquals(2, result.size());
        assertTrue(result.stream().allMatch(r -> joiner.equals(r.getUserEmail())));
        assertTrue(result.stream().noneMatch(r -> notAsked.equals(r.getOfferId())));
    }

    @Test
    void findByUserEmailAndRequestIdIsEmptyForAnEmptyList() {
        insertJoinForRequest(simpleRequest(owner), joiner, "PENDING");

        assertTrue(joinRequests.findByUserEmailAndRequestId(joiner, List.of()).isEmpty());
    }

    @Test
    void findByUserEmailAndRequestIdReturnsOnlyThatUsersRowsForTheGivenRequests() {
        UUID first = simpleRequest(owner);
        UUID second = simpleRequest(owner);
        UUID notAsked = simpleRequest(owner);
        insertJoinForRequest(first, joiner, "PENDING");
        insertJoinForRequest(second, joiner, "DECLINED");
        insertJoinForRequest(notAsked, joiner, "PENDING");
        insertJoinForRequest(first, data.createUser("Else", "Where"), "PENDING");

        List<JoinRequest> result =
                joinRequests.findByUserEmailAndRequestId(joiner, List.of(first, second));

        assertEquals(2, result.size());
        assertTrue(result.stream().allMatch(r -> joiner.equals(r.getUserEmail())));
        assertTrue(result.stream().noneMatch(r -> notAsked.equals(r.getRequestId())));
    }

    //cancel (pending-only delete)

    @Test
    void deletePendingForOfferRemovesThePendingRow() {
        UUID offerId = data.simpleOffer(owner);
        insertJoin(offerId, joiner, "PENDING");

        int deleted = joinRequests.deletePendingForOffer(offerId, joiner);

        assertEquals(1, deleted);
        assertEquals(0, countOfferJoins(offerId, joiner));
    }

    @Test
    void deletePendingForOfferLeavesAcceptedAndDeclinedRowsAlone() {
        UUID offerId = data.simpleOffer(owner);
        String accepted = data.createUser("Acc", "Epted");
        String declined = data.createUser("Dec", "Lined");
        insertJoin(offerId, accepted, "ACCEPTED");
        insertJoin(offerId, declined, "DECLINED");

        assertEquals(0, joinRequests.deletePendingForOffer(offerId, accepted));
        assertEquals(0, joinRequests.deletePendingForOffer(offerId, declined));
        assertEquals(1, countOfferJoins(offerId, accepted));
        assertEquals(1, countOfferJoins(offerId, declined));
    }

    @Test
    void deletePendingForOfferOnlyTouchesTheCallersOwnRow() {
        UUID offerId = data.simpleOffer(owner);
        String other = data.createUser("Oth", "Er");
        insertJoin(offerId, joiner, "PENDING");
        insertJoin(offerId, other, "PENDING");

        assertEquals(1, joinRequests.deletePendingForOffer(offerId, joiner));
        assertEquals(0, countOfferJoins(offerId, joiner));
        assertEquals(1, countOfferJoins(offerId, other));
    }

    @Test
    void deletePendingForOfferOnlyTouchesTheGivenOffer() {
        UUID first = data.simpleOffer(owner);
        UUID second = data.simpleOffer(owner);
        insertJoin(first, joiner, "PENDING");
        insertJoin(second, joiner, "PENDING");

        assertEquals(1, joinRequests.deletePendingForOffer(first, joiner));
        assertEquals(0, countOfferJoins(first, joiner));
        assertEquals(1, countOfferJoins(second, joiner));
    }

    @Test
    void deletePendingForOfferReturnsZeroWhenThereIsNothingToDelete() {
        assertEquals(0, joinRequests.deletePendingForOffer(data.simpleOffer(owner), joiner));
    }

    @Test
    void deletePendingForRequestRemovesThePendingRow() {
        UUID requestId = simpleRequest(owner);
        insertJoinForRequest(requestId, joiner, "PENDING");

        int deleted = joinRequests.deletePendingForRequest(requestId, joiner);

        assertEquals(1, deleted);
        assertEquals(0, countRequestJoins(requestId, joiner));
    }

    @Test
    void deletePendingForRequestLeavesAcceptedRowsAlone() {
        UUID requestId = simpleRequest(owner);
        insertJoinForRequest(requestId, joiner, "ACCEPTED");

        assertEquals(0, joinRequests.deletePendingForRequest(requestId, joiner));
        assertEquals(1, countRequestJoins(requestId, joiner));
    }

    @Test
    void deletePendingForRequestOnlyTouchesTheCallersOwnRow() {
        UUID requestId = simpleRequest(owner);
        String other = data.createUser("Oth", "Er");
        insertJoinForRequest(requestId, joiner, "PENDING");
        insertJoinForRequest(requestId, other, "PENDING");

        assertEquals(1, joinRequests.deletePendingForRequest(requestId, joiner));
        assertEquals(0, countRequestJoins(requestId, joiner));
        assertEquals(1, countRequestJoins(requestId, other));
    }

    @Test
    void deletePendingForRequestReturnsZeroWhenThereIsNothingToDelete() {
        assertEquals(0, joinRequests.deletePendingForRequest(simpleRequest(owner), joiner));
    }

    // ---- helpers ----

    private UUID simpleRequest(String ownerEmail) {
        return data.insertRequest(ownerEmail, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, "OPEN", null, DayOfWeek.MONDAY);
    }

    private long insertJoin(UUID offerId, String email, String status) {
        return insertRowAt(offerId, null, email, "PASSENGER", status, Instant.now());
    }

    private long insertJoinForRequest(UUID requestId, String email, String status) {
        return insertRowAt(null, requestId, email, "DRIVER", status, Instant.now());
    }

    private long insertRowAt(
            UUID offerId, UUID requestId, String email, String role, String status, Instant createdAt) {
        Long id = jdbcTemplate.queryForObject(
                """
                INSERT INTO ride_join_requests (offer_id, request_id, user_email, role, status, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                RETURNING join_id
                """,
                Long.class,
                offerId, requestId, email, role, status, Timestamp.from(createdAt));
        joinIds.add(id);
        return id;
    }

    private String storedStatus(long joinId) {
        return jdbcTemplate.queryForObject(
                "SELECT status FROM ride_join_requests WHERE join_id = ?", String.class, joinId);
    }

    private int countOfferJoins(UUID offerId, String email) {
        return jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM ride_join_requests WHERE offer_id = ? AND user_email = ?",
                Integer.class, offerId, email);
    }

    private int countRequestJoins(UUID requestId, String email) {
        return jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM ride_join_requests WHERE request_id = ? AND user_email = ?",
                Integer.class, requestId, email);
    }
}