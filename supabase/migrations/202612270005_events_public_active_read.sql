-- Guests and authenticated users can read active alerts only.
DROP POLICY IF EXISTS "events_select_active_for_authenticated" ON public.events;
DROP POLICY IF EXISTS "events_select_active_for_public" ON public.events;

CREATE POLICY "events_select_active_for_public"
ON public.events
FOR SELECT
TO anon, authenticated
USING (
  visible_until > now()
);
