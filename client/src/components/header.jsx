'use client';

import { Button } from '@/components/ui/button';
import Cookies from 'js-cookie';
import Link from 'next/link';
import { useRouter, usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';
import { Menu, X, Moon, Sun, Wrench } from 'lucide-react';
import { useTheme } from './theme-provider';

export function Header() {
  const router = useRouter();
  const pathname = usePathname();
  const { theme, toggleTheme } = useTheme();
  const [isHandyman, setIsHandyman] = useState(false);
  const [userId, setUserId] = useState('');
  const [isMobileMenuOpen, setIsMobileMenuOpen] = useState(false);

  useEffect(() => {
    setIsHandyman(Cookies.get('isHandyman') === 'true');
    setUserId(Cookies.get('id') || '');
  }, []);

  const handleLogout = () => {
    Cookies.remove('accessToken');
    Cookies.remove('firstName');
    Cookies.remove('id');
    Cookies.remove('isHandyman');
    localStorage.clear();
    router.push('/auth/login');
  };

  const isActive = (path) => {
    if (!pathname) return false;
    if (path === '/dashboard') return pathname === '/dashboard';
    return pathname.startsWith(path);
  };

  const navLink = (path) => {
    const active = isActive(path);
    return `px-3 py-2 rounded-lg text-sm font-medium transition-all duration-200 ${
      active
        ? 'bg-primary/10 text-primary font-semibold'
        : 'text-muted-foreground hover:text-foreground hover:bg-muted/60'
    }`;
  };

  const isDark = theme === 'dark';

  return (
    <header className="sticky top-0 z-50 w-full border-b border-border bg-card/80 backdrop-blur-sm">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 py-3 flex items-center justify-between">
        <div className="flex items-center gap-2.5">
          <div className="w-8 h-8 bg-primary rounded-lg flex items-center justify-center">
            <Wrench className="w-4 h-4 text-white" strokeWidth={2.5} />
          </div>
          <span className="text-lg font-bold text-foreground">FixUp</span>
        </div>

        <nav className="hidden md:flex items-center gap-1">
          <Link href="/dashboard" className={navLink('/dashboard')}>Dashboard</Link>
          {!isHandyman && (
            <Link href="/dashboard/requests" className={navLink('/dashboard/requests')}>My Requests</Link>
          )}
          {isHandyman && (
            <Link href={`/dashboard/available-jobs/${userId}`} className={navLink('/dashboard/available-jobs')}>
              Available Jobs
            </Link>
          )}
          <Link href="/dashboard/profile" className={navLink('/dashboard/profile')}>Profile</Link>
        </nav>

        <div className="flex items-center gap-2">
          <button
            onClick={toggleTheme}
            className="hidden md:flex w-9 h-9 items-center justify-center rounded-lg border border-border hover:bg-muted/60 transition-all cursor-pointer"
            aria-label="Toggle dark mode"
          >
            {isDark ? (
              <Sun className="w-4 h-4" />
            ) : (
              <Moon className="w-4 h-4" />
            )}
          </button>

          <Button
            variant="outline"
            size="sm"
            onClick={handleLogout}
            className="hidden md:flex h-9 border-border hover:border-red-400 hover:text-red-500 hover:bg-red-500/5 transition-all"
          >
            Logout
          </Button>

          <button
            className="md:hidden flex items-center justify-center w-9 h-9 rounded-lg border border-border hover:bg-muted/60 transition-all"
            onClick={() => setIsMobileMenuOpen(!isMobileMenuOpen)}
            aria-label="Toggle menu"
          >
            {isMobileMenuOpen ? <X className="w-5 h-5" /> : <Menu className="w-5 h-5" />}
          </button>
        </div>
      </div>

      {isMobileMenuOpen && (
        <nav className="md:hidden border-t border-border bg-card px-4 py-3 space-y-1 animate-fade-in">
          <Link href="/dashboard" onClick={() => setIsMobileMenuOpen(false)} className={`block ${navLink('/dashboard')}`}>
            Dashboard
          </Link>
          {!isHandyman && (
            <Link href="/dashboard/requests" onClick={() => setIsMobileMenuOpen(false)} className={`block ${navLink('/dashboard/requests')}`}>
              My Requests
            </Link>
          )}
          {isHandyman && (
            <Link href={`/dashboard/available-jobs/${userId}`} onClick={() => setIsMobileMenuOpen(false)} className={`block ${navLink('/dashboard/available-jobs')}`}>
              Available Jobs
            </Link>
          )}
          <Link href="/dashboard/profile" onClick={() => setIsMobileMenuOpen(false)} className={`block ${navLink('/dashboard/profile')}`}>
            Profile
          </Link>
          <div className="pt-2 border-t border-border flex gap-2">
            <button
              onClick={() => { toggleTheme(); setIsMobileMenuOpen(false); }}
              className="flex-1 flex items-center justify-center gap-2 h-9 rounded-lg border border-border text-sm text-muted-foreground hover:bg-muted/60 transition-all cursor-pointer"
            >
              {isDark ? <Sun className="w-4 h-4" /> : <Moon className="w-4 h-4" />}
              {isDark ? 'Light Mode' : 'Dark Mode'}
            </button>
            <Button
              variant="outline"
              size="sm"
              onClick={handleLogout}
              className="flex-1 h-9 border-border hover:border-red-400 hover:text-red-500 hover:bg-red-500/5 transition-all"
            >
              Logout
            </Button>
          </div>
        </nav>
      )}
    </header>
  );
}
