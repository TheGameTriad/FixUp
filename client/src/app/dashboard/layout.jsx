'use client';

import { Sidebar } from '@/components/sidebar';

export default function DashboardLayout({ children }) {
  return (
    <div className="min-h-screen bg-background">
      <Sidebar />
      {/* Offset for desktop sidebar */}
      <div className="lg:pl-64">
        {/* Mobile top padding for hamburger button */}
        <div className="lg:hidden h-16" />
        <main className="min-h-screen">
          {children}
        </main>
      </div>
    </div>
  );
}
