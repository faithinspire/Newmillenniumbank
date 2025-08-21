-- ====================================================================================
-- MILLENNIUM POTTER - DEFINITIVE SCHEMA RESET
-- This script will COMPLETELY reset and rebuild the application's database schema.
-- It is designed to be run once to fix all previous migration errors.
-- It safely drops all objects in the correct order and recreates them from scratch.
-- ====================================================================================

BEGIN;

-- STEP 1: DROP ALL EXISTING OBJECTS (in reverse order of dependency)
-- This section cleans up the broken state from previous failed migrations.

-- Drop triggers first
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Drop policies that depend on functions
-- We drop all policies from all tables to be safe
DO $$
DECLARE
    policy_record RECORD;
BEGIN
    FOR policy_record IN (SELECT policyname, tablename FROM pg_policies WHERE schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || policy_record.policyname || '" ON public."' || policy_record.tablename || '";';
    END LOOP;
END $$;

-- Drop functions
DROP FUNCTION IF EXISTS public.handle_new_user();
DROP FUNCTION IF EXISTS public.get_user_role(uuid);
DROP FUNCTION IF EXISTS public.get_user_branch(uuid);
DROP FUNCTION IF EXISTS public.get_dashboard_stats();

-- Drop tables
DROP TABLE IF EXISTS public.payments;
DROP TABLE IF EXISTS public.guarantors;
DROP TABLE IF EXISTS public.loan_applications;
DROP TABLE IF EXISTS public.customers;
DROP TABLE IF EXISTS public.profiles;

-- Drop enums (custom types)
DROP TYPE IF EXISTS public.user_role;
DROP TYPE IF EXISTS public.branch;
DROP TYPE IF EXISTS public.id_type;
DROP TYPE IF EXISTS public.loan_status;


-- STEP 2: CREATE EVERYTHING FROM SCRATCH (in the correct order)

-- Create Enums
CREATE TYPE public.user_role AS ENUM ('ADMIN', 'SUB_ADMIN', 'AGENT');
CREATE TYPE public.branch AS ENUM ('IGANDO', 'ABULE_EGBA');
CREATE TYPE public.id_type AS ENUM ('NIN', 'PASSPORT', 'DRIVERS_LICENSE', 'VOTERS_CARD', 'BVN');
CREATE TYPE public.loan_status AS ENUM ('PENDING', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'DISBURSED');

-- Create Tables
CREATE TABLE public.profiles (
    id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    email text NOT NULL UNIQUE,
    phone text NOT NULL,
    role public.user_role NOT NULL,
    branch public.branch,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.customers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name text NOT NULL,
    date_of_birth date NOT NULL,
    phone_number text NOT NULL,
    email text NOT NULL,
    address text NOT NULL,
    occupation text NOT NULL,
    monthly_income numeric NOT NULL,
    bank_account_details text NOT NULL,
    id_type public.id_type NOT NULL,
    id_number text NOT NULL,
    id_document_url text,
    branch public.branch NOT NULL,
    agent_id uuid NOT NULL REFERENCES public.profiles(id),
    is_verified boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.loan_applications (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id uuid NOT NULL REFERENCES public.customers(id),
    loan_amount numeric NOT NULL,
    loan_term integer NOT NULL, -- in months
    purpose text NOT NULL,
    status public.loan_status DEFAULT 'PENDING' NOT NULL,
    agent_id uuid NOT NULL REFERENCES public.profiles(id),
    sub_admin_id uuid REFERENCES public.profiles(id),
    branch public.branch NOT NULL,
    application_date timestamp with time zone DEFAULT now() NOT NULL,
    review_date timestamp with time zone,
    approval_date timestamp with time zone,
    rejection_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.guarantors (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_application_id uuid NOT NULL REFERENCES public.loan_applications(id) ON DELETE CASCADE,
    full_name text NOT NULL,
    phone_number text NOT NULL,
    email text NOT NULL,
    address text NOT NULL,
    relationship text NOT NULL,
    id_type public.id_type NOT NULL,
    id_number text NOT NULL,
    id_document_url text,
    is_verified boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.payments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL REFERENCES public.loan_applications(id),
    amount numeric NOT NULL,
    payment_date timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


-- Create Functions
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data->>'name',
    new.email,
    new.raw_user_meta_data->>'phone',
    (new.raw_user_meta_data->>'role')::public.user_role,
    CASE
      WHEN (new.raw_user_meta_data->>'role')::public.user_role = 'ADMIN' THEN NULL
      ELSE (new.raw_user_meta_data->>'branch')::public.branch
    END
  );
  RETURN new;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_user_role(user_id uuid)
RETURNS public.user_role
LANGUAGE sql
SECURITY DEFINER SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE id = user_id;
$$;

CREATE OR REPLACE FUNCTION public.get_user_branch(user_id uuid)
RETURNS public.branch
LANGUAGE sql
SECURITY DEFINER SET search_path = public
AS $$
  SELECT branch FROM public.profiles WHERE id = user_id;
$$;

CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  current_user_id uuid := auth.uid();
  current_user_role public.user_role := get_user_role(current_user_id);
  current_user_branch public.branch := get_user_branch(current_user_id);
  result json;
BEGIN
  IF current_user_role = 'ADMIN' THEN
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED'),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED'),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status = 'PENDING'),
      'branchPerformance', json_build_object(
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
      )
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


-- Create Trigger
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();


-- STEP 3: ENABLE RLS AND CREATE POLICIES

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guarantors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- Policies for `profiles` table
CREATE POLICY "Users can view their own profile" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Admins can view all profiles" ON public.profiles FOR SELECT USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can view profiles in their branch" ON public.profiles FOR SELECT USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Admins can update any profile" ON public.profiles FOR UPDATE USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can update agents in their branch" ON public.profiles FOR UPDATE USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND role = 'AGENT' AND branch = get_user_branch(auth.uid()));

-- Policies for `customers` table
CREATE POLICY "Admins can manage all customers" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can manage customers in their branch" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can create customers for their branch" ON public.customers FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT' AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can view customers they created" ON public.customers FOR SELECT USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

-- Policies for `loan_applications` table
CREATE POLICY "Admins can manage all loan applications" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can manage loan applications in their branch" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can create loan applications" ON public.loan_applications FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT');
CREATE POLICY "Agents can view loan applications they created" ON public.loan_applications FOR SELECT USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

-- Policies for `guarantors` and `payments` (simple ownership)
CREATE POLICY "Allow full access based on linked loan application" ON public.guarantors FOR ALL USING (
  (SELECT get_user_role(auth.uid())) IN ('ADMIN', 'SUB_ADMIN') OR 
  (
    (SELECT get_user_role(auth.uid())) = 'AGENT' AND 
    loan_application_id IN (SELECT id FROM loan_applications WHERE agent_id = auth.uid())
  )
);

CREATE POLICY "Allow full access based on linked loan" ON public.payments FOR ALL USING (
  (SELECT get_user_role(auth.uid())) IN ('ADMIN', 'SUB_ADMIN') OR 
  (
    (SELECT get_user_role(auth.uid())) = 'AGENT' AND 
    loan_id IN (SELECT id FROM loan_applications WHERE agent_id = auth.uid())
  )
);


COMMIT;
