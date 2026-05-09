'use client';

import { ShieldCheck, ArrowLeft, Eye, Lock, Trash2, Server, Mail } from 'lucide-react';
import Link from 'next/link';

const sections = [
  {
    icon: Eye,
    title: 'Information We Collect',
    content:
      'We collect information you provide when registering, such as your name, email address, phone number, and service area. We also collect usage data to improve our platform experience.',
  },
  {
    icon: Server,
    title: 'How We Use Your Data',
    content:
      'Your data is used to match clients with handymen, process job requests, send notifications, and improve our AI-powered matching system. We do not sell your personal information to third parties.',
  },
  {
    icon: Lock,
    title: 'Data Security',
    content:
      'We use industry-standard encryption (TLS/HTTPS) to protect data in transit. Your passwords are hashed and never stored in plain text. Access to production systems is strictly controlled.',
  },
  {
    icon: ShieldCheck,
    title: 'Cookies & Tracking',
    content:
      'FixUp uses cookies and localStorage to maintain your session and remember preferences such as dark mode. We do not use third-party advertising trackers.',
  },
  {
    icon: Mail,
    title: 'Communications',
    content:
      'By signing up, you consent to receive transactional messages (job updates, offer alerts). You can opt out of non-essential communications at any time from your profile settings.',
  },
  {
    icon: Trash2,
    title: 'Account Deletion',
    content:
      'You may request permanent deletion of your account and associated data at any time from the Profile page. Deletion is processed within 30 days.',
  },
];

export default function PrivacyPage() {
  return (
    <div className="px-4 sm:px-6 py-8 max-w-2xl">
      <Link
        href="/dashboard"
        className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground transition-colors mb-8 group"
      >
        <ArrowLeft className="w-4 h-4 transition-transform group-hover:-translate-x-0.5" />
        Back to Dashboard
      </Link>

      {/* Header */}
      <div className="mb-10 animate-fade-up">
        <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full text-xs font-semibold bg-[#FF6B1A]/10 text-[#FF6B1A] border border-[#FF6B1A]/20 mb-4">
          <ShieldCheck className="w-3.5 h-3.5" />
          Legal Document
        </div>
        <h1 className="text-3xl font-bold text-foreground mb-2">Privacy Policy</h1>
        <p className="text-muted-foreground text-sm">
          Last updated: <span className="font-medium text-foreground">April 2025</span>
        </p>

        <div className="mt-4 p-4 rounded-xl bg-[#FF6B1A]/6 border border-[#FF6B1A]/15">
          <p className="text-sm text-foreground leading-relaxed">
            FixUp is committed to protecting your privacy. This policy explains how we collect, use,
            and safeguard your personal information when you use our platform.
          </p>
        </div>
      </div>

      {/* Sections */}
      <div className="space-y-4">
        {sections.map((section, i) => (
          <div
            key={section.title}
            className="card-premium p-5 animate-fade-up"
            style={{ animationDelay: `${i * 60}ms` }}
          >
            <div className="flex items-start gap-4">
              <div className="w-9 h-9 rounded-xl bg-[#FF6B1A]/10 flex items-center justify-center flex-shrink-0 mt-0.5">
                <section.icon className="w-4.5 h-4.5 text-[#FF6B1A]" strokeWidth={1.8} />
              </div>
              <div>
                <h2 className="text-sm font-semibold text-foreground mb-1.5">{section.title}</h2>
                <p className="text-sm text-muted-foreground leading-relaxed">{section.content}</p>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Footer note */}
      <div className="mt-8 p-4 rounded-xl border border-border bg-card text-center animate-fade-up" style={{ animationDelay: '400ms' }}>
        <p className="text-xs text-muted-foreground">
          Questions about this policy?{' '}
          <a
            href="https://wa.me/923115293538"
            target="_blank"
            rel="noopener noreferrer"
            className="text-[#FF6B1A] hover:underline font-medium"
          >
            Contact us on WhatsApp
          </a>
        </p>
      </div>
    </div>
  );
}
