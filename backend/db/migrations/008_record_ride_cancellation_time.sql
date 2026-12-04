ALTER TABLE public.ride_offers
    ADD COLUMN IF NOT EXISTS cancelled_at timestamptz;

ALTER TABLE public.ride_requests
    ADD COLUMN IF NOT EXISTS cancelled_at timestamptz;

CREATE OR REPLACE FUNCTION public.stamp_ride_cancellation()
RETURNS trigger
LANGUAGE plpgsql
AS '
BEGIN
    NEW.cancelled_at := statement_timestamp();
    RETURN NEW;
END;
';

CREATE OR REPLACE TRIGGER stamp_ride_cancellation
BEFORE UPDATE OF status ON public.ride_offers
FOR EACH ROW
WHEN (NEW.status = 'CANCELLED' AND OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION public.stamp_ride_cancellation();

CREATE OR REPLACE TRIGGER stamp_ride_cancellation
BEFORE UPDATE OF status ON public.ride_requests
FOR EACH ROW
WHEN (NEW.status = 'CANCELLED' AND OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION public.stamp_ride_cancellation();