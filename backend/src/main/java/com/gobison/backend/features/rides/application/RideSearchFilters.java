package com.gobison.backend.features.rides.application;

import com.gobison.backend.features.rides.domain.model.RideType;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;

record RideSearchFilters(List<DayOfWeek> daysOfWeek, RideType rideType,
                         Boolean roundTrip, LocalTime departureTime, LocalTime arrivalTime) {

    static RideSearchFilters parse(String days, String type, String departure, String arrival) {
        List<DayOfWeek> daysOfWeek = parseDays(days);
        RideType rideType = null;
        Boolean roundTrip = null;

        if (type != null && !type.isBlank()) {
            switch (type.trim().toLowerCase(Locale.ROOT)) {
                case "arriving", "arrival" -> rideType = RideType.ARRIVAL;
                case "departing", "departure" -> rideType = RideType.DEPARTURE;
                case "roundtrip", "round_trip" -> roundTrip = true;
                default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid ride type");
            }
        }

        return new RideSearchFilters(daysOfWeek, rideType, roundTrip,
                parseTime(departure, "departureTime"), parseTime(arrival, "arrivalTime"));
    }

    private static List<DayOfWeek> parseDays(String value) {
        if (value == null || value.isBlank()) {
            return List.of();
        }
        try {
            return Arrays.stream(value.split(","))
                    .map(String::trim)
                    .filter(day -> !day.isEmpty())
                    .map(day -> DayOfWeek.valueOf(day.toUpperCase(Locale.ROOT)))
                    .toList();
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid day of week provided");
        }
    }

    private static LocalTime parseTime(String value, String name) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return LocalTime.parse(value.trim());
        } catch (DateTimeParseException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Invalid " + name + " format (expected HH:mm)");
        }
    }
}