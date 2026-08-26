-- Fix: Allow new users to insert their own profile row
-- The profiles table has RLS enabled but was missing an INSERT policy,
-- which caused "Database error saving new user" on signup.

-- Option 1: RLS-based policy (preferred - uses auth.uid())
CREATE POLICY "Users can insert their own profile"
  ON public.profiles
  FOR INSERT
  WITH CHECK (auth.uid() = id);

-- Option 2: Allow service_role to bypass RLS for the trigger function
-- (Only needed if you use a database trigger to create profiles on signup)

-- Also ensure the auto-profile trigger function exists.
-- This trigger auto-creates a profile row whenever a new auth user is created:
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
    'buyer'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

-- Attach the trigger to auth.users (fires after every new signup)
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE PROCEDURE public.handle_new_user();
