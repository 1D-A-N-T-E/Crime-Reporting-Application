-- No client may read an event after its visible_until timer has elapsed.
DROP POLICY IF EXISTS "events_select_active_for_authenticated" ON public.events;
DROP POLICY IF EXISTS "events_select_active_for_public" ON public.events;

CREATE POLICY "events_select_active_for_public"
ON public.events
FOR SELECT
TO anon, authenticated
USING (visible_until > now());
