package com.gobison.backend.features.rides.presentation;

import com.gobison.backend.features.rides.domain.model.GeoLocation;

final class PickupArea {
    private static final double CELL_SIZE_METERS = 500.0;
    private static final double METERS_PER_DEGREE = 111_320.0;
    private static final int LATITUDE_BANDS = (int) Math.ceil(180 * METERS_PER_DEGREE / CELL_SIZE_METERS);

    private PickupArea() {}

    static GeoLocation centerFor(GeoLocation location) {
        if (location == null) {
            return null;
        }

        double latitude = cellCenter(location.latitude(), 90, LATITUDE_BANDS);
        double metersPerLongitudeDegree = METERS_PER_DEGREE * Math.cos(Math.toRadians(latitude));
        int longitudeCells = Math.max(1, (int) Math.ceil(360 * metersPerLongitudeDegree / CELL_SIZE_METERS));
        double longitude = location.longitude() == 180 ? -180 : location.longitude();
        return new GeoLocation(cellCenter(longitude, 180, longitudeCells), latitude);
    }

    private static double cellCenter(double coordinate, double limit, int cells) {
        double width = 2 * limit / cells;
        int index = Math.min(cells - 1, (int) ((coordinate + limit) / width));
        return -limit + (index + 0.5) * width;
    }
}
