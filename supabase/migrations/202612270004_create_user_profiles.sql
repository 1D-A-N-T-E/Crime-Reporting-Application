-- Backfill public profiles for existing Supabase Auth users.
INSERT INTO public."Users" (id, first_name, last_name, phone_number)
SELECT
  au.id,
  au.raw_user_meta_data ->> 'first_name',
  au.raw_user_meta_data ->> 'last_name',
  au.raw_user_meta_data ->> 'phone'
FROM auth.users AS au
ON CONFLICT (id) DO NOTHING;

-- Ensure every existing profile has its default reputation row.
INSERT INTO public.user_reputation (user_id, score)
SELECT u.id, 5
FROM public."Users" AS u
ON CONFLICT (user_id) DO NOTHING;

-- Create a profile and reputation for each new Auth user. SECURITY DEFINER
-- lets the trigger maintain these rows without client INSERT policies.
CREATE OR REPLACE FUNCTION public.handle_auth_user_profile_init()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  INSERT INTO public."Users" (id, first_name, last_name, phone_number)
  VALUES (
    NEW.id,
    NEW.raw_user_meta_data ->> 'first_name',
    NEW.raw_user_meta_data ->> 'last_name',
    NEW.raw_user_meta_data ->> 'phone'
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_reputation (user_id, score)
  VALUES (NEW.id, 5)
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS safezone_auth_user_profile_init ON auth.users;

CREATE TRIGGER safezone_auth_user_profile_init
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.handle_auth_user_profile_init();
