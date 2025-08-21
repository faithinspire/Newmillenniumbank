import React, { useState } from 'react';
import { motion } from 'framer-motion';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { 
  User, Mail, Phone, MapPin, Briefcase, DollarSign, CreditCard, Upload, CheckCircle, AlertCircle
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { supabase } from '../lib/supabase';

const customerSchema = z.object({
  fullName: z.string().min(2, 'Full name must be at least 2 characters'),
  dateOfBirth: z.string().min(1, 'Date of birth is required'),
  phoneNumber: z.string().min(10, 'Phone number must be at least 10 digits'),
  email: z.string().email('Please enter a valid email address'),
  address: z.string().min(10, 'Address must be at least 10 characters'),
  occupation: z.string().min(2, 'Occupation is required'),
  monthlyIncome: z.preprocess(
    (val) => Number(String(val)),
    z.number().min(1, 'Monthly income must be greater than 0')
  ),
  bankAccountDetails: z.string().min(10, 'Bank account details are required'),
  idType: z.enum(['NIN', 'PASSPORT', 'DRIVERS_LICENSE', 'VOTERS_CARD', 'BVN']),
  idNumber: z.string().min(5, 'ID number is required'),
});

type CustomerFormData = z.infer<typeof customerSchema>;

const CustomerRegistration: React.FC = () => {
  const { user } = useAuth();
  const [idDocument, setIdDocument] = useState<File | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [formError, setFormError] = useState('');

  const {
    register,
    handleSubmit,
    formState: { errors },
    reset
  } = useForm<CustomerFormData>({
    resolver: zodResolver(customerSchema)
  });

  const handleFileUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) {
      setIdDocument(file);
    }
  };

  const onSubmit = async (data: CustomerFormData) => {
    if (!user || !user.branch) {
      setFormError('Cannot register customer: current user is not associated with a branch.');
      return;
    }
    if (!idDocument) {
      setFormError('ID Document is mandatory for registration.');
      return;
    }

    setIsSubmitting(true);
    setFormError('');

    try {
      // 1. Upload file to Supabase Storage
      const fileExt = idDocument.name.split('.').pop();
      const fileName = `${data.idType}-${data.idNumber}-${new Date().toISOString()}.${fileExt}`;
      const filePath = `${user.branch}/${fileName}`;

      const { error: uploadError } = await supabase.storage
        .from('id-documents')
        .upload(filePath, idDocument);

      if (uploadError) throw uploadError;

      // 2. Get public URL of the uploaded file
      const { data: urlData } = supabase.storage
        .from('id-documents')
        .getPublicUrl(filePath);

      // 3. Insert customer data into the database
      const { error: insertError } = await supabase.from('customers').insert({
        full_name: data.fullName,
        date_of_birth: data.dateOfBirth,
        phone_number: data.phoneNumber,
        email: data.email,
        address: data.address,
        occupation: data.occupation,
        monthly_income: data.monthlyIncome,
        bank_account_details: data.bankAccountDetails,
        id_type: data.idType,
        id_number: data.idNumber,
        id_document_url: urlData.publicUrl,
        branch: user.branch,
        agent_id: user.id
      });

      if (insertError) throw insertError;

      setSubmitted(true);
      reset();
      setIdDocument(null);
    } catch (error: any) {
      setFormError(error.message || 'An unexpected error occurred.');
      console.error(error);
    } finally {
      setIsSubmitting(false);
    }
  };

  if (submitted) {
    return (
      <div className="max-w-2xl mx-auto">
        <motion.div
          initial={{ opacity: 0, scale: 0.9 }}
          animate={{ opacity: 1, scale: 1 }}
          className="bg-white rounded-2xl p-8 shadow-md text-center border border-border-color"
        >
          <div className="w-20 h-20 bg-emerald-green/10 rounded-full flex items-center justify-center mx-auto mb-6">
            <CheckCircle className="w-10 h-10 text-emerald-green" />
          </div>
          <h2 className="text-3xl font-bold text-text-primary mb-4 font-playfair">Registration Successful!</h2>
          <p className="text-text-secondary mb-6">
            The customer has been registered and is pending ID verification.
          </p>
          <button
            onClick={() => setSubmitted(false)}
            className="bg-primary text-white font-semibold px-8 py-3 rounded-lg hover:bg-primary-hover transition-all"
          >
            Register Another Customer
          </button>
        </motion.div>
      </div>
    );
  }

  return (
    <div className="max-w-4xl mx-auto">
      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        className="mb-8"
      >
        <h1 className="text-3xl font-bold text-text-primary mb-2 font-playfair">Customer Registration</h1>
        <p className="text-text-secondary">Register a new customer with mandatory ID verification.</p>
      </motion.div>

      <form onSubmit={handleSubmit(onSubmit)}>
        <motion.div
          initial={{ opacity: 0, x: 20 }}
          animate={{ opacity: 1, x: 0 }}
          className="bg-white rounded-2xl p-8 shadow-md border border-border-color"
        >
          <div className="space-y-6">
            {formError && (
              <div className="bg-ruby-red/10 border border-ruby-red/30 text-ruby-red px-4 py-3 rounded-lg text-sm">
                {formError}
              </div>
            )}
            <h2 className="text-xl font-semibold text-text-primary font-montserrat border-b border-border-color pb-4">Personal Information</h2>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              {/* Form Fields */}
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Full Name</label>
                <input {...register('fullName')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.fullName && <p className="text-ruby-red text-sm mt-1">{errors.fullName.message}</p>}
              </div>
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Date of Birth</label>
                <input {...register('dateOfBirth')} type="date" className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.dateOfBirth && <p className="text-ruby-red text-sm mt-1">{errors.dateOfBirth.message}</p>}
              </div>
               <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Phone Number</label>
                <input {...register('phoneNumber')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.phoneNumber && <p className="text-ruby-red text-sm mt-1">{errors.phoneNumber.message}</p>}
              </div>
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Email Address</label>
                <input {...register('email')} type="email" className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.email && <p className="text-ruby-red text-sm mt-1">{errors.email.message}</p>}
              </div>
            </div>

            <h2 className="text-xl font-semibold text-text-primary font-montserrat border-b border-border-color pb-4 pt-4">Contact & Work Information</h2>
            <div className="space-y-6">
               <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Residential Address</label>
                <textarea {...register('address')} rows={3} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.address && <p className="text-ruby-red text-sm mt-1">{errors.address.message}</p>}
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div>
                  <label className="block text-sm font-medium text-text-primary mb-2">Occupation</label>
                  <input {...register('occupation')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                  {errors.occupation && <p className="text-ruby-red text-sm mt-1">{errors.occupation.message}</p>}
                </div>
                <div>
                  <label className="block text-sm font-medium text-text-primary mb-2">Monthly Income (₦)</label>
                  <input {...register('monthlyIncome')} type="number" className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                  {errors.monthlyIncome && <p className="text-ruby-red text-sm mt-1">{errors.monthlyIncome.message}</p>}
                </div>
              </div>
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">Bank Account Details</label>
                <input {...register('bankAccountDetails')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.bankAccountDetails && <p className="text-ruby-red text-sm mt-1">{errors.bankAccountDetails.message}</p>}
              </div>
            </div>
            
            <h2 className="text-xl font-semibold text-text-primary font-montserrat border-b border-border-color pb-4 pt-4">ID Verification</h2>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">ID Type</label>
                <select {...register('idType')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary">
                  <option value="">Select ID Type</option>
                  <option value="NIN">NIN</option>
                  <option value="PASSPORT">Passport</option>
                  <option value="DRIVERS_LICENSE">Driver's License</option>
                  <option value="VOTERS_CARD">Voter's Card</option>
                  <option value="BVN">BVN</option>
                </select>
                {errors.idType && <p className="text-ruby-red text-sm mt-1">{errors.idType.message}</p>}
              </div>
              <div>
                <label className="block text-sm font-medium text-text-primary mb-2">ID Number</label>
                <input {...register('idNumber')} className="w-full px-4 py-3 border border-border-color rounded-lg focus:ring-2 focus:ring-primary" />
                {errors.idNumber && <p className="text-ruby-red text-sm mt-1">{errors.idNumber.message}</p>}
              </div>
            </div>
            <div>
              <label className="block text-sm font-medium text-text-primary mb-2">Upload ID Document</label>
              <div className="border-2 border-dashed border-gray-300 rounded-lg p-6 text-center hover:border-primary transition-colors">
                <input type="file" accept="image/*,.pdf" onChange={handleFileUpload} className="hidden" id="id-upload" />
                <label htmlFor="id-upload" className="cursor-pointer">
                  <Upload className="w-8 h-8 text-gray-400 mx-auto mb-2" />
                  <p className="text-text-secondary">{idDocument ? idDocument.name : 'Click to upload'}</p>
                </label>
              </div>
            </div>
          </div>
          <div className="flex justify-end pt-8 mt-6 border-t border-border-color">
            <button
              type="submit"
              disabled={isSubmitting}
              className="px-8 py-3 bg-primary text-white font-semibold rounded-lg hover:bg-primary-hover transition-all disabled:opacity-50"
            >
              {isSubmitting ? 'Registering...' : 'Register Customer'}
            </button>
          </div>
        </motion.div>
      </form>
    </div>
  );
};

export default CustomerRegistration;
