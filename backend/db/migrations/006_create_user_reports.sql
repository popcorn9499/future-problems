CREATE TABLE IF NOT EXISTS public.user_reports (
    report_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id uuid NOT NULL,
    conversation_id varchar(41) NOT NULL REFERENCES public.conversations(conversation_id) ON DELETE CASCADE,
    reporter_email varchar(254) NOT NULL REFERENCES public.users(email) ON DELETE CASCADE,
    reported_email varchar(254) NOT NULL REFERENCES public.users(email) ON DELETE CASCADE,
    agreement_id bigint REFERENCES public.ride_agreements(agreement_id) ON DELETE SET NULL,
    category varchar(32) NOT NULL CHECK (category IN ('HARASSMENT', 'UNSAFE_BEHAVIOR', 'SPAM', 'OTHER')),
    description varchar(1000) NOT NULL CHECK (btrim(description) <> ''),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (reporter_email, request_id),
    CHECK (reporter_email <> reported_email)
);

ALTER TABLE public.user_reports ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_reports FROM PUBLIC;