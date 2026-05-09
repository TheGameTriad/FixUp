'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, useState } from 'react';
import Cookies from 'js-cookie';
import {
  LayoutDashboard,
  ClipboardList,
  Briefcase,
  User,
  MessageCircle,
  ShieldCheck,
  LogOut,
  Sun,
  Moon,
  Menu,
  X,
  ChevronRight,
  Wrench,
} from 'lucide-react';
import { useTheme } from './theme-provider';

const WhatsAppIcon = () => (
  <svg viewBox="0 0 24 24" fill="currentColor" className="w-5 h-5" aria-hidden="true">
    <path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z" />
  </svg>
);

function NavItem({ href, icon: Icon, label, active, onClick, external }) {
  const baseClass =
    'flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all duration-200 cursor-pointer group relative';

  const content = (
    <>
      {active && (
        <span
          className="absolute left-0 top-1/2 -translate-y-1/2 w-0.5 h-5 rounded-r-full bg-primary"
        />
      )}
      <Icon
        className={`w-5 h-5 shrink-0 transition-transform duration-200 group-hover:scale-110 ${active ? 'text-primary' : ''}`}
        strokeWidth={active ? 2.5 : 2}
      />
      <span className="flex-1">{label}</span>
      {!external && (
        <ChevronRight
          className="w-3.5 h-3.5 transition-all duration-200"
          style={{ opacity: active ? 0.6 : 0 }}
        />
      )}
    </>
  );

  const activeStyle = { backgroundColor: 'rgba(255,107,26,0.12)', color: '#FF6B1A' };
  const inactiveClass = 'text-muted-foreground hover:text-foreground hover:bg-muted/50';

  if (external) {
    return (
      <a
        href={href}
        target="_blank"
        rel="noopener noreferrer"
        className={`${baseClass} ${inactiveClass}`}
        onClick={onClick}
      >
        {content}
      </a>
    );
  }

  return (
    <Link
      href={href}
      className={`${baseClass} ${active ? 'font-semibold' : inactiveClass}`}
      style={active ? activeStyle : undefined}
      onClick={onClick}
    >
      {content}
    </Link>
  );
}

