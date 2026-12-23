"use client";

import { useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { api } from "@/lib/api";
import { SkeletonCard } from "@/components/skeleton-loader";
import Cookies from "js-cookie";
import { Star } from "lucide-react";
import { useSocket } from "@/hooks/useSocket";

const API_BASE_URL =
  process.env.NEXT_PUBLIC_API_URL || "/api";

const AREAS = [
  "Islamabad",
  "Rawalpindi",
  "Lahore",
  "Karachi",
  "Peshawar",
  "Quetta",
  "Multan",
];

const PROFESSIONS = ["Electrician", "Plumber", "Carpenter"];

export default function ProfilePage({}) {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [user, setUser] = useState(null);
  const [isHandyman, setIsHandyman] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [id, setId] = useState(Cookies.get("id") || "");
  const [reviews, setReviews] = useState([]);
  const [avgRating, setAvgRating] = useState(0);
  const { socket } = useSocket();

  const [formData, setFormData] = useState({
    firstName: "",
    lastName: "",
    phoneNumber: "",
    email: "",
    address: "",
    profession: "",
    area: "",
  });

  useEffect(() => {
    const fetchProfile = async () => {
      try {
        setLoading(true);
        setIsHandyman(Cookies.get("isHandyman"));

        const data =
          Cookies.get("isHandyman") === "true"
            ? await api.getHandymanDashboard(id)
            : await api.getClientDashboard(id);

        console.log("Fetched profile data:", data);
        setUser(data);
        setFormData({
          firstName: data.firstName || "",
          lastName: data.lastName || "",
          phoneNumber: data.phoneNumber || "",
          email: data.email || "",
          address: data.address || "",
          profession: data.profession || "",
          area: data.area || "",
        });

        // Fetch reviews for current user (handyman or client)
        if (id) {
          try {
            const reviewsData =
              Cookies.get("isHandyman") === "true"
                ? await api.getHandymanReviews(id)
                : await api.getClientReviews(id);
            const reviewsArray = Array.isArray(reviewsData) ? reviewsData : [];
            setReviews(reviewsArray);
            
            if (reviewsArray.length > 0) {
              const totalRating = reviewsArray.reduce((sum, review) => {
                return sum + (review.rating || 0);
              }, 0);
              setAvgRating((totalRating / reviewsArray.length).toFixed(1));
            } else {
              setAvgRating(0);
            }
          } catch (err) {
            console.error("Error fetching reviews:", err);
            // Fallback: try to get reviews from the user data
            if (data.reviews && Array.isArray(data.reviews) && data.reviews.length > 0) {
              setReviews(data.reviews);
              const totalRating = data.reviews.reduce((sum, review) => {
                return sum + (review.rating || 0);
              }, 0);
              setAvgRating((totalRating / data.reviews.length).toFixed(1));
            }
          }
        }
      } catch (err) {
        setError("Failed to load profile");
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    if (id) {
      fetchProfile();
    }
  }, [id]);

  // Listen for review updates
  useEffect(() => {
    if (!socket || !id) return;

    const handleReviewAdded = async () => {
      // Refresh reviews when a new one is added
      try {
        const reviewsData =
          Cookies.get("isHandyman") === "true"
            ? await api.getHandymanReviews(id)
            : await api.getClientReviews(id);
        const reviewsArray = Array.isArray(reviewsData) ? reviewsData : [];
        setReviews(reviewsArray);
        
        if (reviewsArray.length > 0) {
          const totalRating = reviewsArray.reduce((sum, review) => {
            return sum + (review.rating || 0);
          }, 0);
          setAvgRating((totalRating / reviewsArray.length).toFixed(1));
        } else {
          setAvgRating(0);
        }
      } catch (err) {
        console.error("Error refreshing reviews:", err);
      }
    };

    socket.on("review-added", handleReviewAdded);

    return () => {
      socket.off("review-added", handleReviewAdded);
    };
  }, [socket, id]);

  const handleSave = async (e) => {
    e.preventDefault();
    try {
      setSaving(true);
      setError("");
      
      const isHandymanUser = Cookies.get("isHandyman") === "true";
      const endpoint = isHandymanUser 
        ? `${API_BASE_URL}/handymen/${id}`
        : `${API_BASE_URL}/clients/${id}`;
      
      const response = await fetch(endpoint, {
        method: "PUT",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${Cookies.get("accessToken")}`,
        },
        body: JSON.stringify(formData),
      });

      if (!response.ok) {
        throw new Error("Failed to update profile");
      }

      const updatedData = await response.json();
      setUser(updatedData);
      setSuccess("Profile updated successfully!");
      setTimeout(() => setSuccess(""), 3000);
    } catch (err) {
      setError(err.message || "Failed to save profile");
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return (
      <div className="px-4 sm:px-6 py-8 max-w-3xl">
        <SkeletonCard />
      </div>
    );
  }

  return (
    <div className="px-4 sm:px-6 py-8 max-w-3xl">
      <h1 className="text-2xl font-bold text-foreground mb-8 animate-fade-up">My Profile</h1>

        {success && (
          <Alert className="mb-6 bg-green-50 border-green-200">
            <AlertDescription className="text-green-700">
              {success}
            </AlertDescription>
          </Alert>
        )}

        {error && (
          <Alert variant="destructive" className="mb-6">
            <AlertDescription>{error}</AlertDescription>
          </Alert>
        )}

        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <CardTitle>Profile Information</CardTitle>
              {avgRating > 0 && (
                <div className="flex items-center gap-2">
                  <div className="flex items-center gap-1">
                    {[1, 2, 3, 4, 5].map((star) => (
                      <Star
                        key={star}
                        className={`w-4 h-4 ${
                          star <= Math.round(avgRating)
                            ? "text-yellow-500 fill-yellow-500"
                            : "text-gray-300"
                        }`}
                      />
                    ))}
                  </div>
                  <span className="text-sm font-semibold">{avgRating}</span>
                  <span className="text-xs text-muted-foreground">
                    ({reviews.length} {reviews.length === 1 ? "review" : "reviews"})
                  </span>
                </div>
              )}
            </div>
          </CardHeader>
          <CardContent>
            <form onSubmit={handleSave} className="space-y-6">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div>
                  <Label htmlFor="firstName">First Name</Label>
                  <Input
                    id="firstName"
                    value={formData.firstName}
                    onChange={(e) =>
                      setFormData({ ...formData, firstName: e.target.value })
                    }
                  />
                </div>
                <div>
                  <Label htmlFor="lastName">Last Name</Label>
                  <Input
                    id="lastName"
                    value={formData.lastName}
                    onChange={(e) =>
                      setFormData({ ...formData, lastName: e.target.value })
                    }
                  />
                </div>
              </div>

              <div>
                <Label htmlFor="email">Email</Label>
                <Input
                  id="email"
                  value={formData.email}
                  disabled
                  className="bg-muted"
                />
              </div>

              <div>
                <Label htmlFor="phoneNumber">Phone Number</Label>
                <Input
                  id="phoneNumber"
                  value={formData.phoneNumber}
                  onChange={(e) =>
                    setFormData({ ...formData, phoneNumber: e.target.value })
                  }
                />
              </div>

              {isHandyman === `true` ? (
                <>
                  <div>
                    <Label htmlFor="profession">Profession</Label>
                    <select
                      id="profession"
                      value={formData.profession}
                      onChange={(e) =>
                        setFormData({ ...formData, profession: e.target.value })
                      }
                      className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary"
                    >
                      {PROFESSIONS.map((prof) => (
                        <option key={prof} value={prof}>
                          {prof}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <Label htmlFor="area">Service Area</Label>
                    <select
                      id="area"
                      value={formData.area}
                      onChange={(e) =>
                        setFormData({ ...formData, area: e.target.value })
                      }
                      className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary"
                    >
                      {AREAS.map((area) => (
                        <option key={area} value={area}>
                          {area}
                        </option>
                      ))}
                    </select>
                  </div>
                </>
              ) : (
                <div>
                  <Label htmlFor="address">Address</Label>
                  <Input
                    id="address"
                    value={formData.address}
                    onChange={(e) =>
                      setFormData({ ...formData, address: e.target.value })
                    }
                  />
                </div>
              )}

              <div className="flex gap-4">
                <Button
                  type="submit"
                  disabled={saving}
                  className="bg-primary hover:bg-primary/90"
                >
                  {saving ? "Saving..." : "Save Changes"}
                </Button>
                <Button type="button" variant="outline">
                  Cancel
                </Button>
              </div>
            </form>
          </CardContent>
        </Card>

        {/* Reviews Section */}
        {reviews.length > 0 && (
          <Card className="mt-8">
            <CardHeader>
              <CardTitle>
                {isHandyman === "true"
                  ? "My Reviews (from Clients)"
                  : "My Reviews (from Handymen)"}
              </CardTitle>
            </CardHeader>
            <CardContent>
              <div className="space-y-4">
                {reviews.slice(0, 5).map((review, index) => (
                  <div key={index} className="border-b border-border pb-4 last:border-0 last:pb-0">
                    <div className="flex items-center gap-2 mb-2">
                      <div className="flex items-center gap-1">
                        {[1, 2, 3, 4, 5].map((star) => (
                          <Star
                            key={star}
                            className={`w-4 h-4 ${
                              star <= (review.rating || 0)
                                ? "text-yellow-500 fill-yellow-500"
                                : "text-gray-300"
                            }`}
                          />
                        ))}
                      </div>
                      <span className="text-sm font-medium">{review.rating}/5</span>
                      <span className="text-xs text-muted-foreground">
                        {new Date(review.datetime).toLocaleDateString()}
                      </span>
                    </div>
                    {review.comment && (
                      <p className="text-sm text-muted-foreground mt-2">{review.comment}</p>
                    )}
                  </div>
                ))}
                {reviews.length > 5 && (
                  <p className="text-xs text-muted-foreground text-center pt-2">
                    Showing 5 of {reviews.length} reviews
                  </p>
                )}
              </div>
            </CardContent>
          </Card>
        )}

        <Card className="mt-8 border-red-200">
          <CardHeader>
            <CardTitle className="text-red-700">Danger Zone</CardTitle>
          </CardHeader>
          <CardContent>
            <p className="text-sm text-muted-foreground mb-4">
              Permanently delete your account and all associated data
            </p>
            <Button variant="destructive">Delete Account</Button>
          </CardContent>
        </Card>
    </div>
  );
}
