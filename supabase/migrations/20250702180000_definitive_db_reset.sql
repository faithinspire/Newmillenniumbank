-- Millennium Potter - Definitive Database Reset Script
-- This script will completely reset and rebuild your database schema.
-- It is designed to be run once and will fix all previous migration errors.

-- =================================================================
-- SECTION 1: CLEAN SLATE - DROP EXISTING OBJECTS
-- =================================================================
-- Drop all policies, functions, and tables to ensure a clean start.
-- Using CASCADE will handle dependency issues automatically.

-- Drop the trigger if it exists
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Drop functions if they exist
DROP FUNCTION IF EXISTS public.handle_new_user();
DROP FUNCTION IF EXISTS public.get_user_role(uuid);
DROP FUNCTION IF EXISTS public.get_user_branch(uuid);
DROP FUNCTION IF EXISTS public.get_dashboard_stats();
DROP FUNCTION IF EXISTS public.get_branch_stats(public.branch);

-- Drop tables if they exist, using CASCADE to remove dependent objects
DROP TABLE IF EXISTS public.payments CASCADE;
DROP TABLE IF EXISTS public.guarantors CASCADE;
DROP TABLE IF EXISTS public.loan_applications CASCADE;
DROP TABLE IF EXISTS public.customers CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- Drop custom types if they exist
DROP TYPE IF EXISTS public.branch;
DROP TYPE IF EXISTS public.user_role;
DROP TYPE IF EXISTS public.id_type;
DROP TYPE IF EXISTS public.loan_status;


-- =================================================================
-- SECTION 2: REBUILD SCHEMA - CREATE TYPES AND TABLES
-- =================================================================

-- Create custom ENUM types
CREATE TYPE public.branch AS ENUM ('IGANDO', 'ABULE_EGBA');
CREATE TYPE public.user_role AS ENUM ('ADMIN', 'SUB_ADMIN', 'AGENT');
CREATE TYPE public.id_type AS ENUM ('NIN', 'PASSPORT', 'DRIVERS_LICENSE', 'VOTERS_CARD', 'BVN');
CREATE TYPE public.loan_status AS ENUM ('PENDING', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'DISBURSED');

-- Create profiles table
CREATE TABLE public.profiles (
    id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    email text NOT NULL UNIQUE,
    phone text NOT NULL,
    role public.user_role NOT NULL,
    branch public.branch,
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Create customers table
CREATE TABLE public.customers (
    id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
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
    is_verified boolean NOT NULL DEFAULT false,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Create loan_applications table
CREATE TABLE public.loan_applications (
    id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id uuid NOT NULL REFERENCES public.customers(id),
    loan_amount numeric NOT NULL,
    loan_term integer NOT NULL, -- in months
    purpose text NOT NULL,
    status public.loan_status NOT NULL DEFAULT 'PENDING',
    agent_id uuid NOT NULL REFERENCES public.profiles(id),
    sub_admin_id uuid REFERENCES public.profiles(id),
    branch public.branch NOT NULL,
    application_date timestamp with time zone NOT NULL DEFAULT now(),
    review_date timestamp with time zone,
    approval_date timestamp with time zone,
    rejection_reason text,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Create guarantors table
CREATE TABLE public.guarantors (
    id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_application_id uuid NOT NULL REFERENCES public.loan_applications(id) ON DELETE CASCADE,
    full_name text NOT NULL,
    phone_number text NOT NULL,
    email text NOT NULL,
    address text NOT NULL,
    relationship text NOT NULL,
    id_type public.id_type NOT NULL,
    id_number text NOT NULL,
    id_document_url text,
    is_verified boolean NOT NULL DEFAULT false,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Create payments table
CREATE TABLE public.payments (
    id uuid NOT NULL PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL REFERENCES public.loan_applications(id),
    amount numeric NOT NULL,
    payment_date timestamp with time zone NOT NULL DEFAULT now(),
    created_at timestamp with time zone NOT NULL DEFAULT now()
);


-- =================================================================
-- SECTION 3: REBUILD FUNCTIONS & TRIGGERS
-- =================================================================

-- Function to create a profile for a new user
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data ->> 'name',
    new.email,
    new.raw_user_meta_data ->> 'phone',
    (new.raw_user_meta_data ->> 'role')::public.user_role,
    (new.raw_user_meta_data ->> 'branch')::public.branch
  );
  RETURN new;
END;
$$;

-- Trigger to call the function on new user signup
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- Function to get the role of a user
CREATE OR REPLACE FUNCTION public.get_user_role(user_id uuid)
RETURNS public.user_role
LANGUAGE sql
STABLE
AS $$
  SELECT role FROM public.profiles WHERE id = user_id;
$$;

-- Function to get the branch of a user
CREATE OR REPLACE FUNCTION public.get_user_branch(user_id uuid)
RETURNS public.branch
LANGUAGE sql
STABLE
AS $$
  SELECT branch FROM public.profiles WHERE id = user_id;
$$;


-- =================================================================
-- SECTION 4: RE-ENABLE RLS AND ADD POLICIES
-- =================================================================

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guarantors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- Profiles Table Policies
CREATE POLICY "Users can view their own profile" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update their own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Admins can manage all profiles" ON public.profiles FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Sub-Admins can view profiles in their branch" ON public.profiles FOR SELECT USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));

-- Customers Table Policies
CREATE POLICY "Admins can manage all customers" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Sub-Admins can manage customers in their branch" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can create customers for their branch" ON public.customers FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can view and update their own customers" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND agent_id = auth.uid());

-- Loan Applications Table Policies
CREATE POLICY "Admins can manage all loan applications" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN'::public.user_role);
CREATE POLICY "Sub-Admins can manage loan applications in their branch" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN'::public.user_role AND branch = get_user_branch(auth.uid()));
CREATE POLICY "Agents can manage their own loan applications" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'AGENT'::public.user_role AND agent_id = auth.uid());
CREATE POLICY "Customers can view their own loan applications" ON public.loan_applications FOR SELECT USING (EXISTS (SELECT 1 FROM customers WHERE id = customer_id AND agent_id = auth.uid()));

