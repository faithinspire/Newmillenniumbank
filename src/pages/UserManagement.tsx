import React, { useState, useEffect, useCallback } from 'react';
import { motion } from 'framer-motion';
import { supabase } from '../lib/supabase';
import { useAuth } from '../context/AuthContext';
import { Profile, UserWithStats } from '../types';
import { User, Building2, Shield, ToggleLeft, ToggleRight, MoreVertical, Users } from 'lucide-react';
import { format } from 'date-fns';

const RoleBadge: React.FC<{ role: Profile['role'] }> = ({ role }) => {
  const roleMap = {
    ADMIN: { text: 'Admin', color: 'bg-ruby-red/10 text-ruby-red' },
    SUB_ADMIN: { text: 'Sub Admin', color: 'bg-purple-500/10 text-purple-600' },
    AGENT: { text: 'Agent', color: 'bg-blue-500/10 text-blue-500' },
  };
  const { text, color } = roleMap[role];
  return (
    <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${color}`}>
      <Shield className="w-3 h-3 mr-1.5" /> {text}
    </span>
  );
};

const UserManagement: React.FC = () => {
  const { user, updateUserProfile } = useAuth();
  const [users, setUsers] = useState<UserWithStats[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchUsers = useCallback(async () => {
    setIsLoading(true);
    setError(null);

    const { data, error } = await supabase.rpc('get_users_with_stats');

    if (error) {
      console.error('Error fetching users with stats:', error);
      setError('Failed to load user data.');
    } else {
      setUsers(data as UserWithStats[]);
    }
    setIsLoading(false);
  }, []);

  useEffect(() => {
    fetchUsers();
  }, [fetchUsers]);

  const handleToggleActive = async (profile: Profile) => {
    const newStatus = !profile.is_active;
    const { error } = await updateUserProfile(profile.id, { is_active: newStatus });
    if (error) {
      alert('Failed to update user status.');
    } else {
      setUsers(users.map(u => u.id === profile.id ? { ...u, is_active: newStatus } : u));
    }
  };

  return (
    <div className="max-w-full mx-auto">
      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        className="mb-8"
      >
        <h1 className="text-3xl font-bold text-text-primary mb-2 font-playfair">User Management</h1>
        <p className="text-text-secondary">
          {user?.role === 'ADMIN' ? 'Manage all users and view their performance.' : 'Manage all agents in your branch.'}
        </p>
      </motion.div>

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
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">User</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Role</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Branch</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Customers</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Status</th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-text-secondary uppercase tracking-wider">Joined On</th>
                <th scope="col" className="relative px-6 py-3"><span className="sr-only">Actions</span></th>
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-border-color">
              {isLoading && (
                <tr><td colSpan={7} className="text-center p-6 text-text-secondary">Loading users...</td></tr>
              )}
              {error && (
                <tr><td colSpan={7} className="text-center p-6 text-ruby-red">{error}</td></tr>
              )}
              {!isLoading && !error && users.length === 0 && (
                <tr><td colSpan={7} className="text-center p-6 text-text-secondary">No users found.</td></tr>
              )}
              {!isLoading && !error && users.map((profile, index) => (
                <motion.tr
                  key={profile.id}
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
                        <div className="text-sm font-medium text-text-primary">{profile.name}</div>
                        <div className="text-sm text-text-secondary">{profile.email}</div>
                      </div>
                    </div>
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    <RoleBadge role={profile.role} />
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    {profile.branch ? (
                      <span className={`px-2 inline-flex text-xs leading-5 font-semibold rounded-full ${profile.branch === 'IGANDO' ? 'bg-blue-100 text-blue-800' : 'bg-purple-100 text-purple-800'}`}>
                        {profile.branch}
                      </span>
                    ) : (
                      <span className="text-sm text-text-secondary">-</span>
                    )}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    <div className="flex items-center text-sm text-text-primary">
                      <Users className="w-4 h-4 mr-2 text-text-secondary" />
                      {profile.customer_count}
                    </div>
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    <button onClick={() => handleToggleActive(profile)} className="flex items-center focus:outline-none" disabled={profile.id === user?.id}>
                      {profile.is_active ? (
                        <ToggleRight className="w-10 h-10 text-emerald-green" />
                      ) : (
                        <ToggleLeft className="w-10 h-10 text-gray-400" />
                      )}
                      <span className={`text-sm font-medium ${profile.is_active ? 'text-emerald-green' : 'text-text-secondary'}`}>
                        {profile.is_active ? 'Active' : 'Inactive'}
                      </span>
                    </button>
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-text-secondary">
                    {format(new Date(profile.created_at), 'MMM d, yyyy')}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <button className="text-primary hover:text-primary-hover"><MoreVertical className="w-5 h-5" /></button>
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

export default UserManagement;
