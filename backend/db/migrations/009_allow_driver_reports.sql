ALTER TABLE public.user_reports
    ADD COLUMN IF NOT EXISTS reports_driver boolean NOT NULL DEFAULT false,
    DROP CONSTRAINT IF EXISTS user_reports_context_check,
    ADD CONSTRAINT user_reports_context_check CHECK (
        (
            conversation_id IS NOT NULL
            AND ride_listing_id IS NULL
            AND ride_date IS NULL
            AND NOT reports_driver
            AND category IN ('HARASSMENT', 'UNSAFE_BEHAVIOR', 'SPAM', 'OTHER')
        )
        OR
        (
            conversation_id IS NULL
            AND ride_listing_id IS NOT NULL
            AND ride_date IS NOT NULL
            AND (
                category IN ('NO_SHOW', 'INAPPROPRIATE_BEHAVIOR', 'OTHER')
                OR (reports_driver AND category = 'UNSAFE_DRIVING')
            )
        )
    );
