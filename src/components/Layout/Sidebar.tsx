import React from 'react';
import { NavLink } from 'react-router-dom';
import { motion } from 'framer-motion';
import { 
  LayoutDashboard, 
  Users, 
  CreditCard, 
  Building2, 
  FileText, 
  BarChart3,
  UserPlus,
  Shield,
  Banknote
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';

const Sidebar: React.FC = () => {
  const { user } = useAuth();

  const getNavigationItems = () => {
    const commonItems = [
      { to: '/dashboard', icon: LayoutDashboard, label: 'Dashboard' },
    ];

    switch (user?.role) {
      case 'ADMIN':
        return [
          ...commonItems,
          { to: '/branches', icon: Building2, label: 'Branch Management' },
          { to: '/users', icon: Users, label: 'User Management' },
          { to: '/customers', icon: UserPlus, label: 'All Customers' },
          { to: '/loans', icon: CreditCard, label: 'All Loans' },
          { to: '/analytics', icon: BarChart3, label: 'Global Analytics' },
          { to: '/compliance', icon: Shield, label: 'Compliance' },
        ];
      
      case 'SUB_ADMIN':
        return [
          ...commonItems,
          { to: '/agents', icon: Users, label: 'Agent Management' },
          { to: '/customers', icon: UserPlus, label: 'Branch Customers' },
          { to: '/loans', icon: CreditCard, label: 'Loan Applications' },
          { to: '/analytics', icon: BarChart3, label: 'Branch Analytics' },
          { to: '/payments', icon: Banknote, label: 'Payment Tracking' },
        ];
      
      case 'AGENT':
        return [
          ...commonItems,
          { to: '/customer-registration', icon: UserPlus, label: 'Register Customer' },
          { to: '/customers', icon: Users, label: 'My Customers' },
          { to: '/loan-application', icon: FileText, label: 'New Loan' },
          { to: '/loans', icon: CreditCard, label: 'My Loans' },
          { to: '/payments', icon: Banknote, label: 'Payment Collection' },
        ];
      
      default:
        return commonItems;
    }
  };

  const navigationItems = getNavigationItems();

  return (
    <motion.aside 
      className="w-64 bg-sidebar-bg shadow-md h-screen sticky top-0"
      initial={{ x: -264 }}
      animate={{ x: 0 }}
      transition={{ duration: 0.3 }}
    >
      <div className="h-full flex flex-col">
        <div className="flex items-center justify-center h-16 border-b border-border-color">
          <div className="flex items-center space-x-2">
            <div className="w-8 h-8 bg-primary/10 rounded-lg flex items-center justify-center">
              <Banknote className="w-5 h-5 text-primary" />
            </div>
            <h1 className="text-xl font-playfair font-bold text-text-primary">
              Millennium <span className="text-primary">Potter</span>
            </h1>
          </div>
        </div>
        <div className="flex-1 flex flex-col pt-5 pb-4 overflow-y-auto">
          <nav className="mt-5 flex-1 px-2 space-y-1">
            {navigationItems.map((item, index) => (
              <motion.div
                key={item.to}
                initial={{ opacity: 0, x: -20 }}
                animate={{ opacity: 1, x: 0 }}
                transition={{ duration: 0.3, delay: index * 0.1 }}
              >
                <NavLink
                  to={item.to}
                  end={item.to === '/dashboard'}
                  className={({ isActive }) =>
                    `group flex items-center px-3 py-2.5 text-sm font-medium rounded-md transition-all duration-200 ${
                      isActive
                        ? 'bg-primary/10 text-primary'
                        : 'text-text-secondary hover:bg-gray-100 hover:text-text-primary'
                    }`
                  }
                >
                  <item.icon
                    className="mr-3 flex-shrink-0 h-5 w-5"
                    aria-hidden="true"
                  />
                  {item.label}
                </NavLink>
              </motion.div>
            ))}
          </nav>
        </div>
      </div>
    </motion.aside>
  );
};

export default Sidebar;
