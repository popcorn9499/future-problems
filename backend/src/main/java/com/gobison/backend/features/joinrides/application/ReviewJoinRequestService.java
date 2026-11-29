package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.model.RideOffer;
import com.gobison.backend.features.rides.domain.model.RideRequest;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.JOIN_REQUEST_NOT_FOUND;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.JOIN_REQUEST_NOT_PENDING;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.NOT_POSTING_OWNER;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.POSTING_CLOSED;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.POSTING_FULL;
import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.POSTING_NOT_FOUND;

@Service
public class ReviewJoinRequestService {

    private static final String DRIVER = "DRIVER";
    private static final String PASSENGER = "PASSENGER";

    /** A ride request needs exactly one driver. */
    private static final int DRIVERS_NEEDED = 1;

    private final JoinRequestRepository joinRequestRepository;
    private final RideOfferRepository rideOfferRepository;
    private final RideRequestRepository rideRequestRepository;
    private final RideAgreementRepository rideAgreementRepository;

    public ReviewJoinRequestService(
            JoinRequestRepository joinRequestRepository,
            RideOfferRepository rideOfferRepository,
            RideRequestRepository rideRequestRepository,
            RideAgreementRepository rideAgreementRepository) {
        this.joinRequestRepository = joinRequestRepository;
        this.rideOfferRepository = rideOfferRepository;
        this.rideRequestRepository = rideRequestRepository;
        this.rideAgreementRepository = rideAgreementRepository;
    }

    @Transactional
    public JoinRequest accept(Long joinId, String ownerEmail) {
        // Locks the row, so a double click can't accept the same request twice.
        JoinRequest joinRequest = joinRequestRepository.findByIdForUpdate(joinId)
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));

        if (joinRequest.getOfferId() != null) {
            acceptForOffer(joinRequest, ownerEmail);
        } else {
            acceptForRequest(joinRequest, ownerEmail);
        }

        return joinRequestRepository.updateStatus(joinId, "ACCEPTED")
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));
    }

    @Transactional
    public JoinRequest reject(Long joinId, String ownerEmail) {
        JoinRequest joinRequest = joinRequestRepository.findByIdForUpdate(joinId)
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));

        String postingOwner;
        if (joinRequest.getOfferId() != null) {
            postingOwner = rideOfferRepository.findById(joinRequest.getOfferId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND))
                    .getUserId();
        } else {
            postingOwner = rideRequestRepository.findById(joinRequest.getRequestId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND))
                    .getUserId();
        }

        verifyOwnerThenPending(ownerEmail, postingOwner, joinRequest);

        return joinRequestRepository.updateStatus(joinId, "DECLINED")
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));
    }

    private void acceptForOffer(JoinRequest joinRequest, String ownerEmail) {
        RideOffer offer = rideOfferRepository.findById(joinRequest.getOfferId())
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

        verifyOwnerThenPending(ownerEmail, offer.getUserId(), joinRequest);

        if ("FULL".equals(offer.getStatus())) {
            throw new JoinRequestException(POSTING_FULL);
        }
        if (!"OPEN".equals(offer.getStatus())) {
            throw new JoinRequestException(POSTING_CLOSED);
        }

        // For a round trip the agreement hangs off the arrival leg.
        UUID anchorOfferId = getArrivalOfferId(offer);

        Long agreementId = rideAgreementRepository.findIdByOfferId(anchorOfferId)
                .orElseGet(() -> rideAgreementRepository.createForOffer(anchorOfferId));

        if (rideAgreementRepository.countMembers(agreementId, PASSENGER)
                >= offer.getPassengerNum()) {
            throw new JoinRequestException(POSTING_FULL);
        }

        // addMember ignores a member who is already there.
        rideAgreementRepository.addMember(
                agreementId, joinRequest.getUserEmail(), joinRequest.getRole());

        if (rideAgreementRepository.countMembers(agreementId, PASSENGER)
                >= offer.getPassengerNum()) {
            rideAgreementRepository.markOfferFull(joinRequest.getOfferId());
        }
    }

    private void acceptForRequest(JoinRequest joinRequest, String ownerEmail) {
        RideRequest request = rideRequestRepository.findById(joinRequest.getRequestId())
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

        verifyOwnerThenPending(ownerEmail, request.getUserId(), joinRequest);

        if ("FULL".equals(request.getStatus())) {
            throw new JoinRequestException(POSTING_FULL);
        }
        if (!"OPEN".equals(request.getStatus())) {
            throw new JoinRequestException(POSTING_CLOSED);
        }

        UUID anchorRequestId = getArrivalRequestId(request);

        Long agreementId = rideAgreementRepository.findIdByRequestId(anchorRequestId)
                .orElseGet(() -> rideAgreementRepository.createForRequest(anchorRequestId));

        if (rideAgreementRepository.countMembers(agreementId, DRIVER) >= DRIVERS_NEEDED) {
            throw new JoinRequestException(POSTING_FULL);
        }

        rideAgreementRepository.addMember(
                agreementId, joinRequest.getUserEmail(), joinRequest.getRole());

        if (rideAgreementRepository.countMembers(agreementId, DRIVER) >= DRIVERS_NEEDED) {
            rideAgreementRepository.markRequestFull(joinRequest.getRequestId());
        }
    }

    /**
     * Ownership is checked before the status, so someone who doesn't own the
     * posting learns nothing about the join request.
     */
    private void verifyOwnerThenPending(
            String authenticatedEmail,
            String postingOwnerEmail,
            JoinRequest joinRequest) {

        if (!authenticatedEmail.equals(postingOwnerEmail)) {
            throw new JoinRequestException(NOT_POSTING_OWNER);
        }

        if (!"PENDING".equals(joinRequest.getStatus())) {
            throw new JoinRequestException(JOIN_REQUEST_NOT_PENDING);
        }
    }

    private UUID getArrivalOfferId(RideOffer offer) {
        if (offer.getRoundTripId() == null) {
            return offer.getOfferId();
        }

        return rideOfferRepository.findRoundTripLegs(
                        offer.getRoundTripId(), offer.getUserId())
                .stream()
                .filter(leg -> leg.getRideType() == RideType.ARRIVAL)
                .map(RideOffer::getOfferId)
                .findFirst()
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));
    }

    private UUID getArrivalRequestId(RideRequest request) {
        if (request.getRoundTripId() == null) {
            return request.getRequestId();
        }

        return rideRequestRepository.findRoundTripLegs(
                        request.getRoundTripId(), request.getUserId())
                .stream()
                .filter(leg -> leg.getRideType() == RideType.ARRIVAL)
                .map(RideRequest::getRequestId)
                .findFirst()
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));
    }
}
