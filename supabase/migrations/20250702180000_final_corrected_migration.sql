-- =================================================================
-- MIGRATION SCRIPT: FINAL CORRECTION FOR TYPE CASTING &amp; POLICIES
-- Fixes all known dependency and type-casting errors.
-- =================================================================

-- Drop dependent objects first to avoid errors
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP FUNCTION IF EXISTS public.handle_new_user();
DROP FUNCTION IF EXISTS public.get_dashboard_stats();

-- =================================================================
-- SECTION 1: CORE USER REGISTRATION FUNCTION
-- This function correctly creates a user profile upon sign-up.
-- =================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data-&gt;&gt;'name',
    new.email,
    new.raw_user_meta_data-&gt;&gt;'phone',
    (new.raw_user_meta_data-&gt;&gt;'role')::public.user_role,
    (new.raw_user_meta_data-&gt;&gt;'branch')::public.branch
  );
  RETURN new;
END;
$$;

-- Recreate the trigger to call the function
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- =================================================================
-- SECTION 2: DASHBOARD STATISTICS FUNCTION (CORRECTED)
-- This function efficiently fetches dashboard data.
-- FIX: Correctly casts text literals to their enum types.
-- =================================================================
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
AS $$
DECLARE
    result json;
    current_user_id uuid := auth.uid();
    user_role public.user_role;
    user_branch public.branch;
BEGIN
    -- Get current user's role and branch
    SELECT role, branch INTO user_role, user_branch FROM public.profiles WHERE id = current_user_id;

    WITH stats AS (
        SELECT
            -- Total Customers
            (SELECT COUNT(*) FROM public.customers
                WHERE
                    CASE
                        WHEN user_role = 'ADMIN'::public.user_role THEN TRUE
                        WHEN user_role = 'SUB_ADMIN'::public.user_role THEN branch = user_branch
                        WHEN user_role = 'AGENT'::public.user_role THEN agent_id = current_user_id
                        ELSE FALSE
                    END
            ) AS total_customers,

            -- Active Loans
            (SELECT COUNT(*) FROM public.loan_applications
                WHERE status = 'DISBURSED'::public.loan_status AND
                    CASE
                        WHEN user_role = 'ADMIN'::public.user_role THEN TRUE
                        WHEN user_role = 'SUB_ADMIN'::public.user_role THEN branch = user_branch
                        WHEN user_role = 'AGENT'::public.user_role THEN agent_id = current_user_id
                        ELSE FALSE
                    END
            ) AS active_loans,

            -- Total Disbursed Amount
            (SELECT COALESCE(SUM(loan_amount), 0) FROM public.loan_applications
                WHERE status = 'DISBURSED'::public.loan_status AND
                    CASE
                        WHEN user_role = 'ADMIN'::public.user_role THEN TRUE
                        WHEN user_role = 'SUB_ADMIN'::public.user_role THEN branch = user_branch
                        WHEN user_role = 'AGENT'::public.user_role THEN agent_id = current_user_id
                        ELSE FALSE
                    END
            ) AS total_disbursed,

            -- Pending Applications
            (SELECT COUNT(*) FROM public.loan_applications
                WHERE status = 'PENDING'::public.loan_status AND
                    CASE
                        WHEN user_role = 'ADMIN'::public.user_role THEN TRUE
                        WHEN user_role = 'SUB_ADMIN'::public.user_role THEN branch = user_branch
                        WHEN user_role = 'AGENT'::public.user_role THEN agent_id = current_user_id
                        ELSE FALSE
                    END
            ) AS pending_applications
    ),
    branch_perf AS (
        SELECT
            json_build_object(
                'igando', json_build_object(
                    'customers', (SELECT COUNT(*) FROM public.customers WHERE branch = 'IGANDO'::public.branch),
                    'agents', (SELECT COUNT(*) FROM public.profiles WHERE branch = 'IGANDO'::public.branch AND role = 'AGENT'::public.user_role),
                    'activeLoans', (SELECT COUNT(*) FROM public.loan_applications WHERE branch = 'IGANDO'::public.branch AND status = 'DISBURSED'::public.loan_status),
                    'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM public.loan_applications WHERE branch = 'IGANDO'::public.branch AND status = 'DISBURSED'::public.loan_status)
                ),
                'abuleEgba', json_build_object(
                    'customers', (SELECT COUNT(*) FROM public.customers WHERE branch = 'ABULE_EGBA'::public.branch),
                    'agents', (SELECT COUNT(*) FROM public.profiles WHERE branch = 'ABULE_EGBA'::public.branch AND role = 'AGENT'::public.user_role),
                    'activeLoans', (SELECT COUNT(*) FROM public.loan_applications WHERE branch = 'ABULE_EGBA'::public.branch AND status = 'DISBURSED'::public.loan_status),
                    'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM public.loan_applications WHERE branch = 'ABULE_EGBA'::public.branch AND status = 'DISBURSED'::public.loan_status)
                )
            ) as performance
    )
    SELECT
        json_build_object(
            'totalCustomers', s.total_customers,
            'activeLoans', s.active_loans,
            'totalDisbursed', s.total_disbursed,
            'pendingApplications', s.pending_applications,
            'branchPerformance', CASE WHEN user_role = 'ADMIN'::public.user_role THEN bp.performance ELSE NULL END
        )
    INTO result
    FROM stats s, branch_perf bp;

    RETURN result;
