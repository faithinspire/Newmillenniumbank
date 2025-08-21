import React, { useState } from 'react';
import { motion } from 'framer-motion';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { Link, useNavigate } from 'react-router-dom';
import { 
  User, 
  Mail, 
  Phone, 
  Lock, 
  Eye, 
  EyeOff, 
  Building2, 
  CheckCircle,
  Banknote
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';

const registerSchema = z.object({
  name: z.string().min(2, 'Name must be at least 2 characters'),
  email: z.string().email('Please enter a valid email address'),
  phone: z.string().min(10, 'Phone number must be at least 10 digits'),
  role: z.enum(['ADMIN', 'SUB_ADMIN', 'AGENT']),
  branch: z.enum(['IGANDO', 'ABULE_EGBA']).optional(),
  password: z.string().min(8, 'Password must be at least 8 characters'),
  confirmPassword: z.string(),
}).refine((data) => data.password === data.confirmPassword, {
  message: "Passwords don't match",
  path: ["confirmPassword"],
}).refine((data) => {
  if (data.role === 'SUB_ADMIN' || data.role === 'AGENT') {
    return !!data.branch;
  }
  return true;
}, {
  message: "Branch selection is required for Sub-Admin and Agent roles",
  path: ["branch"],
});

type RegisterFormData = z.infer<typeof registerSchema>;

const Register: React.FC = () => {
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirmPassword, setShowConfirmPassword] = useState(false);
  const [registrationSuccess, setRegistrationSuccess] = useState(false);
  const [formError, setFormError] = useState('');
  
  const { signUp, isLoading } = useAuth();
  const navigate = useNavigate();

  const {
    register,
    handleSubmit,
    formState: { errors },
    watch
  } = useForm<RegisterFormData>({
    resolver: zodResolver(registerSchema)
  });

  const selectedRole = watch('role');

  const onSubmit = async (data: RegisterFormData) => {
    setFormError('');
    const { error } = await signUp(data);

    if (error) {
      setFormError(error.message);
    } else {
      setRegistrationSuccess(true);
      setTimeout(() => {
        navigate('/login');
      }, 3000);
    }
  };

  if (registrationSuccess) {
    return (
      <div className="min-h-screen bg-background flex items-center justify-center p-4">
        <motion.div
          initial={{ opacity: 0, scale: 0.9 }}
          animate={{ opacity: 1, scale: 1 }}
          className="max-w-md w-full text-center"
        >
          <div className="bg-white rounded-2xl p-8 shadow-md border border-border-color">
            <div className="w-20 h-20 bg-emerald-green/10 rounded-full flex items-center justify-center mx-auto mb-6">
              <CheckCircle className="w-10 h-10 text-emerald-green" />
            </div>
            <h2 className="text-3xl font-bold text-text-primary mb-4 font-playfair">Registration Successful!</h2>
            <p className="text-text-secondary mb-6">
              Your account has been created. Please check your email to verify your account. Redirecting to login...
            </p>
            <div className="flex justify-center">
              <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary"></div>
            </div>
          </div>
        </motion.div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4">
      <motion.div
        initial={{ opacity: 0, scale: 0.95 }}
        animate={{ opacity: 1, scale: 1 }}
        transition={{ duration: 0.5 }}
        className="max-w-md w-full"
      >
        <div className="text-center mb-8">
           <div className="mx-auto w-16 h-16 bg-primary/10 rounded-2xl flex items-center justify-center mb-4">
            <Banknote className="w-8 h-8 text-primary" />
          </div>
          <h1 className="text-4xl font-playfair font-bold text-text-primary mb-2">
            Millennium <span className="text-primary">Potter</span>
          </h1>
          <p className="text-text-secondary font-inter">Create a new account</p>
        </div>

        <div className="bg-white rounded-2xl p-8 shadow-md border border-border-color">
          <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
            {formError && (
              <motion.div
                initial={{ opacity: 0, y: -10 }}
                animate={{ opacity: 1, y: 0 }}
                className="bg-ruby-red/10 border border-ruby-red/30 text-ruby-red px-4 py-3 rounded-lg text-sm"
              >
                {formError}
              </motion.div>
            )}
            
            {/* Form fields */}
            <div>
              <label className="block text-sm font-medium text-text-primary mb-1">Full Name</label>
              <div className="relative">
                <User className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                <input {...register('name')} className="w-full pl-10 pr-3 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary" />
              </div>
              {errors.name && <p className="text-ruby-red text-sm mt-1">{errors.name.message}</p>}
            </div>
            
            <div>
              <label className="block text-sm font-medium text-text-primary mb-1">Email</label>
              <div className="relative">
                <Mail className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                <input {...register('email')} type="email" className="w-full pl-10 pr-3 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary" />
              </div>
              {errors.email && <p className="text-ruby-red text-sm mt-1">{errors.email.message}</p>}
            </div>
            
            <div>
              <label className="block text-sm font-medium text-text-primary mb-1">Phone</label>
              <div className="relative">
                <Phone className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                <input {...register('phone')} className="w-full pl-10 pr-3 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary" />
              </div>
              {errors.phone && <p className="text-ruby-red text-sm mt-1">{errors.phone.message}</p>}
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-sm font-medium text-text-primary mb-1">Role</label>
                <select {...register('role')} className="w-full px-3 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary">
                  <option value="">Select role</option>
                  <option value="ADMIN">Admin</option>
                  <option value="SUB_ADMIN">Sub-Admin</option>
                  <option value="AGENT">Agent</option>
                </select>
                {errors.role && <p className="text-ruby-red text-sm mt-1">{errors.role.message}</p>}
              </div>

              {(selectedRole === 'SUB_ADMIN' || selectedRole === 'AGENT') && (
                <div>
                  <label className="block text-sm font-medium text-text-primary mb-1">Branch</label>
                  <div className="relative">
                    <Building2 className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                    <select {...register('branch')} className="w-full pl-10 pr-3 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary">
                      <option value="">Select branch</option>
                      <option value="IGANDO">Igando</option>
                      <option value="ABULE_EGBA">Abule-Egba</option>
                    </select>
                  </div>
                  {errors.branch && <p className="text-ruby-red text-sm mt-1">{errors.branch.message}</p>}
                </div>
              )}
            </div>
            
            <div>
              <label className="block text-sm font-medium text-text-primary mb-1">Password</label>
              <div className="relative">
                <Lock className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                <input {...register('password')} type={showPassword ? 'text' : 'password'} className="w-full pl-10 pr-12 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary" />
                <button type="button" onClick={() => setShowPassword(!showPassword)} className="absolute right-3 top-1/2 -translate-y-1/2 text-text-secondary"><Eye className="h-5 w-5" /></button>
              </div>
              {errors.password && <p className="text-ruby-red text-sm mt-1">{errors.password.message}</p>}
            </div>

            <div>
              <label className="block text-sm font-medium text-text-primary mb-1">Confirm Password</label>
              <div className="relative">
                <Lock className="absolute left-3 top-1/2 -translate-y-1/2 h-5 w-5 text-text-secondary" />
                <input {...register('confirmPassword')} type={showConfirmPassword ? 'text' : 'password'} className="w-full pl-10 pr-12 py-2.5 border border-border-color rounded-lg focus:outline-none focus:ring-2 focus:ring-primary" />
                <button type="button" onClick={() => setShowConfirmPassword(!showConfirmPassword)} className="absolute right-3 top-1/2 -translate-y-1/2 text-text-secondary"><Eye className="h-5 w-5" /></button>
              </div>
              {errors.confirmPassword && <p className="text-ruby-red text-sm mt-1">{errors.confirmPassword.message}</p>}
            </div>

            <motion.button
              type="submit"
              disabled={isLoading}
              whileHover={{ scale: 1.02 }}
              whileTap={{ scale: 0.98 }}
              className="w-full bg-primary text-white font-semibold py-3 px-4 rounded-lg hover:bg-primary-hover focus:outline-none focus:ring-2 focus:ring-primary focus:ring-offset-2 transition-all disabled:opacity-50 mt-6"
            >
              {isLoading ? 'Creating Account...' : 'Create Account'}
            </motion.button>
          </form>

          <div className="mt-6 text-center">
            <p className="text-text-secondary">
              Already have an account?{' '}
              <Link to="/login" className="text-primary hover:underline font-medium">
                Sign in
              </Link>
            </p>
          </div>
        </div>
      </motion.div>
    </div>
  );
};

export default Register;
