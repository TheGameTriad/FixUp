var express = require("express");
const router = express.Router();
const jwt = require('jsonwebtoken');
var encryptionJWTKey = require('../../Domain/Constants.js');

const Client = require("../../Infrastructure/models/ClientSchema");
const HandyMan = require("../../Infrastructure/models/HandyManSchema");
const Request = require("../../Infrastructure/models/RequestSchema");
const Review = require("../../Infrastructure/models/ReviewSchema");
const AIPrediction = require("../../Infrastructure/models/AIPredictionSchema");

// Demo admin login (username: password). Showcase only: change before deploying.
const ADMIN_CREDENTIALS = {
  'admin': 'admin'
};

// Admin login
router.post("/api/admin/login", async function (req, res) {
  try {
    const { username, password } = req.body;

    if (!username || !password) {
      return res.status(400).json({ message: "Username and password are required" });
    }

    // Check if credentials match
    if (ADMIN_CREDENTIALS[username] && ADMIN_CREDENTIALS[username] === password) {
      const token = jwt.sign(
        { 
          data: username,
          role: 'admin'
        },
        encryptionJWTKey,
        { expiresIn: '7d' }
      );

      return res.status(200).json({
        token,
        username,
        message: "Admin login successful"
      });
    } else {
      return res.status(401).json({ message: "Invalid admin credentials" });
    }
  } catch (err) {
    console.error("Admin login error:", err);
    return res.status(500).json({ message: "Internal server error" });
  }
});

// Middleware to verify admin token
const verifyAdmin = (req, res, next) => {
  try {
    const token = req.headers.authorization?.replace('Bearer ', '');
    
    if (!token) {
      return res.status(401).json({ message: "No token provided" });
    }

    const decoded = jwt.verify(token, encryptionJWTKey);
    
    if (decoded.role !== 'admin' || !ADMIN_CREDENTIALS[decoded.data]) {
      return res.status(403).json({ message: "Invalid admin token" });
    }

    req.admin = decoded;
    next();
  } catch (err) {
    return res.status(401).json({ message: "Invalid or expired token" });
  }
};

// Get all clients
router.get("/api/admin/clients", verifyAdmin, async function (req, res) {
  try {
    const clients = await Client.find({})
      .select('-password -accessToken')
      .populate({
        path: 'reviews',
        select: 'rating comment datetime sender senderModel to toModel'
      })
      .lean();
    return res.status(200).json({ clients });
  } catch (err) {
    console.error("Get all clients error:", err);
    return res.status(500).json({ message: "Failed to fetch clients" });
  }
});

// Get client details with jobs
router.get("/api/admin/clients/:id", verifyAdmin, async function (req, res) {
  try {
    const client = await Client.findById(req.params.id)
      .select('-password -accessToken')
      .populate({
        path: 'requests',
        select: 'job description date status address'
      })
      .populate({
        path: 'reviews',
        select: 'rating comment datetime sender senderModel to toModel'
      })
      .lean();

    if (!client) {
      return res.status(404).json({ message: "Client not found" });
    }

    return res.status(200).json(client);
  } catch (err) {
    console.error("Get client details error:", err);
    return res.status(500).json({ message: "Failed to fetch client details" });
  }
});

// Delete client
router.delete("/api/admin/clients/:id", verifyAdmin, async function (req, res) {
  try {
    const client = await Client.findById(req.params.id);
    
    if (!client) {
      return res.status(404).json({ message: "Client not found" });
    }

    // Delete all requests associated with this client
    await Request.deleteMany({ client: req.params.id });
    await Review.deleteMany({ to: req.params.id, toModel: "Client" });

    // Delete the client
    await Client.findByIdAndDelete(req.params.id);

    return res.status(200).json({ message: "Client deleted successfully" });
  } catch (err) {
    console.error("Delete client error:", err);
    return res.status(500).json({ message: "Failed to delete client" });
  }
});

// Get all handymen
router.get("/api/admin/handymen", verifyAdmin, async function (req, res) {
  try {
    const handymen = await HandyMan.find({})
      .select('-password -accessToken')
      .populate({
        path: 'reviews',
        select: 'rating comment datetime'
      })
      .lean();

    return res.status(200).json({ handymen });
  } catch (err) {
    console.error("Get all handymen error:", err);
    return res.status(500).json({ message: "Failed to fetch handymen" });
  }
});

// Get handyman details with reviews
router.get("/api/admin/handymen/:id", verifyAdmin, async function (req, res) {
  try {
    const handyman = await HandyMan.findById(req.params.id)
      .select('-password -accessToken')
      .populate({
        path: 'reviews',
        select: 'rating comment datetime sender'
      })
      .lean();

    if (!handyman) {
      return res.status(404).json({ message: "Handyman not found" });
    }

    return res.status(200).json(handyman);
  } catch (err) {
    console.error("Get handyman details error:", err);
    return res.status(500).json({ message: "Failed to fetch handyman details" });
  }
});

