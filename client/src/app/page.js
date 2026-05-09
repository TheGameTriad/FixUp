import Link from "next/link";
import { Button } from "@/components/ui/button";
import { Wrench, Shield, Zap, Star } from "lucide-react";

export default function Home() {
  return (
    <div className="min-h-screen bg-background flex flex-col items-center justify-center p-6 relative overflow-hidden">
      {/* Glow orbs */}
      <div className="absolute top-[-15%] right-[-10%] w-[600px] h-[600px] rounded-full bg-[#FF6B1A]/8 blur-[140px] pointer-events-none" />
      <div className="absolute bottom-[-15%] left-[-10%] w-[500px] h-[500px] rounded-full bg-[#FF6B1A]/5 blur-[120px] pointer-events-none" />

      <div className="text-center space-y-8 max-w-sm w-full animate-fade-up relative z-10">
        {/* Logo */}
        <div>
          <div className="inline-flex items-center justify-center w-16 h-16 bg-[#FF6B1A] rounded-2xl mb-5 shadow-xl glow-brand">
            <Wrench className="w-8 h-8 text-white" strokeWidth={2.5} />
          </div>
          <h1 className="text-4xl font-bold text-foreground mb-2">FixUp</h1>
          <p className="text-base text-muted-foreground">
            AI-powered handyman service platform
          </p>
        </div>

        {/* Trust pillars */}
        <div className="grid grid-cols-3 gap-3">
          {[
            { icon: Zap, label: "Fast Matching" },
            { icon: Shield, label: "Verified Pros" },
            { icon: Star, label: "Top Rated" },
          ].map(({ icon: Icon, label }) => (
            <div
              key={label}
              className="flex flex-col items-center gap-1.5 p-3 rounded-xl bg-card border border-border"
            >
              <Icon className="w-4 h-4 text-[#FF6B1A]" strokeWidth={2} />
              <span className="text-[11px] font-medium text-muted-foreground text-center leading-tight">
                {label}
              </span>
            </div>
          ))}
        </div>

        {/* CTA */}
        <div className="space-y-3">
          <Link href="/auth/login" className="block">
            <Button className="w-full h-12 bg-[#FF6B1A] hover:bg-[#E55A0A] text-white font-semibold rounded-xl text-base transition-all duration-200 hover:shadow-xl hover:shadow-[#FF6B1A]/25 hover:-translate-y-0.5 active:translate-y-0 cursor-pointer">
              Sign In
            </Button>
          </Link>
          <Link href="/auth/signup" className="block">
            <Button
              variant="outline"
              className="w-full h-12 border-border hover:border-[#FF6B1A]/40 hover:text-[#FF6B1A] font-semibold rounded-xl text-base transition-all duration-200 cursor-pointer"
            >
              Create Account
            </Button>
          </Link>
        </div>

        <p className="text-xs text-muted-foreground">
          Connect with verified professionals today
        </p>
      </div>
    </div>
  );
}
