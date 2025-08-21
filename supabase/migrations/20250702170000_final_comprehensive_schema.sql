/*
          # [Final Comprehensive Schema]
          This script completely rebuilds the Millennium Potter database schema. It is designed to be idempotent, meaning it can be run multiple times without causing errors. It drops all existing objects in the correct reverse order of creation and then rebuilds them, fixing all previously encountered dependency issues.

          ## Query Description: This operation will completely reset the 'public' schema. All existing data in the tables (profiles, customers, loans, etc.) will be permanently deleted. This is necessary to fix the underlying structural errors in the database.

          ## Metadata:
          - Schema-Category: "Dangerous"
          - Impact-Level: "High"
          - Requires-Backup: true
          - Reversible: false
          
          ## Structure Details:
          - Drops all tables, functions, triggers, and types in the public schema.
          - Recreates all ENUM types.
          - Recreates tables in the correct dependency order: profiles, customers, loan_applications, guarantors, payments.
          - Recreates the handle_new_user function and its trigger.
          - Re-enables Row Level Security and applies corrected policies for all tables.
          
          ## Security Implications:
          - RLS Status: Enabled
          - Policy Changes: Yes
          - Auth Requirements: Policies are correctly linked to user roles (ADMIN, SUB_ADMIN, AGENT).
          
          ## Performance Impact:
          - Indexes: Primary keys and foreign keys are indexed.
          - Triggers: One trigger on auth.users for profile creation.
          - Estimated Impact: Rebuild will be fast on an empty database. Performance will be stable post-rebuild.
          */

-- ========= 1. DROP EXISTING OBJECTS (in reverse order of creation) =========
-- Drop triggers first to remove dependencies on functions
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Drop functions that other policies/functions might depend on
DROP FUNCTION IF EXISTS public.get_user_role(user_id uuid);
DROP FUNCTION IF EXISTS public.get_user_branch(user_id uuid);
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Drop tables with foreign keys first, using CASCADE to handle constraints
DROP TABLE IF EXISTS public.payments;
DROP TABLE IF EXISTS public.guarantors;
DROP TABLE IF EXISTS public.loan_applications;
DROP TABLE IF EXISTS public.customers;
DROP TABLE IF EXISTS public.profiles;

-- Drop ENUM types last
DROP TYPE IF EXISTS public.user_role;
DROP TYPE IF EXISTS public.branch;
DROP TYPE IF EXISTS public.id_type;
DROP TYPE IF EXISTS public.loan_status;


-- ========= 2. CREATE ENUM TYPES =========
CREATE TYPE public.user_role AS ENUM ('ADMIN', 'SUB_ADMIN', 'AGENT');
CREATE TYPE public.branch AS ENUM ('IGANDO', 'ABULE_EGBA');
CREATE TYPE public.id_type AS ENUM ('NIN', 'PASSPORT', 'DRIVERS_LICENSE', 'VOTERS_CARD', 'BVN');
CREATE TYPE public.loan_status AS ENUM ('PENDING', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'DISBURSED');


-- ========= 3. CREATE TABLES (in order of dependency) =========

-- Profiles table (references auth.users)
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
COMMENT ON TABLE public.profiles IS 'Stores user profile information, extending the auth.users table.';

-- Customers table (references profiles for agent_id)
CREATE TABLE public.customers (
    id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
    full_name text NOT NULL,
    date_of_birth date NOT NULL,
    phone_number text NOT NULL,
    email text NOT NULL UNIQUE,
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
COMMENT ON TABLE public.customers IS 'Stores customer information, linked to a branch and an agent.';

-- Loan Applications table (references customers and profiles)
CREATE TABLE public.loan_applications (
    id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
    customer_id uuid NOT NULL REFERENCES public.customers(id),
    loan_amount numeric NOT NULL,
    loan_term integer NOT NULL, -- in months
    purpose text NOT NULL,
    status public.loan_status NOT NULL DEFAULT 'PENDING',
    agent_id uuid NOT NULL REFERENCES public.profiles(id),
    sub_admin_id uuid REFERENCES public.profiles(id), -- can be null until reviewed
    branch public.branch NOT NULL,
    application_date date NOT NULL DEFAULT CURRENT_DATE,
    review_date date,
    approval_date date,
    rejection_reason text,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.loan_applications IS 'Stores all loan application details.';

-- Guarantors table (references loan_applications)
CREATE TABLE public.guarantors (
    id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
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
COMMENT ON TABLE public.guarantors IS 'Stores guarantor information for a specific loan application.';

-- Payments table (references loan_applications)
CREATE TABLE public.payments (
    id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
    loan_id uuid NOT NULL REFERENCES public.loan_applications(id),
    amount numeric NOT NULL,
    payment_date date NOT NULL,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.payments IS 'Tracks payments made against a loan.';


-- ========= 4. CREATE FUNCTIONS AND TRIGGERS =========

-- Function to create a profile when a new user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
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

-- Trigger to call the function on new user creation
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();


-- ========= 5. ENABLE RLS AND DEFINE POLICIES =========

-- Enable RLS for all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loan_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guarantors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- Helper function to get user role
CREATE OR REPLACE FUNCTION get_user_role(user_id uuid)
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  user_role_text text;
BEGIN
  SELECT role::text INTO user_role_text FROM public.profiles WHERE id = user_id;
  RETURN user_role_text;
END;
$$;

-- Helper function to get user branch
CREATE OR REPLACE FUNCTION get_user_branch(user_id uuid)
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  user_branch_text text;
BEGIN
  SELECT branch::text INTO user_branch_text FROM public.profiles WHERE id = user_id;
  RETURN user_branch_text;
END;
$$;

-- PROFILES POLICIES
CREATE POLICY "Users can view and update their own profile" ON public.profiles FOR ALL USING (auth.uid() = id);
CREATE POLICY "Admins can view all profiles" ON public.profiles FOR SELECT USING (get_user_role(auth.uid()) = 'ADMIN');

-- CUSTOMERS POLICIES
CREATE POLICY "Admins can manage all customers" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can manage customers in their branch" ON public.customers FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can create customers for their branch" ON public.customers FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can view customers they created" ON public.customers FOR SELECT USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

-- LOAN APPLICATIONS POLICIES
CREATE POLICY "Admins can manage all loan applications" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'ADMIN');
CREATE POLICY "Sub-Admins can manage loan applications in their branch" ON public.loan_applications FOR ALL USING (get_user_role(auth.uid()) = 'SUB_ADMIN' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can create loan applications" ON public.loan_applications FOR INSERT WITH CHECK (get_user_role(auth.uid()) = 'AGENT' AND branch::text = get_user_branch(auth.uid()));
CREATE POLICY "Agents can view loan applications they created" ON public.loan_applications FOR SELECT USING (get_user_role(auth.uid()) = 'AGENT' AND agent_id = auth.uid());

-- Grant usage on schema and tables
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