// Delete handyman
router.delete("/api/admin/handymen/:id", verifyAdmin, async function (req, res) {
  try {
    const handyman = await HandyMan.findById(req.params.id);
    
    if (!handyman) {
      return res.status(404).json({ message: "Handyman not found" });
    }

    // Delete all requests associated with this handyman
    await Request.deleteMany({ handyman: req.params.id });
    await Review.deleteMany({ to: req.params.id, toModel: "Handyman" });

    // Delete the handyman
    await HandyMan.findByIdAndDelete(req.params.id);

    return res.status(200).json({ message: "Handyman deleted successfully" });
  } catch (err) {
    console.error("Delete handyman error:", err);
    return res.status(500).json({ message: "Failed to delete handyman" });
  }
});

// Delete a review (for either client or handyman)
router.delete("/api/admin/reviews/:id", verifyAdmin, async function (req, res) {
  try {
    const review = await Review.findById(req.params.id);

    if (!review) {
      return res.status(404).json({ message: "Review not found" });
    }

    if (review.toModel === "Handyman") {
      await HandyMan.findByIdAndUpdate(review.to, { $pull: { reviews: review._id } });
    } else if (review.toModel === "Client") {
      await Client.findByIdAndUpdate(review.to, { $pull: { reviews: review._id } });
    }

    await Review.findByIdAndDelete(review._id);

    return res.status(200).json({ message: "Review deleted successfully" });
  } catch (err) {
    console.error("Delete review error:", err);
    return res.status(500).json({ message: "Failed to delete review" });
  }
});

// AI Analytics — persistent stats from MongoDB
router.get("/api/admin/ai-stats", verifyAdmin, async function (req, res) {
  try {
    const total = await AIPrediction.countDocuments();
    if (total === 0) {
      return res.status(200).json({ total_requests: 0 });
    }

    const cutoff24h = new Date(Date.now() - 24 * 60 * 60 * 1000);

    const [agg] = await AIPrediction.aggregate([
      {
        $group: {
          _id: null,
          total:          { $sum: 1 },
          llmUsed:        { $sum: { $cond: ["$usedLLM", 1, 0] } },
          fallbackCount:  { $sum: { $cond: ["$summaryFallback", 1, 0] } },
          rejectedCount:  { $sum: { $cond: [{ $ifNull: ["$rejectionStage", false] }, 1, 0] } },
          avgConf:        { $avg: "$confidenceScore" },
          avgThreshold:   { $avg: "$adaptiveThreshold" },
          last24h:        { $sum: { $cond: [{ $gte: ["$timestamp", cutoff24h] }, 1, 0] } },
        },
      },
    ]);

    const byCategory = await AIPrediction.aggregate([
      { $match: { finalCategory: { $ne: null } } },
      { $group: { _id: "$finalCategory", count: { $sum: 1 } } },
      { $sort: { count: -1 } },
    ]);

    const bySource = await AIPrediction.aggregate([
      { $match: { source: { $ne: null } } },
      { $group: { _id: "$source", count: { $sum: 1 } } },
    ]);

    const byLanguage = await AIPrediction.aggregate([
      { $match: { detectedLanguage: { $ne: null } } },
      { $group: { _id: "$detectedLanguage", count: { $sum: 1 } } },
      { $sort: { count: -1 } },
    ]);

    const byLanguageType = await AIPrediction.aggregate([
      { $match: { languageType: { $ne: null } } },
      { $group: { _id: "$languageType", count: { $sum: 1 } } },
      { $sort: { count: -1 } },
    ]);

    const t = agg.total;
    const fallbackRate = t > 0 ? Math.round((agg.fallbackCount / t) * 10000) / 10000 : 0;

    return res.status(200).json({
      total_requests:          t,
      last_24h_requests:       agg.last24h,
      llm_used_count:          agg.llmUsed,
      local_handled_count:     t - agg.llmUsed,
      llm_usage_rate:          t > 0 ? Math.round((agg.llmUsed / t) * 10000) / 10000 : 0,
      avg_confidence:          Math.round((agg.avgConf || 0) * 10000) / 10000,
      avg_adaptive_threshold:  Math.round((agg.avgThreshold || 0.62) * 10000) / 10000,
      summary_fallback_count:  agg.fallbackCount,
      summary_fallback_rate:   fallbackRate,
      fallback_warning:        fallbackRate > 0.05,
      rejected_count:          agg.rejectedCount,
      rejection_rate:          t > 0 ? Math.round((agg.rejectedCount / t) * 10000) / 10000 : 0,
      by_category:    Object.fromEntries(byCategory.map(r => [r._id, r.count])),
      by_source:      Object.fromEntries(bySource.map(r => [r._id, r.count])),
      by_language:    Object.fromEntries(byLanguage.map(r => [r._id, r.count])),
      by_language_type: Object.fromEntries(byLanguageType.map(r => [r._id, r.count])),
    });
  } catch (err) {
    console.error("AI stats error:", err);
    return res.status(500).json({ message: "Failed to fetch AI stats" });
  }
});

module.exports = router;

