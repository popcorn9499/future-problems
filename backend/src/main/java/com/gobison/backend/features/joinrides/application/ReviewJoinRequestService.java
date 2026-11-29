package com.gobison.backend.features.joinrides.application;

import com.gobison.backend.features.joinrides.domain.model.JoinRequest;
import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.model.RideType;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import com.gobison.backend.features.rides.domain.repository.RideOfferRepository;
import com.gobison.backend.features.rides.domain.repository.RideRequestRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

import static com.gobison.backend.features.joinrides.application.JoinRequestException.Reason.*;

@Service
public class ReviewJoinRequestService {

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
        JoinRequest joinRequest = getPendingRequest(joinId);

        if (joinRequest.getOfferId() != null) {
            var offer = rideOfferRepository.findById(joinRequest.getOfferId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

            verifyOwner(ownerEmail, offer.getUserId());

            if (!"OPEN".equals(offer.getStatus())) {
                throw new JoinRequestException(POSTING_CLOSED);
            }

            UUID agreementOfferId = getArrivalOfferId(offer);

            Long agreementId = rideAgreementRepository
                    .findIdByOfferId(agreementOfferId)
                    .orElseGet(() ->
                            rideAgreementRepository.createForOffer(agreementOfferId));

            rideAgreementRepository.addMember(
                    agreementId,
                    joinRequest.getUserEmail(),
                    joinRequest.getRole()
            );

        } else {
            var request = rideRequestRepository.findById(joinRequest.getRequestId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

            verifyOwner(ownerEmail, request.getUserId());

            if (!"OPEN".equals(request.getStatus())) {
                throw new JoinRequestException(POSTING_CLOSED);
            }

            UUID agreementRequestId = getArrivalRequestId(request);

            Long agreementId = rideAgreementRepository
                    .findIdByRequestId(agreementRequestId)
                    .orElseGet(() ->
                            rideAgreementRepository.createForRequest(agreementRequestId));

            rideAgreementRepository.addMember(
                    agreementId,
                    joinRequest.getUserEmail(),
                    joinRequest.getRole()
            );
        }

        return joinRequestRepository.updateStatus(joinId, "ACCEPTED")
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));
    }

    @Transactional
    public JoinRequest reject(Long joinId, String ownerEmail) {
        JoinRequest joinRequest = getPendingRequest(joinId);

        if (joinRequest.getOfferId() != null) {
            var offer = rideOfferRepository.findById(joinRequest.getOfferId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

            verifyOwner(ownerEmail, offer.getUserId());

        } else {
            var request = rideRequestRepository.findById(joinRequest.getRequestId())
                    .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));

            verifyOwner(ownerEmail, request.getUserId());
        }

        return joinRequestRepository.updateStatus(joinId, "DECLINED")
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));
    }

    private JoinRequest getPendingRequest(Long joinId) {
        JoinRequest joinRequest = joinRequestRepository.findById(joinId)
                .orElseThrow(() -> new JoinRequestException(JOIN_REQUEST_NOT_FOUND));

        if (!"PENDING".equals(joinRequest.getStatus())) {
            throw new JoinRequestException(JOIN_REQUEST_NOT_PENDING);
        }

        return joinRequest;
    }

    private void verifyOwner(String authenticatedEmail, String postingOwnerEmail) {
        if (!authenticatedEmail.equals(postingOwnerEmail)) {
            throw new JoinRequestException(NOT_POSTING_OWNER);
        }
    }

    private UUID getArrivalOfferId(
            com.gobison.backend.features.rides.domain.model.RideOffer offer) {

        if (offer.getRoundTripId() == null) {
            return offer.getOfferId();
        }

        return rideOfferRepository.findRoundTripLegs(
                        offer.getRoundTripId(), offer.getUserId())
                .stream()
                .filter(leg -> leg.getRideType() == RideType.ARRIVAL)
                .map(com.gobison.backend.features.rides.domain.model.RideOffer::getOfferId)
                .findFirst()
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));
    }

    private UUID getArrivalRequestId(
            com.gobison.backend.features.rides.domain.model.RideRequest request) {

        if (request.getRoundTripId() == null) {
            return request.getRequestId();
        }

        return rideRequestRepository.findRoundTripLegs(
                        request.getRoundTripId(), request.getUserId())
                .stream()
                .filter(leg -> leg.getRideType() == RideType.ARRIVAL)
                .map(com.gobison.backend.features.rides.domain.model.RideRequest::getRequestId)
                .findFirst()
                .orElseThrow(() -> new JoinRequestException(POSTING_NOT_FOUND));
    }
}