export function Sidebar() {
  const pathname = usePathname();
  const router = useRouter();
  const { theme, toggleTheme } = useTheme();
  const [isOpen, setIsOpen] = useState(false);
  const [isHandyman, setIsHandyman] = useState(false);
  const [userId, setUserId] = useState('');
  const [firstName, setFirstName] = useState('');

  useEffect(() => {
    setIsHandyman(Cookies.get('isHandyman') === 'true');
    setUserId(Cookies.get('id') || '');
    setFirstName(Cookies.get('firstName') || 'User');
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

  const closeSidebar = () => setIsOpen(false);
  const avatarLetter = firstName.charAt(0).toUpperCase() || 'U';
  const isDark = theme === 'dark';

  const sidebarContent = (
    <div className="flex flex-col h-full overflow-hidden">

      {/* Logo */}
      <div className="flex items-center gap-3 px-4 py-5 border-b border-border shrink-0">
        <div
          className="w-8 h-8 rounded-lg flex items-center justify-center shrink-0 bg-primary ambient-glow-sm"
        >
          <Wrench className="w-4 h-4 text-white" strokeWidth={2.5} />
        </div>
        <div className="flex-1 min-w-0">
          <span className="font-bold text-base text-foreground tracking-tight">FixUp</span>
          <p className="text-[10px] text-muted-foreground leading-none mt-0.5">Handyman Platform</p>
        </div>
      </div>

      {/* Profile */}
      <Link
        href="/dashboard/profile"
        onClick={closeSidebar}
        className="flex items-center gap-3 mx-3 mt-3 mb-1 px-3 py-2.5 rounded-xl hover:bg-muted/50 transition-all duration-200 group cursor-pointer shrink-0"
      >
        <div
          className="w-9 h-9 rounded-full flex items-center justify-center text-white text-sm font-bold shrink-0 shadow-sm"
          style={{ background: 'linear-gradient(135deg, #FF6B1A 0%, #FF9A56 100%)' }}
        >
          {avatarLetter}
        </div>
        <div className="flex-1 min-w-0">
          <p className="text-sm font-semibold text-foreground truncate">{firstName}</p>
          <p className="text-xs text-muted-foreground">View Profile</p>
        </div>
        <ChevronRight className="w-3.5 h-3.5 text-muted-foreground opacity-0 group-hover:opacity-100 transition-opacity shrink-0" />
      </Link>

      {/* Nav */}
      <nav className="flex-1 px-3 py-3 space-y-0.5 overflow-y-auto">
        <p className="text-[10px] font-semibold text-muted-foreground uppercase tracking-wider px-3 mb-2">
          Navigation
        </p>

        <NavItem
          href="/dashboard"
          icon={LayoutDashboard}
          label="Dashboard"
          active={isActive('/dashboard')}
          onClick={closeSidebar}
        />

        {!isHandyman && (
          <NavItem
            href="/dashboard/requests"
            icon={ClipboardList}
            label="My Requests"
            active={isActive('/dashboard/requests')}
            onClick={closeSidebar}
          />
        )}

        {isHandyman && (
          <NavItem
            href={`/dashboard/available-jobs/${userId}`}
            icon={Briefcase}
            label="Available Jobs"
            active={isActive('/dashboard/available-jobs')}
            onClick={closeSidebar}
          />
        )}

        <NavItem
          href="/dashboard/profile"
          icon={User}
          label="Profile"
          active={isActive('/dashboard/profile')}
          onClick={closeSidebar}
        />

        <div className="pt-3 pb-1">
          <p className="text-[10px] font-semibold text-muted-foreground uppercase tracking-wider px-3 mb-2">
            Support
          </p>
        </div>

        <NavItem
          href="/dashboard/support"
          icon={MessageCircle}
          label="Chat Support"
          active={isActive('/dashboard/support')}
          onClick={closeSidebar}
        />

        <NavItem
          href="/dashboard/privacy"
          icon={ShieldCheck}
          label="Privacy Policy"
          active={isActive('/dashboard/privacy')}
          onClick={closeSidebar}
        />
      </nav>

      {/* Bottom */}
      <div className="px-3 pb-4 space-y-1 border-t border-border pt-3 shrink-0">

        {/* Dark mode toggle */}
        <button
          onClick={toggleTheme}
          className="flex items-center gap-3 w-full px-3 py-2.5 rounded-lg text-sm font-medium text-muted-foreground hover:text-foreground hover:bg-muted/50 transition-all duration-200 cursor-pointer group"
          aria-label={isDark ? 'Switch to light mode' : 'Switch to dark mode'}
        >
          <div className="w-5 h-5 shrink-0">
            {isDark ? (
              <Sun className="w-5 h-5 group-hover:text-yellow-400 transition-colors" />
            ) : (
              <Moon className="w-5 h-5 group-hover:text-blue-400 transition-colors" />
            )}
          </div>
          <span className="flex-1">{isDark ? 'Light Mode' : 'Dark Mode'}</span>
          {/* Toggle pill */}
          <div
            className="w-9 h-5 rounded-full relative flex items-center transition-all duration-300 shrink-0"
            style={{
              backgroundColor: isDark ? '#FF6B1A' : undefined,
              border: isDark ? '1px solid #FF6B1A' : '1px solid var(--border)',
            }}
          >
            <span
              className="absolute w-3.5 h-3.5 rounded-full bg-white shadow transition-all duration-300"
              style={{ left: isDark ? '18px' : '2px' }}
            />
          </div>
        </button>

        {/* WhatsApp */}
        <NavItem
          href="https://wa.me/923115293538"
          icon={WhatsAppIcon}
          label="Chat on WhatsApp"
          active={false}
          external
        />

        {/* Logout */}
        <button
          onClick={handleLogout}
          className="flex items-center gap-3 w-full px-3 py-2.5 rounded-lg text-sm font-medium text-muted-foreground hover:text-red-500 hover:bg-red-500/8 transition-all duration-200 cursor-pointer group"
        >
          <LogOut className="w-5 h-5 shrink-0 transition-transform duration-200 group-hover:scale-110" strokeWidth={2} />
          <span>Logout</span>
        </button>
      </div>
    </div>
  );

  return (
    <>
      {/* Mobile hamburger */}
      <button
        className="fixed top-4 left-4 z-50 lg:hidden flex items-center justify-center w-10 h-10 rounded-xl bg-card border border-border shadow-sm hover:bg-muted/50 transition-all duration-200 cursor-pointer"
        onClick={() => setIsOpen(!isOpen)}
        aria-label="Toggle menu"
      >
        {isOpen
          ? <X className="w-5 h-5 text-foreground" />
          : <Menu className="w-5 h-5 text-foreground" />
        }
      </button>

      {/* Mobile backdrop */}
      {isOpen && (
        <div
          className="fixed inset-0 z-40 bg-black/50 lg:hidden"
          style={{ backdropFilter: 'blur(4px)' }}
          onClick={closeSidebar}
        />
      )}

      {/* Mobile drawer */}
      <aside
        className="fixed top-0 left-0 z-40 h-full w-72 bg-card border-r border-border shadow-2xl lg:hidden"
        style={{
          transform: isOpen ? 'translateX(0)' : 'translateX(-100%)',
          transition: 'transform 0.3s cubic-bezier(0.4, 0, 0.2, 1)',
        }}
      >
        {sidebarContent}
      </aside>

      {/* Desktop sidebar */}
      <aside
        className="hidden lg:flex flex-col fixed left-0 top-0 h-full w-64 bg-card border-r border-border z-30"
      >
        {sidebarContent}
      </aside>
    </>
  );
}
