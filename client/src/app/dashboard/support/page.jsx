'use client';

import { MessageCircle, Clock, Sparkles, ArrowLeft } from 'lucide-react';
import Link from 'next/link';
import { Button } from '@/components/ui/button';

export default function SupportPage() {
  return (
    <div className="px-4 sm:px-6 py-8 max-w-2xl">
      <Link
        href="/dashboard"
        className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground transition-colors mb-8 group"
      >
        <ArrowLeft className="w-4 h-4 transition-transform group-hover:-translate-x-0.5" />
        Back to Dashboard
      </Link>

      <div className="flex flex-col items-center text-center py-16 animate-fade-up">
        {/* Icon cluster */}
        <div className="relative mb-8">
          <div className="w-24 h-24 rounded-3xl bg-[#FF6B1A]/10 border border-[#FF6B1A]/20 flex items-center justify-center glow-brand">
            <MessageCircle className="w-12 h-12 text-[#FF6B1A]" strokeWidth={1.5} />
          </div>
          <div className="absolute -top-2 -right-2 w-8 h-8 rounded-full bg-card border border-border flex items-center justify-center shadow-sm">
            <Clock className="w-4 h-4 text-muted-foreground" strokeWidth={2} />
          </div>
          <div className="absolute -bottom-2 -left-2 w-8 h-8 rounded-full bg-[#FF6B1A]/10 border border-[#FF6B1A]/30 flex items-center justify-center">
            <Sparkles className="w-4 h-4 text-[#FF6B1A]" strokeWidth={2} />
          </div>
        </div>

        {/* Pill badge */}
        <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-semibold bg-[#FF6B1A]/10 text-[#FF6B1A] border border-[#FF6B1A]/20 mb-5">
          <span className="w-1.5 h-1.5 rounded-full bg-[#FF6B1A] animate-pulse" />
          Coming Soon
        </span>

        <h1 className="text-3xl font-bold text-foreground mb-3">
          Chat Support
        </h1>
        <p className="text-muted-foreground text-base max-w-sm leading-relaxed mb-8">
          We're building an in-app support chat to help you resolve issues faster.
          Stay tuned — it's almost ready.
        </p>

        {/* Feature preview */}
        <div className="w-full max-w-sm space-y-3 mb-10 text-left">
          {[
            { label: 'Instant response', desc: 'Get answers in seconds, not days' },
            { label: 'Smart AI assistance', desc: 'Powered by AI for common questions' },
            { label: 'Human escalation', desc: 'Connect to a real person when needed' },
          ].map((feature, i) => (
            <div
              key={feature.label}
              className="flex items-start gap-3 p-3 rounded-xl bg-card border border-border animate-fade-up"
              style={{ animationDelay: `${100 + i * 75}ms` }}
            >
              <div className="w-6 h-6 rounded-full bg-[#FF6B1A]/10 flex items-center justify-center flex-shrink-0 mt-0.5">
                <span className="w-2 h-2 rounded-full bg-[#FF6B1A]" />
              </div>
              <div>
                <p className="text-sm font-semibold text-foreground">{feature.label}</p>
                <p className="text-xs text-muted-foreground">{feature.desc}</p>
              </div>
            </div>
          ))}
        </div>

        {/* WhatsApp CTA */}
        <p className="text-sm text-muted-foreground mb-3">Need help right now?</p>
        <a
          href="https://wa.me/923115293538"
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-[#25D366] hover:bg-[#1fbc58] text-white text-sm font-semibold transition-all duration-200 hover:shadow-lg hover:-translate-y-0.5 active:translate-y-0 cursor-pointer"
        >
          <svg viewBox="0 0 24 24" fill="currentColor" className="w-4 h-4">
            <path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z" />
          </svg>
          Chat on WhatsApp
        </a>
      </div>
    </div>
  );
}
