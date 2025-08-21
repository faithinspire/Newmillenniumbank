export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  public: {
    Tables: {
      customers: {
        Row: {
          address: string
          agent_id: string
          bank_account_details: string
          branch: Database["public"]["Enums"]["branch"]
          created_at: string
          date_of_birth: string
          email: string
          full_name: string
          id: string
          id_document_url: string | null
          id_number: string
          id_type: Database["public"]["Enums"]["id_type"]
          is_verified: boolean
          monthly_income: number
          occupation: string
          phone_number: string
        }
        Insert: {
          address: string
          agent_id: string
          bank_account_details: string
          branch: Database["public"]["Enums"]["branch"]
          created_at?: string
          date_of_birth: string
          email: string
          full_name: string
          id?: string
          id_document_url?: string | null
          id_number: string
          id_type: Database["public"]["Enums"]["id_type"]
          is_verified?: boolean
          monthly_income: number
          occupation: string
          phone_number: string
        }
        Update: {
          address?: string
          agent_id?: string
          bank_account_details?: string
          branch?: Database["public"]["Enums"]["branch"]
          created_at?: string
          date_of_birth?: string
          email?: string
          full_name?: string
          id?: string
          id_document_url?: string | null
          id_number?: string
          id_type?: Database["public"]["Enums"]["id_type"]
          is_verified?: boolean
          monthly_income?: number
          occupation?: string
          phone_number?: string
        }
        Relationships: [
          {
            foreignKeyName: "customers_agent_id_fkey"
            columns: ["agent_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      daily_repayments: {
        Row: {
          agent_id: string
          created_at: string
          customer_id: string
          id: string
          loan_id: string
          repayment_date: string
        }
        Insert: {
          agent_id: string
          created_at?: string
          customer_id: string
          id?: string
          loan_id: string
          repayment_date: string
        }
        Update: {
          agent_id?: string
          created_at?: string
          customer_id?: string
          id?: string
          loan_id?: string
          repayment_date?: string
        }
        Relationships: [
          {
            foreignKeyName: "daily_repayments_agent_id_fkey"
            columns: ["agent_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "daily_repayments_customer_id_fkey"
            columns: ["customer_id"]
            isOneToOne: false
            referencedRelation: "customers"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "daily_repayments_loan_id_fkey"
            columns: ["loan_id"]
            isOneToOne: false
            referencedRelation: "loan_applications"
            referencedColumns: ["id"]
          },
        ]
      }
      disbursements: {
        Row: {
          amount: number
          created_at: string
          disbursed_by: string
          disbursement_date: string
          id: string
          loan_id: string
        }
        Insert: {
          amount: number
          created_at?: string
          disbursed_by: string
          disbursement_date?: string
          id?: string
          loan_id: string
        }
        Update: {
          amount?: number
          created_at?: string
          disbursed_by?: string
          disbursement_date?: string
          id?: string
          loan_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "disbursements_disbursed_by_fkey"
            columns: ["disbursed_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "disbursements_loan_id_fkey"
            columns: ["loan_id"]
            isOneToOne: false
            referencedRelation: "loan_applications"
            referencedColumns: ["id"]
          },
        ]
      }
      guarantors: {
        Row: {
          address: string
          created_at: string
          email: string
          full_name: string
          id: string
          id_document_url: string | null
          id_number: string
          id_type: Database["public"]["Enums"]["id_type"]
          is_verified: boolean
          loan_application_id: string
          phone_number: string
          relationship: string
        }
        Insert: {
          address: string
          created_at?: string
          email: string
          full_name: string
          id?: string
          id_document_url?: string | null
          id_number: string
          id_type: Database["public"]["Enums"]["id_type"]
          is_verified?: boolean
          loan_application_id: string
          phone_number: string
          relationship: string
        }
        Update: {
          address?: string
          created_at?: string
          email?: string
          full_name?: string
          id?: string
          id_document_url?: string | null
          id_number?: string
          id_type?: Database["public"]["Enums"]["id_type"]
          is_verified?: boolean
          loan_application_id?: string
          phone_number?: string
          relationship?: string
        }
        Relationships: [
          {
            foreignKeyName: "guarantors_loan_application_id_fkey"
            columns: ["loan_application_id"]
            isOneToOne: false
            referencedRelation: "loan_applications"
            referencedColumns: ["id"]
          },
        ]
      }
      loan_applications: {
        Row: {
          agent_id: string
          application_date: string
          approval_date: string | null
          branch: Database["public"]["Enums"]["branch"]
          created_at: string
          customer_id: string
          id: string
          loan_amount: number
          loan_term: number
          purpose: string
          rejection_reason: string | null
          review_date: string | null
          status: Database["public"]["Enums"]["loan_status"]
          sub_admin_id: string | null
        }
        Insert: {
          agent_id: string
          application_date: string
          approval_date?: string | null
          branch: Database["public"]["Enums"]["branch"]
          created_at?: string
          customer_id: string
          id?: string
          loan_amount: number
          loan_term: number
          purpose: string
          rejection_reason?: string | null
          review_date?: string | null
          status?: Database["public"]["Enums"]["loan_status"]
          sub_admin_id?: string | null
        }
        Update: {
          agent_id?: string
          application_date?: string
          approval_date?: string | null
          branch?: Database["public"]["Enums"]["branch"]
          created_at?: string
          customer_id?: string
          id?: string
          loan_amount?: number
          loan_term?: number
          purpose?: string
          rejection_reason?: string | null
          review_date?: string | null
          status?: Database["public"]["Enums"]["loan_status"]
          sub_admin_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "loan_applications_agent_id_fkey"
            columns: ["agent_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "loan_applications_customer_id_fkey"
            columns: ["customer_id"]
            isOneToOne: false
            referencedRelation: "customers"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "loan_applications_sub_admin_id_fkey"
            columns: ["sub_admin_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      payments: {
        Row: {
          amount: number
          created_at: string
          id: string
          loan_id: string
          payment_date: string
        }
        Insert: {
          amount: number
          created_at?: string
          id?: string
          loan_id: string
          payment_date: string
        }
        Update: {
          amount?: number
          created_at?: string
          id?: string
          loan_id?: string
          payment_date?: string
        }
        Relationships: [
          {
            foreignKeyName: "payments_loan_id_fkey"
            columns: ["loan_id"]
            isOneToOne: false
            referencedRelation: "loan_applications"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          branch: Database["public"]["Enums"]["branch"] | null
          created_at: string
          email: string
          id: string
          is_active: boolean
          name: string
          phone: string
          role: Database["public"]["Enums"]["user_role"]
        }
        Insert: {
          branch?: Database["public"]["Enums"]["branch"] | null
          created_at?: string
          email: string
          id: string
          is_active?: boolean
          name: string
          phone: string
          role: Database["public"]["Enums"]["user_role"]
        }
        Update: {
          branch?: Database["public"]["Enums"]["branch"] | null
          created_at?: string
          email?: string
          id?: string
          is_active?: boolean
          name?: string
          phone?: string
          role?: Database["public"]["Enums"]["user_role"]
        }
        Relationships: [
          {
            foreignKeyName: "profiles_id_fkey"
            columns: ["id"]
            isOneToOne: true
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      approve_loan: {
        Args: {
          p_loan_id: string
          p_sub_admin_id: string
        }
        Returns: undefined
      }
      disburse_loan: {
        Args: {
          p_loan_id: string
          p_admin_id: string
        }
        Returns: undefined
      }
      get_dashboard_stats: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      get_user_branch: {
        Args: {
          p_user_id: string
        }
        Returns: Database["public"]["Enums"]["branch"]
      }
      get_user_role: {
        Args: {
          p_user_id: string
        }
        Returns: Database["public"]["Enums"]["user_role"]
      }
      get_users_with_stats: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      handle_new_user: {
        Args: Record<PropertyKey, never>
        Returns: Record<string, unknown>
      }
      reject_loan: {
        Args: {
          p_loan_id: string
          p_sub_admin_id: string
          p_rejection_reason: string
        }
        Returns: undefined
      }
    }
    Enums: {
      branch: "IGANDO" | "ABULE_EGBA"
      id_type: "NIN" | "PASSPORT" | "DRIVERS_LICENSE" | "VOTERS_CARD" | "BVN"
      loan_status:
        | "PENDING"
        | "UNDER_REVIEW"
        | "APPROVED"
        | "REJECTED"
        | "DISBURSED"
      user_role: "ADMIN" | "SUB_ADMIN" | "AGENT"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type PublicSchema = Database[Extract<keyof Database, "public">]

export type Tables<
  PublicTableNameOrOptions extends
    | keyof (PublicSchema["Tables"] & PublicSchema["Views"])
    | { schema: keyof Database },
  TableName extends PublicTableNameOrOptions extends { schema: keyof Database }
    ? keyof (Database[PublicTableNameOrOptions["schema"]]["Tables"] &
        Database[PublicTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = PublicTableNameOrOptions extends { schema: keyof Database }
  ? (Database[PublicTableNameOrOptions["schema"]]["Tables"] &
      Database[PublicTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : PublicTableNameOrOptions extends keyof (PublicSchema["Tables"] &
        PublicSchema["Views"])
    ? (PublicSchema["Tables"] &
        PublicSchema["Views"])[PublicTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  PublicTableNameOrOptions extends
    | keyof PublicSchema["Tables"]
    | { schema: keyof Database },
  TableName extends PublicTableNameOrOptions extends { schema: keyof Database }
    ? keyof Database[PublicTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = PublicTableNameOrOptions extends { schema: keyof Database }
  ? Database[PublicTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : PublicTableNameOrOptions extends keyof PublicSchema["Tables"]
    ? PublicSchema["Tables"][PublicTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  PublicTableNameOrOptions extends
    | keyof PublicSchema["Tables"]
    | { schema: keyof Database },
  TableName extends PublicTableNameOrOptions extends { schema: keyof Database }
    ? keyof Database[PublicTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = PublicTableNameOrOptions extends { schema: keyof Database }
  ? Database[PublicTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : PublicTableNameOrOptions extends keyof PublicSchema["Tables"]
    ? PublicSchema["Tables"][PublicTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  PublicEnumNameOrOptions extends
    | keyof PublicSchema["Enums"]
    | { schema: keyof Database },
  EnumName extends PublicEnumNameOrOptions extends { schema: keyof Database }
    ? keyof Database[PublicEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = PublicEnumNameOrOptions extends { schema: keyof Database }
  ? Database[PublicEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : PublicEnumNameOrOptions extends keyof PublicSchema["Enums"]
    ? PublicSchema["Enums"][PublicEnumNameOrOptions]
    : never
