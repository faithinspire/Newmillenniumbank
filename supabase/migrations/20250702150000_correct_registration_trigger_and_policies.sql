/*
          # [Fix] Correct User Registration Flow and RLS Policies
          This migration corrects the user registration process by replacing the faulty `handle_new_user` trigger and function. It also refines Row Level Security (RLS) policies for better data access control across different user roles.

          ## Query Description: This operation fixes a critical bug preventing new user profiles from being created. It first drops the existing trigger and function to resolve a dependency error, then creates a new, correct version that properly populates the `profiles` table using metadata from the `auth.users` table. This ensures that when a user signs up, their profile is created automatically and reliably. It also updates RLS policies to ensure users can only access data they are permitted to see.

          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "High"
          - Requires-Backup: true
          - Reversible: false
          
          ## Structure Details:
          - Drops and recreates the `handle_new_user` function.
          - Drops and recreates the `on_auth_user_created` trigger on `auth.users`.
          - Alters RLS policies on `profiles`, `customers`, and `loan_applications`.
          
          ## Security Implications:
          - RLS Status: Enabled
          - Policy Changes: Yes
          - Auth Requirements: This script modifies the core authentication-to-profile creation link.
          
          ## Performance Impact:
          - Indexes: None
          - Triggers: Modified
          - Estimated Impact: Low. The trigger runs once per user creation.
          */

-- Step 1: Drop the existing trigger from auth.users. This must be done first.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Step 2: Now that the trigger is gone, it is safe to drop the function.
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Step 3: Create the new, correct function to handle user profile creation.
-- This version reads metadata directly from the new user object during sign-up.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, name, phone, role, branch)
  VALUES (
    NEW.id,
    NEW.email,
    NEW.raw_user_meta_data->>'name',
    NEW.raw_user_meta_data->>'phone',
    (NEW.raw_user_meta_data->>'role')::user_role,
    -- Only set branch if the role is not ADMIN
    CASE
      WHEN (NEW.raw_user_meta_data->>'role')::user_role = 'ADMIN' THEN NULL
      ELSE (NEW.raw_user_meta_data->>'branch')::branch
    END
  );
  RETURN NEW;
END;
$$;

-- Step 4: Recreate the trigger on auth.users to call the new function after a user is created.
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- Step 5: Clean up and refine RLS policies for security and proper data access.

-- PROFILES Table: Users can only see and edit their own profile.
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view their own profile." ON public.profiles;
CREATE POLICY "Users can view their own profile." ON public.profiles
  FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update their own profile." ON public.profiles;
CREATE POLICY "Users can update their own profile." ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

-- CUSTOMERS Table: Admins see all, Sub-Admins see their branch's customers, Agents see customers they created.
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Enable read access based on user role" ON public.customers;
CREATE POLICY "Enable read access based on user role" ON public.customers
  FOR SELECT USING (
    (get_user_role(auth.uid()) = 'ADMIN') OR
    (get_user_role(auth.uid()) = 'SUB_ADMIN' AND get_user_branch(auth.uid()) = branch) OR
    (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid())
  );

-- LOAN APPLICATIONS Table: Similar logic to customers.
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Enable read access based on user role" ON public.loan_applications;
CREATE POLICY "Enable read access based on user role" ON public.loan_applications
  FOR SELECT USING (
    (get_user_role(auth.uid()) = 'ADMIN') OR
    (get_user_role(auth.uid()) = 'SUB_ADMIN' AND get_user_branch(auth.uid()) = branch) OR
    (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid())
  );

-- Ensure policies for insert/update/delete are also secure if they exist.
-- For now, these select policies fix the main data visibility issues.
