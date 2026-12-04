ALTER TABLE public.user_reports
    ALTER COLUMN conversation_id DROP NOT NULL,
    ADD COLUMN IF NOT EXISTS ride_listing_id uuid,
    ADD COLUMN IF NOT EXISTS ride_date date,
    DROP CONSTRAINT IF EXISTS user_reports_category_check,
    DROP CONSTRAINT IF EXISTS user_reports_context_check,
    ADD CONSTRAINT user_reports_context_check CHECK (
        (
            conversation_id IS NOT NULL
            AND ride_listing_id IS NULL
            AND ride_date IS NULL
            AND category IN ('HARASSMENT', 'UNSAFE_BEHAVIOR', 'SPAM', 'OTHER')
        )
        OR
        (
            conversation_id IS NULL
            AND ride_listing_id IS NOT NULL
            AND ride_date IS NOT NULL
            AND category IN ('NO_SHOW', 'INAPPROPRIATE_BEHAVIOR', 'OTHER')
        )
    );
