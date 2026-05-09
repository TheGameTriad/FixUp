"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { api } from "@/lib/api";
import Link from "next/link";
import { AlertTriangle, Wrench, Loader2, Eye, EyeOff } from "lucide-react";
import Cookies from "js-cookie";

export default function LoginPage() {
  const router = useRouter();
  const [userType, setUserType] = useState("client");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const handleLogin = async (e) => {
    e.preventDefault();
    setError("");
    setLoading(true);
    try {
      const result =
        userType === "client"
          ? await api.loginClient(email, password)
          : await api.loginHandyman(email, password);

      Cookies.set("accessToken", result.accessToken, { expires: 7 });
      Cookies.set("firstName", result.firstName);
      Cookies.set("id", result._id);
      Cookies.set("isHandyman", result.profession ? true : false);
      router.push("/dashboard");
    } catch (err) {
      setError(err.message || "Login failed. Please try again.");
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4 relative overflow-hidden">
      {/* Background glow orbs */}
      <div className="absolute top-[-20%] right-[-10%] w-[500px] h-[500px] rounded-full bg-[#FF6B1A]/6 blur-[120px] pointer-events-none" />
      <div className="absolute bottom-[-20%] left-[-10%] w-[400px] h-[400px] rounded-full bg-[#FF6B1A]/4 blur-[100px] pointer-events-none" />

      {/* Admin Login */}
      <div className="absolute top-4 right-4 z-10">
        <Link href="/admin/login">
          <Button
            variant="outline"
            size="sm"
            className="text-xs border-border hover:border-[#FF6B1A]/50 hover:text-[#FF6B1A] transition-all duration-200"
          >
            Admin Login
          </Button>
        </Link>
      </div>

      <div className="w-full max-w-md animate-fade-up">
        {/* Logo */}
        <div className="text-center mb-8">
          <div className="inline-flex items-center justify-center w-14 h-14 bg-[#FF6B1A] rounded-2xl mb-4 glow-brand shadow-lg">
            <Wrench className="w-7 h-7 text-white" strokeWidth={2.5} />
          </div>
          <h1 className="text-3xl font-bold text-foreground mb-1">FixUp</h1>
          <p className="text-muted-foreground text-sm">
            Connect with trusted professionals
          </p>
        </div>

        <Card className="card-premium border-border/50 shadow-xl">
          <CardHeader className="pb-4 pt-6 px-6">
            <CardTitle className="text-xl">Welcome back</CardTitle>
            <CardDescription>Sign in to your account to continue</CardDescription>
          </CardHeader>

          <CardContent className="px-6 pb-6 space-y-5">
            {/* User Type Toggle */}
            <div className="grid grid-cols-2 gap-2 p-1 bg-muted rounded-xl">
              {['client', 'handyman'].map((type) => (
                <button
                  key={type}
                  type="button"
                  onClick={() => setUserType(type)}
                  className={`py-2.5 px-4 rounded-lg text-sm font-medium transition-all duration-200 cursor-pointer ${
                    userType === type
                      ? 'bg-[#FF6B1A] text-white shadow-sm'
                      : 'text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {type === 'client' ? "I'm a Client" : "I'm a Handyman"}
                </button>
              ))}
            </div>

            {/* Error */}
            {error && (
              <Alert variant="destructive" className="border-destructive/50 animate-scale-in">
                <AlertTriangle className="h-4 w-4" />
                <AlertDescription className="text-sm">{error}</AlertDescription>
              </Alert>
            )}

            {/* Form */}
            <form onSubmit={handleLogin} className="space-y-4">
              <div className="space-y-1.5">
                <Label htmlFor="email" className="text-sm font-medium">
                  Email Address
                </Label>
                <Input
                  id="email"
                  type="email"
                  placeholder="you@example.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  required
                  className="h-11 bg-background border-border focus:border-[#FF6B1A] focus:ring-[#FF6B1A]/20 transition-all"
                />
              </div>

              <div className="space-y-1.5">
                <div className="flex items-center justify-between">
                  <Label htmlFor="password" className="text-sm font-medium">
                    Password
                  </Label>
                  <Link
                    href="/auth/forgot-password"
                    className="text-xs text-[#FF6B1A] hover:text-[#E55A0A] transition-colors"
                  >
                    Forgot password?
                  </Link>
                </div>
                <div className="relative">
                  <Input
                    id="password"
                    type={showPassword ? 'text' : 'password'}
                    placeholder="••••••••"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    required
                    className="h-11 bg-background border-border focus:border-[#FF6B1A] focus:ring-[#FF6B1A]/20 pr-10 transition-all"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword(!showPassword)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors cursor-pointer"
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                  >
                    {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  </button>
                </div>
              </div>

              <Button
                type="submit"
                disabled={loading}
                className="w-full h-11 bg-[#FF6B1A] hover:bg-[#E55A0A] text-white font-semibold rounded-xl transition-all duration-200 hover:shadow-lg hover:shadow-[#FF6B1A]/25 disabled:opacity-60 disabled:cursor-not-allowed"
              >
                {loading ? (
                  <span className="flex items-center gap-2">
                    <Loader2 className="w-4 h-4 animate-spin" />
                    Signing in...
                  </span>
                ) : (
                  'Sign In'
                )}
              </Button>
            </form>

            {/* Divider */}
            <div className="flex items-center gap-3 pt-1">
              <div className="flex-1 h-px bg-border" />
              <span className="text-xs text-muted-foreground">or</span>
              <div className="flex-1 h-px bg-border" />
            </div>

            {/* Signup link */}
            <p className="text-center text-sm text-muted-foreground">
              Don't have an account?{' '}
              <Link
                href="/auth/signup"
                className="text-[#FF6B1A] hover:text-[#E55A0A] font-semibold transition-colors"
              >
                Sign up free
              </Link>
            </p>
          </CardContent>
        </Card>

        <p className="text-center text-xs text-muted-foreground mt-5">
          By signing in, you agree to our{' '}
          <Link href="/dashboard/privacy" className="hover:text-[#FF6B1A] underline underline-offset-2 transition-colors">
            Privacy Policy
          </Link>
        </p>
      </div>
    </div>
  );
}
