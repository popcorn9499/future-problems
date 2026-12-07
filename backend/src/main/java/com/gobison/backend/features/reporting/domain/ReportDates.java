package com.gobison.backend.features.reporting.domain;

import java.time.LocalDate;
import java.util.List;

public record ReportDates(LocalDate firstDate, LocalDate lastDate, List<String> weekdays) {
    public static ReportDates within(LocalDate first, LocalDate last, List<String> weekdays) {
        if (first == null || last == null || weekdays.isEmpty()) {
            return new ReportDates(null, null, List.of());
        }
        LocalDate start = first;
        while (!start.isAfter(last) && !weekdays.contains(start.getDayOfWeek().name())) {
            start = start.plusDays(1);
        }
        LocalDate end = last;
        while (!end.isBefore(start) && !weekdays.contains(end.getDayOfWeek().name())) {
            end = end.minusDays(1);
        }
        if (start.isAfter(end)) {
            return new ReportDates(null, null, List.of());
        }
        return new ReportDates(start, end, weekdays);
    }
}

