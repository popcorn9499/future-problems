package com.gobison.backend.features.reporting.domain;

import java.util.UUID;

public record UserReport(
        UUID requestId, String conversationId, String reporterEmail, String reportedEmail,
        String category, String description, Long agreementId) {}
