package com.gobison.backend.features.rides.application.geocoding;

import com.gobison.backend.features.rides.domain.model.GeoLocation;

@SuppressWarnings("PMD.ImplicitFunctionalInterface") //may gain methods, not used as a lambda
public interface Geocoder {
    GeoLocation locate(String street, String city);
}
