var express = require("express");
require("dotenv").config();
var mongoose = require("mongoose");
var morgan = require("morgan");
var path = require("path");
var cors = require("cors");
var history = require("connect-history-api-fallback");
const http = require("http");
const https = require("https");
const { Server } = require("socket.io");
const router = express.Router();

const Offer = require("./src/Infrastructure/models/OfferSchema");
const Request = require("./src/Infrastructure/models/RequestSchema");
const Client = require("./src/Infrastructure/models/ClientSchema");
const HandyMan = require("./src/Infrastructure/models/HandyManSchema");

const ClientController = require("./src/API/Controllers/ClientController");
const HandymanController = require("./src/API/Controllers/HandymanController");
const RequestController = require("./src/API/Controllers/RequestController");
const ReviewController = require("./src/API/Controllers/ReviewController");
const AuthController = require("./src/API/Controllers/AuthController");
const AdminController = require("./src/API/Controllers/AdminController");
const AIController        = require("./src/API/Controllers/AIController");
const RoleSwitchController = require("./src/API/Controllers/RoleSwitchController");
const { verifyUserToken } = require("./src/API/middleware/auth");

// Create Express app
var app = express();

// Environment and Variables
var env = app.get("env"); // <-- moved this up (was used before defined)
var mongoURI = process.env.MONGODB_URI;
var port = process.env.PORT || 3000;

// Connect to MongoDB
mongoose.connect(
  mongoURI,
  { useNewUrlParser: true, useUnifiedTopology: true },
  function (err) {
    if (err) {
      console.error(`❌ Failed to connect to MongoDB with URI: ${mongoURI}`);
      console.error(err.stack);
      process.exit(1);
    }
    console.log(`✅ Connected to MongoDB with URI: ${mongoURI}`);
  }
);

// Parse requests
app.use(express.urlencoded({ extended: true }));
app.use(express.json());

// HTTP request logger
app.use(morgan("dev"));

// Enable cross-origin resource sharing for frontend
app.options("*", cors());
app.use(cors());

// Import routes
app.get("/api", function (req, res) {
  res.json({ message: "Welcome to your DIT342 backend ExpressJS project!" });
});

