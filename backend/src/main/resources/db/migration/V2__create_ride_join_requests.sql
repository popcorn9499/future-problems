CREATE TABLE IF NOT EXISTS ride_join_requests (
    join_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    offer_id uuid REFERENCES ride_offers(offer_id),
    request_id uuid REFERENCES ride_requests(request_id),
    user_email varchar NOT NULL REFERENCES users(email),
    role varchar NOT NULL CHECK (role IN ('DRIVER', 'PASSENGER')),
    status varchar NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'ACCEPTED', 'DECLINED')),
    created_at timestamptz NOT NULL DEFAULT now()
);
