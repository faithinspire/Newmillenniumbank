/*
          # [Critical Fix] Correct Type Casting and Finalize RLS Policies
          This script resolves the "operator does not exist" error by correctly casting text values to their corresponding enum types (e.g., 'branch', 'user_role'). It also correctly implements the remaining Row Level Security (RLS) policies for the 'guarantors' and 'payments' tables, which will clear the outstanding security advisories. This is the definitive script to stabilize the database.

          ## Query Description: This operation is safe and non-destructive. It drops and recreates one database function and adds security policies. It does not touch any of your existing user or customer data.
          
          ## Metadata:
          - Schema-Category: ["Structural", "Safe"]
          - Impact-Level: ["Low"]
          - Requires-Backup: false
          - Reversible: true
          
          ## Structure Details:
          - Drops and recreates the `get_dashboard_stats` function.
          - Adds RLS policies to `guarantors` and `payments` tables.
          
          ## Security Implications:
          - RLS Status: [Enabled]
          - Policy Changes: [Yes]
          - Auth Requirements: [Policies are based on user roles and branch assignments]
          
          ## Performance Impact:
          - Indexes: [None]
          - Triggers: [None]
          - Estimated Impact: [Positive. The dashboard function is optimized for performance.]
*/

-- Drop the faulty function if it exists to ensure a clean slate.
DROP FUNCTION IF EXISTS public.get_dashboard_stats();

-- Recreate the dashboard statistics function with CORRECT type casting.
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE sql
SECURITY DEFINER
AS $$
  WITH user_details AS (
    SELECT
      id,
      get_user_role(auth.uid()) as role,
      get_user_branch(auth.uid()) as branch
    FROM auth.users
    WHERE id = auth.uid()
  ),
  admin_stats AS (
    SELECT
      (SELECT COUNT(*) FROM public.customers) as total_customers,
      (SELECT COUNT(*) FROM public.loan_applications WHERE status IN ('APPROVED', 'DISBURSED')) as active_loans,
      COALESCE((SELECT SUM(loan_amount) FROM public.loan_applications WHERE status = 'DISBURSED'), 0) as total_disbursed,
      (SELECT COUNT(*) FROM public.loan_applications WHERE status = 'PENDING') as pending_applications,
      json_build_object(
        'igando', json_build_object(
          'customers', (SELECT COUNT(*) FROM public.customers WHERE branch = 'IGANDO'::public.branch),
          'activeLoans', (SELECT COUNT(*) FROM public.loan_applications WHERE branch = 'IGANDO'::public.branch AND status IN ('APPROVED', 'DISBURSED')),
          'totalDisbursed', COALESCE((SELECT SUM(loan_amount) FROM public.loan_applications WHERE branch = 'IGANDO'::public.branch AND status = 'DISBURSED'), 0),
          'agents', (SELECT COUNT(*) FROM public.profiles WHERE role = 'AGENT'::public.user_role AND branch = 'IGANDO'::public.branch)
        ),
        'abuleEgba', json_build_object(
          'customers', (SELECT COUNT(*) FROM public.customers WHERE branch = 'ABULE_EGBA'::public.branch),
          'activeLoans', (SELECT COUNT(*) FROM public.loan_applications WHERE branch = 'ABULE_EGBA'::public.branch AND status IN ('APPROVED', 'DISBURSED')),
          'totalDisbursed', COALESCE((SELECT SUM(loan_amount) FROM public.loan_applications WHERE branch = 'ABULE_EGBA'::public.branch AND status = 'DISBURSED'), 0),
          'agents', (SELECT COUNT(*) FROM public.profiles WHERE role = 'AGENT'::public.user_role AND branch = 'ABULE_EGBA'::public.branch)
        )
      ) as branch_performance
    FROM user_details WHERE role = 'ADMIN'::public.user_role
  ),
  branch_stats AS (
    SELECT
      (SELECT COUNT(*) FROM public.customers WHERE branch = ud.branch) as total_customers,
      (SELECT COUNT(*) FROM public.loan_applications WHERE branch = ud.branch AND status IN ('APPROVED', 'DISBURSED')) as active_loans,
      COALESCE((SELECT SUM(loan_amount) FROM public.loan_applications WHERE branch = ud.branch AND status = 'DISBURSED'), 0) as total_disbursed,
      (SELECT COUNT(*) FROM public.loan_applications WHERE branch = ud.branch AND status = 'PENDING') as pending_applications
    FROM user_details ud WHERE ud.role IN ('SUB_ADMIN'::public.user_role, 'AGENT'::public.user_role)
  )
  SELECT 
    CASE
      WHEN (SELECT role FROM user_details) = 'ADMIN'::public.user_role THEN to_json(admin_stats)
      ELSE to_json(branch_stats)
    END
  FROM user_details;
$$;


-- Finalize RLS Policies to resolve security warnings

-- Policies for 'guarantors' table
DROP POLICY IF EXISTS "Allow full access for admins" ON public.guarantors;
CREATE POLICY "Allow full access for admins" ON public.guarantors
FOR ALL
TO authenticated
USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);

DROP POLICY IF EXISTS "Allow branch access for sub-admins and agents" ON public.guarantors;
CREATE POLICY "Allow branch access for sub-admins and agents" ON public.guarantors
FOR ALL
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.loan_applications l
    WHERE l.id = guarantors.loan_application_id
      AND l.branch = get_user_branch(auth.uid())
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.loan_applications l
    WHERE l.id = guarantors.loan_application_id
      AND l.branch = get_user_branch(auth.uid())
  )
);


-- Policies for 'payments' table
DROP POLICY IF EXISTS "Allow full access for admins" ON public.payments;
CREATE POLICY "Allow full access for admins" ON public.payments
FOR ALL
TO authenticated
USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);

DROP POLICY IF EXISTS "Allow branch access for sub-admins and agents" ON public.payments;
CREATE POLICY "Allow branch access for sub-admins and agents" ON public.payments
FOR ALL
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.loan_applications l
    WHERE l.id = payments.loan_id
      AND l.branch = get_user_branch(auth.uid())
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.loan_applications l
    WHERE l.id = payments.loan_id
      AND l.branch = get_user_branch(auth.uid())
  )
);
