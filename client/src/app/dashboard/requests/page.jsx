"use client";

import { useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogFooter,
} from "@/components/ui/dialog";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { api } from "@/lib/api";
import Link from "next/link";
import { SkeletonCard } from "@/components/skeleton-loader";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Loader2, Mic, Square, Play, Trash2, Star, Clock, CheckCircle, XCircle, AlertTriangle } from "lucide-react";
import Cookies from "js-cookie";
import { Gmap } from "@/components/gmap";
import { useSocket } from "@/hooks/useSocket";

const AREAS = [
  "Islamabad",
  "Rawalpindi",
  "Lahore",
  "Karachi",
  "Peshawar",
  "Quetta",
  "Multan",
];

const AI_API_URL =
  process.env.NEXT_PUBLIC_AI_API_URL || "http://localhost:8000";

export default function MyRequestsPage({ params }) {
  const { id } = params || {};
  const userId = id || Cookies.get("id");
  const [loading, setLoading] = useState(true);
  const [client, setClient] = useState(null);
  const [requests, setRequests] = useState([]);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [creating, setCreating] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [selectedRequest, setSelectedRequest] = useState(null);
  const [showOffersModal, setShowOffersModal] = useState(false);
  const [offers, setOffers] = useState([]);
  const [loadingOffers, setLoadingOffers] = useState(false);
  const [statusFilter, setStatusFilter] = useState("all"); // all, open, assigned, completed
  const [showReviewModal, setShowReviewModal] = useState(false);
  const [reviewData, setReviewData] = useState({ rating: 5, comment: "" });
  const [reviewingJob, setReviewingJob] = useState(null);
  const [deleteConfirmModal, setDeleteConfirmModal] = useState(false);
  const [requestToDelete, setRequestToDelete] = useState(null);
  const [deleting, setDeleting] = useState(false);

  const [aiProcessing, setAiProcessing] = useState(false);
  const [aiProfession, setAiProfession] = useState("");
  const [aiUrduSummary, setAiUrduSummary] = useState("");
  const [aiAudioUrl, setAiAudioUrl] = useState(null);
  const [aiAudioBase64, setAiAudioBase64] = useState("");
  const [aiComplete, setAiComplete] = useState(false);
  const [aiRawInput, setAiRawInput] = useState("");
  const [showManualFallback, setShowManualFallback] = useState(false);
  const [manualProblem, setManualProblem] = useState("");
  const [postingMode, setPostingMode] = useState("ai");

  // Audio recording states
  const [isRecording, setIsRecording] = useState(false);
  const [recordedAudio, setRecordedAudio] = useState(null);
  const [recordedAudioUrl, setRecordedAudioUrl] = useState(null);
  const [mediaRecorder, setMediaRecorder] = useState(null);
  const [recordingDuration, setRecordingDuration] = useState(0);
  const [recordingTimer, setRecordingTimer] = useState(null);

  const [formData, setFormData] = useState({
    description: "",
    location: "",
    details: "",
    budget: "",
    area: "",
  });

  const [aiFormData, setAiFormData] = useState({
    area: "",
  });

  // WebSocket connection
  const { socket, isConnected } = useSocket();

  useEffect(() => {
    const fetchData = async () => {
      try {
        setLoading(true);
        const data = await api.fetchAllRequests();
        console.log("Fetched requests data:", data);
        setClient(data);
        setRequests(data.data);
      } catch (err) {
        setError("Failed to load data");
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    if (userId) {
      fetchData();
    }
  }, [userId]);

  // Listen for WebSocket events
  useEffect(() => {
    if (!socket) return;

    // Listen for new offers on any of the user's requests
    const handleNewOffer = async (data) => {
      console.log("New offer received via WebSocket:", data);
      
      // Refresh the requests to get updated offers
      try {
        const updatedData = await api.fetchAllRequests();
        setRequests(updatedData.data);
        
        // If the offers modal is open for the same job, refresh the offers
        if (showOffersModal && selectedRequest?.request?._id === data.jobId) {
          const requestData = updatedData.data.find(
            (r) => r.request._id === data.jobId
          );
          if (requestData) {
            setOffers(requestData.applications || []);
          }
        }
        
        setSuccess(`New offer received for your job!`);
        setTimeout(() => setSuccess(""), 5000);
      } catch (err) {
        console.error("Error refreshing requests:", err);
      }
    };

    // Listen for offer accepted events
    const handleOfferAccepted = async (data) => {
      console.log("Offer accepted via WebSocket:", data);
      
      // Refresh the requests
      try {
        const updatedData = await api.fetchAllRequests();
        setRequests(updatedData.data);
        setSuccess(`An offer was accepted for your job!`);
        setTimeout(() => setSuccess(""), 5000);
      } catch (err) {
        console.error("Error refreshing requests:", err);
      }
    };

    // Listen for new request created (if user creates one)
    const handleRequestCreated = async (data) => {
      console.log("Request created via WebSocket:", data);
      
      // Refresh the requests
      try {
        const updatedData = await api.fetchAllRequests();
        setRequests(updatedData.data);
      } catch (err) {
        console.error("Error refreshing requests:", err);
      }
    };

    // Listen for job completed events
    const handleJobCompleted = async (data) => {
      console.log("Job completed via WebSocket:", data);
      
      // Refresh the requests
      try {
        const updatedData = await api.fetchAllRequests();
        setRequests(updatedData.data);
      } catch (err) {
        console.error("Error refreshing requests:", err);
      }
    };

    // Listen for review updates on handymen (when viewing offers)
    const handleHandymanReviewUpdated = async (data) => {
      console.log("Handyman review updated via WebSocket:", data);
      
      // If offers modal is open, refresh the offers to show updated ratings
      if (showOffersModal && selectedRequest?.request?._id) {
        try {
          const offersResponse = await api.getJobOffers(selectedRequest.request._id);
          setOffers(offersResponse.offers || []);
        } catch (err) {
          console.error("Error refreshing offers:", err);
        }
      }
    };

    socket.on("new-offer", handleNewOffer);
    socket.on("offer-accepted", handleOfferAccepted);
    socket.on("request-created", handleRequestCreated);
    socket.on("job-completed", handleJobCompleted);
    socket.on("handyman-review-updated", handleHandymanReviewUpdated);

    return () => {
      socket.off("new-offer", handleNewOffer);
      socket.off("offer-accepted", handleOfferAccepted);
      socket.off("request-created", handleRequestCreated);
      socket.off("job-completed", handleJobCompleted);
      socket.off("handyman-review-updated", handleHandymanReviewUpdated);
    };
  }, [socket, showOffersModal, selectedRequest]);

  // Cleanup audio URLs on unmount
  useEffect(() => {
    return () => {
      if (recordedAudioUrl) {
        URL.revokeObjectURL(recordedAudioUrl);
      }
      if (aiAudioUrl) {
        URL.revokeObjectURL(aiAudioUrl);
      }
      if (mediaRecorder && mediaRecorder.state !== "inactive") {
        mediaRecorder.stop();
      }
      if (recordingTimer) {
        clearInterval(recordingTimer);
      }
    };
  }, [recordedAudioUrl, aiAudioUrl, mediaRecorder, recordingTimer]);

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

  const handleCreateRequest = async (e) => {
    e.preventDefault();
    if (!formData.description || !formData.location || !formData.area) {
      setError("Please fill in all required fields");
      return;
    }

    try {
      setCreating(true);
      setError("");
      await api.createRequest({ ...formData, client: id });
      setSuccess("Job posted successfully! Handymen can now apply.");
      setFormData({
        description: "",
        location: "",
        details: "",
        budget: "",
        area: "",
      });
      setShowCreateModal(false);
      setTimeout(() => setSuccess(""), 3000);
    } catch (err) {
      setError("Failed to create request");
    } finally {
      setCreating(false);
    }
  };

  const startRecording = async () => {
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      
      // Try to find a supported mimeType
      let mimeType = "audio/webm;codecs=opus";
      if (!MediaRecorder.isTypeSupported(mimeType)) {
        mimeType = "audio/webm";
        if (!MediaRecorder.isTypeSupported(mimeType)) {
          mimeType = "audio/mp4";
          if (!MediaRecorder.isTypeSupported(mimeType)) {
            mimeType = ""; // Use default
          }
        }
      }
      
      const recorder = new MediaRecorder(stream, mimeType ? { mimeType } : undefined);

      const chunks = [];
      recorder.ondataavailable = (e) => {
        if (e.data.size > 0) {
          chunks.push(e.data);
        }
      };

      recorder.onstop = () => {
        const blob = new Blob(chunks, { type: "audio/webm" });
        const audioUrl = URL.createObjectURL(blob);
        setRecordedAudio(blob);
        setRecordedAudioUrl(audioUrl);
        stream.getTracks().forEach((track) => track.stop());
      };

      recorder.start();
      setMediaRecorder(recorder);
      setIsRecording(true);
      setRecordingDuration(0);

      // Start timer
      const timer = setInterval(() => {
        setRecordingDuration((prev) => prev + 1);
      }, 1000);
      setRecordingTimer(timer);
    } catch (err) {
      console.error("Error accessing microphone:", err);
      setError("Failed to access microphone. Please grant microphone permissions.");
    }
  };

  const stopRecording = () => {
    if (mediaRecorder && mediaRecorder.state !== "inactive") {
      mediaRecorder.stop();
      setIsRecording(false);
      if (recordingTimer) {
        clearInterval(recordingTimer);
        setRecordingTimer(null);
      }
    }
  };

  const deleteRecording = () => {
    if (recordedAudioUrl) {
      URL.revokeObjectURL(recordedAudioUrl);
    }
    setRecordedAudio(null);
    setRecordedAudioUrl(null);
    setRecordingDuration(0);
  };

  const formatDuration = (seconds) => {
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${mins}:${secs.toString().padStart(2, "0")}`;
  };

  const handleProcessAI = async (e) => {
    e.preventDefault();
    if (!recordedAudio || !aiFormData.area) {
      setError("Please record an audio message and select an area");
      return;
    }

    try {
      setAiProcessing(true);
      setError("");
      console.log("[v0] Starting AI processing with audio file");

      // Convert blob to File for FormData
      // Use appropriate extension based on blob type
      const extension = recordedAudio.type.includes("mp4") ? "m4a" : 
                       recordedAudio.type.includes("webm") ? "webm" : "wav";
      const audioFile = new File([recordedAudio], `recording.${extension}`, {
        type: recordedAudio.type,
      });

      // Create FormData with audio file
      const formData = new FormData();
      formData.append("file", audioFile);

      const response = await fetch(`${AI_API_URL}/dispatch_job/`, {
        method: "POST",
        body: formData,
      });

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}));
        throw new Error(
          errorData.detail || errorData.message || "AI processing failed"
        );
      }

      const data = await response.json();
      console.log("[v0] AI response received:", data);

      // Handle different response statuses
      if (data.status === "error") {
        throw new Error(data.message || "AI processing failed");
      }

      if (data.status === "INVALID" || data.status === "UNCLEAR") {
        const errorMessage = data.message || data.refusal_reason || "The audio could not be processed. Please try again.";
        // Make error messages more user-friendly
        let friendlyMessage = errorMessage;
        if (errorMessage.toLowerCase().includes("vague") || errorMessage.toLowerCase().includes("unclear")) {
          friendlyMessage = "Your audio input was not clear enough. Please try recording again with more specific details about the problem (e.g., 'My kitchen sink is leaking' instead of just 'hello').";
        } else if (errorMessage.toLowerCase().includes("invalid") || errorMessage.toLowerCase().includes("gibberish")) {
          friendlyMessage = "We couldn't understand your audio. Please make sure you're speaking clearly and describing a home repair or maintenance issue.";
        }
        setError(friendlyMessage);
        setShowManualFallback(true);
        return;
      }

      if (data.status !== "VALID") {
        throw new Error("Unexpected response from AI service");
      }

      setAiProfession(data.category || "");
      setAiUrduSummary(data.urduSummary || "");
      setAiAudioBase64(data.audioBase64 || "");
      setAiRawInput(data.transcript || "");
      setShowManualFallback(false);

      if (data.audioBase64) {
        const url = base64ToObjectUrl(data.audioBase64);
        setAiAudioUrl(url);
      }

      // Don't create job yet - wait for user to click "Done"
      setAiComplete(true);
      setSuccess("AI analysis complete! Review the results and click 'Done' to post the job.");
    } catch (err) {
      console.error("[v0] AI processing error:", err);
      setError(err.message || "AI processing failed. Please try again.");
      setShowManualFallback(true);
    } finally {
      setAiProcessing(false);
    }
  };

  const createJobFromAI = async (aiData) => {
    try {
      const payload = {
        description: `${aiData.category} - ${aiData.urduSummary?.substring(
          0,
          50
        )}...`,
        details: "", // Audio-based input, no text details
        location: aiFormData.area,
        area: aiFormData.area,
        category: aiData.category,
        urduSummary: aiData.urduSummary,
        audioBase64: aiData.audioBase64,
        rawInput: aiData.rawInput || aiRawInput || manualProblem || "",
        client: Cookies.get("id"),
      };

      console.log("[v0] Creating job with payload:", payload);

      await api.createRequest(payload);
      console.log("[v0] Job created from AI");
    } catch (err) {
      console.error("[v0] Failed to create AI job:", err);
      throw err;
    }
  };

  const handleProcessManualAI = async (e) => {
    e.preventDefault();
    if (!manualProblem.trim() || !aiFormData.area) {
      setError("Please type your problem and select an area");
      return;
    }

    try {
      setAiProcessing(true);
      setError("");

      const response = await fetch(`${AI_API_URL}/dispatch_text/`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ text: manualProblem.trim() }),
      });

      const data = await response.json().catch(() => ({}));

      // Handle soft rejections (UNCLEAR / INVALID) gracefully — same as audio path
      if (data.status === "INVALID" || data.status === "UNCLEAR") {
        const rawMsg = data.message || data.detail || "";
        let friendlyMessage = rawMsg ||
          "We couldn't understand your request. Please describe a specific home repair issue (e.g. 'My bathroom tap is leaking').";
        setError(friendlyMessage);
        setShowManualFallback(true);
        return;
      }

      if (!response.ok) {
        throw new Error(data.detail || data.message || "AI processing failed");
      }

      setAiProfession(data.category || "");
      setAiUrduSummary(data.urduSummary || "");
      setAiAudioBase64(data.audioBase64 || "");
      setAiRawInput(data.transcript || manualProblem.trim());
      if (data.audioBase64) {
        const url = base64ToObjectUrl(data.audioBase64);
        setAiAudioUrl(url);
      }
      setAiComplete(true);
      setSuccess("AI analysis complete! Review and click 'Done' to post.");
    } catch (err) {
      setError(err.message || "Manual AI processing failed");
    } finally {
      setAiProcessing(false);
    }
  };

  const handleResetAI = () => {
    setAiFormData({ area: "" });
    setAiProfession("");
    setAiUrduSummary("");
    setAiAudioBase64("");
    setAiRawInput("");
    setManualProblem("");
    setShowManualFallback(false);
    if (aiAudioUrl) {
      URL.revokeObjectURL(aiAudioUrl);
      setAiAudioUrl(null);
    }
    deleteRecording();
    setAiComplete(false);
  };

  const handleViewOffers = async (request) => {
    try {
      setShowOffersModal(true);
      setSelectedRequest(request);
      setLoadingOffers(true);
      
      // Fetch offers from API to get populated reviews
      const offersResponse = await api.getJobOffers(request.request._id);
      setOffers(offersResponse.offers || request.applications || []);
    } catch (err) {
      setError("Failed to load offers");
      // Fallback to applications if API fails
      setOffers(request.applications || []);
    } finally {
      setLoadingOffers(false);
    }
  };

  if (loading) {
    return (
      <div className="px-4 sm:px-6 py-8">
        <SkeletonCard />
      </div>
    );
  }

  return (
    <div>
      <main className="px-4 sm:px-6 py-8 max-w-5xl">
        <div className="mb-8 flex flex-col sm:flex-row justify-between items-start sm:items-center gap-4">
          <div>
            <h1 className="text-3xl font-bold text-foreground mb-2">
              My Requests
            </h1>
            <p className="text-muted-foreground">
              Post jobs and manage offers from handymen
            </p>
          </div>
          <Button
            onClick={() => {
              setShowCreateModal(true);
              setPostingMode("manual");
              setError("");
            }}
            className="bg-gradient-to-r from-blue-600 to-purple-600 hover:from-blue-700 hover:to-purple-700 dark:from-blue-500 dark:to-purple-500 dark:hover:from-blue-600 dark:hover:to-purple-600 text-white font-semibold w-full sm:w-auto transition-all hover:scale-110 active:scale-95 shadow-lg hover:shadow-xl px-6 py-3 rounded-lg text-base"
          >
            <svg className="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 4v16m8-8H4" />
            </svg>
            Post a Job
          </Button>
        </div>

        {/* Status Filter */}
        <div className="mb-6 flex flex-wrap gap-3">
          <Button
            variant={statusFilter === "all" ? "default" : "outline"}
            size="sm"
            onClick={() => setStatusFilter("all")}
            className={`rounded-full transition-all hover:scale-110 active:scale-95 font-medium ${
              statusFilter === "all" 
                ? "bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 dark:from-indigo-500 dark:to-purple-500 dark:hover:from-indigo-600 dark:hover:to-purple-600 text-white shadow-md" 
                : "hover:bg-indigo-50 dark:hover:bg-indigo-900/30 hover:border-indigo-300 dark:hover:border-indigo-600 hover:text-indigo-700 dark:hover:text-indigo-300"
            }`}
          >
            All
          </Button>
          <Button
            variant={statusFilter === "open" ? "default" : "outline"}
            size="sm"
            onClick={() => setStatusFilter("open")}
            className={`rounded-full transition-all hover:scale-110 active:scale-95 font-medium ${
              statusFilter === "open" 
                ? "bg-gradient-to-r from-yellow-500 to-orange-500 hover:from-yellow-600 hover:to-orange-600 dark:from-yellow-400 dark:to-orange-400 dark:hover:from-yellow-500 dark:hover:to-orange-500 text-white shadow-md" 
                : "hover:bg-yellow-50 dark:hover:bg-yellow-900/30 hover:border-yellow-300 dark:hover:border-yellow-600 hover:text-yellow-700 dark:hover:text-yellow-300"
            }`}
          >
            <Clock className="w-4 h-4 mr-1" />
            Open
          </Button>
          <Button
            variant={statusFilter === "assigned" ? "default" : "outline"}
            size="sm"
            onClick={() => setStatusFilter("assigned")}
            className={`rounded-full transition-all hover:scale-110 active:scale-95 font-medium ${
              statusFilter === "assigned" 
                ? "bg-gradient-to-r from-green-500 to-emerald-500 hover:from-green-600 hover:to-emerald-600 dark:from-green-400 dark:to-emerald-400 dark:hover:from-green-500 dark:hover:to-emerald-500 text-white shadow-md" 
                : "hover:bg-green-50 dark:hover:bg-green-900/30 hover:border-green-300 dark:hover:border-green-600 hover:text-green-700 dark:hover:text-green-300"
            }`}
          >
            <CheckCircle className="w-4 h-4 mr-1" />
            Assigned
          </Button>
          <Button
            variant={statusFilter === "completed" ? "default" : "outline"}
            size="sm"
            onClick={() => setStatusFilter("completed")}
            className={`rounded-full transition-all hover:scale-110 active:scale-95 font-medium ${
              statusFilter === "completed" 
                ? "bg-gradient-to-r from-blue-500 to-cyan-500 hover:from-blue-600 hover:to-cyan-600 dark:from-blue-400 dark:to-cyan-400 dark:hover:from-blue-500 dark:hover:to-cyan-500 text-white shadow-md" 
                : "hover:bg-blue-50 dark:hover:bg-blue-900/30 hover:border-blue-300 dark:hover:border-blue-600 hover:text-blue-700 dark:hover:text-blue-300"
            }`}
          >
            Completed
          </Button>
        </div>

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

        {requests.length === 0 ? (
          <Card className="text-center py-12">
            <CardContent>
              <p className="text-muted-foreground mb-4">No jobs posted yet</p>
              <Button
                onClick={() => {
                  setShowCreateModal(true);
                  setPostingMode("manual");
                }}
                className="bg-primary hover:bg-primary-dark text-white font-medium transition-all hover:scale-105 active:scale-95 shadow-md hover:shadow-lg"
              >
                Post Your First Job
              </Button>
            </CardContent>
          </Card>
        ) : (
          <div className="space-y-4">
            {requests
              .filter((r) => {
                if (statusFilter === "all") return true;
                return r.request.status === statusFilter;
              })
              .map((request) => (
              <Card
                key={request.request._id}
                className="hover:shadow-xl hover:scale-[1.01] transition-all duration-300 border-border hover:border-primary/20"
              >
                <CardHeader className="flex flex-col sm:flex-row justify-between items-start gap-4 pb-3">
                  <div className="flex-1">
                    <div className="flex items-start justify-between gap-2 mb-2">
                      <CardTitle className="text-xl">{request.request.aiCategory || "Job Request"}</CardTitle>
                      <div className="flex flex-col gap-2 items-end">
                        {request.request.status === "assigned" ? (
                          <span className="flex items-center gap-1 text-sm font-medium text-green-700 bg-green-100 px-3 py-1 rounded-full whitespace-nowrap">
                            <CheckCircle className="w-4 h-4" />
                            Assigned
                          </span>
                        ) : request.request.status === "completed" ? (
                          <span className="flex items-center gap-1 text-sm font-medium text-blue-700 bg-blue-100 px-3 py-1 rounded-full whitespace-nowrap">
                            <CheckCircle className="w-4 h-4" />
                            Completed
                          </span>
                        ) : (
                          <span className="flex items-center gap-1 text-sm font-medium text-yellow-700 bg-yellow-100 px-3 py-1 rounded-full whitespace-nowrap">
                            <Clock className="w-4 h-4" />
                            Open
                          </span>
                        )}
                        {request.request.reviewedByClient && (
                          <span className="text-xs font-medium text-purple-700 bg-purple-100 px-2 py-1 rounded-full">
                            Reviewed
                          </span>
                        )}
                      </div>
                    </div>
                    <p className="text-sm text-muted-foreground mt-1 line-clamp-2">
                      {request.request.aiSummary || request.request.job}
                    </p>
                    {request.request.status !== "open" && request.request.handyman && (
                      <div className="text-xs text-muted-foreground mt-2 space-y-1">
                        <p>
                          Handyman: {request.request.handyman.firstName} {request.request.handyman.lastName}
                        </p>
                        <p>Email: {request.request.handyman.email || "N/A"}</p>
                        <p>Contact: {request.request.handyman.phoneNumber || "N/A"}</p>
                        <p>
                          Accepted Price: PKR {request.request.acceptedOffer?.price ?? "N/A"}
                        </p>
                      </div>
                    )}
                  </div>

                  <div className="flex flex-col sm:flex-row gap-2 w-full sm:w-auto">
                    {request.request.status === "open" && (
                      <>
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() => handleViewOffers(request)}
                          className="w-full sm:w-auto transition-all hover:scale-105 active:scale-95 hover:bg-primary hover:text-white"
                        >
                          View Offers ({request.applications?.length || 0})
                        </Button>
                        <Button
                          variant="destructive"
                          size="sm"
                          onClick={() => {
                            setRequestToDelete(request);
                            setDeleteConfirmModal(true);
                          }}
                          className="w-full sm:w-auto transition-all hover:scale-105 active:scale-95"
                        >
                          <Trash2 className="w-4 h-4 mr-1" />
                          Delete
                        </Button>
                      </>
                    )}
                    {request.request.status === "assigned" && (
                      <>
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() => handleViewOffers(request)}
                          className="w-full sm:w-auto transition-all hover:scale-105 active:scale-95 hover:bg-primary hover:text-white"
                        >
                          View Details
                        </Button>
                        {!request.request.reviewedByClient && (
                          <Button
                            variant="default"
                            size="sm"
                            onClick={() => {
                              setReviewingJob(request);
                              setShowReviewModal(true);
                            }}
                            className="w-full sm:w-auto bg-primary hover:bg-primary-dark text-white transition-all hover:scale-105 active:scale-95"
                          >
                            Mark Complete & Review
                          </Button>
                        )}
                      </>
                    )}
                    {request.request.status === "completed" && (
                      <>
                        {!request.request.reviewedByClient && (
                          <Button
                            variant="default"
                            size="sm"
                            onClick={() => {
                              setReviewingJob(request);
                              setShowReviewModal(true);
                            }}
                            className="w-full sm:w-auto bg-primary hover:bg-primary-dark text-white transition-all hover:scale-105 active:scale-95"
                          >
                            Leave Review
                          </Button>
                        )}
                        <Button
                          variant="destructive"
                          size="sm"
                          onClick={() => {
                            setRequestToDelete(request);
                            setDeleteConfirmModal(true);
                          }}
                          className="w-full sm:w-auto transition-all hover:scale-105 active:scale-95"
                        >
                          <Trash2 className="w-4 h-4 mr-1" />
                          Delete
                        </Button>
                      </>
                    )}
                  </div>
                </CardHeader>
                <CardContent>
                  <p className="text-sm text-foreground">{request.details}</p>
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </main>

      <Dialog open={showCreateModal} onOpenChange={setShowCreateModal}>
        <DialogContent className="max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Post a Job</DialogTitle>
            <DialogDescription>
              Choose how you want to post your job
            </DialogDescription>
          </DialogHeader>

          {error && (
            <Alert variant="destructive" className="mb-4 border-2 border-red-400 bg-gradient-to-r from-red-50 to-orange-50 shadow-lg animate-in slide-in-from-top-2">
              <AlertTriangle className="h-5 w-5 text-red-600" />
              <AlertDescription className="text-red-800 font-semibold text-base py-2">
                <div className="flex items-center gap-2">
                  <span className="font-bold">⚠️ Error:</span>
                  <span>{error.includes("too vague") || error.includes("vague") 
                    ? "Your audio input was not clear enough. Please try recording again with more details about the problem you need help with." 
                    : error.includes("INVALID") || error.includes("UNCLEAR")
                    ? "We couldn't understand your request. Please provide more specific details about the repair or service you need."
                    : error
                  }</span>
                </div>
              </AlertDescription>
            </Alert>
          )}

          <Tabs
            value={postingMode}
            onValueChange={setPostingMode}
            className="w-full"
          >
            {/* <TabsList className="grid w-full grid-cols-2">
              <TabsTrigger value="manual">Manual Entry</TabsTrigger>
              <TabsTrigger value="ai">AI Assistant</TabsTrigger>
            </TabsList> */}

            {/* Manual Entry Tab */}
            {/* <TabsContent value="manual">
              <form onSubmit={handleCreateRequest} className="space-y-4 mt-4">
                <div>
                  <Label htmlFor="description">Job Title *</Label>
                  <Input
                    id="description"
                    placeholder="e.g., Fix leaky kitchen sink"
                    value={formData.description}
                    onChange={(e) => setFormData({ ...formData, description: e.target.value })}
                    required
                  />
                </div>

                <div>
                  <Label htmlFor="location">Location *</Label>
                  <Input
                    id="location"
                    placeholder="e.g., 123 Main Street"
                    value={formData.location}
                    onChange={(e) => setFormData({ ...formData, location: e.target.value })}
                    required
                  />
                </div>

                <div>
                  <Label htmlFor="area">Area *</Label>
                  <select
                    id="area"
                    value={formData.area}
                    onChange={(e) => setFormData({ ...formData, area: e.target.value })}
                    required
                    className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary"
                  >
                    <option value="">Select area</option>
                    {AREAS.map((area) => (
                      <option key={area} value={area}>
                        {area}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <Label htmlFor="details">Details</Label>
                  <textarea
                    id="details"
                    placeholder="Describe the issue in detail..."
                    value={formData.details}
                    onChange={(e) => setFormData({ ...formData, details: e.target.value })}
                    className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary resize-none"
                    rows="3"
                  />
                </div>

                <div>
                  <Label htmlFor="budget">Budget (Optional)</Label>
                  <Input
                    id="budget"
                    placeholder="e.g., ₹500-1000"
                    value={formData.budget}
                    onChange={(e) => setFormData({ ...formData, budget: e.target.value })}
                  />
                </div>

                <DialogFooter>
                  <Button 
                    variant="outline" 
                    onClick={() => setShowCreateModal(false)}
                    className="transition-all hover:scale-105 active:scale-95"
                  >
                    Cancel
                  </Button>
                  <Button
                    type="submit"
                    disabled={creating}
                    className="bg-primary hover:bg-primary-dark text-white font-medium transition-all hover:scale-105 active:scale-95 shadow-md hover:shadow-lg disabled:hover:scale-100"
                  >
                    {creating ? (
                      <>
                        <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                        Posting...
                      </>
                    ) : (
                      "Post Job"
                    )}
                  </Button>
                </DialogFooter>
              </form>
            </TabsContent> */}

            {/* AI Assistant Tab */}
          </Tabs>

          <form onSubmit={handleProcessAI} className="space-y-4 mt-4">
            <div>
              <Label htmlFor="aiAudio">Record Your Problem *</Label>
              <p className="text-sm text-muted-foreground mb-2">
                Click the microphone to record your problem description. Our AI will analyze and
                categorize it from your audio.
              </p>
              
              {!recordedAudio ? (
                <div className="flex flex-col items-center justify-center p-8 border-2 border-dashed border-border rounded-lg">
                  {!isRecording ? (
                    <>
                      <Button
                        type="button"
                        onClick={startRecording}
                        className="w-20 h-20 rounded-full bg-red-500 hover:bg-red-600 text-white mb-4 transition-all hover:scale-110 active:scale-95 shadow-lg hover:shadow-xl"
                      >
                        <Mic className="w-8 h-8" />
                      </Button>
                      <p className="text-sm text-muted-foreground">Click to start recording</p>
                    </>
                  ) : (
                    <>
                      <div className="flex items-center gap-4 mb-4">
                        <div className="w-4 h-4 bg-red-500 rounded-full animate-pulse"></div>
                        <p className="text-sm font-medium">Recording... {formatDuration(recordingDuration)}</p>
                      </div>
                      <Button
                        type="button"
                        onClick={stopRecording}
                        className="w-20 h-20 rounded-full bg-gray-500 hover:bg-gray-600 text-white transition-all hover:scale-110 active:scale-95 shadow-lg hover:shadow-xl"
                      >
                        <Square className="w-8 h-8" />
                      </Button>
                      <p className="text-sm text-muted-foreground mt-4">Click to stop recording</p>
                    </>
                  )}
                </div>
              ) : (
                <div className="p-4 border border-border rounded-lg bg-muted/50">
                  <div className="flex items-center justify-between mb-3">
                    <p className="text-sm font-medium">Recording complete ({formatDuration(recordingDuration)})</p>
                    <div className="flex gap-2">
                      <Button
                        type="button"
                        variant="outline"
                        size="sm"
                        onClick={deleteRecording}
                        className="transition-all hover:scale-105 active:scale-95"
                      >
                        <Trash2 className="w-4 h-4 mr-1" />
                        Delete
                      </Button>
                    </div>
                  </div>
                  <audio controls src={recordedAudioUrl} className="w-full" />
                </div>
              )}
            </div>

            <div>
              <Label htmlFor="aiArea">Area *</Label>
              <select
                id="aiArea"
                value={aiFormData.area}
                onChange={(e) =>
                  setAiFormData({ ...aiFormData, area: e.target.value })
                }
                required
                className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary"
              >
                <option value="">Select area</option>
                {AREAS.map((area) => (
                  <option key={area} value={area}>
                    {area}
                  </option>
                ))}
              </select>
            </div>

            {aiFormData.area && <Gmap region={aiFormData.area} />}

            {showManualFallback && !aiComplete && (
              <div className="space-y-3 p-4 border border-border rounded-lg bg-muted/30">
                <p className="text-sm font-semibold text-foreground">
                  Audio failed? Enter your issue manually
                </p>
                <textarea
                  value={manualProblem}
                  onChange={(e) => setManualProblem(e.target.value)}
                  className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary resize-none"
                  rows="4"
                  placeholder="Type your home problem in simple English/Urdu..."
                />
                <Button
                  type="button"
                  onClick={handleProcessManualAI}
                  disabled={aiProcessing || !manualProblem.trim() || !aiFormData.area}
                  className="w-full"
                >
                  {aiProcessing ? "Processing..." : "Process Typed Problem with AI"}
                </Button>
              </div>
            )}

            {aiComplete && (
              <div className="space-y-3 p-4 bg-gradient-to-r from-blue-50 via-indigo-50 to-purple-50 border-2 border-blue-300 rounded-lg shadow-md">
                <div>
                  <p className="text-sm font-semibold text-foreground">
                    ✨ AI Analysis Results
                  </p>
                  <p className="text-sm text-muted-foreground mt-1">
                    <strong>Identified Profession:</strong> {aiProfession}
                  </p>
                </div>

                {aiUrduSummary && (
                  <div>
                    <p className="text-sm text-muted-foreground">
                      <strong>Urdu Summary:</strong>
                    </p>
                    <p className="text-sm mt-1">{aiUrduSummary}</p>
                  </div>
                )}

                {aiAudioUrl && (
                  <div>
                    <p className="text-sm font-semibold text-muted-foreground mb-2">
                      Audio Summary:
                    </p>
                    <audio controls className="w-full" src={aiAudioUrl} />
                  </div>
                )}

                <div className="flex gap-2 pt-2">
                  <Button
                    type="button"
                    variant="outline"
                    onClick={handleResetAI}
                    className="flex-1 transition-all hover:scale-105 active:scale-95"
                  >
                    Analyze Again
                  </Button>
                  <Button
                    type="button"
                    onClick={async () => {
                      try {
                        // Create job from AI data when user clicks "Done"
                        const aiData = {
                          category: aiProfession,
                          urduSummary: aiUrduSummary,
                          audioBase64: aiAudioBase64,
                          rawInput: aiRawInput || manualProblem,
                        };
                        
                        await createJobFromAI(aiData);
                        setShowCreateModal(false);
                        setSuccess(
                          "Job posted successfully! Handymen can now apply."
                        );
                        handleResetAI();
                        setTimeout(() => setSuccess(""), 3000);
                      } catch (err) {
                        console.error("Failed to create job:", err);
                        setError("Failed to post job. Please try again.");
                      }
                    }}
                    className="flex-1 bg-primary hover:bg-primary-dark text-white font-medium transition-all hover:scale-105 active:scale-95 shadow-md hover:shadow-lg"
                  >
                    Done
                  </Button>
                </div>
              </div>
            )}

            {!aiComplete && (
              <DialogFooter>
                <Button
                  variant="outline"
                  onClick={() => {
                    setShowCreateModal(false);
                    handleResetAI();
                  }}
                  disabled={aiProcessing}
                  className="transition-all hover:scale-105 active:scale-95 disabled:hover:scale-100"
                >
                  Cancel
                </Button>
                <Button
                  type="submit"
                  disabled={aiProcessing || !recordedAudio || !aiFormData.area || showManualFallback}
                  className="bg-primary hover:bg-primary-dark text-white font-medium transition-all hover:scale-105 active:scale-95 shadow-md hover:shadow-lg disabled:hover:scale-100"
                >
                  {aiProcessing ? (
                    <>
                      <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                      Analyzing...
                    </>
                  ) : (
                    "Analyze & Create Job"
                  )}
                </Button>
              </DialogFooter>
            )}
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={showOffersModal} onOpenChange={setShowOffersModal}>
        <DialogContent className="max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle className="text-2xl">Offers Received</DialogTitle>
            <DialogDescription className="text-base">
              {selectedRequest?.request?.aiCategory} - {selectedRequest?.request?.aiSummary}
            </DialogDescription>
          </DialogHeader>

          {loadingOffers ? (
            <div className="space-y-3">
              <SkeletonCard />
              <SkeletonCard />
            </div>
          ) : offers.length === 0 ? (
            <div className="text-center py-8">
              <Clock className="w-12 h-12 text-muted-foreground mx-auto mb-4" />
              <p className="text-sm text-muted-foreground">
                No offers yet. Wait for handymen to respond.
              </p>
            </div>
          ) : (
            <div className="space-y-4 max-h-[500px] overflow-y-auto pr-2">
              {offers.map((offer) => {
                // Calculate average rating
                const reviews = offer.handymanId?.reviews || [];
                const avgRating = reviews.length > 0
                  ? (reviews.reduce((sum, r) => sum + (r.rating || 0), 0) / reviews.length).toFixed(1)
                  : null;

                return (
                  <Card key={offer._id} className="hover:shadow-lg transition-shadow border-2">
                    <CardContent className="pt-6">
                      <div className="flex items-start justify-between mb-4">
                        <div className="flex-1">
                          <h3 className="font-semibold text-lg mb-1">
                            {offer.handymanId?.firstName} {offer.handymanId?.lastName}
                          </h3>
                          <div className="flex items-center gap-3 flex-wrap">
                            {offer.handymanId?.profession && (
                              <span className="text-xs bg-primary/10 text-primary px-2 py-1 rounded-full">
                                {offer.handymanId.profession}
                              </span>
                            )}
                            {offer.handymanId?.area && (
                              <span className="text-xs text-muted-foreground">
                                📍 {offer.handymanId.area}
                              </span>
                            )}
                            {avgRating && reviews.length > 0 ? (
                              <div className="flex items-center gap-1">
                                <Star className="w-4 h-4 text-yellow-500 fill-yellow-500" />
                                <span className="text-sm font-medium">{avgRating}</span>
                                <span className="text-xs text-muted-foreground">({reviews.length})</span>
                              </div>
                            ) : (
                              <div className="flex items-center gap-1">
                                <span className="text-xs text-muted-foreground">No ratings yet</span>
                              </div>
                            )}
                          </div>
                        </div>
                        <div className="text-right">
                          <p className="text-2xl font-bold text-primary">Pkr. {offer.price}</p>
                          <p className="text-xs text-muted-foreground">Total Cost</p>
                        </div>
                      </div>

                      <div className="grid grid-cols-2 gap-4 mb-4 p-3 bg-muted/50 rounded-lg">
                        <div>
                          <p className="text-xs text-muted-foreground mb-1">Estimated Time</p>
                          <p className="font-medium">{offer.estimatedTime}</p>
                        </div>
                        <div>
                          <p className="text-xs text-muted-foreground mb-1">Status</p>
                          <p className={`font-medium ${
                            offer.status === 'accepted' ? 'text-green-600' : 
                            offer.status === 'rejected' ? 'text-red-600' : 
                            'text-yellow-600'
                          }`}>
                            {offer.status === 'accepted' ? 'Accepted' : 
                             offer.status === 'rejected' ? 'Rejected' : 
                             'Pending'}
                          </p>
                        </div>
                      </div>

                      {offer.message && (
                        <div className="mb-4 p-3 bg-blue-50 border border-blue-200 rounded-lg">
                          <p className="text-xs text-blue-900 font-medium mb-1">Message:</p>
                          <p className="text-sm text-blue-800">{offer.message}</p>
                        </div>
                      )}

                      {offer.status === 'pending' && (
                        <Button
                          size="sm"
                          className="w-full bg-primary hover:bg-primary/90"
                          onClick={async () => {
                            try {
                              await api.acceptOffer(offer._id, selectedRequest.request._id);
                              setSuccess("Offer accepted successfully!");
                              setShowOffersModal(false);
                              // Refresh requests
                              const updatedData = await api.fetchAllRequests();
                              setRequests(updatedData.data);
                              setTimeout(() => setSuccess(""), 3000);
                            } catch (err) {
                              setError("Failed to accept offer");
                            }
                          }}
                        >
                          Accept This Offer
                        </Button>
                      )}
                    </CardContent>
                  </Card>
                );
              })}
            </div>
          )}
        </DialogContent>
      </Dialog>

      {/* Review Modal */}
      <Dialog open={showReviewModal} onOpenChange={setShowReviewModal}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle>
              {reviewingJob?.request?.status === "completed"
                ? "Review Handyman"
                : "Review & Mark Job Complete"}
            </DialogTitle>
            <DialogDescription>
              {reviewingJob?.request?.status === "completed"
                ? "Please rate and review the handyman."
                : "Please rate and review the handyman before marking the job as complete."}
            </DialogDescription>
          </DialogHeader>

          {reviewingJob && (
            <div className="space-y-4">
              <div>
                <Label>Handyman</Label>
                {reviewingJob.request?.handyman ? (
                  <p className="text-sm font-medium mt-1">
                    {reviewingJob.request.handyman.firstName} {reviewingJob.request.handyman.lastName}
                  </p>
                ) : (
                  <p className="text-sm text-red-600 mt-1">
                    ⚠️ Handyman information not available. Cannot submit review.
                  </p>
                )}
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
                        className={`w-8 h-8 ${
                          rating <= reviewData.rating
                            ? "text-yellow-500 fill-yellow-500"
                            : "text-gray-300"
                        } hover:text-yellow-500 transition-colors`}
                      />
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <Label htmlFor="reviewComment">Comment</Label>
                <textarea
                  id="reviewComment"
                  value={reviewData.comment}
                  onChange={(e) =>
                    setReviewData({ ...reviewData, comment: e.target.value })
                  }
                  className="w-full px-3 py-2 border border-border rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary resize-none mt-2"
                  rows="4"
                  placeholder="Share your experience..."
                />
              </div>

              <DialogFooter>
                <Button
                  variant="outline"
                  onClick={() => {
                    setShowReviewModal(false);
                    setReviewData({ rating: 5, comment: "" });
                    setReviewingJob(null);
                  }}
                >
                  Cancel
                </Button>
                <Button
                  onClick={async () => {
                    try {
                      // Get handyman ID - Structure: reviewingJob = {request: {...}, applications: [...]}
                      // So handyman is at reviewingJob.request.handyman
                      const handymanObj = reviewingJob.request?.handyman;
                      
                      let handymanId = null;
                      if (handymanObj) {
                        if (handymanObj._id) {
                          handymanId = typeof handymanObj._id === 'string' 
                            ? handymanObj._id 
                            : handymanObj._id.toString();
                        } else if (typeof handymanObj === 'string') {
                          handymanId = handymanObj;
                        } else if (handymanObj.toString) {
                          handymanId = handymanObj.toString();
                        }
                      }

                      if (!handymanId) {
                        console.error("Handyman data:", reviewingJob);
                        console.error("Request structure:", reviewingJob.request);
                        setError("Handyman information not found. Cannot submit review. Please refresh and try again.");
                        return;
                      }

                      console.log("Submitting review for handyman:", handymanId);

                      // Submit review first
                      await api.submitReview(
                        handymanId,
                        reviewData.rating,
                        reviewData.comment,
                        Cookies.get("id")
                      );
                      
                      // Then mark job as complete
                      await api.markJobComplete(reviewingJob.request._id, "client");

                      setSuccess("Job marked complete and review submitted!");
                      setShowReviewModal(false);
                      setReviewData({ rating: 5, comment: "" });
                      setReviewingJob(null);

                      // Refresh requests
                      const updatedData = await api.fetchAllRequests();
                      setRequests(updatedData.data);
                      setTimeout(() => setSuccess(""), 3000);
                    } catch (err) {
                      console.error("Review submission error:", err);
                      setError(err.message || "Failed to complete job and submit review");
                      setTimeout(() => setError(""), 5000);
                    }
                  }}
                  className="bg-primary hover:bg-primary/90"
                >
                  Submit Review & Complete
                </Button>
              </DialogFooter>
            </div>
          )}
        </DialogContent>
      </Dialog>

      {/* Delete Confirmation Modal */}
      <Dialog open={deleteConfirmModal} onOpenChange={setDeleteConfirmModal}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <AlertTriangle className="w-5 h-5 text-destructive" />
              Delete Request
            </DialogTitle>
            <DialogDescription>
              Are you sure you want to delete this request? This action cannot be undone.
            </DialogDescription>
          </DialogHeader>

          {requestToDelete && (
            <div className="py-4">
              <p className="text-sm font-medium mb-2">
                {requestToDelete.request.aiCategory || "Job Request"}
              </p>
              <p className="text-sm text-muted-foreground">
                {requestToDelete.request.aiSummary || requestToDelete.request.job}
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
            >
              Cancel
            </Button>
            <Button
              variant="destructive"
              onClick={async () => {
                try {
                  setDeleting(true);
                  await api.deleteRequest(requestToDelete.request._id);
                  setSuccess("Request deleted successfully!");
                  setDeleteConfirmModal(false);
                  setRequestToDelete(null);
                  
                  // Refresh requests
                  const updatedData = await api.fetchAllRequests();
                  setRequests(updatedData.data);
                  setTimeout(() => setSuccess(""), 3000);
                } catch (err) {
                  setError("Failed to delete request");
                } finally {
                  setDeleting(false);
                }
              }}
              disabled={deleting}
            >
              {deleting ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Deleting...
                </>
              ) : (
                "Delete"
              )}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