// GET /api/user-requests/:userId
app.get("/api/requests/user-requests/:userId", verifyUserToken, async (req, res) => {
  try {
    const { userId } = req.params;
    const authUserId = req.auth?.data?.toString();
    if (authUserId !== userId && req.auth?.role !== "admin") {
      return res.status(403).json({ success: false, error: "Forbidden" });
    }

    if (!mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(400).json({ error: "Invalid user ID" });
    }

    // 1️⃣ Get all requests created by the client
    const userRequests = await Request.find({ client: userId })
      .populate({
        path: "handyman",
        select: "firstName lastName email phoneNumber profession area",
        populate: {
          path: "reviews",
          select: "rating comment datetime"
        }
      })
      .populate({
        path: "acceptedOffer",
        select: "price estimatedTime message status"
      })
      .lean();

    // 2️⃣ For each request, get offers (applications) with populated reviews
    const result = await Promise.all(
      userRequests.map(async (request) => {
        const applications = await Offer.find({ jobId: request._id })
          .populate({
            path: "handymanId",
            select: "firstName lastName email profession area phoneNumber",
            populate: {
              path: "reviews",
              select: "rating comment datetime"
            }
          })
          .lean();

        return {
          request,
          applications,
        };
      })
    );

    return res.status(200).json({ success: true, data: result });
  } catch (err) {
    console.error("GET /api/user-requests/:userId error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

app.use("/offers", require("./src/API/Controllers/offers"));

app.route("/api/handymen").all(HandymanController);
app.route("/api/handymen/:id").all(HandymanController);

// New routes
app.route("/api/clients/:id/reviews").all(ClientController);
app.route("/api/clients").all(ClientController);

app.route("/api/clients/:id").all(ClientController);
app.route("/api/requests").all(RequestController);
app.route("/api/requests/:id").all(RequestController);
app.route("/api/reviews").all(ReviewController);
app.route("/api/reviews/:id").all(ReviewController);
app.route("/api/handymen/:id/reviews").all(HandymanController);
app.route("/api/handymen/:id/requests").all(HandymanController);
app.route("/api/clients/:id/requests").all(ClientController);
app.route("/api/clients/:id/requests/:rq_id").all(ClientController);
app.route("/api/handymen/:id/requests/:rq_id").all(HandymanController);
app.route("/api/auth/signin/clients").all(AuthController);
app.route("/api/auth/signin/handymen").all(AuthController);
app.use(RoleSwitchController);
app.route("/api/ai/:action").all(AIController);

// Admin routes
app.use(AdminController);

// Health check for keep-alive pings
app.get("/api/health", function (req, res) {
  res.json({ status: "ok" });
});

// Catch all non-error handler for api (404 Not Found)
app.use("/api/*", function (req, res) {
  res.status(404).json({ message: "Not Found" });
});

// Configuration for serving frontend in production mode
app.use(history());

// Serve static assets
var root = path.normalize(__dirname + "/..");
var client = path.join(root, "client", "dist");
app.use(express.static(client));

// Error handler (must be last)
app.use(function (err, req, res, next) {
  console.error(err.stack);
  var err_res = {
    message: err.message,
    error: {},
  };
  if (env === "development") {
    err_res["error"] = err.stack;
  }
  res.status(err.status || 500);
  res.json(err_res);
});

// Create HTTP server and attach Socket.IO
const server = http.createServer(app);

const io = new Server(server, {
  cors: {
    origin: [
      "http://localhost:3000",
      "http://localhost:3001",
      "http://127.0.0.1:3000",
      "http://127.0.0.1:3001",
      "http://localhost:8080",
      "http://127.0.0.1:8080",
      process.env.RENDER_EXTERNAL_URL,
      process.env.CLIENT_URL,
    ].filter(Boolean),
    methods: ["GET", "POST"],
    credentials: true,
  },
});

// Socket.IO connection handling
io.on("connection", (socket) => {
  console.log(`✅ Client connected: ${socket.id}`);

  // Handle client joining rooms (for user-specific updates)
  socket.on("join-user-room", async (userId) => {
    if (!userId) return;
    socket.join(`user:${userId}`);
    console.log(`User ${userId} joined their room`);

    // If the connecting user is a handyman, also join their category room so
    // new-request events can be targeted only to matching handymen.
    try {
      const handyman = await HandyMan.findById(userId).select("profession").lean();
      if (handyman?.profession) {
        const categoryRoom = `category:${handyman.profession.toLowerCase()}`;
        socket.join(categoryRoom);
        console.log(`Handyman ${userId} joined ${categoryRoom}`);
      }
    } catch (_) {
      // Not a handyman or DB lookup failed — ignore, clients don't need category rooms.
    }
  });

  socket.on("disconnect", () => {
    console.log(`❌ Client disconnected: ${socket.id}`);
  });
});

// Make io available globally for use in controllers
global.io = io;

async function expireStaleOpenRequests() {
  try {
    const cutoff = new Date(Date.now() - 20 * 60 * 1000);
    const staleRequests = await Request.find({
      status: "open",
      creationDate: { $lte: cutoff },
    }).select("_id client");

    for (const request of staleRequests) {
      const bidsCount = await Offer.countDocuments({ jobId: request._id });
      if (bidsCount > 0) continue;

      await Request.findByIdAndDelete(request._id);
      await Client.updateMany(
        { requests: request._id },
        { $pull: { requests: request._id } }
      );

      if (global.io) {
        global.io.emit("job-expired", { jobId: request._id.toString() });
        if (request.client) {
          global.io.to(`user:${request.client}`).emit("job-expired", {
            jobId: request._id.toString(),
          });
        }
      }
    }
  } catch (error) {
    console.error("expireStaleOpenRequests error:", error);
  }
}

setInterval(expireStaleOpenRequests, 60 * 1000);
expireStaleOpenRequests();

// Start the server
server.listen(port, function (err) {
  if (err) throw err;
  console.log(`🚀 Express server listening on port ${port}, in ${env} mode`);
  console.log(`📡 Backend: http://localhost:${port}/api/`);
  console.log(`🌐 Frontend (production): http://localhost:${port}/`);
  console.log(`🔌 WebSocket server ready on port ${port}`);

  // Keep-alive self-ping (prevents Render free tier from sleeping)
  const pingTarget = process.env.RENDER_EXTERNAL_URL;
  if (pingTarget) {
    setInterval(() => {
      https.get(`${pingTarget}/api/health`, (res) => {
        console.log(`Keep-alive ping: ${res.statusCode}`);
      }).on("error", (err) => {
        console.error("Keep-alive ping failed:", err.message);
      });
    }, 14 * 60 * 1000);
  }
});

module.exports = { app, io };
