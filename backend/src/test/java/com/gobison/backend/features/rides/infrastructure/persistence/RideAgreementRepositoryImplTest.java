package com.gobison.backend.features.rides.infrastructure.persistence;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

//runs RideAgreementRepositoryImpl against a real database
 
@SpringBootTest
@Sql("/ci_ride_agreements_schema.sql")
class RideAgreementRepositoryImplTest {

    @Autowired private RideAgreementRepository agreements;
    @Autowired private UserRepository userRepository;
    @Autowired private JdbcTemplate jdbcTemplate;

    private DashboardTestData data;
    private final List<Long> agreementIds = new ArrayList<>();

    private String owner;
    private String member;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbcTemplate, userRepository);
        owner = data.createUser("Olive", "Owner");
        member = data.createUser("Mem", "Ber");
    }

    @AfterEach
    void cleanUp() {
        for (Long id : agreementIds) {
            jdbcTemplate.update("DELETE FROM ride_agreement_members WHERE agreement_id = ?", id);
            jdbcTemplate.update("DELETE FROM ride_agreements WHERE agreement_id = ?", id);
        }
        data.cleanUp();
    }

    //createForOffer and findIdByOfferId

    @Test
    void createForOfferCreatesAnAgreementThatCanBeFound() {
        UUID offerId = data.simpleOffer(owner);

        Long id = track(agreements.createForOffer(offerId));

        assertNotNull(id);
        assertEquals(id, agreements.findIdByOfferId(offerId).orElseThrow());
    }

    @Test
    void createForOfferTwiceReturnsTheExistingAgreement() {
        UUID offerId = data.simpleOffer(owner);

        Long first = track(agreements.createForOffer(offerId));
        Long second = track(agreements.createForOffer(offerId));

        assertEquals(first, second);
        assertEquals(1, jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM ride_agreements WHERE offer_id = ?", Integer.class, offerId));
    }

    @Test
    void findIdByOfferIdIsEmptyWhenThereIsNoAgreement() {
        assertTrue(agreements.findIdByOfferId(data.simpleOffer(owner)).isEmpty());
    }

    //createForRequest and findIdByRequestId

    @Test
    void createForRequestCreatesAnAgreementThatCanBeFound() {
        UUID requestId = request(owner, "OPEN", null);

        Long id = track(agreements.createForRequest(requestId));

        assertNotNull(id);
        assertEquals(id, agreements.findIdByRequestId(requestId).orElseThrow());
    }

    @Test
    void createForRequestTwiceReturnsTheExistingAgreement() {
        UUID requestId = request(owner, "OPEN", null);

        Long first = track(agreements.createForRequest(requestId));
        Long second = track(agreements.createForRequest(requestId));

        assertEquals(first, second);
        assertEquals(1, jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM ride_agreements WHERE request_id = ?", Integer.class, requestId));
    }

    @Test
    void findIdByRequestIdIsEmptyWhenThereIsNoAgreement() {
        assertTrue(agreements.findIdByRequestId(request(owner, "OPEN", null)).isEmpty());
    }

    //addMember and countMembers

    @Test
    void addMemberStoresTheMemberWithTheirRole() {
        Long id = track(agreements.createForOffer(data.simpleOffer(owner)));

        agreements.addMember(id, member, "PASSENGER");

        assertEquals("PASSENGER", jdbcTemplate.queryForObject(
                "SELECT role FROM ride_agreement_members WHERE agreement_id = ? AND user_email = ?",
                String.class, id, member));
    }

    @Test
    void addMemberIgnoresAMemberWhoIsAlreadyInTheAgreement() {
        Long id = track(agreements.createForOffer(data.simpleOffer(owner)));

        agreements.addMember(id, member, "PASSENGER");
        agreements.addMember(id, member, "DRIVER");

        assertEquals(1, agreements.countMembers(id, "PASSENGER"));
        assertEquals(0, agreements.countMembers(id, "DRIVER"));
    }

    @Test
    void countMembersIsZeroForAnAgreementWithNoMembers() {
        Long id = track(agreements.createForOffer(data.simpleOffer(owner)));

        assertEquals(0, agreements.countMembers(id, "PASSENGER"));
    }

    @Test
    void countMembersOnlyCountsTheGivenAgreement() {
        Long first = track(agreements.createForOffer(data.simpleOffer(owner)));
        Long second = track(agreements.createForOffer(data.simpleOffer(owner)));

        agreements.addMember(first, member, "PASSENGER");
        agreements.addMember(second, data.createUser("Oth", "Er"), "PASSENGER");

        assertEquals(1, agreements.countMembers(first, "PASSENGER"));
    }

    //markOfferFull and markRequestFull

    @Test
    void markOfferFullLeavesUnrelatedOffersAlone() {
        UUID offerId = data.simpleOffer(owner);
        UUID unrelated = data.simpleOffer(owner);

        agreements.markOfferFull(offerId);

        assertEquals("FULL", status("ride_offers", "offer_id", offerId));
        assertEquals("OPEN", status("ride_offers", "offer_id", unrelated));
    }

    @Test
    void markRequestFullFlipsAnOpenRequest() {
        UUID requestId = request(owner, "OPEN", null);

        agreements.markRequestFull(requestId);

        assertEquals("FULL", status("ride_requests", "request_id", requestId));
    }

    @Test
    void markRequestFullDoesNotReopenOrChangeACancelledRequest() {
        UUID requestId = request(owner, "CANCELLED", null);

        agreements.markRequestFull(requestId);

        assertEquals("CANCELLED", status("ride_requests", "request_id", requestId));
    }

    @Test
    void markRequestFullLeavesUnrelatedRequestsAlone() {
        UUID requestId = request(owner, "OPEN", null);
        UUID unrelated = request(owner, "OPEN", null);

        agreements.markRequestFull(requestId);

        assertEquals("OPEN", status("ride_requests", "request_id", unrelated));
    }

    // helpers

    private Long track(Long agreementId) {
        if (!agreementIds.contains(agreementId)) {
            agreementIds.add(agreementId);
        }
        return agreementId;
    }

    private UUID request(String ownerEmail, String status, UUID roundTripId) {
        return data.insertRequest(ownerEmail, "Steinbach", "ARRIVAL",
                LocalTime.of(8, 30), null, status, roundTripId, DayOfWeek.MONDAY);
    }

    private String status(String table, String idColumn, UUID id) {
        return jdbcTemplate.queryForObject(
                "SELECT status FROM " + table + " WHERE " + idColumn + " = ?", String.class, id);
    }
}