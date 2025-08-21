import React from 'react';
import { motion } from 'framer-motion';
import { Wrench } from 'lucide-react';

const ComingSoon: React.FC<{ pageTitle?: string }> = ({ pageTitle = "Page" }) => {
  return (
    <div className="flex flex-col items-center justify-center h-full text-center">
      <motion.div
        initial={{ scale: 0.8, opacity: 0 }}
        animate={{ scale: 1, opacity: 1 }}
        transition={{ type: 'spring', stiffness: 260, damping: 20 }}
        className="bg-white p-12 rounded-2xl shadow-subtle border border-border-color"
      >
        <div className="w-20 h-20 bg-amber/10 rounded-full flex items-center justify-center mx-auto mb-6">
          <Wrench className="w-10 h-10 text-amber" />
        </div>
        <h1 className="text-3xl font-bold text-text-primary mb-3 font-playfair">{pageTitle} Coming Soon</h1>
        <p className="text-text-secondary max-w-md">
          This feature is currently under construction. We are working hard to bring it to you as soon as possible!
        </p>
      </motion.div>
    </div>
  );
};

export default ComingSoon;
