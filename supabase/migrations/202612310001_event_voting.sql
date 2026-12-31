-- Community voting for active alerts. Coordinates are checked server side so
-- clients outside the documented 800 m radius cannot submit a vote.
CREATE UNIQUE INDEX IF NOT EXISTS event_confirmations_one_vote_per_user
  ON public.event_confirmations (event_id, voter_user_id);

ALTER TABLE public.event_confirmations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS event_confirmations_read_authenticated
  ON public.event_confirmations;
CREATE POLICY event_confirmations_read_authenticated
  ON public.event_confirmations
  FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS event_confirmations_insert_own
  ON public.event_confirmations;
REVOKE INSERT ON public.event_confirmations FROM PUBLIC, anon, authenticated;

DO $block$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime')
     AND NOT EXISTS (
       SELECT 1 FROM pg_publication_tables
       WHERE pubname = 'supabase_realtime'
         AND schemaname = 'public'
         AND tablename = 'event_confirmations'
     ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.event_confirmations;
  END IF;
END;
$block$;

CREATE OR REPLACE FUNCTION public.cast_event_vote(
  p_event_id uuid,
  p_is_confirmed boolean,
  p_latitude double precision,
  p_longitude double precision
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_event public.events%ROWTYPE;
  v_is_banned boolean;
  v_is_frozen boolean;
  v_yes_votes integer;
  v_required_votes smallint;
  v_max_confirmed_minutes smallint;
  v_distance_m double precision;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'ERR-01: Authentication required';
  END IF;

  IF p_latitude IS NULL OR p_longitude IS NULL
     OR p_latitude NOT BETWEEN -90 AND 90
     OR p_longitude NOT BETWEEN -180 AND 180 THEN
    RAISE EXCEPTION 'ERR-03: Valid GPS coordinates required';
  END IF;

  SELECT u.is_banned, u.is_frozen
    INTO v_is_banned, v_is_frozen
  FROM public."Users" AS u
  WHERE u.id = v_user_id;

  IF COALESCE(v_is_banned, false) THEN
    RAISE EXCEPTION 'ERR-09: Account is blocked';
  END IF;
  IF COALESCE(v_is_frozen, false) THEN
    RAISE EXCEPTION 'ERR-13: Account is frozen';
  END IF;

  SELECT e.*
    INTO v_event
  FROM public.events AS e
  WHERE e.id = p_event_id
  FOR UPDATE;

  IF NOT FOUND OR v_event.visible_until <= clock_timestamp() THEN
    RAISE EXCEPTION 'Alert is no longer active';
  END IF;
  IF v_event.reporter_user_id = v_user_id THEN
    RAISE EXCEPTION 'You cannot vote on your own alert';
  END IF;

  v_distance_m := 6371000 * 2 * asin(sqrt(
    power(sin(radians((v_event.latitude - p_latitude) / 2)), 2) +
    cos(radians(p_latitude)) * cos(radians(v_event.latitude)) *
    power(sin(radians((v_event.longitude - p_longitude) / 2)), 2)
  ));
  IF v_distance_m > 800 THEN
    RAISE EXCEPTION 'ERR-04: Voting is limited to 800 m';
  END IF;

  INSERT INTO public.event_confirmations (event_id, voter_user_id, is_confirmed)
  VALUES (p_event_id, v_user_id, p_is_confirmed);

  SELECT count(*)::integer
    INTO v_yes_votes
  FROM public.event_confirmations AS c
  WHERE c.event_id = p_event_id AND c.is_confirmed;

  UPDATE public.events AS e
  SET confirmation_count = v_yes_votes
  WHERE e.id = p_event_id;

  IF v_event.confirmed_at IS NULL THEN
    SELECT t.confirmations_required, t.max_confirmed_minutes
      INTO v_required_votes, v_max_confirmed_minutes
    FROM public.event_types AS t
    WHERE t.id = v_event.event_type_id;

    IF v_yes_votes >= COALESCE(v_required_votes, 32767) THEN
      UPDATE public.events AS e
      SET confirmed_at = clock_timestamp(),
          visible_until = CASE
            WHEN v_max_confirmed_minutes IS NULL THEN e.visible_until
            ELSE clock_timestamp() + make_interval(mins => v_max_confirmed_minutes)
          END
      WHERE e.id = p_event_id;
    END IF;
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.cast_event_vote(uuid, boolean, double precision, double precision)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cast_event_vote(uuid, boolean, double precision, double precision)
  TO authenticated;
