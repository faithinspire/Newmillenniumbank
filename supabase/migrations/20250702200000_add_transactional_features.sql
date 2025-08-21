/*
  # [Feature] Add Transactional Loan & Repayment Features
  This migration introduces core transactional capabilities to the platform, including loan approval/rejection workflows, disbursement tracking, and daily repayment logging. It also adds performance-optimized functions for dashboard reporting.

  ## Query Description:
  This operation adds new tables and functions to support the application's core business logic. It is a structural change and is designed to be non-destructive to existing data in your `profiles`, `customers`, and `loan_applications` tables.

  ## Metadata:
  - Schema-Category: "Structural"
  - Impact-Level: "Medium"
  - Requires-Backup: false
  - Reversible: true (with a corresponding down-migration script)

  ## Structure Details:
  - **New Tables:**
    - `daily_repayments`: To track daily payments collected by agents.
    - `disbursements`: To create an audit log of loans disbursed by admins.
  - **New Functions (RPC):**
    - `approve_loan`: Securely updates a loan's status to 'APPROVED'.
    - `reject_loan`: Securely updates a loan's status to 'REJECTED' with a reason.
    - `disburse_loan`: Securely updates a loan's status to 'DISBURSED' and logs the disbursement.
    - `get_users_with_stats`: Efficiently fetches users along with their total customer count.
  - **Security Policies:** New RLS policies will be added for the new tables to ensure data is only accessible by authorized roles.
*/

-- Step 1: Create the new tables

CREATE TABLE IF NOT EXISTS public.daily_repayments (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    loan_id uuid NOT NULL REFERENCES public.loan_applications(id),
    customer_id uuid NOT NULL REFERENCES public.customers(id),
    agent_id uuid NOT NULL REFERENCES public.profiles(id),
    payment_date date NOT NULL,
    amount_paid numeric(10, 2) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT unique_daily_payment UNIQUE (loan_id, payment_date)
);
COMMENT ON TABLE public.daily_repayments IS 'Tracks daily loan repayments collected by agents.';

CREATE TABLE IF NOT EXISTS public.disbursements (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    loan_id uuid NOT NULL REFERENCES public.loan_applications(id) UNIQUE,
    disbursed_by_admin_id uuid NOT NULL REFERENCES public.profiles(id),
    disbursed_to_agent_id uuid NOT NULL REFERENCES public.profiles(id),
    amount numeric(10, 2) NOT NULL,
    disbursement_date timestamp with time zone DEFAULT now() NOT NULL
);
COMMENT ON TABLE public.disbursements IS 'Audit trail for loan disbursements from admins to agents.';


-- Step 2: Enable RLS on the new tables
ALTER TABLE public.daily_repayments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.disbursements ENABLE ROW LEVEL SECURITY;


-- Step 3: Create RLS policies for the new tables

-- Daily Repayments Policies
CREATE POLICY "Agents can manage repayments for their customers"
ON public.daily_repayments FOR ALL
USING (agent_id = auth.uid());

CREATE POLICY "Sub-Admins can view repayments in their branch"
ON public.daily_repayments FOR SELECT
USING (
  (get_user_branch(auth.uid()) = (SELECT branch FROM public.loan_applications WHERE id = loan_id))
  AND
  (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role)
);

CREATE POLICY "Admins can view all repayments"
ON public.daily_repayments FOR SELECT
USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);


-- Disbursements Policies
CREATE POLICY "Admins can manage all disbursements"
ON public.disbursements FOR ALL
USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);

CREATE POLICY "Sub-Admins can view disbursements in their branch"
ON public.disbursements FOR SELECT
USING (
  (get_user_branch(auth.uid()) = (SELECT branch FROM public.loan_applications WHERE id = loan_id))
  AND
  (get_user_role(auth.uid()) IN ('SUB_ADMIN'::public.user_role, 'ADMIN'::public.user_role))
);

