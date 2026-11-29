package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.UUID;

@Service
public class SubmitJoinRequestService {

    private final UserRepository userRepository;
    private final RideOfferRepository rideOfferRepository;
    private final RideRequestRepository rideRequestRepository;
    private final JoinRequestRepository joinRequestRepository;

    public SubmitJoinRequestService(
            UserRepository userRepository,
            RideOfferRepository rideOfferRepository,
            RideRequestRepository rideRequestRepository,
            JoinRequestRepository joinRequestRepository) {
        this.userRepository = userRepository;
        this.rideOfferRepository = rideOfferRepository;
        this.rideRequestRepository = rideRequestRepository;
        this.joinRequestRepository = joinRequestRepository;
    }

    @Transactional
    public JoinRequest submitForOffer(String email, UUID offerId) {
        var user = getVerifiedUser(email);

        var offer = rideOfferRepository.findById(offerId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Ride offer not found"));

        if (!"OPEN".equals(offer.getStatus())) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT, "This ride offer is no longer accepting requests");
        }

        if (user.getEmail().equals(offer.getUserId())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN, "You cannot join your own ride offer");
        }

        if (joinRequestRepository.findByOfferIdAndUserEmail(
                offerId, user.getEmail()).isPresent()) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT, "You have already submitted a request for this ride offer");
        }

        String role = "PASSENGER";

        var joinRequest = new JoinRequest(
                null,
                offerId,
                null,
                user.getEmail(),
                role,
                "PENDING",
                Instant.now());

        return joinRequestRepository.create(joinRequest);
    }

    @Transactional
    public JoinRequest submitForRequest(String email, UUID requestId) {
        var user = getVerifiedUser(email);

        var request = rideRequestRepository.findById(requestId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Ride request not found"));

        if (!"OPEN".equals(request.getStatus())) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT, "This ride request is no longer accepting requests");
        }

        if (user.getEmail().equals(request.getUserId())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN, "You cannot join your own ride request");
        }

        if (joinRequestRepository.findByRequestIdAndUserEmail(
                requestId, user.getEmail()).isPresent()) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT, "You have already submitted a request for this ride request");
        }

        var joinRequest = new JoinRequest(
                null,
                null,
                requestId,
                user.getEmail(),
                "DRIVER",
                "PENDING",
                Instant.now());

        return joinRequestRepository.create(joinRequest);
    }

    private com.gobison.backend.features.user.domain.model.User getVerifiedUser(String email) {
        var user = userRepository.findByEmail(email)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED));

        if (!user.isVerified()) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN, "Email verification required");
        }

        return user;
    }
}