export type UserRole = 'ADMIN' | 'SUB_ADMIN' | 'AGENT';
export type Branch = 'IGANDO' | 'ABULE_EGBA';

export interface Profile {
  id: string;
  name: string;
  email: string;
  phone: string;
  role: UserRole;
  branch?: Branch;
  created_at: string;
  is_active: boolean;
}

export interface UserWithStats extends Profile {
  customer_count: number;
}

export interface Customer {
  id: string;
  full_name: string;
  date_of_birth: string;
  phone_number: string;
  email: string;
  address: string;
  occupation: string;
  monthly_income: number;
  bank_account_details: string;
  id_type: 'NIN' | 'PASSPORT' | 'DRIVERS_LICENSE' | 'VOTERS_CARD' | 'BVN';
  id_number: string;
  id_document_url?: string;
  branch: Branch;
  agent_id: string;
  created_at: string;
  is_verified: boolean;
}

export interface Guarantor {
  id: string;
  full_name: string;
  phone_number: string;
  email: string;
  address: string;
  relationship: string;
  id_type: 'NIN' | 'PASSPORT' | 'DRIVERS_LICENSE' | 'VOTERS_CARD' | 'BVN';
  id_number: string;
  id_document_url?: string;
  is_verified: boolean;
}

export type LoanStatus = 'PENDING' | 'UNDER_REVIEW' | 'APPROVED' | 'REJECTED' | 'DISBURSED';

export interface LoanApplication {
  id: string;
  customer_id: string;
  loan_amount: number;
  loan_term: number;
  purpose: string;
  status: LoanStatus;
  agent_id: string;
  sub_admin_id?: string;
  branch: Branch;
  application_date: string;
  review_date?: string;
  approval_date?: string;
  rejection_reason?: string;
  customers: Pick<Customer, 'full_name' | 'email'>;
  agent: { name: string } | null;
}

export interface DailyRepayment {
  id: string;
  customer_id: string;
  loan_id: string;
  agent_id: string;
  repayment_date: string; // YYYY-MM-DD
}

export interface Disbursement {
  id: string;
  loan_id: string;
  amount: number;
  disbursement_date: string;
  disbursed_by: string; // user id
}

export interface DashboardStats {
  totalCustomers: number;
  activeLoans: number;
  totalDisbursed: number;
  pendingApplications: number;
  branchPerformance?: {
    igando: BranchStats;
    abuleEgba: BranchStats;
  };
}

export interface BranchStats {
  customers: number;
  activeLoans: number;
  totalDisbursed: number;
  agents: number;
}
