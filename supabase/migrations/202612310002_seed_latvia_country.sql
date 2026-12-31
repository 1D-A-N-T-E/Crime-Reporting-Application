-- The registration flow no longer asks users to select a location. Event
-- reports resolve their country from GPS reverse geocoding, so keep Latvia in
-- the country lookup table for the app's primary operating region.
INSERT INTO public.countries (iso2, name, calling_code)
VALUES ('LV', 'Latvia', '+371')
ON CONFLICT (iso2) DO NOTHING;
