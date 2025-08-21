/*
# [Fix] Auth, RLS, and Dashboard Functions
This migration script fixes a critical bug in the user registration flow, tightens security by refining Row-Level Security (RLS) policies, and adds database functions (RPC) for securely fetching role-specific dashboard statistics.

## Query Description:
- **User Registration Fix**: The `handle_new_user` function is updated to atomically create a user profile using metadata from the sign-up process. This resolves the "database error saving new user" by eliminating a race condition and an RLS permission issue.
- **Security Enhancement**: RLS policies for `customers` and `loan_applications` are now role-aware. Admins can see all data, Sub-Admins can see data for their branch, and Agents can only see data they own. This is a critical security update.
- **Dashboard Functions**: New RPC functions are created to aggregate dashboard statistics. This is more efficient and secure than performing complex queries on the client-side.

## Metadata:
- Schema-Category: ["Structural", "Security"]
- Impact-Level: ["High"]
- Requires-Backup: true
- Reversible: false

## Structure Details:
- **Functions Modified**: `public.handle_new_user`
- **Functions Added**: `public.get_dashboard_stats`
- **Policies Modified**: RLS policies on `customers`, `loan_applications` tables.

## Security Implications:
- RLS Status: Enabled
- Policy Changes: Yes. Policies are now much stricter and correctly enforce the business logic for data access based on user roles (ADMIN, SUB_ADMIN, AGENT).
- Auth Requirements: All operations are tied to `auth.uid()`.

## Performance Impact:
- Indexes: None added or removed.
- Triggers: The `on_auth_user_created` trigger logic is modified for correctness.
- Estimated Impact: Positive. RPC functions for stats will be more performant than client-side aggregations.
*/

-- Step 1: Drop the old user handler function
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Step 2: Create the new user handler function that reads from metadata
/*
  ## Function: handle_new_user
  Description: This trigger function automatically creates a user profile when a new user signs up in Supabase Auth. It now correctly populates the profile with data (name, phone, role, branch) passed during the sign-up process, ensuring an atomic and secure transaction.
*/
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, name, phone, role, branch)
  VALUES (
    new.id,
    new.email,
    new.raw_user_meta_data->>'name',
    new.raw_user_meta_data->>'phone',
    (new.raw_user_meta_data->>'role')::user_role,
    CASE
      WHEN (new.raw_user_meta_data->>'role')::user_role IN ('SUB_ADMIN', 'AGENT')
      THEN (new.raw_user_meta_data->>'branch')::branch
      ELSE NULL
    END
  );
  RETURN new;
END;
$$;

-- Re-link the trigger to the function (it might have been dropped with the function)
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- Step 3: Refine RLS Policies for enhanced security

-- Customers Table RLS
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow authenticated user to read customers" ON public.customers;
DROP POLICY IF EXISTS "Allow agents to create customers" ON public.customers;
DROP POLICY IF EXISTS "Enable full access for admin" ON public.customers;
DROP POLICY IF EXISTS "Sub-admins can manage customers in their branch" ON public.customers;
DROP POLICY IF EXISTS "Agents can manage their own customers" ON public.customers;


CREATE POLICY "Admins can see all customers"
  ON public.customers FOR SELECT
  USING (get_user_role(auth.uid()) = 'ADMIN');

CREATE POLICY "Sub-Admins can see customers in their branch"
  ON public.customers FOR SELECT
  USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = get_user_branch(auth.uid()));

CREATE POLICY "Agents can see their own customers"
  ON public.customers FOR SELECT
  USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

CREATE POLICY "Agents can insert new customers"
  ON public.customers FOR INSERT
  WITH CHECK (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid() AND branch = get_user_branch(auth.uid()));


-- Loan Applications Table RLS
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow authenticated users to read loan applications" ON public.loan_applications;
DROP POLICY IF EXISTS "Enable full access for admin" ON public.loan_applications;
DROP POLICY IF EXISTS "Sub-admins can manage loans in their branch" ON public.loan_applications;
DROP POLICY IF EXISTS "Agents can manage their own loans" ON public.loan_applications;


CREATE POLICY "Admins can see all loan applications"
  ON public.loan_applications FOR SELECT
  USING (get_user_role(auth.uid()) = 'ADMIN');

CREATE POLICY "Sub-Admins can see loan applications in their branch"
  ON public.loan_applications FOR SELECT
  USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = get_user_branch(auth.uid()));

CREATE POLICY "Agents can see their own loan applications"
  ON public.loan_applications FOR SELECT
  USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

-- NOTE: Insert/Update policies for loans will be added in a future step when the loan application page is built.

-- Step 4: Create RPC function for dashboard stats
/*
  ## Function: get_dashboard_stats
  Description: Securely calculates and returns dashboard statistics based on the calling user's role and branch.
  - ADMIN: Gets platform-wide statistics.
  - SUB_ADMIN: Gets statistics for their assigned branch.
  - AGENT: Gets statistics related to their own customers and loans.
*/
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  current_user_id uuid := auth.uid();
  current_user_role user_role := get_user_role(current_user_id);
  current_user_branch branch := get_user_branch(current_user_id);
  
  total_customers bigint;
  active_loans bigint;
  total_disbursed numeric;
  pending_applications bigint;
BEGIN
  IF current_user_role = 'ADMIN' THEN
    SELECT
      count(*),
      (SELECT count(*) FROM loan_applications WHERE status = 'DISBURSED'),
      coalesce(sum(loan_amount), 0)
    INTO
      total_customers,
      active_loans,
      total_disbursed
    FROM customers;
    
    SELECT count(*) INTO pending_applications FROM loan_applications WHERE status = 'PENDING';

  ELSIF current_user_role = 'SUB_ADMIN' THEN
    SELECT
      count(*),
      (SELECT count(*) FROM loan_applications WHERE status = 'DISBURSED' AND branch = current_user_branch),
      coalesce(sum(loan_amount), 0)
    INTO
      total_customers,
      active_loans,
      total_disbursed
    FROM customers WHERE branch = current_user_branch;

    SELECT count(*) INTO pending_applications FROM loan_applications WHERE status = 'PENDING' AND branch = current_user_branch;

  ELSIF current_user_role = 'AGENT' THEN
    SELECT
      count(*),
      (SELECT count(*) FROM loan_applications WHERE status = 'DISBURSED' AND agent_id = current_user_id),
      coalesce(sum(loan_amount), 0)
    INTO
      total_customers,
      active_loans,
      total_disbursed
    FROM customers WHERE agent_id = current_user_id;

    SELECT count(*) INTO pending_applications FROM loan_applications WHERE status = 'PENDING' AND agent_id = current_user_id;
  END IF;

  RETURN json_build_object(
    'totalCustomers', total_customers,
    'activeLoans', active_loans,
    'totalDisbursed', total_disbursed,
    'pendingApplications', pending_applications
  );
END;
$$;