CREATE POLICY "Agents can view disbursements for their loans"
ON public.disbursements FOR SELECT
USING (disbursed_to_agent_id = auth.uid());


-- Step 4: Create secure RPC functions for loan lifecycle management

-- Function to approve a loan
CREATE OR REPLACE FUNCTION approve_loan(p_loan_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_approver_role public.user_role;
  v_approver_branch public.branch;
  v_loan_branch public.branch;
BEGIN
  -- Check user's role and branch
  v_approver_role := get_user_role(auth.uid());
  v_approver_branch := get_user_branch(auth.uid());
  
  SELECT branch INTO v_loan_branch FROM public.loan_applications WHERE id = p_loan_id;

  -- Ensure the user is an Admin or a Sub-Admin of the correct branch
  IF v_approver_role = 'ADMIN'::public.user_role OR (v_approver_role = 'SUB_ADMIN'::public.user_role AND v_approver_branch = v_loan_branch) THEN
    UPDATE public.loan_applications
    SET 
      status = 'APPROVED',
      review_date = now(),
      approval_date = now(),
      sub_admin_id = auth.uid()
    WHERE id = p_loan_id AND status = 'PENDING';
  ELSE
    RAISE EXCEPTION 'User does not have permission to approve this loan.';
  END IF;
END;
$$;

-- Function to reject a loan
CREATE OR REPLACE FUNCTION reject_loan(p_loan_id uuid, p_reason text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_rejector_role public.user_role;
  v_rejector_branch public.branch;
  v_loan_branch public.branch;
BEGIN
  v_rejector_role := get_user_role(auth.uid());
  v_rejector_branch := get_user_branch(auth.uid());

  SELECT branch INTO v_loan_branch FROM public.loan_applications WHERE id = p_loan_id;

  IF v_rejector_role = 'ADMIN'::public.user_role OR (v_rejector_role = 'SUB_ADMIN'::public.user_role AND v_rejector_branch = v_loan_branch) THEN
    UPDATE public.loan_applications
    SET 
      status = 'REJECTED',
      review_date = now(),
      rejection_reason = p_reason,
      sub_admin_id = auth.uid()
    WHERE id = p_loan_id AND status = 'PENDING';
  ELSE
    RAISE EXCEPTION 'User does not have permission to reject this loan.';
  END IF;
END;
$$;

-- Function to disburse a loan
CREATE OR REPLACE FUNCTION disburse_loan(p_loan_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_loan_details record;
BEGIN
  -- Only Admins can disburse loans
  IF get_user_role(auth.uid()) != 'ADMIN'::public.user_role THEN
    RAISE EXCEPTION 'Only Admins can disburse loans.';
  END IF;

  -- Get loan details
  SELECT loan_amount, agent_id INTO v_loan_details FROM public.loan_applications WHERE id = p_loan_id;

  -- Update loan status
  UPDATE public.loan_applications
  SET status = 'DISBURSED'
  WHERE id = p_loan_id AND status = 'APPROVED';

  -- Insert into disbursements audit trail
  INSERT INTO public.disbursements (loan_id, disbursed_by_admin_id, disbursed_to_agent_id, amount)
  VALUES (p_loan_id, auth.uid(), v_loan_details.agent_id, v_loan_details.loan_amount);
END;
$$;


-- Step 5: Create a performant function to get users with their customer counts
CREATE OR REPLACE FUNCTION get_users_with_stats()
RETURNS TABLE (
  id uuid,
  name text,
  email text,
  phone text,
  role public.user_role,
  branch public.branch,
  created_at timestamptz,
  is_active boolean,
  customer_count bigint
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  SELECT
    p.id,
    p.name,
    p.email,
    p.phone,
    p.role,
    p.branch,
    p.created_at,
    p.is_active,
    (SELECT count(*) FROM public.customers c WHERE c.agent_id = p.id) as customer_count
  FROM
    public.profiles p;
END;
$$;
