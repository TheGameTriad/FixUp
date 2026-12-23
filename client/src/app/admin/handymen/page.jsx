"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import Cookies from "js-cookie";
import { api } from "@/lib/api";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Alert, AlertDescription } from "@/components/ui/alert";
import {
  Wrench,
  Shield,
  LogOut,
  Search,
  Trash2,
  Eye,
  ArrowLeft,
  Mail,
  Phone,
  MapPin,
  Star,
  MessageSquare,
  Calendar,
} from "lucide-react";

export default function AdminHandymenPage() {
  const router = useRouter();
  const [isAuthenticated, setIsAuthenticated] = useState(false);
  const [handymen, setHandymen] = useState([]);
  const [filteredHandymen, setFilteredHandymen] = useState([]);
  const [searchQuery, setSearchQuery] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [selectedHandyman, setSelectedHandyman] = useState(null);
  const [showHandymanModal, setShowHandymanModal] = useState(false);
  const [showDeleteModal, setShowDeleteModal] = useState(false);
  const [handymanToDelete, setHandymanToDelete] = useState(null);
  const [deleting, setDeleting] = useState(false);
  const [deletingReviewId, setDeletingReviewId] = useState(null);

  useEffect(() => {
    const adminToken = Cookies.get("adminToken");
    const isAdmin = Cookies.get("isAdmin");
    
    if (!adminToken || isAdmin !== "true") {
      router.push("/admin/login");
    } else {
      setIsAuthenticated(true);
      fetchHandymen();
    }
  }, [router]);

  useEffect(() => {
    if (searchQuery.trim() === "") {
      setFilteredHandymen(handymen);
    } else {
      const query = searchQuery.toLowerCase();
      setFilteredHandymen(
        handymen.filter(
          (handyman) =>
            handyman.firstName?.toLowerCase().includes(query) ||
            handyman.lastName?.toLowerCase().includes(query) ||
            handyman.email?.toLowerCase().includes(query) ||
            handyman.profession?.toLowerCase().includes(query) ||
            handyman.area?.toLowerCase().includes(query) ||
            `${handyman.firstName} ${handyman.lastName}`.toLowerCase().includes(query)
        )
      );
    }
  }, [searchQuery, handymen]);

  const fetchHandymen = async () => {
    try {
      setLoading(true);
      const data = await api.getAllHandymen();
      setHandymen(data.handymen || []);
      setFilteredHandymen(data.handymen || []);
    } catch (err) {
      setError(err.message || "Failed to fetch handymen");
    } finally {
      setLoading(false);
    }
  };

  const calculateAverageRating = (reviews) => {
    if (!reviews || reviews.length === 0) return 0;
    const sum = reviews.reduce((acc, review) => acc + (review.rating || 0), 0);
    return (sum / reviews.length).toFixed(1);
  };

  const handleViewHandyman = async (handymanId) => {
    try {
      const handymanData = await api.getHandymanDetails(handymanId);
      setSelectedHandyman(handymanData);
      setShowHandymanModal(true);
    } catch (err) {
      setError(err.message || "Failed to fetch handyman details");
    }
  };

  const handleDeleteClick = (handyman) => {
    setHandymanToDelete(handyman);
    setShowDeleteModal(true);
  };

  const handleDeleteConfirm = async () => {
    if (!handymanToDelete) return;
    
    try {
      setDeleting(true);
      await api.deleteHandyman(handymanToDelete._id);
      setHandymen(handymen.filter((h) => h._id !== handymanToDelete._id));
      setFilteredHandymen(filteredHandymen.filter((h) => h._id !== handymanToDelete._id));
      setShowDeleteModal(false);
      setHandymanToDelete(null);
    } catch (err) {
      setError(err.message || "Failed to delete handyman");
    } finally {
      setDeleting(false);
    }
  };

  const handleDeleteReview = async (reviewId) => {
    if (!selectedHandyman?._id) return;

    try {
      setDeletingReviewId(reviewId);
      await api.deleteAdminReview(reviewId);
      const updated = await api.getHandymanDetails(selectedHandyman._id);
      setSelectedHandyman(updated);
      setHandymen((prev) =>
        prev.map((handyman) => (handyman._id === updated._id ? updated : handyman))
      );
      setFilteredHandymen((prev) =>
        prev.map((handyman) => (handyman._id === updated._id ? updated : handyman))
      );
    } catch (err) {
      setError(err.message || "Failed to delete review");
    } finally {
      setDeletingReviewId(null);
    }
  };

  const handleLogout = () => {
    Cookies.remove("adminToken");
    Cookies.remove("adminUsername");
    Cookies.remove("isAdmin");
    router.push("/admin/login");
  };

  if (!isAuthenticated) {
    return null;
  }

  return (
    <div className="min-h-screen bg-gradient-to-br from-background via-surface to-background dark:from-gray-900 dark:via-gray-800 dark:to-gray-900">
      {/* Header */}
      <div className="bg-white dark:bg-gray-900 border-b border-border shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-4">
              <Link href="/admin/dashboard">
                <Button variant="ghost" size="sm">
                  <ArrowLeft className="w-4 h-4 mr-2" />
                  Back
                </Button>
              </Link>
              <div className="flex items-center gap-3">
                <div className="inline-flex items-center justify-center w-10 h-10 bg-primary rounded-lg">
                  <Shield className="text-white w-5 h-5" />
                </div>
                <div>
                  <h1 className="text-2xl font-bold text-foreground">Manage Handymen</h1>
                  <p className="text-sm text-muted-foreground">View and manage all handyman accounts</p>
                </div>
              </div>
            </div>
            <Button variant="outline" onClick={handleLogout} className="flex items-center gap-2">
              <LogOut className="w-4 h-4" />
              Logout
            </Button>
          </div>
        </div>
      </div>

      {/* Main Content */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Search Bar */}
        <div className="mb-6">
          <div className="relative">
            <Search className="absolute left-3 top-1/2 transform -translate-y-1/2 text-muted-foreground w-5 h-5" />
            <Input
              type="text"
              placeholder="Search handymen by name, email, profession, or area..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="pl-10 h-12"
            />
          </div>
        </div>

        {/* Error Alert */}
        {error && (
          <Alert variant="destructive" className="mb-6">
            <AlertDescription>{error}</AlertDescription>
          </Alert>
        )}

        {/* Handymen List */}
        {loading ? (
          <div className="text-center py-12">
            <p className="text-muted-foreground">Loading handymen...</p>
          </div>
        ) : filteredHandymen.length === 0 ? (
          <Card>
            <CardContent className="py-12 text-center">
              <Wrench className="w-12 h-12 text-muted-foreground mx-auto mb-4" />
              <p className="text-muted-foreground">
                {searchQuery ? "No handymen found matching your search." : "No handymen found."}
              </p>
            </CardContent>
          </Card>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {filteredHandymen.map((handyman) => {
              const avgRating = calculateAverageRating(handyman.reviews);
              const reviewCount = handyman.reviews?.length || 0;
              
              return (
                <Card key={handyman._id} className="hover:shadow-lg transition-shadow">
                  <CardHeader>
                    <div className="flex items-start justify-between">
                      <div>
                        <CardTitle className="text-lg">
                          {handyman.firstName} {handyman.lastName}
                        </CardTitle>
                        <p className="text-sm text-muted-foreground mt-1">{handyman.email}</p>
                      </div>
                    </div>
                  </CardHeader>
                  <CardContent className="space-y-3">
                    <div className="flex items-center gap-2 text-sm">
                      <Wrench className="w-4 h-4 text-muted-foreground" />
                      <span className="font-medium">{handyman.profession || "N/A"}</span>
                    </div>
                    <div className="flex items-center gap-2 text-sm text-muted-foreground">
                      <MapPin className="w-4 h-4" />
                      <span>{handyman.area || "N/A"}</span>
                    </div>
                    <div className="flex items-center gap-2 text-sm text-muted-foreground">
                      <Phone className="w-4 h-4" />
                      <span>{handyman.phoneNumber || "N/A"}</span>
                    </div>
                    <div className="flex items-center gap-2 text-sm">
                      <Star className="w-4 h-4 text-yellow-500 fill-yellow-500" />
                      <span className="font-medium">
                        {avgRating > 0 ? `${avgRating} (${reviewCount} reviews)` : "No ratings yet"}
                      </span>
                    </div>
                    <div className="flex gap-2 pt-2">
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleViewHandyman(handyman._id)}
                        className="flex-1"
                      >
                        <Eye className="w-4 h-4 mr-2" />
                        View Details
                      </Button>
                      <Button
                        variant="destructive"
                        size="sm"
                        onClick={() => handleDeleteClick(handyman)}
                        className="flex-1"
                      >
                        <Trash2 className="w-4 h-4 mr-2" />
                        Delete
                      </Button>
                    </div>
                  </CardContent>
                </Card>
              );
            })}
          </div>
        )}
      </div>

      {/* Handyman Details Modal */}
      <Dialog open={showHandymanModal} onOpenChange={setShowHandymanModal}>
        <DialogContent className="max-w-3xl max-h-[80vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Handyman Details</DialogTitle>
            <DialogDescription>
              View handyman information and reviews
            </DialogDescription>
          </DialogHeader>
          {selectedHandyman && (
            <div className="space-y-6">
              {/* Handyman Info */}
              <div>
                <h3 className="font-semibold mb-3">Personal Information</h3>
                <div className="grid grid-cols-2 gap-4">
                  <div className="flex items-center gap-2">
                    <Wrench className="w-4 h-4 text-muted-foreground" />
                    <div>
                      <p className="text-sm text-muted-foreground">Name</p>
                      <p className="font-medium">
                        {selectedHandyman.firstName} {selectedHandyman.lastName}
                      </p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <Mail className="w-4 h-4 text-muted-foreground" />
                    <div>
                      <p className="text-sm text-muted-foreground">Email</p>
                      <p className="font-medium">{selectedHandyman.email}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <Phone className="w-4 h-4 text-muted-foreground" />
                    <div>
                      <p className="text-sm text-muted-foreground">Phone</p>
                      <p className="font-medium">{selectedHandyman.phoneNumber || "N/A"}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <Wrench className="w-4 h-4 text-muted-foreground" />
                    <div>
                      <p className="text-sm text-muted-foreground">Profession</p>
                      <p className="font-medium">{selectedHandyman.profession || "N/A"}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <MapPin className="w-4 h-4 text-muted-foreground" />
                    <div>
                      <p className="text-sm text-muted-foreground">Service Area</p>
                      <p className="font-medium">{selectedHandyman.area || "N/A"}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <Star className="w-4 h-4 text-yellow-500 fill-yellow-500" />
                    <div>
                      <p className="text-sm text-muted-foreground">Average Rating</p>
                      <p className="font-medium">
                        {calculateAverageRating(selectedHandyman.reviews) > 0
                          ? `${calculateAverageRating(selectedHandyman.reviews)} / 5.0`
                          : "No ratings yet"}
                      </p>
                    </div>
                  </div>
                </div>
              </div>

              {/* Reviews */}
              <div>
                <h3 className="font-semibold mb-3">
                  Reviews ({selectedHandyman.reviews?.length || 0})
                </h3>
                {selectedHandyman.reviews && selectedHandyman.reviews.length > 0 ? (
                  <div className="space-y-3">
                    {selectedHandyman.reviews.map((review, index) => (
                      <Card key={review._id || index} className="p-4">
                        <div className="space-y-2">
                          <div className="flex items-center justify-between">
                            <div className="flex items-center gap-2">
                              {[...Array(5)].map((_, i) => (
                                <Star
                                  key={i}
                                  className={`w-4 h-4 ${
                                    i < (review.rating || 0)
                                      ? "text-yellow-500 fill-yellow-500"
                                      : "text-gray-300"
                                  }`}
                                />
                              ))}
                              <span className="ml-2 font-medium">{review.rating || 0}/5</span>
                            </div>
                            <div className="flex items-center gap-2">
                              {review.datetime && (
                                <div className="flex items-center gap-1 text-sm text-muted-foreground">
                                  <Calendar className="w-4 h-4" />
                                  <span>{new Date(review.datetime).toLocaleDateString()}</span>
                                </div>
                              )}
                              <Button
                                variant="destructive"
                                size="sm"
                                onClick={() => handleDeleteReview(review._id)}
                                disabled={deletingReviewId === review._id}
                              >
                                {deletingReviewId === review._id ? "Deleting..." : "Delete"}
                              </Button>
                            </div>
                          </div>
                          {review.comment && (
                            <div className="flex items-start gap-2">
                              <MessageSquare className="w-4 h-4 text-muted-foreground mt-0.5" />
                              <p className="text-sm text-muted-foreground">{review.comment}</p>
                            </div>
                          )}
                        </div>
                      </Card>
                    ))}
                  </div>
                ) : (
                  <p className="text-muted-foreground text-sm">No reviews yet.</p>
                )}
              </div>
            </div>
          )}
        </DialogContent>
      </Dialog>

      {/* Delete Confirmation Modal */}
      <Dialog open={showDeleteModal} onOpenChange={setShowDeleteModal}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Delete Handyman</DialogTitle>
            <DialogDescription>
              Are you sure you want to delete {handymanToDelete?.firstName} {handymanToDelete?.lastName}? This action cannot be undone.
            </DialogDescription>
          </DialogHeader>
          <div className="flex gap-3 justify-end mt-4">
            <Button variant="outline" onClick={() => setShowDeleteModal(false)}>
              Cancel
            </Button>
            <Button variant="destructive" onClick={handleDeleteConfirm} disabled={deleting}>
              {deleting ? "Deleting..." : "Delete"}
            </Button>
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}

