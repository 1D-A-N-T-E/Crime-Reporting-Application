-- Existing profiles need a reputation row before they can report events.
INSERT INTO public.user_reputation (user_id, score)
SELECT u.id, 5
FROM public."Users" AS u
ON CONFLICT (user_id) DO NOTHING;

-- Keep the reputation row in sync whenever a profile is created.
CREATE OR REPLACE FUNCTION public.initialize_user_reputation_for_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.user_reputation (user_id, score)
  VALUES (NEW.id, 5)
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS users_initialize_user_reputation ON public."Users";

CREATE TRIGGER users_initialize_user_reputation
AFTER INSERT ON public."Users"
FOR EACH ROW
EXECUTE FUNCTION public.initialize_user_reputation_for_user();
