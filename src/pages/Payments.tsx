import React, { useState, useEffect, useCallback } from 'react';
import { motion } from 'framer-motion';
import { useAuth } from '../context/AuthContext';
import { supabase } from '../lib/supabase';
import { Customer, DailyRepayment, LoanApplication } from '../types';
import { format, startOfWeek, endOfWeek, eachDayOfInterval, getDay, isSameDay } from 'date-fns';
import { Download, User, Calendar } from 'lucide-react';
import Papa from 'papaparse';

type CustomerWithLoan = Customer & { loan_applications: LoanApplication[] };

const DailyRepaymentSheet: React.FC = () => {
  const { user } = useAuth();
  const [customers, setCustomers] = useState<CustomerWithLoan[]>([]);
  const [repayments, setRepayments] = useState<DailyRepayment[]>([]);
  const [isLoading, setIsLoading] = useState(true);

  const weekDays = eachDayOfInterval({
    start: startOfWeek(new Date(), { weekStartsOn: 1 }), // Monday
    end: endOfWeek(new Date(), { weekStartsOn: 1 }) // Sunday
  }).filter(day => getDay(day) !== 0); // Filter out Sunday

  const fetchAgentData = useCallback(async () => {
    if (!user) return;
    setIsLoading(true);

    // Fetch customers with active loans for the current agent
    const { data: customerData, error: customerError } = await supabase
      .from('customers')
      .select('*, loan_applications!inner(*)')
      .eq('agent_id', user.id)
      .eq('loan_applications.status', 'DISBURSED');

    if (customerError) console.error(customerError);
    else setCustomers(customerData as any[] as CustomerWithLoan[]);

    // Fetch repayments for this week for these customers
    const { data: repaymentData, error: repaymentError } = await supabase
      .from('daily_repayments')
      .select('*')
      .in('customer_id', customerData?.map(c => c.id) || [])
      .gte('repayment_date', format(weekDays[0], 'yyyy-MM-dd'))
      .lte('repayment_date', format(weekDays[5], 'yyyy-MM-dd'));

    if (repaymentError) console.error(repaymentError);
    else setRepayments(repaymentData);

    setIsLoading(false);
  }, [user, weekDays]);

  useEffect(() => {
    fetchAgentData();
  }, [fetchAgentData]);

  const handleRepaymentToggle = async (customer: CustomerWithLoan, day: Date, isPaid: boolean) => {
    if (!user) return;
    const loanId = customer.loan_applications[0]?.id;
    if (!loanId) return;

    if (isPaid) {
      // Delete the repayment record
      const { error } = await supabase
        .from('daily_repayments')
        .delete()
        .match({ customer_id: customer.id, repayment_date: format(day, 'yyyy-MM-dd') });
      if (error) console.error(error);
      else setRepayments(repayments.filter(r => !(r.customer_id === customer.id && isSameDay(new Date(r.repayment_date), day))));
    } else {
      // Insert a new repayment record
      const newRepayment = {
        customer_id: customer.id,
        loan_id: loanId,
        agent_id: user.id,
        repayment_date: format(day, 'yyyy-MM-dd'),
      };
      const { data, error } = await supabase.from('daily_repayments').insert(newRepayment).select().single();
      if (error) console.error(error);
      else setRepayments([...repayments, data as DailyRepayment]);
    }
  };

  const downloadSheet = () => {
    const data = customers.map(customer => {
      const row: { [key: string]: any } = { 'Customer Name': customer.full_name };
      weekDays.forEach(day => {
        const isPaid = repayments.some(r => r.customer_id === customer.id && isSameDay(new Date(r.repayment_date), day));
        row[format(day, 'EEE, MMM d')] = isPaid ? 'PAID' : 'PENDING';
      });
      return row;
    });

    const csv = Papa.unparse(data);
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const link = document.createElement('a');
    link.href = URL.createObjectURL(blob);
    link.setAttribute('download', `repayment_sheet_${format(new Date(), 'yyyy-MM-dd')}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  return (
    <>
      <div className="flex justify-between items-center mb-8">
        <div>
          <h1 className="text-3xl font-bold text-text-primary mb-2 font-playfair">Daily Repayment Sheet</h1>
          <p className="text-text-secondary flex items-center"><Calendar className="w-4 h-4 mr-2" /> Week of {format(weekDays[0], 'MMM d, yyyy')}</p>
        </div>
        <button onClick={downloadSheet} className="flex items-center space-x-2 bg-primary text-white px-4 py-2 rounded-lg hover:bg-primary-hover">
          <Download className="w-4 h-4" />
          <span>Download Sheet</span>
        </button>
      </div>
      <div className="bg-white rounded-xl shadow-subtle border border-border-color overflow-hidden">
        <div className="overflow-x-auto">
          <table className="min-w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Customer</th>
                {weekDays.map(day => (
                  <th key={day.toString()} className="px-6 py-3 text-center text-xs font-medium text-text-secondary uppercase tracking-wider">
                    {format(day, 'EEE')} <span className="block font-normal normal-case">{format(day, 'd')}</span>
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-border-color">
              {isLoading && <tr><td colSpan={7} className="text-center p-6">Loading customers...</td></tr>}
              {!isLoading && customers.map(customer => {
                const isPaidForDay = (day: Date) => repayments.some(r => r.customer_id === customer.id && isSameDay(new Date(r.repayment_date), day));
                return (
                  <tr key={customer.id}>
                    <td className="px-6 py-4 whitespace-nowrap">
                      <div className="flex items-center">
                        <div className="flex-shrink-0 h-10 w-10 bg-primary/10 rounded-full flex items-center justify-center"><User className="h-5 w-5 text-primary" /></div>
                        <div className="ml-4"><div className="text-sm font-medium text-text-primary">{customer.full_name}</div></div>
                      </div>
                    </td>
                    {weekDays.map(day => {
                      const paid = isPaidForDay(day);
                      return (
                        <td key={day.toISOString()} className="px-6 py-4 text-center">
                          <input
                            type="checkbox"
                            checked={paid}
                            onChange={() => handleRepaymentToggle(customer, day, paid)}
                            className="h-6 w-6 rounded border-gray-300 text-primary focus:ring-primary"
                          />
                        </td>
                      );
                    })}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
};

const AdminTransactionView: React.FC = () => {
  // Placeholder for Admin/Sub-Admin view
  return (
     <div className="flex flex-col items-center justify-center h-full text-center">
        <h1 className="text-3xl font-bold text-text-primary mb-3 font-playfair">Transaction History</h1>
        <p className="text-text-secondary max-w-md">
          A comprehensive view of all transactions is coming soon.
        </p>
     </div>
  )
}

const Payments: React.FC = () => {
  const { user } = useAuth();
  
  if (user?.role === 'AGENT') {
    return <DailyRepaymentSheet />;
  }
  
  return <AdminTransactionView />;
};

export default Payments;
