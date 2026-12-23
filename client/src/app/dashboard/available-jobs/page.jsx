"use client";

import { useState, useEffect, useRef } from "react";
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
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogFooter,
} from "@/components/ui/dialog";
import { Skeleton } from "@/components/ui/skeleton";
import { Loader2, Trash2, AlertTriangle, CheckCircle, Star } from "lucide-react";
import { api } from "@/lib/api";
import Cookies from "js-cookie";
import { useSocket } from "@/hooks/useSocket";

export default function RequestsPage() {
  const router = useRouter();
  const audioRef = useRef(null);

  const [requests, setRequests] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [searchQuery, setSearchQuery] = useState("");
  const [handymanProfession, setHandymanProfession] = useState("");
  const [playingAudioId, setPlayingAudioId] = useState(null);

  // Modal states
  const [selectedRequest, setSelectedRequest] = useState(null);
  const [applyModalOpen, setApplyModalOpen] = useState(false);
  const [applyFormData, setApplyFormData] = useState({
    price: "",
    eta: "",
    message: "",
  });
  const [applyLoading, setApplyLoading] = useState(false);
  const [deleteConfirmModal, setDeleteConfirmModal] = useState(false);
  const [requestToDelete, setRequestToDelete] = useState(null);
  const [deleting, setDeleting] = useState(false);
  const [assignedRequests, setAssignedRequests] = useState([]);
  const [showReviewModal, setShowReviewModal] = useState(false);
  const [reviewTargetRequest, setReviewTargetRequest] = useState(null);
  const [reviewData, setReviewData] = useState({ rating: 5, comment: "" });
  const [submittingReview, setSubmittingReview] = useState(false);

  const base64ToObjectUrl = (base64String, mime = "audio/mpeg") => {
    const byteChars = atob(base64String);
    const byteNumbers = new Array(byteChars.length);
    for (let i = 0; i < byteChars.length; i++) {
      byteNumbers[i] = byteChars.charCodeAt(i);
    }
    const byteArray = new Uint8Array(byteNumbers);
    const blob = new Blob([byteArray], { type: mime });
    return URL.createObjectURL(blob);
  };

  const calculateAverageRating = (reviews) => {
    if (!reviews || reviews.length === 0) return 0;
    const sum = reviews.reduce((acc, review) => acc + (review.rating || 0), 0);
    return (sum / reviews.length).toFixed(1);
  };

  // WebSocket connection
  const { socket, isConnected } = useSocket();

  // Fetch all requests
  useEffect(() => {
    const fetchRequests = async () => {
      try {
        setLoading(true);
        setError("");
        const handymanId = Cookies.get("id");

        // Fetch open marketplace requests + assigned jobs for this handyman
        const [availableData, handymanRequests] = await Promise.all([
          api.getAvailableRequests(),
          handymanId ? api.getHandymanRequests(handymanId) : Promise.resolve([]),
        ]);

        if (handymanId) {
          const handyman = await api.getHandymanDashboard(handymanId);
          setHandymanProfession(handyman.profession || "");
        }

        setRequests(availableData.requests || availableData || []);
        const assigned = (handymanRequests || []).filter(
          (req) =>
            req.status === "assigned" ||
            (req.status === "completed" && !req.reviewedByHandyman)
        );
        setAssignedRequests(assigned);
      } catch (err) {
        setError(err.message || "Failed to load requests");
      } finally {
        setLoading(false);
      }
    };

    fetchRequests();
  }, []);

  // Listen for WebSocket events
  useEffect(() => {
    if (!socket) return;

    // Listen for new requests
    const handleNewRequest = async (data) => {
      console.log("New request received via WebSocket:", data);
      
      // Only add if it's open and not already in the list
      if (
        data.request &&
        data.request.status === "open" &&
        (!handymanProfession ||
          data.request.aiCategory?.toLowerCase() === handymanProfession.toLowerCase())
      ) {
        setRequests((prev) => {
          // Check if request already exists
          const exists = prev.some((r) => r._id === data.request._id);
          if (!exists) {
            return [data.request, ...prev];
          }
          return prev;
        });
        setSuccess(`New job request available: ${data.request.aiCategory || "Job"}`);
        setTimeout(() => setSuccess(""), 5000);
      }
    };

    // Listen for job assigned (job is no longer available)
    const handleJobAssigned = async (data) => {
      console.log("Job assigned via WebSocket:", data);
      
      // Remove the job from the list if it was assigned
      setRequests((prev) => prev.filter((r) => r._id !== data.jobId));
      setSuccess("A job you were viewing has been assigned to someone else.");
      setTimeout(() => setSuccess(""), 5000);

      // Refresh assigned jobs for this handyman
      try {
        const handymanId = Cookies.get("id");
        if (handymanId) {
          const handymanRequests = await api.getHandymanRequests(handymanId);
          setAssignedRequests(
            (handymanRequests || []).filter(
              (req) =>
                req.status === "assigned" ||
                (req.status === "completed" && !req.reviewedByHandyman)
            )
          );
        }
      } catch (err) {
        console.error("Failed to refresh assigned jobs:", err);
      }
    };

    const handleJobCompleted = async () => {
      try {
        const handymanId = Cookies.get("id");
        if (handymanId) {
          const handymanRequests = await api.getHandymanRequests(handymanId);
          setAssignedRequests(
            (handymanRequests || []).filter(
              (req) =>
                req.status === "assigned" ||
                (req.status === "completed" && !req.reviewedByHandyman)
            )
          );
        }
      } catch (err) {
        console.error("Failed to refresh assigned jobs:", err);
      }
    };

    // Listen for offer created (when handyman applies)
    const handleOfferCreated = async (data) => {
      console.log("Offer created via WebSocket:", data);
      // This is just for confirmation - the job is still available
    };

    socket.on("new-request", handleNewRequest);
    socket.on("job-assigned", handleJobAssigned);
    socket.on("offer-created", handleOfferCreated);
    socket.on("job-completed", handleJobCompleted);

    return () => {
      socket.off("new-request", handleNewRequest);
      socket.off("job-assigned", handleJobAssigned);
      socket.off("offer-created", handleOfferCreated);
      socket.off("job-completed", handleJobCompleted);
    };
  }, [socket, handymanProfession]);

  // Filter and search requests
  const filteredRequests = requests.filter((request) => {
    const matchesSearch =
      request.job?.toLowerCase().includes(searchQuery.toLowerCase()) ||
      request.description?.toLowerCase().includes(searchQuery.toLowerCase()) ||
      request.address?.toLowerCase().includes(searchQuery.toLowerCase());

    return matchesSearch && request.status === "open";
  });

  // Handle audio playback
  const toggleAudio = (request) => {
    if (!request.aiAudio) return;

    if (playingAudioId === request._id) {
      if (audioRef.current) {
        audioRef.current.pause();
      }
      setPlayingAudioId(null);
    } else {
      if (audioRef.current) {
        audioRef.current.pause();
      }
      setPlayingAudioId(request._id);

      setTimeout(() => {
        if (audioRef.current) {
          audioRef.current.src = request.aiAudio;
          audioRef.current.play().catch(() => setError("Failed to play audio"));
        }
      }, 100);
    }
  };

  // Handle apply form
  const handleApplyChange = (field, value) => {
    setApplyFormData((prev) => ({ ...prev, [field]: value }));
  };

  // Submit application
  const handleApplySubmit = async () => {
    if (!applyFormData.price || !applyFormData.eta) {
      setError("Please fill in all required fields");
      return;
    }

    try {
      setApplyLoading(true);
      setError("");

      await api.applyForRequest(
        selectedRequest._id,
        Cookies.get("id"),
        parseFloat(applyFormData.price),
        applyFormData.eta,
        applyFormData.message,
        selectedRequest._id
      );

      setSuccess("Application submitted successfully!");
      setApplyModalOpen(false);
      setApplyFormData({ price: "", eta: "", message: "" });

      // Remove applied request from list
      setRequests(requests.filter((r) => r._id !== selectedRequest._id));

      setTimeout(() => setSuccess(""), 3000);
    } catch (err) {
      setError(err.message || "Failed to apply for request");
    } finally {
      setApplyLoading(false);
    }
  };

  const openApplyModal = (request) => {
    setSelectedRequest(request);
    setApplyModalOpen(true);
  };

  const openReviewModal = (request) => {
    setReviewTargetRequest(request);
    setReviewData({ rating: 5, comment: "" });
    setShowReviewModal(true);
  };

  const handleSubmitClientReview = async () => {
    if (!reviewTargetRequest?.client?._id) {
      setError("Client information not found for this job.");
      return;
    }

    try {
      setSubmittingReview(true);
      const handymanId = Cookies.get("id");

      await api.submitClientReview(
        reviewTargetRequest.client._id,
        reviewData.rating,
        reviewData.comment,
        handymanId
      );
      await api.markJobComplete(reviewTargetRequest._id, "handyman");

      setSuccess("Job marked complete and client review submitted.");
      setShowReviewModal(false);
      setReviewTargetRequest(null);

      const handymanRequests = await api.getHandymanRequests(handymanId);
      setAssignedRequests(
        (handymanRequests || []).filter(
          (req) =>
            req.status === "assigned" ||
            (req.status === "completed" && !req.reviewedByHandyman)
        )
      );
      setTimeout(() => setSuccess(""), 3000);
    } catch (err) {
      setError(err.message || "Failed to submit review and complete job");
    } finally {
      setSubmittingReview(false);
    }
  };

  return (
    <div className="px-4 sm:px-6 py-8">
      <div className="max-w-5xl mx-auto">
        {/* Header */}
        <div className="mb-8">
          <h1 className="text-3xl font-bold text-foreground mb-2">
            Available Job Requests
          </h1>
          <p className="text-muted-foreground">
            Browse and apply to job requests from clients
          </p>
        </div>

        {assignedRequests.length > 0 && (
          <div className="mb-8">
            <h2 className="text-xl font-semibold text-foreground mb-3">
              My Assigned / Pending Review Jobs
            </h2>
            <div className="space-y-3">
              {assignedRequests.map((request) => (
                <Card key={request._id} className="border-border">
                  <CardContent className="pt-5">
                    <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-3">
                      <div>
                        <p className="font-semibold text-foreground">
                          {request.aiCategory || request.job || "Assigned Job"}
                        </p>
                        <p className="text-sm text-muted-foreground">
                          Client: {request.client?.firstName || "N/A"}{" "}
                          {request.client?.lastName || ""}
                        </p>
                        <p className="text-sm text-muted-foreground">
                          {request.address || "No address provided"}
                        </p>
                        {request.reviewedByHandyman && (
                          <span className="inline-block mt-2 text-xs font-medium text-purple-700 bg-purple-100 px-2 py-1 rounded-full">
                            Reviewed
                          </span>
                        )}
                      </div>
                      {!request.reviewedByHandyman && (
                        <Button
                          onClick={() => openReviewModal(request)}
                          className="bg-primary hover:bg-primary/90"
                        >
                          {request.status === "completed"
                            ? "Review Client"
                            : "Mark Complete & Review Client"}
                        </Button>
                      )}
                    </div>
                  </CardContent>
                </Card>
              ))}
            </div>
          </div>
        )}

        {/* Search and Filter */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mb-6">
          <div>
            <Label htmlFor="search" className="text-sm font-medium mb-2 block">
              Search requests
            </Label>
            <Input
              id="search"
              type="text"
              placeholder="Search by job type, location, or description..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="h-11 px-4 border-border bg-background"
            />
          </div>

          <div>
            <Label className="text-sm font-medium mb-2 block">
              Your category (locked)
            </Label>
            <div className="h-11 w-full px-4 rounded-lg border border-border bg-muted text-foreground flex items-center">
              {handymanProfession || "Not set"}
            </div>
          </div>
        </div>

        {/* Alerts */}
        {error && (
          <Alert
            variant="destructive"
            className="mb-6 border-2 border-red-400 bg-gradient-to-r from-red-50 to-orange-50 shadow-lg animate-in slide-in-from-top-2"
          >
            <AlertTriangle className="h-5 w-5 text-red-600" />
            <AlertDescription className="text-red-800 font-semibold text-base py-2">
              <div className="flex items-center gap-2">
                <span className="font-bold">⚠️ Error:</span>
                <span>{error}</span>
              </div>
            </AlertDescription>
          </Alert>
        )}

        {success && (
          <Alert className="mb-6 bg-gradient-to-r from-green-50 to-emerald-50 border-2 border-green-400 shadow-lg animate-in slide-in-from-top-2">
            <CheckCircle className="h-5 w-5 text-green-600" />
            <AlertDescription className="text-green-800 font-semibold text-base py-2">
              <div className="flex items-center gap-2">
                <span className="font-bold">✓ Success:</span>
                <span>{success}</span>
              </div>
            </AlertDescription>
          </Alert>
        )}

        {/* Loading State */}
        {loading && (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {[...Array(6)].map((_, i) => (
              <Card key={i} className="overflow-hidden">
                <CardHeader>
                  <Skeleton className="h-5 w-3/4 mb-2" />
                  <Skeleton className="h-4 w-full" />
                </CardHeader>
                <CardContent className="space-y-4">
                  <Skeleton className="h-4 w-full" />
                  <Skeleton className="h-4 w-full" />
                  <Skeleton className="h-10 w-full" />
                </CardContent>
              </Card>
            ))}
          </div>
        )}

        {/* Requests Grid */}
        {!loading && filteredRequests.length > 0 && (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {filteredRequests.map((request) => (
              <Card
                key={request._id}
                className="overflow-hidden hover:shadow-xl hover:scale-[1.02] transition-all duration-300 border-border hover:border-primary/20"
              >
                <CardHeader className="pb-3">
                  <div className="flex items-start justify-between">
                    <div className="flex-1">
                      <CardTitle className="text-lg">
                        {request.aiCategory || "Job Request"}
                      </CardTitle>
                      <CardDescription className="text-sm mt-1">
                        Posted{" "}
                        {new Date(request.creationDate).toLocaleDateString()}
                      </CardDescription>
                    </div>
                    {request.aiAudio && (
                      <button
                        onClick={() => toggleAudio(request)}
                        className="ml-2 p-2 rounded-lg hover:bg-muted transition-colors"
                        title="Play Urdu summary"
                      >
                        <svg
                          className="w-5 h-5 text-foreground"
                          fill={
                            playingAudioId === request._id
                              ? "currentColor"
                              : "none"
                          }
                          stroke="currentColor"
                          viewBox="0 0 24 24"
                        >
                          <path
                            strokeLinecap="round"
                            strokeLinejoin="round"
                            strokeWidth={2}
                            d="M9 5l7 7-7 7V5z"
                          />
                        </svg>
                      </button>
                    )}
                  </div>
                </CardHeader>

                <CardContent className="space-y-4">
                  {/* AI Summary */}
                  {request.aiSummary && (
                    <div className="p-3 bg-muted rounded-lg">
                      <p className="text-sm font-medium text-foreground mb-1">
                        Urdu Summary:
                      </p>
                      <p className="text-sm text-muted-foreground">
                        {request.aiSummary}
                      </p>
                    </div>
                  )}

                  {/* Original Problem */}
                  <div>
                    <p className="text-sm font-medium text-foreground mb-1">
                      Problem:
                    </p>
                    <p className="text-sm text-muted-foreground line-clamp-2">
                      {request.job}
                    </p>
                  </div>

                  {request.client && (
                    <div className="p-3 bg-muted/50 rounded-lg">
                      <p className="text-sm font-medium text-foreground">
                        Client: {request.client.firstName || "N/A"} {request.client.lastName || ""}
                      </p>
                      <p className="text-xs text-muted-foreground mt-1 flex items-center gap-1">
                        <Star className="w-3.5 h-3.5 text-yellow-500 fill-yellow-500" />
                        {calculateAverageRating(request.client.reviews) > 0
                          ? `${calculateAverageRating(request.client.reviews)} / 5.0`
                          : "No ratings yet"}
                      </p>
                    </div>
                  )}

                  {request.aiAudio && (
                    <div>
                      <p className="text-sm font-semibold text-muted-foreground mb-2">
                        Audio Summary:
                      </p>
                      <audio
                        controls
                        className="w-full"
                        src={base64ToObjectUrl(request.aiAudio)}
                      />
                    </div>
                  )}

                  {/* Description */}
                  {request.description && (
                    <div>
                      <p className="text-sm font-medium text-foreground mb-1">
                        Details:
                      </p>
                      <p className="text-sm text-muted-foreground line-clamp-2">
                        {request.description}
                      </p>
                    </div>
                  )}

                  {/* Location */}
                  {request.address && (
                    <div className="flex items-center gap-2 text-sm">
                      <svg
                        className="w-4 h-4 text-muted-foreground"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path
                          strokeLinecap="round"
                          strokeLinejoin="round"
                          strokeWidth={2}
                          d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z"
                        />
                        <path
                          strokeLinecap="round"
                          strokeLinejoin="round"
                          strokeWidth={2}
                          d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"
                        />
                      </svg>
                      <span className="text-muted-foreground">
                        {request.address}
                      </span>
                    </div>
                  )}

                  {/* Request Date */}
                  <div className="flex items-center gap-2 text-sm">
                    <svg
                      className="w-4 h-4 text-muted-foreground"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        strokeLinecap="round"
                        strokeLinejoin="round"
                        strokeWidth={2}
                        d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
                      />
                    </svg>
                    <span className="text-muted-foreground">
                      {new Date(request.date).toLocaleDateString()}
                    </span>
                  </div>

                  {/* Action Buttons */}
                  <div className="flex gap-2">
                    <Button
                      onClick={() => openApplyModal(request)}
                      className="flex-1 h-10 bg-gradient-to-r from-green-600 to-emerald-600 hover:from-green-700 hover:to-emerald-700 dark:from-green-500 dark:to-emerald-500 dark:hover:from-green-600 dark:hover:to-emerald-600 text-white font-semibold rounded-lg transition-all hover:scale-110 active:scale-95 shadow-lg hover:shadow-xl"
                    >
                      <svg className="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                      </svg>
                      Apply Now
                    </Button>
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => {
                        setRequestToDelete(request);
                        setDeleteConfirmModal(true);
                      }}
                      className="h-10 px-3 border-destructive text-destructive hover:bg-destructive hover:text-white transition-all hover:scale-105 active:scale-95"
                      title="Remove from my view"
                    >
                      <Trash2 className="w-4 h-4" />
                    </Button>
                  </div>
                </CardContent>
              </Card>
            ))}
          </div>
        )}

        {/* Empty State */}
        {!loading && filteredRequests.length === 0 && (
          <div className="text-center py-12">
            <div className="inline-flex items-center justify-center w-16 h-16 bg-muted rounded-full mb-4">
              <svg
                className="w-8 h-8 text-muted-foreground"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={2}
                  d="M9.172 16.172a4 4 0 015.656 0M9 10h.01M15 10h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
            </div>
            <h3 className="text-lg font-semibold text-foreground mb-1">
              No requests found
            </h3>
            <p className="text-muted-foreground">
              Try adjusting your search or check back later
            </p>
          </div>
        )}
      </div>

      {/* Hidden Audio Element */}
      <audio ref={audioRef} onEnded={() => setPlayingAudioId(null)} />

      {/* Client Review Modal */}
      <Dialog open={showReviewModal} onOpenChange={setShowReviewModal}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle>Review Client & Complete Job</DialogTitle>
            <DialogDescription>
              Submit your review for the client before marking this job as completed.
            </DialogDescription>
          </DialogHeader>

          {reviewTargetRequest && (
            <div className="space-y-4 py-2">
              <div>
                <Label>Client</Label>
                <p className="text-sm font-medium mt-1">
                  {reviewTargetRequest.client?.firstName || "N/A"}{" "}
                  {reviewTargetRequest.client?.lastName || ""}
                </p>
              </div>

              <div>
                <Label>Rating *</Label>
                <div className="flex gap-2 mt-2">
                  {[1, 2, 3, 4, 5].map((rating) => (
                    <button
                      key={rating}
                      type="button"
                      onClick={() => setReviewData({ ...reviewData, rating })}
                      className="focus:outline-none"
                    >
                      <Star
                        className={`w-7 h-7 ${
                          rating <= reviewData.rating
                            ? "text-yellow-500 fill-yellow-500"
                            : "text-gray-300"
                        }`}
                      />
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <Label htmlFor="clientReviewComment">Comment</Label>
                <textarea
                  id="clientReviewComment"
                  value={reviewData.comment}
                  onChange={(e) =>
                    setReviewData({ ...reviewData, comment: e.target.value })
                  }
                  className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary resize-none mt-2"
                  rows="4"
                  placeholder="Share your experience with this client..."
                />
              </div>
            </div>
          )}

          <DialogFooter>
            <Button
              variant="outline"
              onClick={() => {
                setShowReviewModal(false);
                setReviewTargetRequest(null);
                setReviewData({ rating: 5, comment: "" });
              }}
              disabled={submittingReview}
            >
              Cancel
            </Button>
            <Button
              onClick={handleSubmitClientReview}
              disabled={submittingReview}
              className="bg-primary hover:bg-primary/90"
            >
              {submittingReview ? "Submitting..." : "Submit Review & Complete"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Apply Modal */}
      <Dialog open={applyModalOpen} onOpenChange={setApplyModalOpen}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle className="text-2xl">Submit Your Bid</DialogTitle>
            <DialogDescription className="text-base">
              Provide your quote and estimated completion time for this job
            </DialogDescription>
          </DialogHeader>

          {selectedRequest && (
            <div className="space-y-6 py-4">
              {/* Request Summary Card */}
              <Card className="border-2 bg-gradient-to-br from-primary/5 to-primary/10">
                <CardContent className="pt-6">
                  <div className="flex items-start justify-between mb-3">
                    <div>
                      <h3 className="font-bold text-lg text-foreground mb-1">
                        {selectedRequest.aiCategory || "Job Request"}
                      </h3>
                      <p className="text-sm text-muted-foreground line-clamp-2">
                        {selectedRequest.aiSummary || selectedRequest.job}
                      </p>
                    </div>
                  </div>
                  {selectedRequest.address && (
                    <div className="flex items-center gap-2 mt-3 pt-3 border-t border-border/50">
                      <svg
                        className="w-4 h-4 text-muted-foreground"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path
                          strokeLinecap="round"
                          strokeLinejoin="round"
                          strokeWidth={2}
                          d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z"
                        />
                        <path
                          strokeLinecap="round"
                          strokeLinejoin="round"
                          strokeWidth={2}
                          d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"
                        />
                      </svg>
                      <span className="text-sm text-muted-foreground">
                        {selectedRequest.address}
                      </span>
                    </div>
                  )}
                </CardContent>
              </Card>

              {/* Apply Form */}
              <div className="space-y-5">
                <div>
                  <Label htmlFor="price" className="text-sm font-semibold mb-2 block">
                    💰 Your Price Quote *
                  </Label>
                  <div className="relative">
                    <div className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground font-medium">
                      PKR
                    </div>
                    <Input
                      id="price"
                      type="number"
                      placeholder="0.00"
                      value={applyFormData.price}
                      onChange={(e) =>
                        handleApplyChange("price", e.target.value)
                      }
                      className="h-12 pl-16 pr-4 border-2 border-border focus:border-primary text-lg font-medium"
                      min="0"
                      step="0.01"
                    />
                  </div>
                  <p className="text-xs text-muted-foreground mt-1">
                    Enter the total amount you'll charge for this job
                  </p>
                </div>

                <div>
                  <Label htmlFor="eta" className="text-sm font-semibold mb-2 block">
                    ⏱️ Estimated Completion Time *
                  </Label>
                  <Input
                    id="eta"
                    type="text"
                    placeholder="e.g., 2 hours, 1 day, 3 days"
                    value={applyFormData.eta}
                    onChange={(e) => handleApplyChange("eta", e.target.value)}
                    className="h-12 px-4 border-2 border-border focus:border-primary"
                  />
                  <p className="text-xs text-muted-foreground mt-1">
                    How long will it take to complete this job?
                  </p>
                </div>

                <div>
                  <Label htmlFor="message" className="text-sm font-semibold mb-2 block">
                    📝 Additional Notes (Optional)
                  </Label>
                  <textarea
                    id="message"
                    placeholder="Add any relevant information, questions, or special requirements..."
                    value={applyFormData.message}
                    onChange={(e) =>
                      handleApplyChange("message", e.target.value)
                    }
                    className="w-full px-4 py-3 border-2 border-border rounded-lg bg-background text-foreground text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary resize-none"
                    rows="4"
                  />
                  <p className="text-xs text-muted-foreground mt-1">
                    Help the client understand your approach or ask clarifying questions
                  </p>
                </div>
              </div>
            </div>
          )}

          <DialogFooter className="gap-2 sm:gap-0">
            <Button
              variant="outline"
              onClick={() => {
                setApplyModalOpen(false);
                setApplyFormData({ price: "", eta: "", message: "" });
              }}
              className="px-6 h-11 transition-all hover:scale-105 active:scale-95"
            >
              Cancel
            </Button>
            <Button
              onClick={handleApplySubmit}
              disabled={applyLoading || !applyFormData.price || !applyFormData.eta}
              className="px-6 h-11 bg-primary hover:bg-primary-dark text-white font-medium disabled:opacity-50 transition-all hover:scale-105 active:scale-95 shadow-md hover:shadow-lg disabled:hover:scale-100"
            >
              {applyLoading ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Submitting...
                </>
              ) : (
                "Submit Bid"
              )}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Delete Confirmation Modal */}
      <Dialog open={deleteConfirmModal} onOpenChange={setDeleteConfirmModal}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <AlertTriangle className="w-5 h-5 text-destructive" />
              Remove Request
            </DialogTitle>
            <DialogDescription>
              Are you sure you want to remove this request from your view? This won't affect the actual request, but it will be hidden from your available jobs list.
            </DialogDescription>
          </DialogHeader>

          {requestToDelete && (
            <div className="py-4">
              <p className="text-sm font-medium mb-2">
                {requestToDelete.aiCategory || "Job Request"}
              </p>
              <p className="text-sm text-muted-foreground">
                {requestToDelete.aiSummary || requestToDelete.job}
              </p>
            </div>
          )}

          <DialogFooter>
            <Button
              variant="outline"
              onClick={() => {
                setDeleteConfirmModal(false);
                setRequestToDelete(null);
              }}
              disabled={deleting}
              className="transition-all hover:scale-105 active:scale-95"
            >
              Cancel
            </Button>
            <Button
              variant="destructive"
              onClick={async () => {
                try {
                  setDeleting(true);
                  // Remove from local state (this is just hiding it, not deleting from DB)
                  setRequests(requests.filter((r) => r._id !== requestToDelete._id));
                  setSuccess("Request removed from your view");
                  setDeleteConfirmModal(false);
                  setRequestToDelete(null);
                  setTimeout(() => setSuccess(""), 3000);
                } catch (err) {
                  setError("Failed to remove request");
                } finally {
                  setDeleting(false);
                }
              }}
              disabled={deleting}
              className="transition-all hover:scale-105 active:scale-95 disabled:hover:scale-100"
            >
              {deleting ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Removing...
                </>
              ) : (
                "Remove"
              )}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