END;
$$;


-- =================================================================
-- SECTION 3: ROW LEVEL SECURITY POLICIES (CORRECTED)
-- These policies secure your data.
-- FIX: Correctly casts text literals to their enum types.
-- =================================================================

-- Helper function to get user role
CREATE OR REPLACE FUNCTION get_user_role(user_id uuid)
RETURNS public.user_role AS $$
  SELECT role FROM public.profiles WHERE id = user_id;
$$ LANGUAGE sql STABLE;

-- Helper function to get user branch
CREATE OR REPLACE FUNCTION get_user_branch(user_id uuid)
RETURNS public.branch AS $$
  SELECT branch FROM public.profiles WHERE id = user_id;
$$ LANGUAGE sql STABLE;

-- PROFILES TABLE RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow full access for admins" ON public.profiles;
DROP POLICY IF EXISTS "Allow sub-admins to view users in their branch" ON public.profiles;
DROP POLICY IF EXISTS "Allow agents to view their own profile" ON public.profiles;

CREATE POLICY "Allow full access for admins" ON public.profiles FOR SELECT
  USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Allow sub-admins to view users in their branch" ON public.profiles FOR SELECT
  USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Allow agents to view their own profile" ON public.profiles FOR SELECT
  USING (id = auth.uid());
CREATE POLICY "Allow users to update their own profile" ON public.profiles FOR UPDATE
  USING (id = auth.uid()) WITH CHECK (id = auth.uid());
CREATE POLICY "Allow admins to update any profile" ON public.profiles FOR UPDATE
  USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);


-- CUSTOMERS TABLE RLS
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow full access for admins" ON public.customers;
DROP POLICY IF EXISTS "Allow sub-admins to access customers in their branch" ON public.customers;
DROP POLICY IF EXISTS "Allow agents to access their own customers" ON public.customers;
DROP POLICY IF EXISTS "Allow agents to create customers" ON public.customers;

CREATE POLICY "Allow full access for admins" ON public.customers FOR ALL
  USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Allow sub-admins to access customers in their branch" ON public.customers FOR ALL
  USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Allow agents to access their own customers" ON public.customers FOR SELECT
  USING (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND agent_id = auth.uid());
CREATE POLICY "Allow agents to create customers" ON public.customers FOR INSERT
  WITH CHECK (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND agent_id = auth.uid() AND branch = get_user_branch(auth.uid()));


-- LOAN_APPLICATIONS TABLE RLS
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow full access for admins" ON public.loan_applications;
DROP POLICY IF EXISTS "Allow sub-admins to access loans in their branch" ON public.loan_applications;
DROP POLICY IF EXISTS "Allow agents to access their own loans" ON public.loan_applications;

CREATE POLICY "Allow full access for admins" ON public.loan_applications FOR ALL
  USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Allow sub-admins to access loans in their branch" ON public.loan_applications FOR ALL
  USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Allow agents to access their own loans" ON public.loan_applications FOR SELECT
  USING (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND agent_id = auth.uid());


-- GUARANTORS TABLE RLS
ALTER TABLE public.guarantors ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow access based on linked loan application" ON public.guarantors;
CREATE POLICY "Allow access based on linked loan application" ON public.guarantors FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.loan_applications la
      WHERE la.id = loan_application_id
    )
  );

-- PAYMENTS TABLE RLS
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow access based on linked loan application" ON public.payments;
CREATE POLICY "Allow access based on linked loan application" ON public.payments FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.loan_applications la
      WHERE la.id = loan_id
    )
  );