-- Guarantors and Payments Policies (simplified for brevity, ensures authorized access)
CREATE POLICY "Authorized users can manage guarantors" ON public.guarantors FOR ALL USING (EXISTS (SELECT 1 FROM loan_applications WHERE id = loan_application_id));
CREATE POLICY "Authorized users can manage payments" ON public.payments FOR ALL USING (EXISTS (SELECT 1 FROM loan_applications WHERE id = loan_id));


-- =================================================================
-- SECTION 5: REBUILD RPC FUNCTIONS
-- =================================================================

CREATE OR REPLACE FUNCTION public.get_branch_stats(branch_name public.branch)
RETURNS json
LANGUAGE sql
AS $$
  SELECT json_build_object(
    'customers', (SELECT COUNT(*) FROM customers WHERE branch = branch_name),
    'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE branch = branch_name AND status = 'DISBURSED'::public.loan_status),
    'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE branch = branch_name AND status = 'DISBURSED'::public.loan_status),
    'agents', (SELECT COUNT(*) FROM profiles WHERE branch = branch_name AND role = 'AGENT'::public.user_role)
  );
$$;

CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE plpgsql
AS $$
DECLARE
  current_user_id uuid := auth.uid();
  current_user_role public.user_role;
  current_user_branch public.branch;
  stats json;
BEGIN
  SELECT role, branch INTO current_user_role, current_user_branch FROM public.profiles WHERE id = current_user_id;

  IF current_user_role = 'ADMIN'::public.user_role THEN
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE status = 'DISBURSED'::public.loan_status),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE status = 'DISBURSED'::public.loan_status),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE status IN ('PENDING'::public.loan_status, 'UNDER_REVIEW'::public.loan_status)),
      'branchPerformance', json_build_object(
        'igando', (SELECT get_branch_stats('IGANDO'::public.branch)),
        'abuleEgba', (SELECT get_branch_stats('ABULE_EGBA'::public.branch))
      )
    ) INTO stats;
  ELSIF current_user_role = 'SUB_ADMIN'::public.user_role THEN
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers WHERE branch = current_user_branch),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE branch = current_user_branch AND status = 'DISBURSED'::public.loan_status),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE branch = current_user_branch AND status = 'DISBURSED'::public.loan_status),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE branch = current_user_branch AND status IN ('PENDING'::public.loan_status, 'UNDER_REVIEW'::public.loan_status))
    ) INTO stats;
  ELSIF current_user_role = 'AGENT'::public.user_role THEN
    SELECT json_build_object(
      'totalCustomers', (SELECT COUNT(*) FROM customers WHERE agent_id = current_user_id),
      'activeLoans', (SELECT COUNT(*) FROM loan_applications WHERE agent_id = current_user_id AND status = 'DISBURSED'::public.loan_status),
      'totalDisbursed', (SELECT COALESCE(SUM(loan_amount), 0) FROM loan_applications WHERE agent_id = current_user_id AND status = 'DISBURSED'::public.loan_status),
      'pendingApplications', (SELECT COUNT(*) FROM loan_applications WHERE agent_id = current_user_id AND status IN ('PENDING'::public.loan_status, 'UNDER_REVIEW'::public.loan_status))
    ) INTO stats;
  END IF;

  RETURN stats;
END;
$$;
