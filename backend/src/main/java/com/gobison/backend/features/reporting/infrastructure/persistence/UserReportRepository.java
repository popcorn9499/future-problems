package com.gobison.backend.features.reporting.infrastructure.persistence;

import com.gobison.backend.features.reporting.domain.ReportRide;
import com.gobison.backend.features.reporting.domain.UserReport;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Types;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Repository
public class UserReportRepository {
    private static final String SHARED_RIDES = """
            FROM ride_agreements a
            LEFT JOIN ride_offers o ON o.offer_id = a.offer_id
            LEFT JOIN ride_requests r ON r.request_id = a.request_id
            LEFT JOIN ride_agreement_members m1 ON m1.agreement_id = a.agreement_id
                AND m1.user_email = :reporter
            LEFT JOIN ride_agreement_members m2 ON m2.agreement_id = a.agreement_id
                AND m2.user_email = :reported
            WHERE (COALESCE(o.user_email, r.user_email) = :reporter OR m1.user_email IS NOT NULL)
              AND (COALESCE(o.user_email, r.user_email) = :reported OR m2.user_email IS NOT NULL)
            """;

    private final NamedParameterJdbcTemplate jdbc;

    public UserReportRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<String> otherParticipant(String reporter, String conversationId) {
        return jdbc.queryForList("""
                SELECT CASE WHEN c.direct_participant_one_id = u.email THEN c.direct_participant_two_id
                            ELSE c.direct_participant_one_id END AS reported_email
                FROM conversations c
                JOIN users u ON u.email IN (c.direct_participant_one_id, c.direct_participant_two_id)
                WHERE c.conversation_id = :conversationId AND u.email = :reporter AND u.is_deleted IS NOT TRUE
                """, Map.of("conversationId", conversationId, "reporter", reporter), String.class)
                .stream().findFirst();
    }

    public List<ReportRide> sharedRides(String reporter, String reported) {
        String sql = """
                SELECT a.agreement_id, COALESCE(o.city, r.city) AS city
                """ + SHARED_RIDES + "ORDER BY a.agreement_id DESC";
        return jdbc.query(sql, Map.of("reporter", reporter, "reported", reported), (rs, rowNum) -> {
            long id = rs.getLong("agreement_id");
            return new ReportRide(id, rs.getString("city") + " (ride #" + id + ")");
        });
    }

    public boolean insertIfEligible(UserReport report) {
        String sql = """
                INSERT INTO user_reports (request_id, conversation_id, reporter_email, reported_email,
                                          category, description, agreement_id)
                SELECT :requestId, :conversationId, :reporter, :reported, :category, :description, :agreementId
                WHERE CAST(:agreementId AS bigint) IS NULL OR EXISTS (
                    SELECT 1
                """ + SHARED_RIDES + """
                    AND a.agreement_id = :agreementId
                )
                ON CONFLICT (reporter_email, request_id) DO NOTHING
                """;
        return jdbc.update(sql, parameters(report)) == 1;
    }

    public Optional<Boolean> matchesExistingRequest(UserReport report) {
        return jdbc.queryForList("""
                SELECT conversation_id = :conversationId AND reported_email = :reported
                    AND category = :category AND description = :description
                    AND agreement_id IS NOT DISTINCT FROM :agreementId
                FROM user_reports
                WHERE reporter_email = :reporter AND request_id = :requestId
                """, parameters(report), Boolean.class).stream().findFirst();
    }

    private MapSqlParameterSource parameters(UserReport report) {
        return new MapSqlParameterSource()
                .addValue("requestId", report.requestId())
                .addValue("conversationId", report.conversationId())
                .addValue("reporter", report.reporterEmail())
                .addValue("reported", report.reportedEmail())
                .addValue("category", report.category())
                .addValue("description", report.description())
                .addValue("agreementId", report.agreementId(), Types.BIGINT);
    }
}
