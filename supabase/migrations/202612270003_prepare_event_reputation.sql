-- Ensure the event trigger can always initialize a missing reputation row.
-- Keep visibility rules and the existing per-user cooldown behavior intact.
CREATE OR REPLACE FUNCTION public.prepare_event_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_score smallint;
  v_visible_minutes smallint;
  v_cooldown_minutes smallint;
  v_last_event timestamptz;
BEGIN
  IF NEW.reporter_user_id IS DISTINCT FROM (SELECT auth.uid()) THEN
    RAISE EXCEPTION 'Event reporter must be the authenticated user';
  END IF;

  INSERT INTO public.user_reputation (user_id, score)
  VALUES (NEW.reporter_user_id, 5)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT r.score
    INTO v_score
  FROM public.user_reputation AS r
  WHERE r.user_id = NEW.reporter_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User reputation is not initialized for user %', NEW.reporter_user_id;
  END IF;

  SELECT vr.visible_minutes, vr.cooldown_minutes
    INTO v_visible_minutes, v_cooldown_minutes
  FROM public.event_visibility_rules AS vr
  WHERE v_score BETWEEN vr.min_rating AND vr.max_rating
  ORDER BY vr.min_rating
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No event visibility rule matches reputation score % for user %',
      v_score, NEW.reporter_user_id;
  END IF;

  PERFORM pg_advisory_xact_lock(
    hashtextextended(NEW.reporter_user_id::text, 0)
  );

  SELECT MAX(e.created_at)
    INTO v_last_event
  FROM public.events AS e
  WHERE e.reporter_user_id = NEW.reporter_user_id;

  IF v_last_event IS NOT NULL
     AND v_last_event > clock_timestamp() - make_interval(mins => v_cooldown_minutes) THEN
    RAISE EXCEPTION 'Please wait before posting another event';
  END IF;

  NEW.created_at := clock_timestamp();
  NEW.visible_until := NEW.created_at + make_interval(mins => v_visible_minutes);
  NEW.confirmation_count := 0;
  NEW.confirmed_at := NULL;
  RETURN NEW;
END;
$function$;
