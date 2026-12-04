package com.gobison.backend.features.livechat.presentation;

import com.gobison.backend.features.dashboard.DashboardTestData;
import com.gobison.backend.features.livechat.domain.model.Conversation;
import com.gobison.backend.features.livechat.domain.repository.ConversationRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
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

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@Transactional
@Sql({"/ci_ride_agreements_schema.sql", "file:db/migrations/006_create_user_reports.sql"})
class UserReportIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users;
    @Autowired ConversationRepository conversations;

    private DashboardTestData data;
    private String reporter;
    private String peer;
    private String outsider;
    private String conversationId;
    private String url;

    @BeforeEach
    void setUp() {
        data = new DashboardTestData(jdbc, users);
        reporter = data.createUser("First", "Rider");
        peer = data.createUser("Second", "Rider");
        outsider = data.createUser("Third", "Rider");
        conversationId = "conv_" + UUID.randomUUID();
        conversations.create(new Conversation(conversationId, List.of(reporter, peer)));
        url = "/api/v1/conversations/" + conversationId;
    }

    @Test
    void savesChatReportForTheOtherParticipantWithoutARide() throws Exception {
        mvc.perform(report("SPAM", "  Repeated unwanted messages.  ", null).with(user(peer)))
                .andExpect(status().isCreated());

        var saved = jdbc.queryForMap("SELECT * FROM user_reports WHERE conversation_id = ?", conversationId);
        assertEquals(peer, saved.get("reporter_email"));
        assertEquals(reporter, saved.get("reported_email"));
        assertEquals("SPAM", saved.get("category"));
        assertEquals("Repeated unwanted messages.", saved.get("description"));
        assertNull(saved.get("agreement_id"));
        assertNotNull(saved.get("created_at"));
    }

    @Test
    void listsOnlySharedRidesAndSavesTheSelectedRide() throws Exception {
        long sharedId = data.insertAgreementForOffer(data.simpleOffer(peer));
        data.addMember(sharedId, reporter, "PASSENGER");
        data.insertAgreementForOffer(data.simpleOffer(reporter));

        mvc.perform(get(url + "/report-rides").with(user(reporter)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].agreementId").value(sharedId))
                .andExpect(jsonPath("$[0].label").isNotEmpty());
        mvc.perform(report("UNSAFE_BEHAVIOR", "Driver used a phone.", sharedId).with(user(reporter)))
                .andExpect(status().isCreated());

        assertEquals(Long.valueOf(sharedId), jdbc.queryForObject(
                "SELECT agreement_id FROM user_reports WHERE conversation_id = ?", Long.class, conversationId));
    }

    @Test
    void retryingTheSameSubmissionCreatesOnlyOneReport() throws Exception {
        String body = """
                {"category":"SPAM","description":"Repeated messages.","requestId":"%s"}
                """.formatted(UUID.randomUUID());
        for (int attempt = 0; attempt < 2; attempt++) {
            mvc.perform(post(url + "/reports").with(user(reporter))
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isCreated());
        }
        assertEquals(Integer.valueOf(1), jdbc.queryForObject(
                "SELECT COUNT(*) FROM user_reports WHERE conversation_id = ?", Integer.class, conversationId));
    }

    @Test
    void rejectsNonSharedRideEvenIfReporterOwnsIt() throws Exception {
        long unsharedId = data.insertAgreementForOffer(data.simpleOffer(reporter));
        mvc.perform(report("OTHER", "Test description", unsharedId).with(user(reporter)))
                .andExpect(status().isBadRequest());
        assertNoReport();
    }

    @Test
    void requiresLoginAndConversationMembership() throws Exception {
        mvc.perform(get(url + "/report-rides")).andExpect(status().isUnauthorized());
        mvc.perform(report("OTHER", "Test description", null)).andExpect(status().isUnauthorized());
        mvc.perform(get(url + "/report-rides").with(user(outsider))).andExpect(status().isNotFound());
        mvc.perform(report("OTHER", "Test description", null).with(user(outsider)))
                .andExpect(status().isNotFound());
        assertNoReport();
    }

    @Test
    void rejectsUnknownCategoryAndOversizedDescription() throws Exception {
        mvc.perform(report("UNKNOWN", "Test description", null).with(user(reporter)))
                .andExpect(status().isBadRequest());
        mvc.perform(report("SPAM", "x".repeat(1001), null).with(user(reporter)))
                .andExpect(status().isBadRequest());
        assertNoReport();
    }

    @Test
    void retriesWithoutDetailsSaveOneReport() throws Exception {
        UUID requestId = UUID.randomUUID();
        String omitted = """
                {"category":"SPAM","requestId":"%s"}
                """.formatted(requestId);
        String blank = """
                {"category":"SPAM","description":"   ","requestId":"%s"}
                """.formatted(requestId);
        for (String body : List.of(omitted, blank)) {
            mvc.perform(post(url + "/reports").with(user(reporter))
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isCreated());
        }
        assertEquals(List.of(""), jdbc.queryForList(
                "SELECT description FROM user_reports WHERE conversation_id = ?", String.class, conversationId));
    }

    private MockHttpServletRequestBuilder report(String category, String description, Long agreementId) {
        return post(url + "/reports").contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"category":"%s","description":"%s","agreementId":%s}
                        """.formatted(category, description, agreementId));
    }

    private void assertNoReport() {
        assertEquals(Integer.valueOf(0), jdbc.queryForObject(
                "SELECT COUNT(*) FROM user_reports WHERE conversation_id = ?", Integer.class, conversationId));
    }
}
