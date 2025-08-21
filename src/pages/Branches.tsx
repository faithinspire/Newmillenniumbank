import React, { useState, useEffect, useCallback } from 'react';
import { motion } from 'framer-motion';
import { supabase } from '../lib/supabase';
import { useAuth } from '../context/AuthContext';
import { DashboardStats } from '../types';
import { Building2, Users, CreditCard, Banknote } from 'lucide-react';
import ComingSoon from './ComingSoon';

const BranchCard: React.FC<{ title: string; stats: any; color: string; index: number }> = ({ title, stats, color, index }) => {
  const formatCurrency = (amount: number) => new Intl.NumberFormat('en-NG', { style: 'currency', currency: 'NGN' }).format(amount);

  return (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.5, delay: index * 0.15 }}
      className="bg-white rounded-xl shadow-subtle border border-border-color p-6"
    >
      <div className="flex items-center justify-between mb-6">
        <h2 className={`text-2xl font-bold font-montserrat text-${color}-600`}>{title} Branch</h2>
        <div className={`p-4 rounded-lg bg-${color}-500/10`}>
          <Building2 className={`w-8 h-8 text-${color}-600`} />
        </div>
      </div>
      <div className="space-y-4">
        <div className="flex items-center justify-between text-sm">
          <span className="text-text-secondary flex items-center"><Users className="w-4 h-4 mr-2" /> Total Customers</span>
          <span className="font-semibold text-text-primary">{stats.customers.toLocaleString()}</span>
        </div>
        <div className="flex items-center justify-between text-sm">
          <span className="text-text-secondary flex items-center"><Users className="w-4 h-4 mr-2" /> Registered Agents</span>
          <span className="font-semibold text-text-primary">{stats.agents.toLocaleString()}</span>
        </div>
        <div className="flex items-center justify-between text-sm">
          <span className="text-text-secondary flex items-center"><CreditCard className="w-4 h-4 mr-2" /> Active Loans</span>
          <span className="font-semibold text-text-primary">{stats.activeLoans.toLocaleString()}</span>
        </div>
        <div className="flex items-center justify-between text-sm">
          <span className="text-text-secondary flex items-center"><Banknote className="w-4 h-4 mr-2" /> Total Disbursed</span>
          <span className="font-semibold text-text-primary font-roboto-mono">{formatCurrency(stats.totalDisbursed)}</span>
        </div>
      </div>
    </motion.div>
  );
};

const Branches: React.FC = () => {
  const { user } = useAuth();
  const [stats, setStats] = useState<DashboardStats | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  const fetchBranchData = useCallback(async () => {
    if (user?.role !== 'ADMIN') return;
    setIsLoading(true);
    const { data, error } = await supabase.rpc('get_dashboard_stats');
    if (error) {
      console.error("Error fetching branch data:", error);
    } else {
      setStats(data);
    }
    setIsLoading(false);
  }, [user]);

  useEffect(() => {
    fetchBranchData();
  }, [fetchBranchData]);

  if (user?.role !== 'ADMIN') {
    return <ComingSoon pageTitle="Branch Management" />;
  }

  if (isLoading) {
    return <div className="text-center p-10 font-medium text-text-secondary">Loading branch data...</div>;
  }

  return (
    <div className="max-w-full mx-auto">
      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        className="mb-8"
      >
        <h1 className="text-3xl font-bold text-text-primary mb-2 font-playfair">Branch Management</h1>
        <p className="text-text-secondary">An overview of performance across all branches.</p>
      </motion.div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
        {stats?.branchPerformance && (
          <>
            <BranchCard title="Igando" stats={stats.branchPerformance.igando} color="blue" index={0} />
            <BranchCard title="Abule-Egba" stats={stats.branchPerformance.abuleEgba} color="purple" index={1} />
          </>
        )}
      </div>
    </div>
  );
};

export default Branches;
