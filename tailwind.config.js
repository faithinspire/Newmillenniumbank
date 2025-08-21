/** @type {import('tailwindcss').Config} */
module.exports = {
  content: [
    './src/**/*.{js,jsx,ts,tsx}',
  ],
  theme: {
    extend: {
      fontFamily: {
        'montserrat': ['Montserrat', 'sans-serif'],
        'inter': ['Inter', 'sans-serif'],
        'roboto-mono': ['Roboto Mono', 'monospace'],
        'playfair': ['Playfair Display', 'serif'],
      },
      colors: {
        background: '#F8F9FA',
        'sidebar-bg': '#FFFFFF',
        'primary': '#0052FF',
        'primary-hover': '#0045D1',
        'text-primary': '#171A1F',
        'text-secondary': '#5A6472',
        'border-color': '#E5E7EB',
        
        'emerald-green': '#10B981',
        'ruby-red': '#DC2626',
        'amber': '#F59E0B',
      },
      boxShadow: {
        'subtle': '0 4px 6px -1px rgba(0, 0, 0, 0.05), 0 2px 4px -2px rgba(0, 0, 0, 0.05)',
        'md': '0 6px 12px -3px rgba(0, 0, 0, 0.07), 0 4px 8px -4px rgba(0, 0, 0, 0.07)',
      }
    },
  },
  plugins: [],
};
