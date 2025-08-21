import React from 'react';
import { motion } from 'framer-motion';
import { LogOut, User, Bell, Settings } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';

const Header: React.FC = () => {
  const { user, logout } = useAuth();

  return (
    <header className="bg-sidebar-bg shadow-subtle border-b border-border-color sticky top-0 z-20">
      <div className="max-w-full mx-auto px-4 sm:px-6 lg:px-8">
        <div className="flex justify-end items-center h-16">
          <motion.div 
            className="flex items-center space-x-4"
            initial={{ opacity: 0, x: 20 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ duration: 0.5, delay: 0.1 }}
          >
            <button className="p-2 text-text-secondary hover:text-primary transition-colors">
              <Bell className="w-5 h-5" />
            </button>
            <button className="p-2 text-text-secondary hover:text-primary transition-colors">
              <Settings className="w-5 h-5" />
            </button>
            
            <div className="flex items-center space-x-3 border-l border-border-color pl-4">
              <div className="w-10 h-10 bg-primary/10 rounded-full flex items-center justify-center">
                <User className="w-5 h-5 text-primary" />
              </div>
              <div className="text-right">
                <p className="text-sm font-medium text-text-primary">{user?.name}</p>
                <p className="text-xs text-primary font-medium">
                  {user?.role?.replace('_', ' ')} {user?.branch && `- ${user.branch.replace('_', '-')}`}
                </p>
              </div>
              <button
                onClick={logout}
                className="p-2 text-text-secondary hover:text-ruby-red transition-colors"
                title="Logout"
              >
                <LogOut className="w-5 h-5" />
              </button>
            </div>
          </motion.div>
        </div>
      </div>
    </header>
  );
};

export default Header;
