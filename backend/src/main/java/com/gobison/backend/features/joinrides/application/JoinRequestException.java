package com.gobison.backend.features.joinrides.application;

public class JoinRequestException extends RuntimeException {

    public enum Reason {
        POSTING_NOT_FOUND,
        OWN_POSTING,
        ALREADY_JOINED,
        ALREADY_REQUESTED,
        POSTING_CLOSED,
        POSTING_FULL,
        JOIN_REQUEST_NOT_FOUND,
        NOT_POSTING_OWNER,
        JOIN_REQUEST_NOT_PENDING
    }

    private final Reason reason;

    public JoinRequestException(Reason reason) {
        super(reason.name());
        this.reason = reason;
    }

    public Reason getReason() {
        return reason;
    }
}
