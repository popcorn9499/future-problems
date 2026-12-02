package com.gobison.backend.features.reporting.domain;

import java.time.LocalDate;
import java.util.List;

public record ReportDates(LocalDate firstDate, LocalDate lastDate, List<String> weekdays) {
    public static ReportDates within(LocalDate first, LocalDate last, List<String> weekdays) {
        if (first == null || last == null || weekdays.isEmpty()) {
            return new ReportDates(null, null, List.of());
        }
        while (!first.isAfter(last) && !weekdays.contains(first.getDayOfWeek().name())) {
            first = first.plusDays(1);
        }
        while (!last.isBefore(first) && !weekdays.contains(last.getDayOfWeek().name())) {
            last = last.minusDays(1);
        }
        if (first.isAfter(last)) {
            return new ReportDates(null, null, List.of());
        }
        return new ReportDates(first, last, weekdays);
    }
}
