
package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import com.gobison.backend.features.user.domain.repository.UserRepository;
import com.gobison.backend.features.user.domain.model.User;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;
import java.util.Map;

@Service
public class RetrieveJoinRequestsService {

    private final UserRepository userRepository;
    private final RideOfferRepository rideOfferRepository;
    private final RideRequestRepository rideRequestRepository;
    private final JoinRequestRepository joinRequestRepository;

    public RetrieveJoinRequestsService(
            UserRepository userRepository,
            RideOfferRepository rideOfferRepository,
            RideRequestRepository rideRequestRepository,
            JoinRequestRepository joinRequestRepository) {
        this.userRepository = userRepository;
        this.rideOfferRepository = rideOfferRepository;
        this.rideRequestRepository = rideRequestRepository;
        this.joinRequestRepository = joinRequestRepository;
    }

    @Transactional(readOnly = true)
    public List<JoinRequest> retrieveForOffer(String email, UUID offerId) {
        var user = getVerifiedUser(email);

        var offer = rideOfferRepository.findById(offerId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Ride offer not found"));

        if (!user.getEmail().equals(offer.getUserId())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "You can only view requests for your own ride offers");
        }

        return joinRequestRepository.findByOfferId(offerId);
    }

    @Transactional(readOnly = true)
    public List<JoinRequest> retrieveForRequest(String email, UUID requestId) {
        var user = getVerifiedUser(email);

        var request = rideRequestRepository.findById(requestId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Ride request not found"));

        if (!user.getEmail().equals(request.getUserId())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "You can only view requests for your own ride requests");
        }

        return joinRequestRepository.findByRequestId(requestId);
    }

    private com.gobison.backend.features.user.domain.model.User getVerifiedUser(String email) {
        var user = userRepository.findByEmail(email)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.UNAUTHORIZED));

        if (!user.isVerified()) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN, "Email verification required");
        }

        return user;
    }

    @Transactional(readOnly = true)
    public List<JoinRequest> retrievePendingForOwner(String email) {
        var user = getVerifiedUser(email);

        return joinRequestRepository.findPendingByPostingOwnerEmail(
                user.getEmail()
        );
    }

    @Transactional(readOnly = true)
    public Map<String, User> retrieveApplicants(List<JoinRequest> requests) {
        var emails = requests.stream()
                .map(JoinRequest::getUserEmail)
                .distinct()
                .toList();

        if (emails.isEmpty()) {
            return Map.of();
        }

        return userRepository.findAllByEmail(emails);
    }
}
