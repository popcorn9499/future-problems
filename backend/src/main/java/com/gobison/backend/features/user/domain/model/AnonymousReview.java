package com.gobison.backend.features.user.domain.model;

import java.time.Instant;

public record AnonymousReview(int rating, String comment, Instant createdAt) {}
