-- Events are located by their latitude/longitude. City selection is not used.

DROP POLICY IF EXISTS "events_insert_own_nearby" ON public.events;
DROP POLICY IF EXISTS "events_insert_own_events" ON public.events;

CREATE POLICY "events_insert_own_events"
ON public.events
FOR INSERT
TO authenticated
WITH CHECK (reporter_user_id = (SELECT auth.uid()));

-- The client filters the active event list by its current GPS position
-- (10 km by default). Do not constrain this read by city.
DROP POLICY IF EXISTS "events_read_same_city_active" ON public.events;
DROP POLICY IF EXISTS "events_select_active_for_authenticated" ON public.events;

CREATE POLICY "events_select_active_for_authenticated"
ON public.events
FOR SELECT
TO authenticated
USING (visible_until > now());
