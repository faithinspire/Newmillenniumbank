import React from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider, useAuth } from './context/AuthContext';
import Layout from './components/Layout/Layout';
import Login from './pages/Login';
import Register from './pages/Register';
import Dashboard from './pages/Dashboard';
import CustomerRegistration from './pages/CustomerRegistration';
import Customers from './pages/Customers';
import Loans from './pages/Loans';
import Branches from './pages/Branches';
import UserManagement from './pages/UserManagement';
import Analytics from './pages/Analytics';
import Compliance from './pages/Compliance';
import Payments from './pages/Payments';
import LoanApplicationForm from './pages/LoanApplicationForm';
import { Banknote } from 'lucide-react';

const PrivateRoute: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const { user, isLoading } = useAuth();

  if (isLoading) {
    return (
      <div className="min-h-screen bg-background flex items-center justify-center">
        <div className="text-center">
          <div className="w-20 h-20 bg-primary/10 rounded-full flex items-center justify-center mx-auto mb-6">
            <Banknote className="w-10 h-10 text-primary animate-pulse" />
          </div>
          <h1 className="text-3xl font-playfair font-bold text-text-primary mb-2">
            Millennium <span className="text-primary">Potter</span>
          </h1>
          <div className="flex justify-center mt-4">
            <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary"></div>
          </div>
        </div>
      </div>
    );
  }

  return user ? <>{children}</> : <Navigate to="/login" replace />;
};

const AppContent: React.FC = () => {
  const { user } = useAuth();

  return (
    <Router>
      <Routes>
        <Route 
          path="/login" 
          element={user ? <Navigate to="/dashboard" replace /> : <Login />} 
        />
        <Route 
          path="/register" 
          element={user ? <Navigate to="/dashboard" replace /> : <Register />} 
        />
        <Route path="/" element={<PrivateRoute><Layout /></PrivateRoute>}>
          <Route index element={<Navigate to="/dashboard" replace />} />
          <Route path="dashboard" element={<Dashboard />} />
          
          {/* Admin Routes */}
          <Route path="branches" element={<Branches />} />
          <Route path="users" element={<UserManagement />} />
          <Route path="analytics" element={<Analytics />} />
          <Route path="compliance" element={<Compliance />} />

          {/* Sub-Admin Routes */}
          <Route path="agents" element={<UserManagement />} />
          
          {/* Agent Routes */}
          <Route path="customer-registration" element={<CustomerRegistration />} />
          <Route path="loan-application" element={<LoanApplicationForm />} />

          {/* Common Routes */}
          <Route path="customers" element={<Customers />} />
          <Route path="loans" element={<Loans />} />
          <Route path="payments" element={<Payments />} />

        </Route>
      </Routes>
    </Router>
  );
};

const App: React.FC = () => {
  return (
    <AuthProvider>
      <AppContent />
    </AuthProvider>
  );
};

export default App;
