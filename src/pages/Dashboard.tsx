import React, { useState, useEffect, useCallback } from 'react';
import { motion } from 'framer-motion';
import { 
  Users, 
  CreditCard, 
  Banknote,
  Clock,
  Globe,
  Award,
  TrendingUp,
  FileText
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { DashboardStats } from '../types';
import { supabase } from '../lib/supabase';

const StatCard: React.FC<{ card: any, index: number }> = ({ card, index }) => (
  <motion.div
    initial={{ opacity: 0, y: 20 }}
    animate={{ opacity: 1, y: 0 }}
    transition={{ duration: 0.5, delay: 0.1 * index }}
    whileHover={{ scale: 1.03, y: -5 }}
    className="bg-white rounded-xl p-6 shadow-subtle border border-border-color hover:shadow-md transition-all"
  >
    <div className="flex items-center justify-between">
      <div>
        <p className="text-sm font-medium text-text-secondary mb-1">{card.title}</p>
        <p className="text-2xl font-bold text-text-primary font-roboto-mono">{card.value}</p>
      </div>
      <div className={`${card.bgColor} p-3 rounded-lg`}>
        <card.icon className={`w-6 h-6 ${card.textColor}`} />
      </div>
    </div>
  </motion.div>
);

const Dashboard: React.FC = () => {
  const { user } = useAuth();
  const [stats, setStats] = useState<DashboardStats | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  const fetchDashboardData = useCallback(async () => {
    if (!user) return;
    setIsLoading(true);

    try {
      // Use the new RPC function for efficient data fetching
      const { data, error } = await supabase.rpc('get_dashboard_stats');
      
      if (error) {
        throw error;
      }

      setStats(data);
    } catch (error) {
      console.error("Error fetching dashboard data:", error);
    } finally {
      setIsLoading(false);
    }
  }, [user]);

  useEffect(() => {
    fetchDashboardData();
  }, [fetchDashboardData]);

  const formatCurrency = (amount: number) => {
    return new Intl.NumberFormat('en-NG', {
      style: 'currency',
      currency: 'NGN',
      minimumFractionDigits: 0,
      maximumFractionDigits: 0,
    }).format(amount);
  };

  const getWelcomeMessage = () => {
    const hour = new Date().getHours();
    const greeting = hour < 12 ? 'Good Morning' : hour < 18 ? 'Good Afternoon' : 'Good Evening';
    return `${greeting}, ${user?.name.split(' ')[0]}`;
  };

  const getStatCards = () => {
    if (!stats) return [];
    
    const baseCards = [
      { title: 'Total Customers', value: (stats.totalCustomers || 0).toLocaleString(), icon: Users, bgColor: 'bg-emerald-green/10', textColor: 'text-emerald-green' },
      { title: 'Active Loans', value: (stats.activeLoans || 0).toLocaleString(), icon: CreditCard, bgColor: 'bg-blue-500/10', textColor: 'text-blue-500' },
      { title: 'Total Disbursed', value: formatCurrency(stats.totalDisbursed || 0), icon: Banknote, bgColor: 'bg-yellow-500/10', textColor: 'text-yellow-600' },
      { title: 'Pending Applications', value: (stats.pendingApplications || 0).toLocaleString(), icon: Clock, bgColor: 'bg-amber/10', textColor: 'text-amber' }
    ];

    if (user?.role === 'ADMIN') {
      baseCards.push({ title: 'Global Reach', value: '2 Branches', icon: Globe, bgColor: 'bg-purple-500/10', textColor: 'text-purple-600' });
      baseCards.push({ title: 'Platform Rating', value: '4.8★', icon: Award, bgColor: 'bg-pink-500/10', textColor: 'text-pink-600' });
    }
    return baseCards;
  };

  const statCards = getStatCards();

  if (isLoading) {
    return <div className="text-center p-10 font-medium text-text-secondary">Loading dashboard...</div>;
  }

  return (
    <div className="max-w-full mx-auto">
      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        className="mb-8"
      >
        <h1 className="text-3xl font-bold text-text-primary mb-1 font-montserrat">
          {getWelcomeMessage()}
        </h1>
        <p className="text-text-secondary">Here's what's happening with your finances today.</p>
      </motion.div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6 mb-8">
        {statCards.map((card, index) => (
          <StatCard key={card.title} card={card} index={index} />
        ))}
      </div>
      
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
        <div className="lg:col-span-2 bg-white p-6 rounded-xl shadow-subtle border border-border-color">
          <h2 className="text-xl font-semibold text-text-primary mb-4">Performance Metrics</h2>
          <div className="flex items-center justify-center h-48 text-gray-300">
            <TrendingUp className="w-24 h-24" />
          </div>
          <p className="text-center text-text-secondary mt-4">Chart data coming soon.</p>
        </div>
        <div className="bg-white p-6 rounded-xl shadow-subtle border border-border-color">
           <h2 className="text-xl font-semibold text-text-primary mb-4">Recent Applications</h2>
           <div className="flex items-center justify-center h-48 text-gray-300">
            <FileText className="w-24 h-24" />
           </div>
           <p className="text-center text-text-secondary mt-4">Activity feed coming soon.</p>
        </div>
      </div>
    </div>
  );
};

export default Dashboard;
