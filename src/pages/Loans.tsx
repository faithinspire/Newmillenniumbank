import React, { useState, useEffect, useCallback } from 'react';
import { motion } from 'framer-motion';
import { supabase } from '../lib/supabase';
import { LoanApplication } from '../types';
import { User, CheckCircle, Clock, XCircle, TrendingUp, MoreVertical, ThumbsUp, ThumbsDown, Send } from 'lucide-react';
import { format } from 'date-fns';
import { useAuth } from '../context/AuthContext';

const LoanStatusBadge: React.FC<{ status: LoanApplication['status'] }> = ({ status }) => {
  const statusMap = {
    PENDING: { text: 'Pending', icon: Clock, color: 'amber' },
    UNDER_REVIEW: { text: 'In Review', icon: Clock, color: 'blue-500' },
    APPROVED: { text: 'Approved', icon: CheckCircle, color: 'emerald-green' },
    REJECTED: { text: 'Rejected', icon: XCircle, color: 'ruby-red' },
    DISBURSED: { text: 'Disbursed', icon: TrendingUp, color: 'purple-500' },
  };
  const { text, icon: Icon, color } = statusMap[status];
  const colorClasses = `bg-${color}/10 text-${color}`;
  
  return (
    <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${colorClasses}`}>
      <Icon className="w-3 h-3 mr-1.5" /> {text}
    </span>
  );
};

const Loans: React.FC = () => {
  const { user } = useAuth();
  const [loans, setLoans] = useState<LoanApplication[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);

  const fetchLoans = useCallback(async () => {
    setIsLoading(true);
    setError(null);
    
    // Explicitly define the relationship to resolve ambiguity
    const { data, error } = await supabase
      .from('loan_applications')
      .select(`
        *,
        customers (full_name, email),
        agent: profiles!loan_applications_agent_id_fkey (name)
      `)
      .order('application_date', { ascending: false });

    if (error) {
      console.error('Error fetching loans:', error);
      setError('Failed to load loan applications.');
    } else {
      setLoans(data as any[] as LoanApplication[]);
    }
    setIsLoading(false);
  }, []);

  useEffect(() => {
    fetchLoans();
    
    // Set up a real-time subscription
    const channel = supabase.channel('loan_applications')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'loan_applications' },
        (payload) => {
          console.log('Change received!', payload);
          fetchLoans();
        }
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, [fetchLoans]);

  const handleAction = async (action: 'approve' | 'reject' | 'disburse', loanId: string) => {
    setActionError(null);
    if (!user) return;

    let rpcName: 'approve_loan' | 'reject_loan' | 'disburse_loan' | null = null;
    let params: any = {};

    if (action === 'approve') {
      rpcName = 'approve_loan';
      params = { p_loan_id: loanId, p_sub_admin_id: user.id };
    } else if (action === 'reject') {
      const reason = prompt("Please provide a reason for rejection:");
      if (!reason) return; // User cancelled
      rpcName = 'reject_loan';
      params = { p_loan_id: loanId, p_sub_admin_id: user.id, p_rejection_reason: reason };
    } else if (action === 'disburse') {
      if (window.confirm("Are you sure you want to mark this loan as disbursed?")) {
        rpcName = 'disburse_loan';
        params = { p_loan_id: loanId, p_admin_id: user.id };
      }
    }

    if (rpcName) {
      const { error } = await supabase.rpc(rpcName, params);
      if (error) {
        console.error(`Error during ${action}:`, error);
        setActionError(`Failed to ${action} loan. ${error.message}`);
      }
      // Real-time subscription will handle the update
    }
  };

  const formatCurrency = (amount: number) => {
    return new Intl.NumberFormat('en-NG', { style: 'currency', currency: 'NGN' }).format(amount);
  };

  return (
    <div className="max-w-full mx-auto">
      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        className="mb-8"
      >
        <h1 className="text-3xl font-bold text-text-primary mb-2 font-playfair">Loan Applications</h1>
        <p className="text-text-secondary">Review and manage all loan applications.</p>
      </motion.div>
      
      {actionError && (
        <div className="bg-ruby-red/10 border border-ruby-red/30 text-ruby-red px-4 py-3 rounded-lg text-sm mb-4">
          {actionError}
        </div>
      )}

      <motion.div 
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 0.2 }}
        className="bg-white rounded-xl shadow-subtle border border-border-color overflow-hidden"
      >
        <div className="overflow-x-auto">
          <table className="min-w-full divide-y divide-border-color">
            <thead className="bg-gray-50">
              <tr>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Customer</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Agent</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Amount</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Status</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Application Date</th>
                <th scope="col" className="px-6 py-3 text-center text-xs font-medium text-text-secondary uppercase tracking-wider">Actions</th>
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-border-color">
              {isLoading && (
                <tr><td colSpan={6} className="text-center p-6 text-text-secondary">Loading applications...</td></tr>
              )}
              {error && (
                <tr><td colSpan={6} className="text-center p-6 text-ruby-red">{error}</td></tr>
              )}
              {!isLoading && !error && loans.length === 0 && (
                <tr><td colSpan={6} className="text-center p-6 text-text-secondary">No loan applications found.</td></tr>
              )}
              {!isLoading && !error && loans.map((loan, index) => (
                <motion.tr 
                  key={loan.id}
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ duration: 0.3, delay: index * 0.05 }}
                >
                  <td className="px-6 py-4 whitespace-nowrap">
                    <div className="flex items-center">
                      <div className="flex-shrink-0 h-10 w-10 bg-primary/10 rounded-full flex items-center justify-center">
                        <User className="h-5 w-5 text-primary" />
                      </div>
                      <div className="ml-4">
                        <div className="text-sm font-medium text-text-primary">{loan.customers.full_name}</div>
                        <div className="text-sm text-text-secondary">{loan.customers.email}</div>
                      </div>
                    </div>
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-text-secondary">{loan.agent?.name || 'N/A'}</td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-text-primary font-roboto-mono">
                    {formatCurrency(loan.loan_amount)}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    <LoanStatusBadge status={loan.status} />
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-text-secondary">
                    {format(new Date(loan.application_date), 'MMM d, yyyy')}
                  </td>

                  <td className="px-6 py-4 whitespace-nowrap text-center text-sm font-medium">
                    <div className="flex items-center justify-center space-x-2">
                      {user?.role === 'SUB_ADMIN' && loan.status === 'PENDING' && (
                        <>
                          <button onClick={() => handleAction('approve', loan.id)} className="p-2 text-emerald-green hover:bg-emerald-green/10 rounded-full" title="Approve Loan"><ThumbsUp className="w-5 h-5" /></button>
                          <button onClick={() => handleAction('reject', loan.id)} className="p-2 text-ruby-red hover:bg-ruby-red/10 rounded-full" title="Reject Loan"><ThumbsDown className="w-5 h-5" /></button>
                        </>
                      )}
                      {user?.role === 'ADMIN' && loan.status === 'APPROVED' && (
                        <button onClick={() => handleAction('disburse', loan.id)} className="flex items-center space-x-2 bg-primary text-white px-3 py-1.5 rounded-lg text-xs hover:bg-primary-hover" title="Disburse Loan">
                          <Send className="w-4 h-4" />
                          <span>Disburse</span>
                        </button>
                      )}
                       <button className="text-primary hover:text-primary-hover p-2" title="More Actions"><MoreVertical className="w-5 h-5" /></button>
                    </div>
                  </td>
                </motion.tr>
              ))}
            </tbody>
          </table>
        </div>
      </motion.div>
    </div>
  );
};

export default Loans;
