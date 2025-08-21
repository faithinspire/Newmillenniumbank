-- Set a search path to resolve the security warning
SET search_path = 'public';

-- 1. Drop the old function and trigger if they exist to ensure a clean slate
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP FUNCTION IF EXISTS public.handle_new_user();

-- 2. Create the function to insert a new user into the profiles table.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Use the metadata from the signup process to create a profile
  INSERT INTO public.profiles (id, name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data->>'name',
    new.email,
    new.raw_user_meta_data->>'phone',
    (new.raw_user_meta_data->>'role')::user_role,
    (new.raw_user_meta_data->>'branch')::branch
  );
  RETURN new;
END;
$$;

-- 3. Create the trigger to call the function when a new user signs up
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 4. Utility function to get a user's role
CREATE OR REPLACE FUNCTION get_user_role(user_id uuid)
RETURNS text AS $$
  SELECT role::text FROM public.profiles WHERE id = user_id;
$$ LANGUAGE sql STABLE;

-- 5. Utility function to get a user's branch
CREATE OR REPLACE FUNCTION get_user_branch(user_id uuid)
RETURNS text AS $$
  SELECT branch::text FROM public.profiles WHERE id = user_id;
$$ LANGUAGE sql STABLE;


-- 6. ======== ROW LEVEL SECURITY (RLS) POLICIES ========
-- These policies are critical for security and resolve the "RLS Enabled No Policy" advisory.

-- PROFILES TABLE
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view their own profile." ON public.profiles;
DROP POLICY IF EXISTS "Admins can view all profiles." ON public.profiles;
DROP POLICY IF EXISTS "Sub-admins can view profiles in their branch." ON public.profiles;

CREATE POLICY "Users can view their own profile." ON public.profiles
  FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Admins can view all profiles." ON public.profiles
  FOR SELECT USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-admins can view profiles in their branch." ON public.profiles
  FOR SELECT USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Users can update their own profile." ON public.profiles
  FOR UPDATE USING (auth.uid() = id);


-- CUSTOMERS TABLE
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins can manage all customers." ON public.customers;
DROP POLICY IF EXISTS "Sub-admins can manage customers in their branch." ON public.customers;
DROP POLICY IF EXISTS "Agents can manage their own customers." ON public.customers;
DROP POLICY IF EXISTS "Agents can create customers." ON public.customers;

CREATE POLICY "Admins can manage all customers." ON public.customers
  FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-admins can manage customers in their branch." ON public.customers
  FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can manage their own customers." ON public.customers
  FOR ALL USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());
CREATE POLICY "Agents can create customers." ON public.customers
  FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());


-- LOAN APPLICATIONS TABLE
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins can manage all loan applications." ON public.loan_applications;
DROP POLICY IF EXISTS "Sub-admins can manage loan applications in their branch." ON public.loan_applications;
DROP POLICY IF EXISTS "Agents can manage loan applications for their customers." ON public.loan_applications;

CREATE POLICY "Admins can manage all loan applications." ON public.loan_applications
  FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-admins can manage loan applications in their branch." ON public.loan_applications
  FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can manage loan applications for their customers." ON public.loan_applications
  FOR ALL USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());


-- 7. ======== DASHBOARD RPC FUNCTION ========
-- This function fetches all dashboard stats in a single, performant call.

CREATE OR REPLACE FUNCTION get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
AS $$
DECLARE
  current_user_id uuid := auth.uid();
  current_user_role text := get_user_role(current_user_id);
  current_user_branch text := get_user_branch(current_user_id);
  result json;
BEGIN
  -- Admins see global stats
  IF current_user_role = 'ADMIN' THEN
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED'),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED'),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING')
    ) INTO result;
  -- Sub-admins and Agents see branch-specific stats
  ELSE
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers WHERE branch::text = current_user_branch),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED' AND branch::text = current_user_branch),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED' AND branch::text = current_user_branch),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING' AND branch::text = current_user_branch)
    ) INTO result;
  END IF;
  
  RETURN result;
END;
$$;
