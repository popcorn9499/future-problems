
package com.gobison.backend.features.joinrides.presentation;

import com.gobison.backend.features.joinrides.application.JoinRequestException;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

class JoinRequestExceptionHandlerTest {

    private final JoinRequestExceptionHandler handler =
            new JoinRequestExceptionHandler();

    @Test
    void postingNotFoundReturns404() {
        assertError(
                JoinRequestException.Reason.POSTING_NOT_FOUND,
                HttpStatus.NOT_FOUND);
    }

    @Test
    void ownPostingReturns403() {
        assertError(
                JoinRequestException.Reason.OWN_POSTING,
                HttpStatus.FORBIDDEN);
    }

    @Test
    void alreadyJoinedReturns409() {
        assertError(
                JoinRequestException.Reason.ALREADY_JOINED,
                HttpStatus.CONFLICT);
    }

    @Test
    void alreadyRequestedReturns409() {
        assertError(
                JoinRequestException.Reason.ALREADY_REQUESTED,
                HttpStatus.CONFLICT);
    }

    @Test
    void postingClosedReturns409() {
        assertError(
                JoinRequestException.Reason.POSTING_CLOSED,
                HttpStatus.CONFLICT);
    }

    private void assertError(
            JoinRequestException.Reason reason,
            HttpStatus expectedStatus) {

        ResponseEntity<Map<String, String>> response =
                handler.handleJoinRequest(new JoinRequestException(reason));

        assertEquals(expectedStatus, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(reason.name(), response.getBody().get("code"));
    }
}
