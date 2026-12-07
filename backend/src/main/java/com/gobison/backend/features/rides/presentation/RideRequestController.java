
package com.gobison.backend.features.rides.presentation;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.application.CreateRideRequestService;
import com.gobison.backend.features.rides.application.GetRideRequestsService;
import com.gobison.backend.features.rides.domain.model.RideRequest;
import com.gobison.backend.features.user.domain.model.User;
import com.gobison.backend.features.user.domain.repository.UserRepository;

import jakarta.validation.Valid;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/rides/requests")
public class RideRequestController {

    private final CreateRideRequestService createService;
    private final GetRideRequestsService getService;
    private final UserRepository users;
    private final JoinRequestRepository joinRequests;

    public RideRequestController(
            CreateRideRequestService createService,
            GetRideRequestsService getService,
            UserRepository users,
            JoinRequestRepository joinRequests) {
        this.createService = createService;
        this.getService = getService;
        this.users = users;
        this.joinRequests = joinRequests;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public RideRequestResponse create(
            Authentication authentication,
            @Valid @RequestBody CreateRideRequestRequest request) {
        return RideRequestResponse.from(
                createService.create(authentication.getName(), request));
    }

    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public RideRequestListResponse getRequests(
            Authentication authentication,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) String daysOfWeek,
            @RequestParam(required = false) String rideType,
            @RequestParam(required = false) String departureTime,
            @RequestParam(required = false) String arrivalTime) {

        List<RideRequest> rawRequests = getService.getRequests(
                authentication.getName(),
                city,
                daysOfWeek,
                rideType,
                departureTime,
                arrivalTime
        );

        // Group round-trip legs by roundTripId and keep single legs separate.
        Map<UUID, List<RideRequest>> roundTripGroups = new HashMap<>();
        List<RideRequest> singleLegs = new ArrayList<>();

        for (RideRequest request : rawRequests) {
            if (request.getRoundTripId() != null) {
                roundTripGroups
                        .computeIfAbsent(request.getRoundTripId(), k -> new ArrayList<>())
                        .add(request);
            } else {
                singleLegs.add(request);
            }
        }

        Map<String, User> owners = rawRequests.isEmpty()
                ? Map.of()
                : users.findAllByEmail(
                        rawRequests.stream()
                                .map(RideRequest::getUserId)
                                .distinct()
                                .toList());

        // Retrieve the current user's join requests for these postings,
        // keyed by request ID.
        Map<UUID, String> joinStatuses = rawRequests.isEmpty()
                ? Map.of()
                : joinRequests.findByUserEmailAndRequestId(
                                authentication.getName(),
                                rawRequests.stream()
                                        .map(RideRequest::getRequestId)
                                        .toList())
                        .stream()
                        .collect(Collectors.toMap(
                                JoinRequest::getRequestId,
                                JoinRequest::getStatus,
                                (a, b) -> a));

        List<RideRequestResponse> responseLegs = new ArrayList<>();

        // Map single-leg postings.
        for (RideRequest single : singleLegs) {
            responseLegs.add(RideRequestResponse.forListing(
                    List.of(single),
                    RidePosterResponse.from(owners.get(single.getUserId())),
                    joinStatusFor(List.of(single), joinStatuses)));
        }

        // Map round trips as one response, including their join-request status.
        for (List<RideRequest> group : roundTripGroups.values()) {
            responseLegs.add(RideRequestResponse.forListing(
                    group,
                    RidePosterResponse.from(owners.get(group.getFirst().getUserId())),
                    joinStatusFor(group, joinStatuses)));
        }

        return RideRequestListResponse.of(responseLegs);
    }

    // For a round trip, a join request on either leg counts for the whole trip.
    private static String joinStatusFor(
            List<RideRequest> legs,
            Map<UUID, String> statuses) {
        return legs.stream()
                .map(leg -> statuses.get(leg.getRequestId()))
                .filter(Objects::nonNull)
                .findFirst()
                .orElse(null);
    }
}

