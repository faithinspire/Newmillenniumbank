/*
          # [Final Security Policies and Optimizations]
          This script adds the final Row Level Security (RLS) policies to the 'guarantors' and 'payments' tables, resolving the 'RLS Enabled No Policy' security warnings. It also hardens existing database functions against potential search path vulnerabilities.

          ## Query Description: This operation is safe and will not affect existing data. It applies security rules to tables that were previously unprotected and makes database functions more secure. No backup is required.
          
          ## Metadata:
          - Schema-Category: "Safe"
          - Impact-Level: "Low"
          - Requires-Backup: false
          - Reversible: true
          
          ## Security Implications:
          - RLS Status: Enabled
          - Policy Changes: Yes (Policies added for 'guarantors' and 'payments')
          - Auth Requirements: Policies are dependent on the user's authenticated role.
          
          ## Performance Impact:
          - Indexes: None
          - Triggers: None
          - Estimated Impact: Negligible performance impact. Improves security.
*/

-- Harden functions by setting a secure search_path
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    result json;
    current_user_role public.user_role;
    current_user_branch public.branch;
    current_user_id uuid;
BEGIN
    -- Get current user's details
    SELECT role, branch, id INTO current_user_role, current_user_branch, current_user_id FROM public.profiles WHERE id = auth.uid();

    -- Build JSON based on user role
    IF current_user_role = 'ADMIN' THEN
        SELECT json_build_object(
            'totalCustomers', (SELECT COUNT(*) FROM customers),
            'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED'),
            'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED'),
            'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING'),
            'branchPerformance', (SELECT json_build_object(
                'igando', (SELECT json_build_object(
                    'customers', (SELECT COUNT(*) FROM customers WHERE branch = 'IGANDO'),
                    'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED' AND branch = 'IGANDO'),
                    'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED' AND branch = 'IGANDO'),
                    'agents', (SELECT COUNT(*) FROM profiles WHERE role = 'AGENT' AND branch = 'IGANDO')
                )),
                'abuleEgba', (SELECT json_build_object(
                    'customers', (SELECT COUNT(*) FROM customers WHERE branch = 'ABULE_EGBA'),
                    'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED' AND branch = 'ABULE_EGBA'),
                    'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED' AND branch = 'ABULE_EGBA'),
                    'agents', (SELECT COUNT(*) FROM profiles WHERE role = 'AGENT' AND branch = 'ABULE_EGBA')
                ))
            ))
        ) INTO result;
    ELSIF current_user_role = 'SUB_ADMIN' THEN
        SELECT json_build_object(
            'totalCustomers', (SELECT COUNT(*) FROM customers WHERE branch = current_user_branch),
            'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED' AND branch = current_user_branch),
            'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED' AND branch = current_user_branch),
            'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING' AND branch = current_user_branch)
        ) INTO result;
    ELSIF current_user_role = 'AGENT' THEN
        SELECT json_build_object(
            'totalCustomers', (SELECT COUNT(*) FROM customers WHERE agent_id = current_user_id),
            'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED' AND agent_id = current_user_id),
            'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED' AND agent_id = current_user_id),
            'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING' AND agent_id = current_user_id)
        ) INTO result;
    END IF;

    RETURN result;
END;
$$;

-- Add RLS policies for 'guarantors' table
ALTER TABLE public.guarantors ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow read access based on loan application branch"
ON public.guarantors
FOR SELECT
USING (
  (get_user_role(auth.uid()) = 'ADMIN') OR
  (get_user_role(auth.uid()) = 'SUB_ADMIN' AND get_user_branch(auth.uid()) = (SELECT branch FROM loan_applications WHERE id = loan_application_id)) OR
  (get_user_role(auth.uid()) = 'AGENT' AND auth.uid() = (SELECT agent_id FROM loan_applications WHERE id = loan_application_id))
);

CREATE POLICY "Allow insert access to agents for their loans"
ON public.guarantors
FOR INSERT
WITH CHECK (
  get_user_role(auth.uid()) = 'AGENT' AND auth.uid() = (SELECT agent_id FROM loan_applications WHERE id = loan_application_id)
);

-- Add RLS policies for 'payments' table
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow read access based on loan branch"
ON public.payments
FOR SELECT
USING (
  (get_user_role(auth.uid()) = 'ADMIN') OR
  (get_user_role(auth.uid()) = 'SUB_ADMIN' AND get_user_branch(auth.uid()) = (SELECT branch FROM loan_applications WHERE id = loan_id)) OR
  (get_user_role(auth.uid()) = 'AGENT' AND auth.uid() = (SELECT agent_id FROM loan_applications WHERE id = loan_id))
);

CREATE POLICY "Allow insert access to agents for their loans"
ON public.payments
FOR INSERT
WITH CHECK (
  get_user_role(auth.uid()) = 'AGENT' AND auth.uid() = (SELECT agent_id FROM loan_applications WHERE id = loan_id)
);
