package com.gobison.backend.features.rides.application;

import com.gobison.backend.features.rides.domain.model.RideRequest;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@Service
public class GetRideRequestsService {

    private final UserRepository userRepository;
    private final RideRequestRepository rideRequestRepository;

    public GetRideRequestsService(
            UserRepository userRepository,
            RideRequestRepository rideRequestRepository) {
        this.userRepository = userRepository;
        this.rideRequestRepository = rideRequestRepository;
    }

    @Transactional(readOnly = true)
    public List<RideRequest> getRequests(
            String email,
            String city,
            String daysOfWeekParam,
            String rideTypeParam,
            String departureTimeParam,
            String arrivalTimeParam) {

        // 1. Authentication check
        var user = userRepository.findByEmail(email)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED));

        if (!user.isVerified()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Email verification required");
        }

        // 2. Parse and validate query parameters
        var filters = RideSearchFilters.parse(daysOfWeekParam, rideTypeParam, departureTimeParam, arrivalTimeParam);
        RideType type = Boolean.TRUE.equals(filters.roundTrip()) ? RideType.ROUND_TRIP : filters.rideType();
        return rideRequestRepository.findFiltered(
                user.getEmail(), city, filters.daysOfWeek(), type,
                filters.departureTime(), filters.arrivalTime(), "OPEN");
    }
}
