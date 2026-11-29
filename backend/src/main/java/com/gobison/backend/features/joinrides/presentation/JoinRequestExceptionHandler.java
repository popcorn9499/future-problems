package com.gobison.backend.features.joinrides.presentation;

import com.gobison.backend.features.joinrides.application.JoinRequestException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.util.Map;

@RestControllerAdvice(assignableTypes = JoinRequestController.class)
public class JoinRequestExceptionHandler {

    @ExceptionHandler(JoinRequestException.class)
    public ResponseEntity<Map<String, String>> handleJoinRequest(JoinRequestException exception) {
        HttpStatus status = switch (exception.getReason()) {
            case POSTING_NOT_FOUND -> HttpStatus.NOT_FOUND;
            case OWN_POSTING -> HttpStatus.FORBIDDEN;
            case ALREADY_JOINED, ALREADY_REQUESTED, POSTING_CLOSED -> HttpStatus.CONFLICT;
            case JOIN_REQUEST_NOT_FOUND -> HttpStatus.NOT_FOUND;
            case NOT_POSTING_OWNER -> HttpStatus.FORBIDDEN;
            case JOIN_REQUEST_NOT_PENDING -> HttpStatus.CONFLICT;
        };
        return ResponseEntity.status(status).body(Map.of("code", exception.getReason().name()));
    }
}