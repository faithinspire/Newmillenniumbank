/*
          # [Initial Schema Setup]
          This script sets up the core database structure for the Millennium Potter application, including user profiles, customers, and necessary security policies.

          ## Query Description: This operation is foundational and sets up the entire database schema. It creates new tables, types, functions, and Row Level Security (RLS) policies. It is designed to be run on a new or empty Supabase project. There is no risk to existing data if the project is new.

          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "High"
          - Requires-Backup: false
          - Reversible: false

          ## Structure Details:
          - **Types**: `user_role`, `branch_name`, `id_type`
          - **Tables**: `profiles`, `customers`
          - **Functions**: `handle_new_user()` to create a profile on user signup.
          - **Triggers**: A trigger on `auth.users` to call `handle_new_user`.
          - **Storage**: A bucket named `id_documents`.
          - **RLS Policies**: Enabled for `profiles` and `customers` to ensure data security.

          ## Security Implications:
          - RLS Status: Enabled on all primary tables.
          - Policy Changes: Yes, new policies are created.
          - Auth Requirements: Policies are based on the authenticated user's role and ID.

          ## Performance Impact:
          - Indexes: Primary keys are automatically indexed.
          - Triggers: One trigger is added to the `auth.users` table.
          - Estimated Impact: Low performance impact, standard setup for a multi-tenant application.
          */

-- 1. Create Custom Types
CREATE TYPE public.user_role AS ENUM ('ADMIN', 'SUB_ADMIN', 'AGENT');
CREATE TYPE public.branch_name AS ENUM ('IGANDO', 'ABULE_EGBA');
CREATE TYPE public.id_type AS ENUM ('NIN', 'PASSPORT', 'DRIVERS_LICENSE', 'VOTERS_CARD', 'BVN');

-- 2. Create Profiles Table
-- This table stores user-specific information and is linked to the auth.users table.
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    phone TEXT,
    role public.user_role NOT NULL,
    branch public.branch_name,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
COMMENT ON TABLE public.profiles IS 'Stores public profile information for each user.';

-- 3. Create Customers Table
-- This table stores information about the microfinance customers.
CREATE TABLE public.customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name TEXT NOT NULL,
    date_of_birth DATE NOT NULL,
    phone_number TEXT NOT NULL,
    email TEXT,
    address TEXT NOT NULL,
    occupation TEXT NOT NULL,
    monthly_income NUMERIC NOT NULL,
    bank_account_details TEXT NOT NULL,
    id_type public.id_type NOT NULL,
    id_number TEXT NOT NULL,
    id_document_url TEXT,
    branch public.branch_name NOT NULL,
    agent_id UUID NOT NULL REFERENCES public.profiles(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    is_verified BOOLEAN DEFAULT FALSE
);
COMMENT ON TABLE public.customers IS 'Stores information about registered microfinance customers.';

-- 4. Set up Row Level Security (RLS)
-- Enable RLS for all relevant tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;

-- RLS Policies for Profiles
CREATE POLICY "Users can view their own profile"
ON public.profiles FOR SELECT
USING (auth.uid() = id);

CREATE POLICY "Users can update their own profile"
ON public.profiles FOR UPDATE
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- RLS Policies for Customers
CREATE POLICY "Admins can view all customers"
ON public.customers FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'ADMIN'
);

CREATE POLICY "Sub-Admins can view customers in their branch"
ON public.customers FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'SUB_ADMIN' AND
  branch = (SELECT branch FROM public.profiles WHERE id = auth.uid())
);

CREATE POLICY "Agents can view their own customers"
ON public.customers FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'AGENT' AND
  agent_id = auth.uid()
);

CREATE POLICY "Agents can insert new customers"
ON public.customers FOR INSERT
TO authenticated
WITH CHECK (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'AGENT' AND
  agent_id = auth.uid()
);

-- 5. Create Function to Handle New User Signup
-- This function automatically creates a profile entry when a new user signs up.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, email, phone, role, branch)
  VALUES (
    new.id,
    new.raw_user_meta_data->>'full_name',
    new.email,
    new.phone,
    (new.raw_user_meta_data->>'role')::public.user_role,
    (new.raw_user_meta_data->>'branch')::public.branch_name
  );
  RETURN new;
END;
$$;

-- 6. Create Trigger to Call the Function
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- 7. Create Storage Bucket for ID Documents
INSERT INTO storage.buckets (id, name, public)
VALUES ('id_documents', 'id_documents', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Allow authenticated users to upload ID documents"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'id_documents');

CREATE POLICY "Allow users to view their own documents"
ON storage.objects FOR SELECT
TO authenticated
USING (
  bucket_id = 'id_documents' AND
  (select auth.uid())::text = (storage.foldername(name))[1]
);
