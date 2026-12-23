const API_BASE_URL =
  process.env.NEXT_PUBLIC_API_URL || "/api";

// The server mounts offers at /offers, next to /api rather than under it.
const OFFERS_URL = `${API_BASE_URL.replace(/\/api\/?$/, "")}/offers`;

import Cookies from "js-cookie";

export const api = {
  async loginClient(email, password) {
    const response = await fetch(`${API_BASE_URL}/auth/signin/clients`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password }),
    });
    if (!response.ok) throw new Error("Login failed");
    return response.json();
  },

  async loginHandyman(email, password) {
    const response = await fetch(`${API_BASE_URL}/auth/signin/handymen`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password }),
    });
    if (!response.ok) throw new Error("Login failed");
    return response.json();
  },

  async signupClient(data) {
    const response = await fetch(`${API_BASE_URL}/clients`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error("Signup failed");
    return response.json();
  },

  async signupHandyman(data) {
    const response = await fetch(`${API_BASE_URL}/handymen`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error("Signup failed");
    return response.json();
  },

  async getClientDashboard(clientId) {
    const response = await fetch(`${API_BASE_URL}/clients/${clientId}`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch client data");
    return response.json();
  },

  async getHandymanDashboard(handymanId) {
    const response = await fetch(`${API_BASE_URL}/handymen/${handymanId}`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch handyman data");
    return response.json();
  },

  async getAvailableRequests() {
    const handymanId = Cookies.get("id");
    const query = handymanId ? `?handymanId=${encodeURIComponent(handymanId)}` : "";
    const response = await fetch(`${API_BASE_URL}/requests/feed${query}`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch requests");
    return response.json();
  },

  async applyForRequest(
    requestId,
    handymanId,
    price,
    estimatedTime,
    message,
    jobId
  ) {
    const response = await fetch(OFFERS_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify({
        price,
        estimatedTime,
        requestId,
        message,
        handymanId,
        jobId,
      }),
    });
    if (!response.ok) throw new Error("Failed to apply for request");
    return response.json();
  },

  async getJobOffers(jobId) {
    const response = await fetch(`${OFFERS_URL}/job/${jobId}`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch offers");
    return response.json();
  },

  async fetchAllRequests() {
    try {
      const userId = Cookies.get("id"); // get user ID from cookies

      console.log("Fetching requests for userId:", userId);

      // Remove the colon, send the actual ID
      const response = await fetch(
        `${API_BASE_URL}/requests/user-requests/${userId}`,
        {
          method: "GET",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${Cookies.get("accessToken")}`,
          },
        }
      );

      console.log("Response status:", response.status);

      if (!response.ok) {
        throw new Error("Failed to fetch request details");
      }

      const data = await response.json();
      console.log("Fetched requests and applications:", data);

      return data; // this will contain { success: true, data: [...] }
    } catch (error) {
      console.error("Error fetching requests:", error);
      return { success: false, error: error.message };
    }
  },
  async acceptOffer(offerId, jobId) {
    const response = await fetch(`${OFFERS_URL}/accept`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify({ offerId, jobId }),
    });
    if (!response.ok) throw new Error("Failed to accept offer");
    return response.json();
  },

  async createRequest(data) {
    const response = await fetch(`${API_BASE_URL}/requests/fromAI`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error("Failed to create request");
    return response.json();
  },

  async updateProfile(userId, data, isHandyman = false) {
    const endpoint = isHandyman
      ? `${API_BASE_URL}/handymen/${userId}`
      : `${API_BASE_URL}/clients/${userId}`;
    const response = await fetch(endpoint, {
      method: "PUT",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error("Failed to update profile");
    return response.json();
  },

  async markJobComplete(jobId, reviewedBy = null) {
    const body = { status: "completed" };
    if (reviewedBy === "client") body.reviewedByClient = true;
    if (reviewedBy === "handyman") body.reviewedByHandyman = true;
    const response = await fetch(`${API_BASE_URL}/requests/${jobId}`, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify(body),
    });
    if (!response.ok) throw new Error("Failed to mark job as complete");
    return response.json();
  },

  async submitReview(handymanId, rating, comment, senderId) {
    const response = await fetch(`${API_BASE_URL}/handymen/${handymanId}/reviews`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify({
        rating,
        comment,
        sender: senderId,
      }),
    });
    if (!response.ok) throw new Error("Failed to submit review");
    return response.json();
  },

  async getHandymanReviews(handymanId) {
    const response = await fetch(`${API_BASE_URL}/handymen/${handymanId}/reviews`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch reviews");
    return response.json();
  },

  async submitClientReview(clientId, rating, comment, senderId) {
    const response = await fetch(`${API_BASE_URL}/clients/${clientId}/reviews`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
      body: JSON.stringify({
        rating,
        comment,
        sender: senderId,
      }),
    });
    if (!response.ok) throw new Error("Failed to submit review");
    return response.json();
  },

  async getClientReviews(clientId) {
    const response = await fetch(`${API_BASE_URL}/clients/${clientId}/reviews`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch reviews");
    return response.json();
  },

  async getHandymanRequests(handymanId) {
    const response = await fetch(`${API_BASE_URL}/handymen/${handymanId}/requests`, {
      headers: { Authorization: `Bearer ${Cookies.get("accessToken")}` },
    });
    if (!response.ok) throw new Error("Failed to fetch handyman requests");
    return response.json();
  },

  async deleteRequest(requestId) {
    const response = await fetch(`${API_BASE_URL}/requests/${requestId}`, {
      method: "DELETE",
      headers: {
        Authorization: `Bearer ${Cookies.get("accessToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to delete request");
    return response.json();
  },

  // Admin API functions
  async loginAdmin(username, password) {
    const response = await fetch(`${API_BASE_URL}/admin/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ username, password }),
    });
    if (!response.ok) {
      const error = await response.json();
      throw new Error(error.message || "Admin login failed");
    }
    return response.json();
  },

  async getAllClients() {
    const response = await fetch(`${API_BASE_URL}/admin/clients`, {
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to fetch clients");
    return response.json();
  },

  async getClientDetails(clientId) {
    const response = await fetch(`${API_BASE_URL}/admin/clients/${clientId}`, {
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to fetch client details");
    return response.json();
  },

  async deleteClient(clientId) {
    const response = await fetch(`${API_BASE_URL}/admin/clients/${clientId}`, {
      method: "DELETE",
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to delete client");
    return response.json();
  },

  async getAllHandymen() {
    const response = await fetch(`${API_BASE_URL}/admin/handymen`, {
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to fetch handymen");
    return response.json();
  },

  async getHandymanDetails(handymanId) {
    const response = await fetch(`${API_BASE_URL}/admin/handymen/${handymanId}`, {
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to fetch handyman details");
    return response.json();
  },

  async deleteHandyman(handymanId) {
    const response = await fetch(`${API_BASE_URL}/admin/handymen/${handymanId}`, {
      method: "DELETE",
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to delete handyman");
    return response.json();
  },

  async deleteAdminReview(reviewId) {
    const response = await fetch(`${API_BASE_URL}/admin/reviews/${reviewId}`, {
      method: "DELETE",
      headers: {
        Authorization: `Bearer ${Cookies.get("adminToken")}`,
      },
    });
    if (!response.ok) throw new Error("Failed to delete review");
    return response.json();
  },
};
