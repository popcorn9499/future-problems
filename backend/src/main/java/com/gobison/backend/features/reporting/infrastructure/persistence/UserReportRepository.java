package com.gobison.backend.features.reporting.infrastructure.persistence;

import com.gobison.backend.features.reporting.domain.ReportDates;
import com.gobison.backend.features.reporting.domain.ReportRide;
import com.gobison.backend.features.reporting.domain.RideReport;
import com.gobison.backend.features.reporting.domain.UserReport;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Types;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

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

    private static final String RIDE_SCHEDULE = """
            WITH listings AS NOT MATERIALIZED (
                SELECT 'OFFER' AS kind, offer_id AS id, round_trip_id, ride_type, user_email, status, cancelled_at,
                    CASE WHEN ride_type = 'DEPARTURE' THEN departure_time ELSE arrival_time END AS leg_time
                FROM ride_offers
                UNION ALL
                SELECT 'REQUEST', request_id, round_trip_id, ride_type, user_email, status, cancelled_at,
                    CASE WHEN ride_type = 'DEPARTURE' THEN departure_time ELSE arrival_time END
                FROM ride_requests
            ), weekdays AS NOT MATERIALIZED (
                SELECT 'OFFER' AS kind, offer_id AS id, day_of_week FROM ride_offer_days
                UNION ALL
                SELECT 'REQUEST', request_id, day_of_week FROM ride_request_days
            ), schedule AS (
                SELECT a.agreement_id, leg.kind, leg.id, leg.leg_time,
                    GREATEST(a.created_at,
                        CASE WHEN leg.kind <> 'OFFER' OR leg.user_email <> :driver THEN d.joined_at END,
                        CASE WHEN leg.kind <> 'REQUEST' OR leg.user_email <> :passenger THEN p.joined_at END
                    ) AS starts_at,
                    CASE WHEN leg.status <> 'CANCELLED' THEN CURRENT_TIMESTAMP
                         WHEN leg.cancelled_at IS NOT NULL
                         THEN LEAST(CURRENT_TIMESTAMP, leg.cancelled_at - INTERVAL '1 microsecond')
                    END AS ends_at
                FROM ride_agreements a
                JOIN listings anchor ON (anchor.kind = 'OFFER' AND anchor.id = a.offer_id)
                                     OR (anchor.kind = 'REQUEST' AND anchor.id = a.request_id)
                JOIN listings leg ON leg.kind = anchor.kind AND leg.id = :listingId
                    AND (leg.id = anchor.id OR (
                        leg.round_trip_id = anchor.round_trip_id AND leg.ride_type <> anchor.ride_type
                        AND leg.user_email = anchor.user_email
                    ))
                JOIN users u ON u.email = :reporter AND u.is_deleted IS NOT TRUE
                LEFT JOIN ride_agreement_members d ON d.agreement_id = a.agreement_id
                    AND d.user_email = :driver AND d.role = 'DRIVER'
                LEFT JOIN ride_agreement_members p ON p.agreement_id = a.agreement_id
                    AND p.user_email = :passenger AND p.role = 'PASSENGER'
                WHERE a.agreement_id = :agreementId AND :reporter <> :reported
                  AND (d.user_email IS NOT NULL OR (leg.kind = 'OFFER' AND leg.user_email = :driver))
                  AND (p.user_email IS NOT NULL OR (leg.kind = 'REQUEST' AND leg.user_email = :passenger))
            )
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

    public boolean hasDriverAndPassenger(long agreementId, String driver, String passenger) {
        if (driver.equals(passenger)) {
            return false;
        }

        String sql = """
                WITH participants AS (
                    SELECT m.user_email, m.role
                    FROM ride_agreement_members m
                    WHERE m.agreement_id = :agreementId
                    UNION ALL
                    SELECT o.user_email, 'DRIVER'
                    FROM ride_agreements a
                    JOIN ride_offers o ON o.offer_id = a.offer_id
                    WHERE a.agreement_id = :agreementId
                    UNION ALL
                    SELECT r.user_email, 'PASSENGER'
                    FROM ride_agreements a
                    JOIN ride_requests r ON r.request_id = a.request_id
                    WHERE a.agreement_id = :agreementId
                )
                SELECT EXISTS (
                    SELECT 1 FROM participants WHERE user_email = :driver AND role = 'DRIVER'
                ) AND EXISTS (
                    SELECT 1 FROM participants WHERE user_email = :passenger AND role = 'PASSENGER'
                )
                """;
        var params = Map.of("agreementId", agreementId, "driver", driver, "passenger", passenger);
        return Boolean.TRUE.equals(jdbc.queryForObject(sql, params, Boolean.class));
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
                SELECT conversation_id IS NOT DISTINCT FROM :conversationId AND reported_email = :reported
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

    public Optional<ReportDates> reportDates(long agreementId, UUID listingId, String reporter, String reported) {
        return reportDates(agreementId, listingId, new RideReport.Participants(reporter, reported, false));
    }

    public Optional<ReportDates> reportDates(long agreementId, UUID listingId, RideReport.Participants people) {
        String sql = RIDE_SCHEDULE + """
                , local_bounds AS (
                    SELECT s.*, (starts_at AT TIME ZONE 'America/Winnipeg')::date AS first_day,
                        (ends_at AT TIME ZONE 'America/Winnipeg')::date AS last_day
                    FROM schedule s
                )
                SELECT CASE WHEN leg_time IS NULL THEN NULL
                            WHEN ((first_day + leg_time) AT TIME ZONE 'America/Winnipeg') < starts_at THEN first_day + 1
                            ELSE first_day END AS first_date,
                       CASE WHEN ((last_day + leg_time) AT TIME ZONE 'America/Winnipeg') > ends_at THEN last_day - 1
                            ELSE last_day END AS last_date,
                       ARRAY(SELECT w.day_of_week::text FROM weekdays w
                             WHERE w.kind = b.kind AND w.id = b.id ORDER BY w.day_of_week) AS weekdays
                FROM local_bounds b
                """;
        var params = Map.of("agreementId", agreementId, "listingId", listingId,
                "reporter", people.reporter(), "reported", people.reported(),
                "driver", people.driver(), "passenger", people.passenger());
        return jdbc.query(sql, params, (rs, row) -> ReportDates.within(
                rs.getObject("first_date", LocalDate.class), rs.getObject("last_date", LocalDate.class),
                List.of((String[]) rs.getArray("weekdays").getArray()))).stream().findFirst();
    }

    public boolean insertRideIfEligible(RideReport report) {
        String sql = RIDE_SCHEDULE + """
                INSERT INTO user_reports (request_id, agreement_id, ride_listing_id, ride_date,
                                          reporter_email, reported_email, reports_driver, category, description)
                SELECT :requestId, s.agreement_id, s.id, :rideDate, :reporter, :reported, :reportsDriver, :category, :description
                FROM schedule s
                JOIN weekdays w ON w.kind = s.kind AND w.id = s.id AND w.day_of_week = :weekday
                WHERE ((CAST(:rideDate AS date) + s.leg_time) AT TIME ZONE 'America/Winnipeg')
                      BETWEEN s.starts_at AND s.ends_at
                ON CONFLICT (reporter_email, request_id) DO NOTHING
                """;
        return jdbc.update(sql, parameters(report)) == 1;
    }

    public Optional<Boolean> matchesExistingRideRequest(RideReport report) {
        return jdbc.queryForList("""
                SELECT conversation_id IS NULL AND agreement_id IS NOT DISTINCT FROM :agreementId
                    AND ride_listing_id IS NOT DISTINCT FROM :listingId AND ride_date IS NOT DISTINCT FROM :rideDate
                    AND reported_email = :reported AND reports_driver = :reportsDriver
                    AND category = :category AND description = :description
                FROM user_reports
                WHERE reporter_email = :reporter AND request_id = :requestId
                """, parameters(report), Boolean.class).stream().findFirst();
    }

    private MapSqlParameterSource parameters(RideReport report) {
        var people = report.participants();
        return new MapSqlParameterSource()
                .addValue("requestId", report.requestId())
                .addValue("agreementId", report.agreementId())
                .addValue("listingId", report.listingId())
                .addValue("rideDate", report.rideDate(), Types.DATE)
                .addValue("weekday", report.rideDate().getDayOfWeek().name())
                .addValue("reportsDriver", people.reportsDriver())
                .addValue("reporter", people.reporter())
                .addValue("reported", people.reported())
                .addValue("driver", people.driver())
                .addValue("passenger", people.passenger())
                .addValue("category", report.category())
                .addValue("description", report.description());
    }
}
