package com.gobison.backend.features.dashboard.application;

import com.gobison.backend.features.joinrides.domain.repository.JoinRequestRepository;
import com.gobison.backend.features.rides.domain.repository.RideAgreementRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class LeaveRideArrangementService {

    private final RideAgreementRepository rideAgreementRepository;
    private final JoinRequestRepository joinRequestRepository;

    public LeaveRideArrangementService(
            RideAgreementRepository rideAgreementRepository,
            JoinRequestRepository joinRequestRepository) {
        this.rideAgreementRepository = rideAgreementRepository;
        this.joinRequestRepository = joinRequestRepository;
    }

    @Transactional
    public void leave(Long agreementId, String userEmail) {
        if (!rideAgreementRepository.removeMember(agreementId, userEmail)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }

        joinRequestRepository.deleteActiveRequestsForArrangement(agreementId, userEmail);
        rideAgreementRepository.reopenOfferIfCapacityAvailable(agreementId);
        rideAgreementRepository.reopenRequestIfCapacityAvailable(agreementId);
    }
}
