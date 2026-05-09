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
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { api } from "@/lib/api";
import Link from "next/link";
import { AlertTriangle, CheckCircle2, Wrench, Loader2 } from "lucide-react";

const PROFESSIONS = ["Electrician", "Plumber", "Carpenter"];
const AREAS = [
  "Islamabad",
  "Rawalpindi",
  "Lahore",
  "Karachi",
  "Peshawar",
  "Quetta",
  "Multan",
];

export default function SignupPage() {
  const router = useRouter();
  const [userType, setUserType] = useState("client");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);

  const [formData, setFormData] = useState({
    firstName: "",
    lastName: "",
    email: "",
    password: "",
    confirmPassword: "",
    phoneNumber: "",
  });
  const [address, setAddress] = useState("");
  const [profession, setProfession] = useState("");
  const [area, setArea] = useState("");

  const handleInputChange = (e) => {
    const { name, value } = e.target;
    setFormData((prev) => ({ ...prev, [name]: value }));
  };

  const validateForm = () => {
    if (!formData.firstName.trim() || !formData.lastName.trim()) {
      setError("First and last name are required");
      return false;
    }
    if (!formData.email.trim()) { setError("Email is required"); return false; }
    if (!formData.password) { setError("Password is required"); return false; }
    if (formData.password !== formData.confirmPassword) {
      setError("Passwords don't match");
      return false;
    }
    if (formData.password.length < 6) {
      setError("Password must be at least 6 characters");
      return false;
    }
    if (!formData.phoneNumber.trim()) { setError("Phone number is required"); return false; }
    if (userType === "client" && !address.trim()) { setError("Address is required"); return false; }
    if (userType === "handyman") {
      if (!profession) { setError("Please select a profession"); return false; }
      if (!area) { setError("Please select your service area"); return false; }
    }
    return true;
  };

  const handleSignup = async (e) => {
    e.preventDefault();
    setError("");
    setSuccess(false);
    if (!validateForm()) return;
    setLoading(true);
    try {
      const payload = {
        ...formData,
        ...(userType === "client" && { address }),
        ...(userType === "handyman" && { profession, area }),
      };
      if (userType === "client") {
        await api.signupClient(payload);
      } else {
        await api.signupHandyman(payload);
      }
      setSuccess(true);
      setTimeout(() => router.push("/auth/login"), 2000);
    } catch (err) {
      setError(err.message || "Signup failed. Please try again.");
    } finally {
      setLoading(false);
    }
  };

  const inputClass =
    "h-11 bg-background border-border focus:border-[#FF6B1A] focus:ring-[#FF6B1A]/20 transition-all";

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4 relative overflow-hidden">
      {/* Background glow orbs */}
      <div className="absolute top-[-20%] right-[-10%] w-[500px] h-[500px] rounded-full bg-[#FF6B1A]/6 blur-[120px] pointer-events-none" />
      <div className="absolute bottom-[-20%] left-[-10%] w-[400px] h-[400px] rounded-full bg-[#FF6B1A]/4 blur-[100px] pointer-events-none" />

      <div className="w-full max-w-md animate-fade-up">
        {/* Logo */}
        <div className="text-center mb-7">
          <div className="inline-flex items-center justify-center w-14 h-14 bg-[#FF6B1A] rounded-2xl mb-4 glow-brand shadow-lg">
            <Wrench className="w-7 h-7 text-white" strokeWidth={2.5} />
          </div>
          <h1 className="text-3xl font-bold text-foreground mb-1">FixUp</h1>
          <p className="text-muted-foreground text-sm">
            Create your account and get started
          </p>
        </div>

        <Card className="card-premium border-border/50 shadow-xl">
          <CardHeader className="pb-4 pt-6 px-6">
            <CardTitle className="text-xl">Create Account</CardTitle>
            <CardDescription>
              Join FixUp as a client or professional
            </CardDescription>
          </CardHeader>

          <CardContent className="px-6 pb-6 space-y-5">
            {/* User Type Toggle */}
            <div className="grid grid-cols-2 gap-2 p-1 bg-muted rounded-xl">
              {["client", "handyman"].map((type) => (
                <button
                  key={type}
                  type="button"
                  onClick={() => setUserType(type)}
                  className={`py-2.5 px-4 rounded-lg text-sm font-medium transition-all duration-200 cursor-pointer ${
                    userType === type
                      ? "bg-[#FF6B1A] text-white shadow-sm"
                      : "text-muted-foreground hover:text-foreground"
                  }`}
                >
                  {type === "client" ? "I'm a Client" : "I'm a Handyman"}
                </button>
              ))}
            </div>

            {/* Success */}
            {success && (
              <Alert className="border-green-500/30 bg-green-500/8 animate-scale-in">
                <CheckCircle2 className="h-4 w-4 text-green-500" />
                <AlertDescription className="text-green-600 dark:text-green-400 text-sm font-medium">
                  Account created! Redirecting to login…
                </AlertDescription>
              </Alert>
            )}

            {/* Error */}
            {error && (
              <Alert variant="destructive" className="border-destructive/50 animate-scale-in">
                <AlertTriangle className="h-4 w-4" />
                <AlertDescription className="text-sm">{error}</AlertDescription>
              </Alert>
            )}

            <form onSubmit={handleSignup} className="space-y-4">
              {/* Name */}
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="firstName" className="text-sm font-medium">First Name</Label>
                  <Input
                    id="firstName"
                    name="firstName"
                    placeholder="John"
                    value={formData.firstName}
                    onChange={handleInputChange}
                    required
                    className={inputClass}
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="lastName" className="text-sm font-medium">Last Name</Label>
                  <Input
                    id="lastName"
                    name="lastName"
                    placeholder="Doe"
                    value={formData.lastName}
                    onChange={handleInputChange}
                    required
                    className={inputClass}
                  />
                </div>
              </div>

              {/* Email */}
              <div className="space-y-1.5">
                <Label htmlFor="email" className="text-sm font-medium">Email Address</Label>
                <Input
                  id="email"
                  name="email"
                  type="email"
                  placeholder="you@example.com"
                  value={formData.email}
                  onChange={handleInputChange}
                  required
                  className={inputClass}
                />
              </div>

              {/* Phone */}
              <div className="space-y-1.5">
                <Label htmlFor="phoneNumber" className="text-sm font-medium">Phone Number</Label>
                <Input
                  id="phoneNumber"
                  name="phoneNumber"
                  type="tel"
                  placeholder="+92 300 1234567"
                  value={formData.phoneNumber}
                  onChange={handleInputChange}
                  required
                  className={inputClass}
                />
              </div>

              {/* Client: Address */}
              {userType === "client" && (
                <div className="space-y-1.5">
                  <Label htmlFor="address" className="text-sm font-medium">Address</Label>
                  <Input
                    id="address"
                    placeholder="123 Main St, City"
                    value={address}
                    onChange={(e) => setAddress(e.target.value)}
                    required
                    className={inputClass}
                  />
                </div>
              )}

              {/* Handyman: Profession + Area */}
              {userType === "handyman" && (
                <>
                  <div className="space-y-1.5">
                    <Label className="text-sm font-medium">Profession</Label>
                    <Select value={profession} onValueChange={setProfession}>
                      <SelectTrigger className="h-11 border-border bg-background focus:border-[#FF6B1A]">
                        <SelectValue placeholder="Select your profession" />
                      </SelectTrigger>
                      <SelectContent>
                        {PROFESSIONS.map((p) => (
                          <SelectItem key={p} value={p}>{p}</SelectItem>
                        ))}
                      </SelectContent>
                    </Select>
                  </div>

                  <div className="space-y-1.5">
                    <Label className="text-sm font-medium">Service Area</Label>
                    <Select value={area} onValueChange={setArea}>
                      <SelectTrigger className="h-11 border-border bg-background focus:border-[#FF6B1A]">
                        <SelectValue placeholder="Select your area" />
                      </SelectTrigger>
                      <SelectContent>
                        {AREAS.map((loc) => (
                          <SelectItem key={loc} value={loc}>{loc}</SelectItem>
                        ))}
                      </SelectContent>
                    </Select>
                  </div>
                </>
              )}

              {/* Password */}
              <div className="space-y-1.5">
                <Label htmlFor="password" className="text-sm font-medium">Password</Label>
                <Input
                  id="password"
                  name="password"
                  type="password"
                  placeholder="••••••••"
                  value={formData.password}
                  onChange={handleInputChange}
                  required
                  className={inputClass}
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="confirmPassword" className="text-sm font-medium">Confirm Password</Label>
                <Input
                  id="confirmPassword"
                  name="confirmPassword"
                  type="password"
                  placeholder="••••••••"
                  value={formData.confirmPassword}
                  onChange={handleInputChange}
                  required
                  className={inputClass}
                />
              </div>

              <Button
                type="submit"
                disabled={loading || success}
                className="w-full h-11 bg-[#FF6B1A] hover:bg-[#E55A0A] text-white font-semibold rounded-xl transition-all duration-200 hover:shadow-lg hover:shadow-[#FF6B1A]/25 disabled:opacity-60 disabled:cursor-not-allowed"
              >
                {loading ? (
                  <span className="flex items-center gap-2">
                    <Loader2 className="w-4 h-4 animate-spin" />
                    Creating account…
                  </span>
                ) : (
                  "Create Account"
                )}
              </Button>
            </form>

            <div className="flex items-center gap-3">
              <div className="flex-1 h-px bg-border" />
              <span className="text-xs text-muted-foreground">or</span>
              <div className="flex-1 h-px bg-border" />
            </div>

            <p className="text-center text-sm text-muted-foreground">
              Already have an account?{" "}
              <Link
                href="/auth/login"
                className="text-[#FF6B1A] hover:text-[#E55A0A] font-semibold transition-colors"
              >
                Sign in
              </Link>
            </p>
          </CardContent>
        </Card>

        <p className="text-center text-xs text-muted-foreground mt-5">
          By creating an account, you agree to our{" "}
          <Link
            href="/dashboard/privacy"
            className="hover:text-[#FF6B1A] underline underline-offset-2 transition-colors"
          >
            Privacy Policy
          </Link>
        </p>
      </div>
    </div>
  );
}
