/*
          # [Critical Fix] Overhaul Registration Trigger and RLS Policies
          This script completely replaces the user creation logic and strengthens security policies to fix the "database error saving new user" bug and resolve migration errors.

          ## Query Description: This operation is critical for fixing the user registration flow. It drops the old, problematic trigger and function, replacing them with a more robust version that correctly handles new user data. It also redefines all Row Level Security (RLS) policies to ensure users can only access data they are permitted to see, which was a likely cause of the original error. This change is essential for the application's security and functionality.

          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "High"
          - Requires-Backup: true
          - Reversible: false

          ## Structure Details:
          - Drops trigger: `on_auth_user_created` on `auth.users`
          - Drops function: `handle_new_user()`
          - Creates function: `handle_new_user()` (new version)
          - Creates trigger: `on_auth_user_created` (new version)
          - Re-enables and re-creates RLS policies for `profiles`, `customers`, `loan_applications`.

          ## Security Implications:
          - RLS Status: Enabled
          - Policy Changes: Yes
          - Auth Requirements: This fix is central to the authentication flow.

          ## Performance Impact:
          - Indexes: None
          - Triggers: Replaced
          - Estimated Impact: Low. The new trigger is more efficient.
*/

-- Step 1: Drop the dependent trigger from `auth.users` first.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Step 2: Now it's safe to drop the function it depends on.
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Step 3: Create the new, corrected function to handle new user creation.
-- This version correctly reads metadata from the `raw_user_meta_data` field.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data->>'name',
    new.email,
    new.raw_user_meta_data->>'phone',
    (new.raw_user_meta_data->>'role')::public.user_role,
    (new.raw_user_meta_data->>'branch')::public.branch
  );
  RETURN new;
END;
$$;

-- Step 4: Recreate the trigger on the `auth.users` table to call the new function.
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Step 5: Define helper function to get a user's role from their profile.
CREATE OR REPLACE FUNCTION get_user_role(user_id uuid)
RETURNS text AS $$
DECLARE
  user_role text;
BEGIN
  SELECT role::text INTO user_role FROM public.profiles WHERE id = user_id;
  RETURN user_role;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- Step 6: Refresh and strengthen Row Level Security (RLS) policies.

-- PROFILES TABLE
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
CREATE POLICY "Users can view their own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

-- CUSTOMERS TABLE
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Agents can view customers in their branch" ON public.customers;
CREATE POLICY "Agents can view customers in their branch" ON public.customers
  FOR SELECT
  USING (
    (get_user_role(auth.uid()) = 'AGENT' AND branch = (SELECT branch FROM profiles WHERE id = auth.uid()))
  );

DROP POLICY IF EXISTS "Sub-admins can view customers in their branch" ON public.customers;
CREATE POLICY "Sub-admins can view customers in their branch" ON public.customers
  FOR SELECT
  USING (
    (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = (SELECT branch FROM profiles WHERE id = auth.uid()))
  );
  
DROP POLICY IF EXISTS "Admins can view all customers" ON public.customers;
CREATE POLICY "Admins can view all customers" ON public.customers
  FOR SELECT
  USING (
    get_user_role(auth.uid()) = 'ADMIN'
  );

DROP POLICY IF EXISTS "Agents can insert customers for their own branch" ON public.customers;
CREATE POLICY "Agents can insert customers for their own branch" ON public.customers
  FOR INSERT
  WITH CHECK (
    get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid() AND branch = (SELECT branch FROM profiles WHERE id = auth.uid())
  );

-- LOAN APPLICATIONS TABLE
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view loans related to their role and branch" ON public.loan_applications;
CREATE POLICY "Users can view loans related to their role and branch" ON public.loan_applications
  FOR SELECT
  USING (
    (get_user_role(auth.uid()) = 'ADMIN') OR
    (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = (SELECT branch FROM profiles WHERE id = auth.uid())) OR
    (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid())
  );

DROP POLICY IF EXISTS "Agents can create loan applications for their customers" ON public.loan_applications;
CREATE POLICY "Agents can create loan applications for their customers" ON public.loan_applications
  FOR INSERT
  WITH CHECK (
    get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid()
  );

DROP POLICY IF EXISTS "Sub-admins can update loan applications in their branch" ON public.loan_applications;
CREATE POLICY "Sub-admins can update loan applications in their branch" ON public.loan_applications
  FOR UPDATE
  USING (
    get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = (SELECT branch FROM profiles WHERE id = auth.uid())
  );

DROP POLICY IF EXISTS "Admins can update any loan application" ON public.loan_applications;
CREATE POLICY "Admins can update any loan application" ON public.loan_applications
  FOR UPDATE
  USING (
    get_user_role(auth.uid()) = 'ADMIN'
  );
