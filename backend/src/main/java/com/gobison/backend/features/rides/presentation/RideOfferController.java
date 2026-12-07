package com.gobison.backend.features.rides.presentation;


import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.application.CreateRideOfferService;
import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import jakarta.validation.Valid;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;


import com.gobison.backend.features.rides.application.RetrieveRideOffersService;
import com.gobison.backend.features.rides.domain.model.RideOffer;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import com.gobison.backend.features.user.domain.model.User;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.Objects;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/v1/rides/offers")
public class RideOfferController {

    private final CreateRideOfferService createService;
    private final RetrieveRideOffersService getService;
    private final UserRepository users;
    private final JoinRequestRepository joinRequests;
    public RideOfferController(
            CreateRideOfferService createService,
            RetrieveRideOffersService getService,
            UserRepository users, 
            JoinRequestRepository joinRequests) {
        this.createService = createService;
        this.getService = getService;
        this.users = users;
        this.joinRequests = joinRequests;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public RideOfferResponse create(
            Authentication authentication,
            @Valid @RequestBody CreateRideOfferRequest request) {
        return RideOfferResponse.from(createService.create(authentication.getName(), request));
    }

        @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public RideOfferListResponse retrieveOffers(
            Authentication authentication,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) String daysOfWeek,
            @RequestParam(required = false) String rideType,
            @RequestParam(required = false) String departureTime,
            @RequestParam(required = false) String arrivalTime) {

        List<RideOffer> rawOffers = getService.retrieve(
                authentication.getName(),
                city,
                daysOfWeek,
                rideType,
                departureTime,
                arrivalTime
        );

        Map<UUID, List<RideOffer>> roundTripGroups = new HashMap<>();
        List<RideOffer> singleLegs = new ArrayList<>();

        for (RideOffer offer : rawOffers) {
            if (offer.getRoundTripId() != null) {
                roundTripGroups.computeIfAbsent(offer.getRoundTripId(), k -> new ArrayList<>()).add(offer);
            } else {
                singleLegs.add(offer);
            }
        }

        Map<String, User> owners = rawOffers.isEmpty() ? Map.of()
                : users.findAllByEmail(rawOffers.stream().map(RideOffer::getUserId).distinct().toList());

        // The caller's own join requests for these postings, keyed by offer id
        Map<UUID, String> joinStatuses = joinRequests
                .findByUserEmailAndOfferId(
                        authentication.getName(),
                        rawOffers.stream().map(RideOffer::getOfferId).toList())
                .stream()
                .collect(Collectors.toMap(JoinRequest::getOfferId, JoinRequest::getStatus, (a, b) -> a));

        List<RideOfferResponse> responseLegs = new ArrayList<>();

        for (RideOffer single : singleLegs) {
            responseLegs.add(RideOfferResponse.forListing(
                    List.of(single),
                    RidePosterResponse.from(owners.get(single.getUserId())),
                    joinStatusFor(List.of(single), joinStatuses)));
        }

        for (List<RideOffer> group : roundTripGroups.values()) {
            responseLegs.add(RideOfferResponse.forListing(
                    group,
                    RidePosterResponse.from(owners.get(group.getFirst().getUserId())),
                    joinStatusFor(group, joinStatuses)));
        }

        return RideOfferListResponse.of(responseLegs);
    }

    // For a round trip, a request on either leg counts for the whole trip
    private static String joinStatusFor(List<RideOffer> legs, Map<UUID, String> statuses) {
        return legs.stream()
                .map(leg -> statuses.get(leg.getOfferId()))
                .filter(Objects::nonNull)
                .findFirst()
                .orElse(null);
    }
}
