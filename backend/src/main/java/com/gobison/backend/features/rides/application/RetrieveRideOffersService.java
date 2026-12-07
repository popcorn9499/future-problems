package com.gobison.backend.features.rides.application;

import com.gobison.backend.features.rides.domain.model.RideOffer;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@Service
public class RetrieveRideOffersService {

    private final UserRepository userRepository;
    private final RideOfferRepository rideOfferRepository;

    public RetrieveRideOffersService(
            UserRepository userRepository,
            RideOfferRepository rideOfferRepository) {
        this.userRepository = userRepository;
        this.rideOfferRepository = rideOfferRepository;
    }

    @Transactional(readOnly = true)
    public List<RideOffer> retrieve(
            String email,
            String city,
            String daysOfWeekStr,
            String rideTypeStr,
            String departureTimeStr,
            String arrivalTimeStr) {

        // 1. Verify user session / existence
        var user = userRepository.findByEmail(email)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED));

        if (!user.isVerified()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Email verification required");
        }

        var filters = RideSearchFilters.parse(daysOfWeekStr, rideTypeStr, departureTimeStr, arrivalTimeStr);
        return rideOfferRepository.findFilteredOffers(
                user.getEmail(), city, filters.daysOfWeek(), filters.rideType(), filters.roundTrip(),
                filters.departureTime(), filters.arrivalTime(), "OPEN");
    }
}
