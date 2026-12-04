package com.gobison.backend.features.reporting.presentation;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.livechat.domain.model.Conversation;
import com.gobison.backend.features.livechat.domain.repository.ConversationRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

import java.sql.Date;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@Transactional
@Sql({"/ci_ride_agreements_schema.sql", "file:db/migrations/006_create_user_reports.sql",
        "file:db/migrations/007_allow_ride_reports.sql",
        "file:db/migrations/008_record_ride_cancellation_time.sql",
        "file:db/migrations/009_allow_driver_reports.sql"})
class RideReportIntegrationTest {
    private static final LocalDate MONDAY = LocalDate.of(2024, 1, 8);

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManager entities;
    @Autowired UserRepository users;
    @Autowired ConversationRepository conversations;

    private DashboardTestData data;
    private String driver;
    private String passenger;
    private UUID listingId;
    private UUID roundTripId;
    private long agreementId;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbc, users);
        driver = data.createUser("Car", "Owner");
        passenger = data.createUser("Joining", "Passenger");
        entities.flush();
        roundTripId = UUID.randomUUID();
        listingId = data.insertOffer(driver, "Winnipeg", "ARRIVAL", LocalTime.of(8, 30), null,
                "OPEN", roundTripId, DayOfWeek.MONDAY);
        agreementId = data.insertAgreementForOffer(listingId);
        data.addMember(agreementId, passenger, "PASSENGER");
        establishAgreementBeforeRide();
    }

    @Test
    void passengerCanReportDriverForUnsafeDriving() throws Exception {
        mvc.perform(get("/api/v1/dashboard/agreements/{id}/report-dates", agreementId)
                        .param("listingId", listingId.toString())
                        .param("driverEmail", driver)
                        .with(user(passenger)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.firstDate").isString());

        var body = report();
        body.remove("passengerEmail");
        body.put("driverEmail", driver);
        body.put("category", "UNSAFE_DRIVING");
        mvc.perform(submit(body).with(user(passenger))).andExpect(status().isCreated());

        var saved = jdbc.queryForMap("SELECT * FROM user_reports WHERE request_id = ?",
                UUID.fromString((String) body.get("requestId")));
        assertEquals(passenger, saved.get("reporter_email"));
        assertEquals(driver, saved.get("reported_email"));
        assertEquals(Boolean.TRUE, saved.get("reports_driver"));
        assertEquals(Date.valueOf(MONDAY), saved.get("ride_date"));
        assertEquals("UNSAFE_DRIVING", saved.get("category"));
    }

    @Test
    void savesNoShowWithoutConversationOrDescription() throws Exception {
        var body = report();
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isCreated());

        var saved = jdbc.queryForMap("SELECT * FROM user_reports WHERE request_id = ?",
                UUID.fromString((String) body.get("requestId")));
        assertNull(saved.get("conversation_id"));
        assertEquals(agreementId, saved.get("agreement_id"));
        assertEquals(listingId, saved.get("ride_listing_id"));
        assertEquals(Date.valueOf(MONDAY), saved.get("ride_date"));
        assertEquals(driver, saved.get("reporter_email"));
        assertEquals(passenger, saved.get("reported_email"));
        assertEquals("NO_SHOW", saved.get("category"));
        assertEquals("", saved.get("description"));
    }

    @Test
    void aJoinedDriverCanReportThePassengerWhoPostedARequest() throws Exception {
        listingId = data.insertRequest(passenger, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", null, DayOfWeek.MONDAY);
        agreementId = data.insertAgreementForRequest(listingId);
        data.addMember(agreementId, driver, "DRIVER");
        establishAgreementBeforeRide();

        var body = report();
        body.put("category", "INAPPROPRIATE_BEHAVIOR");
        body.put("description", "  Ignored the passenger rules.  ");
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isCreated());
        assertEquals("Ignored the passenger rules.", jdbc.queryForObject(
                "SELECT description FROM user_reports WHERE agreement_id = ?", String.class, agreementId));
    }

    @Test
    void aReturnLegKeepsItsOwnListingId() throws Exception {
        UUID returnLeg = data.insertOffer(driver, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", roundTripId, DayOfWeek.MONDAY);
        var body = report();
        body.put("listingId", returnLeg.toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isCreated());
        assertEquals(returnLeg, jdbc.queryForObject(
                "SELECT ride_listing_id FROM user_reports WHERE agreement_id = ?", UUID.class, agreementId));
    }

    @Test
    void onlyTheDriverCanReportAnotherPassengerOnTheAgreement() throws Exception {
        String outsider = data.createUser("Other", "User");
        var body = report();
        mvc.perform(reportDates(listingId, passenger)).andExpect(status().isUnauthorized());
        mvc.perform(reportDates(listingId, passenger).with(user(outsider))).andExpect(status().isNotFound());
        mvc.perform(reportDates(listingId, driver).with(user(passenger))).andExpect(status().isNotFound());
        mvc.perform(reportDates(listingId, outsider).with(user(driver))).andExpect(status().isNotFound());
        mvc.perform(reportDates(data.simpleOffer(driver), passenger).with(user(driver))).andExpect(status().isNotFound());

        mvc.perform(submit(body)).andExpect(status().isUnauthorized());
        mvc.perform(submit(body).with(user(outsider))).andExpect(status().isNotFound());
        body.put("passengerEmail", driver);
        mvc.perform(submit(body).with(user(passenger))).andExpect(status().isNotFound());
        body.put("passengerEmail", outsider);
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isNotFound());
        assertEquals(0, reportCount());
    }

    @Test
    void rejectsWrongLegWeekdayFutureRideAndPassengerWhoJoinedLate() throws Exception {
        var body = report();
        body.put("listingId", data.simpleOffer(driver).toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        body.put("listingId", listingId.toString());
        body.put("rideDate", MONDAY.plusDays(1).toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        LocalDate futureMonday = LocalDate.now(ZoneId.of("America/Winnipeg")).with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        body.put("rideDate", futureMonday.toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        jdbc.update("UPDATE ride_agreement_members SET joined_at = now() WHERE agreement_id = ?", agreementId);
        body.put("rideDate", MONDAY.toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        assertEquals(0, reportCount());
    }

    @Test
    void requiresConfirmationValidCategoryAndAtMostOneThousandCharacters() throws Exception {
        var body = report();
        body.remove("incidentConfirmed");
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        body.put("incidentConfirmed", false);
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        body.put("incidentConfirmed", true);
        body.put("category", "SPAM");
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        body.put("category", "OTHER");
        body.put("description", "a".repeat(1001));
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        body.remove("description");
        body.remove("requestId");
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        assertEquals(0, reportCount());
    }

    @Test
    void retriesAfterMembershipChangesReturnTheOriginalResult() throws Exception {
        var body = report();
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isCreated());
        jdbc.update("DELETE FROM ride_agreement_members WHERE agreement_id = ?", agreementId);
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isCreated());
        body.put("category", "OTHER");
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isConflict());
        assertEquals(1, reportCount());
    }

    @Test
    void chatAndRideReportsCannotReuseTheSameRequestId() throws Exception {
        String conversationId = "conv_" + UUID.randomUUID();
        conversations.create(new Conversation(conversationId, List.of(driver, passenger)));
        var ride = report();
        ride.put("category", "OTHER");
        var chat = Map.of("requestId", ride.get("requestId"), "category", "OTHER", "agreementId", agreementId);
        mvc.perform(post("/api/v1/conversations/{id}/reports", conversationId).with(user(driver))
                        .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(chat)))
                .andExpect(status().isCreated());
        mvc.perform(submit(ride).with(user(driver))).andExpect(status().isConflict());
        assertEquals(1, reportCount());
    }

    @Test
    void onlyOfferOccurrencesBeforeCancellationCanBeReported() throws Exception {
        jdbc.update("UPDATE ride_offers SET status = 'CANCELLED' WHERE offer_id = ?", listingId);
        assertEquals(Boolean.TRUE, jdbc.queryForObject(
                "SELECT cancelled_at IS NOT NULL FROM ride_offers WHERE offer_id = ?", Boolean.class, listingId));
        jdbc.update("""
                UPDATE ride_offers SET cancelled_at = TIMESTAMPTZ '2024-01-08 08:30:00 America/Winnipeg'
                WHERE offer_id = ?
                """, listingId);

        jdbc.update("""
                UPDATE ride_agreement_members SET joined_at = TIMESTAMPTZ '2023-12-25 08:31 America/Winnipeg'
                WHERE agreement_id = ?
                """, agreementId);
        mvc.perform(reportDates(listingId, passenger).with(user(driver)))
                .andExpect(status().isOk())
                .andExpect(content().json("""
                        {"firstDate":"2024-01-01","lastDate":"2024-01-01","weekdays":["MONDAY"]}
                        """));

        var earlier = report();
        earlier.put("rideDate", MONDAY.minusWeeks(1).toString());
        mvc.perform(submit(earlier).with(user(driver))).andExpect(status().isCreated());

        for (var date : List.of(MONDAY.minusWeeks(2), MONDAY, MONDAY.plusWeeks(1))) {
            var body = report();
            body.put("rideDate", date.toString());
            mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        }
        assertEquals(1, reportCount());
    }

    @Test
    void unknownCancellationTimeBlocksOnlyTheCancelledLeg() throws Exception {
        UUID cancelledReturn = data.insertOffer(driver, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "CANCELLED", roundTripId, DayOfWeek.MONDAY);
        mvc.perform(reportDates(cancelledReturn, passenger).with(user(driver)))
                .andExpect(status().isOk())
                .andExpect(content().json("""
                        {"firstDate":null,"lastDate":null,"weekdays":[]}
                        """));
        mvc.perform(reportDates(listingId, passenger).with(user(driver)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.firstDate").isString());

        var body = report();
        body.put("listingId", cancelledReturn.toString());
        mvc.perform(submit(body).with(user(driver))).andExpect(status().isBadRequest());
        mvc.perform(submit(report()).with(user(driver))).andExpect(status().isCreated());
        assertEquals(1, reportCount());
    }

    @Test
    void cancellingARequestKeepsEarlierRidesReportable() throws Exception {
        listingId = data.insertRequest(passenger, "Winnipeg", "DEPARTURE", null, LocalTime.of(17, 0),
                "OPEN", null, DayOfWeek.MONDAY);
        agreementId = data.insertAgreementForRequest(listingId);
        data.addMember(agreementId, driver, "DRIVER");
        establishAgreementBeforeRide();
        jdbc.update("UPDATE ride_requests SET status = 'CANCELLED' WHERE request_id = ?", listingId);

        mvc.perform(submit(report()).with(user(driver))).andExpect(status().isCreated());
        assertEquals(1, reportCount());
    }

    @Test
    void todayBecomesSelectableAtTheScheduledTimeInWinnipeg() throws Exception {
        var now = jdbc.queryForObject("SELECT CURRENT_TIMESTAMP AT TIME ZONE 'America/Winnipeg'", LocalDateTime.class);
        var today = now.toLocalDate();
        jdbc.update("UPDATE ride_offer_days SET day_of_week = ? WHERE offer_id = ?",
                today.getDayOfWeek().name(), listingId);

        for (var time : List.of(LocalTime.MIDNIGHT, LocalTime.of(23, 59, 59, 999_999_000))) {
            jdbc.update("UPDATE ride_offers SET arrival_time = ? WHERE offer_id = ?", time, listingId);
            boolean eligible = !time.isAfter(now.toLocalTime());
            var lastDate = eligible ? today : today.minusWeeks(1);
            mvc.perform(reportDates(listingId, passenger).with(user(driver)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.lastDate").value(lastDate.toString()));
            var body = report();
            body.put("rideDate", today.toString());
            mvc.perform(submit(body).with(user(driver))).andExpect(status().is(eligible ? 201 : 400));
        }
    }

    private MockHttpServletRequestBuilder reportDates(UUID listing, String reported) {
        return get("/api/v1/dashboard/agreements/{id}/report-dates", agreementId)
                .param("listingId", listing.toString()).param("passengerEmail", reported);
    }

    private void establishAgreementBeforeRide() {
        jdbc.update("UPDATE ride_agreements SET created_at = timestamp with time zone '2023-12-01 00:00:00+00' WHERE agreement_id = ?", agreementId);
        jdbc.update("UPDATE ride_agreement_members SET joined_at = timestamp with time zone '2023-12-01 00:00:00+00' WHERE agreement_id = ?", agreementId);
    }

    private Map<String, Object> report() {
        return new HashMap<>(Map.of("passengerEmail", passenger, "listingId", listingId.toString(),
                "rideDate", MONDAY.toString(), "incidentConfirmed", true, "category", "NO_SHOW",
                "requestId", UUID.randomUUID().toString()));
    }

    private MockHttpServletRequestBuilder submit(Map<String, Object> body) {
        return post("/api/v1/dashboard/agreements/{id}/reports", agreementId)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
    }

    private int reportCount() {
        return jdbc.queryForObject("SELECT COUNT(*) FROM user_reports WHERE agreement_id = ?", Integer.class, agreementId);
    }
}
