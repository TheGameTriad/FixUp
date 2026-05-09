"use client";

import { useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { api } from "@/lib/api";
import Link from "next/link";
import { SkeletonGrid } from "@/components/skeleton-loader";
import Cookies from "js-cookie";
import { Star, AlertTriangle, User, ClipboardList, Briefcase, ChevronRight, TrendingUp } from "lucide-react";
import { useSocket } from "@/hooks/useSocket";

function StatCard({ icon: Icon, label, value, accent = false }) {
  return (
    <div
      className={`flex items-center gap-4 p-4 rounded-xl border transition-all duration-200 ${
        accent
          ? 'bg-accent border-primary/20'
          : 'bg-card border-border'
      }`}
    >
      <div
        className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 ${
          accent ? 'bg-primary/15' : 'bg-muted'
        }`}
      >
        <Icon className={`w-5 h-5 ${accent ? 'text-primary' : 'text-muted-foreground'}`} />
      </div>
      <div>
        <p className="text-xs text-muted-foreground">{label}</p>
        <p className={`text-lg font-bold ${accent ? 'text-primary' : 'text-foreground'}`}>{value}</p>
      </div>
    </div>
  );
}

function DashCard({ href, icon: Icon, iconBg, title, description, cta, ctaVariant = 'default', stagger = 0 }) {
  return (
    <Link href={href} className="block group animate-fade-up" style={{ animationDelay: `${stagger}ms` }}>
      <div className="card-premium h-full p-5 hover:border-primary/30 hover:-translate-y-0.5 hover:shadow-lg transition-all duration-300 cursor-pointer">
        <div className="flex items-start gap-4 mb-4">
          <div className={`w-10 h-10 rounded-xl flex items-center justify-center flex-shrink-0 ${iconBg}`}>
            <Icon className="w-5 h-5" />
          </div>
          <div className="flex-1 min-w-0">
            <h3 className="font-semibold text-foreground">{title}</h3>
            <p className="text-sm text-muted-foreground mt-0.5">{description}</p>
          </div>
          <ChevronRight className="w-4 h-4 text-muted-foreground opacity-0 group-hover:opacity-100 group-hover:translate-x-0.5 transition-all duration-200 mt-0.5" />
        </div>
        <Button
          variant={ctaVariant === 'default' ? 'default' : 'outline'}
          size="sm"
          className={`w-full transition-all duration-200 ${
            ctaVariant === 'default'
              ? 'bg-primary hover:bg-primary/90 text-white border-0 hover:shadow-md'
              : 'hover:border-primary hover:text-primary'
          }`}
          tabIndex={-1}
        >
          {cta}
        </Button>
      </div>
    </Link>
  );
}

export default function DashboardPage() {
  const [loading, setLoading] = useState(true);
  const [user, setUser] = useState(null);
  const [isHandyman, setIsHandyman] = useState(false);
  const [error, setError] = useState("");
  const [reviews, setReviews] = useState([]);
  const [avgRating, setAvgRating] = useState(0);
  const { socket } = useSocket();

  useEffect(() => {
    const fetchUserData = async () => {
      const isHandymanUser = Cookies.get("isHandyman") === "true";
      setIsHandyman(isHandymanUser);

      if (isHandymanUser) {
        try {
          const userId = Cookies.get("id");
          const handymanData = await api.getHandymanDashboard(userId);
          setUser(handymanData);

          try {
            const reviewsData = await api.getHandymanReviews(userId);
            const reviewsArray = Array.isArray(reviewsData) ? reviewsData : [];
            setReviews(reviewsArray);
            if (reviewsArray.length > 0) {
              const total = reviewsArray.reduce((s, r) => s + (r.rating || 0), 0);
              setAvgRating((total / reviewsArray.length).toFixed(1));
            }
          } catch {
            if (handymanData.reviews?.length) {
              setReviews(handymanData.reviews);
              const total = handymanData.reviews.reduce((s, r) => s + (r.rating || 0), 0);
              setAvgRating((total / handymanData.reviews.length).toFixed(1));
            }
          }
        } catch (err) {
          console.error("Error fetching handyman data:", err);
        }
      } else {
        try {
          const userId = Cookies.get("id");
          const clientData = await api.getClientDashboard(userId);
          setUser(clientData);
        } catch (err) {
          console.error("Error fetching client data:", err);
        }
      }

      setTimeout(() => setLoading(false), 800);
    };

    fetchUserData();
  }, []);

  useEffect(() => {
    if (!socket || !isHandyman) return;
    const handleReviewAdded = async () => {
      try {
        const userId = Cookies.get("id");
        const reviewsData = await api.getHandymanReviews(userId);
        const reviewsArray = Array.isArray(reviewsData) ? reviewsData : [];
        setReviews(reviewsArray);
        if (reviewsArray.length > 0) {
          const total = reviewsArray.reduce((s, r) => s + (r.rating || 0), 0);
          setAvgRating((total / reviewsArray.length).toFixed(1));
        }
      } catch (err) {
        console.error("Error refreshing reviews:", err);
      }
    };
    socket.on("review-added", handleReviewAdded);
    return () => socket.off("review-added", handleReviewAdded);
  }, [socket, isHandyman]);

  const firstName = Cookies.get("firstName") || "there";

  if (loading) {
    return (
      <div className="px-6 py-8">
        <div className="mb-8">
          <div className="h-8 w-48 skeleton-shimmer rounded-lg mb-2" />
          <div className="h-4 w-64 skeleton-shimmer rounded" />
        </div>
        <SkeletonGrid count={3} />
      </div>
    );
  }

  return (
    <div className="px-4 sm:px-6 py-8 max-w-5xl">
      {/* Header */}
      <div className="mb-8 animate-fade-up">
        <div className="flex items-center gap-2 mb-1">
          <span className="text-2xl font-bold text-foreground">
            Welcome back, <span className="text-gradient-brand">{firstName}</span>
          </span>
          <span className="text-2xl">👋</span>
        </div>
        <p className="text-muted-foreground text-sm">
          {isHandyman
            ? 'Browse available jobs and manage your work'
            : 'Post a job or track your existing requests'}
        </p>
      </div>

      {/* Stats row */}
      {isHandyman && avgRating > 0 && (
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 mb-8 animate-fade-up delay-75">
          <StatCard icon={Star} label="Avg. Rating" value={avgRating} accent />
          <StatCard icon={TrendingUp} label="Total Reviews" value={reviews.length} />
          <StatCard icon={Briefcase} label="Profession" value={user?.profession || '—'} />
        </div>
      )}

      {error && (
        <Alert variant="destructive" className="mb-6 animate-fade-up">
          <AlertTriangle className="h-4 w-4" />
          <AlertDescription>{error}</AlertDescription>
        </Alert>
      )}

      {/* Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <DashCard
          href="/dashboard/profile"
          icon={User}
          iconBg="bg-violet-500/10 text-violet-500"
          title="Profile"
          description={user?.email || 'Manage your account details'}
          cta="Edit Profile"
          ctaVariant="outline"
          stagger={75}
        />

        {isHandyman && reviews.length > 0 && (
          <DashCard
            href="/dashboard/profile"
            icon={Star}
            iconBg="bg-yellow-500/10 text-yellow-500"
            title="My Reviews"
            description={`${avgRating} avg · ${reviews.length} review${reviews.length !== 1 ? 's' : ''}`}
            cta="View Reviews"
            ctaVariant="outline"
            stagger={150}
          />
        )}

        {!isHandyman && (
          <>
            <DashCard
              href="/dashboard/requests"
              icon={ClipboardList}
              iconBg="bg-primary/10 text-primary"
              title="Post a Job"
              description="Get offers from verified professionals"
              cta="Post a Job"
              stagger={150}
            />
            <DashCard
              href="/dashboard/requests"
              icon={ClipboardList}
              iconBg="bg-blue-500/10 text-blue-500"
              title="My Requests"
              description="Track and manage your job requests"
              cta="View Requests"
              ctaVariant="outline"
              stagger={225}
            />
          </>
        )}

        {isHandyman && (
          <DashCard
            href="/dashboard/available-jobs"
            icon={Briefcase}
            iconBg="bg-green-500/10 text-green-500"
            title="Available Jobs"
            description="Browse jobs in your area"
            cta="View Jobs"
            stagger={225}
          />
        )}
      </div>
    </div>
  );
}
