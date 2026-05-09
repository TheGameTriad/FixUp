var express = require("express");
var router = express.Router();
var Request = require("../../Infrastructure/models/RequestSchema");
var Client = require("../../Infrastructure/models/ClientSchema");
var HandyMan = require("../../Infrastructure/models/HandyManSchema");
var Offer = require("../../Infrastructure/models/OfferSchema");
const { verifyUserToken } = require("../middleware/auth");

/*
  Legacy create request (user creates request and already assigns handyman)
  Keeps original behavior but converted to async/await for clarity.
*/
router.post("/api/requests", async function (req, res) {
  try {
    const request = new Request(req.body);
    const new_request = await request.save();

    // Attach to client
    const client = await Client.findById(new_request.client);
    if (!client) return res.status(400).send("Client does not exist.");
    client.requests.push(new_request._id);
    await client.save();

    // Attach to handyman (if provided)
    if (new_request.handyman) {
      const handyman = await HandyMan.findById(new_request.handyman);
      if (!handyman) return res.status(400).send("Handyman does not exist.");
      handyman.requests.push(new_request._id);
      await handyman.save();
    }

    // Emit WebSocket event for new request
    if (global.io) {
      global.io.emit("new-request", {
        request: new_request,
        clientId: new_request.client?.toString(),
      });
      // Notify the client who created the request
      if (new_request.client) {
        global.io.to(`user:${new_request.client}`).emit("request-created", {
          request: new_request,
        });
      }
    }

    return res.status(201).json(new_request);
  } catch (err) {
    console.error("POST /api/requests error:", err);
    return res.status(500).send(err.toString());
  }
});

/*
  New endpoint:
  Create a request/job coming FROM AI. This creates an "open" request (no handyman assigned)
  Body expected:
  {
    client,          // optional - user id who opened it
    category,        // e.g. "Electrician"
    urduSummary,     // urdu summary string
    audioBase64,     // audio blob base64
    rawInput,        // original problem text
    area             // city/area string
  }
*/
router.post("/api/requests/fromAI", verifyUserToken, async function (req, res) {
  try {
    const { client, category, urduSummary, audioBase64, rawInput, area } = req.body;



    console.log("Creating request from AI with data:", req.body);
    if (!client) {
      return res.status(400).json({ success: false, error: "client is required." });
    }

    // Dedup: reject identical category from same client within 60 s.
    const sixtySecondsAgo = new Date(Date.now() - 60_000);
    const duplicate = await Request.findOne({
      client,
      aiCategory: category || "Other",
      creationDate: { $gte: sixtySecondsAgo },
    });
    if (duplicate) {
      return res.status(409).json({
        success: false,
        error: "Duplicate request. Please wait 60 seconds before submitting again.",
        code: "DUPLICATE_REQUEST",
      });
    }

    const requestObj = {
      client,
      handyman: null,

      // FIXED FIELD NAMES (match schema)
      aiCategory: category || "Other",
      aiSummary: urduSummary || "",
      aiAudio: audioBase64 || "",
      job: rawInput || "",

      // This field does NOT exist in schema → remove or add in schema
      // area: area || "",

      date: new Date(),
      creationDate: new Date(),

      status: "open",
      address: area || ""
    };

    const request = new Request(requestObj);
    const newReq = await request.save();

    // If client exists, link to client
    if (client) {
      const clientDoc = await Client.findById(client);
      if (clientDoc) {
        clientDoc.requests.push(newReq._id);
        await clientDoc.save();
      }
    }

    // Emit WebSocket event for new request.
    // Target only handymen in the matching category room (they joined on connect).
    // Fall back to global broadcast if category is missing.
    if (global.io) {
      const cat = newReq.aiCategory;
      if (cat) {
        global.io.to(`category:${cat.toLowerCase()}`).emit("new-request", {
          request: newReq,
          clientId: client?.toString(),
        });
      } else {
        global.io.emit("new-request", { request: newReq, clientId: client?.toString() });
      }
      // Notify the client who created the request
      if (client) {
        global.io.to(`user:${client}`).emit("request-created", { request: newReq });
      }
    }

    return res.status(201).json({ success: true, request: newReq });
  } catch (err) {
    console.error("POST /api/requests/fromAI error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});



/*
  Feed endpoint for handymen:
  GET /api/requests/feed?area=Rawalpindi&profession=Electrician
  Returns open requests for that area & category
*/
router.get("/api/requests/feed", verifyUserToken, async function (req, res) {
  try {
    const query = { status: "open" };
    const handymanId = req.query.handymanId || "";

    if (handymanId) {
      const handyman = await HandyMan.findById(handymanId).select("profession");
      if (!handyman) {
        return res.status(404).json({ success: false, error: "Handyman not found" });
      }
      if (handyman.profession) {
        query.aiCategory = new RegExp(`^${handyman.profession}$`, "i");
      }

      // Hide jobs where this handyman has already placed a bid.
      const offered = await Offer.find({ handymanId }).select("jobId").lean();
      const offeredJobIds = offered.map((o) => o.jobId).filter(Boolean);
      if (offeredJobIds.length > 0) {
        query._id = { $nin: offeredJobIds };
      }
    }

    const requests = await Request.find(query)
      .populate({
        path: "client",
        select: "firstName lastName reviews",
        populate: {
          path: "reviews",
          select: "rating",
        },
      })
      .sort({ createdAt: -1 })
      .lean();
    return res.status(200).json({ success: true, requests });
  } catch (err) {
    console.error("GET /api/requests/feed error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});



/*
  Handyman requests an open job (indicates intent).
  POST /api/requests/:id/request  with body { handymanId: "..." }
  Sets handyman on request and updates status to 'requested'
*/
router.post("/api/requests/:id/request", verifyUserToken, async function (req, res) {
  try {
    const _id = req.params.id;
    const handymanId = req.body.handymanId;
    if (!handymanId) return res.status(400).send("handymanId is required in body.");

    const request = await Request.findById(_id);
    if (!request) return res.status(404).send("Request could not be found.");

    if (request.status !== "open") {
      return res.status(409).send("Request is no longer open.");
    }

    // assign handyman
    request.handyman = handymanId;
    request.status = "assigned";
    await request.save();

    // update handyman doc
    const handyman = await HandyMan.findById(handymanId);
    if (!handyman) return res.status(400).send("Handyman does not exist.");
    handyman.requests.push(request._id);
    await handyman.save();

    return res.status(200).json({ success: true, request });
  } catch (err) {
    console.error("POST /api/requests/:id/request error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

/*
  Getting all requests
*/
router.get("/api/requests", async function (req, res, next) {
  try {
    const requests = await Request.find();
    return res.status(200).json({ requests: requests });
  } catch (err) {
    return next(err);
  }
});

/*
  Getting a specific request
*/
router.get("/api/requests/:id", verifyUserToken, async function (req, res, next) {
  try {
    const request = await Request.findById(req.params.id);
    if (!request) return res.status(404).send("Request not found.");
    return res.status(200).json(request);
  } catch (err) {
    return next(err);
  }
});

/*
  Update (replace) a request by id
*/
router.put("/api/requests/:id", verifyUserToken, async function (req, res) {
  try {
    const request = await Request.findById(req.params.id);
    if (!request) return res.status(404).send("Request could not be found.");

    // Overwrite fields you allow - be explicit
    request.address = req.body.address || request.address;
    request.status = req.body.status || request.status;
    request.date = req.body.date || request.date;
    request.handyman = req.body.handyman || request.handyman;
    // ... other allowed fields

    await request.save();
    return res.status(200).json(request);
  } catch (err) {
    console.error("PUT /api/requests/:id error:", err);
    return res.status(500).send(err.toString());
  }
});

/*
  Patch a request by id (partial update)
*/
router.patch("/api/requests/:id", verifyUserToken, async function (req, res) {
  try {
    const request = await Request.findById(req.params.id);
    if (!request) return res.status(404).send("Request could not be found.");

    const oldStatus = request.status;

    // Partial updates
    if (typeof req.body.address !== "undefined") request.address = req.body.address;
    if (typeof req.body.status !== "undefined") request.status = req.body.status;
    if (typeof req.body.date !== "undefined") request.date = req.body.date;
    if (typeof req.body.handyman !== "undefined") request.handyman = req.body.handyman;
    if (typeof req.body.reviewedByClient !== "undefined") request.reviewedByClient = req.body.reviewedByClient;
    if (typeof req.body.reviewedByHandyman !== "undefined") request.reviewedByHandyman = req.body.reviewedByHandyman;

    await request.save();

    // Emit WebSocket event if status changed to completed
    if (global.io && oldStatus !== request.status && request.status === "completed") {
      global.io.emit("job-completed", {
        jobId: request._id.toString(),
        request: request,
      });
      if (request.client) {
        global.io.to(`user:${request.client}`).emit("job-completed", {
          jobId: request._id.toString(),
          request: request,
        });
      }
      if (request.handyman) {
        global.io.to(`user:${request.handyman}`).emit("job-completed", {
          jobId: request._id.toString(),
          request: request,
        });
      }
    }

    return res.status(200).json(request);
  } catch (err) {
    console.error("PATCH /api/requests/:id error:", err);
    return res.status(500).send(err.toString());
  }
});

/*
  Delete a request by id
*/
router.delete("/api/requests/:id", verifyUserToken, async (req, res) => {
  try {
    const _id = req.params.id;
    const request = await Request.findByIdAndDelete(_id);
    if (!request) {
      return res.status(404).json({ error: "Request does not exist and could not be deleted." });
    }
    // Notify all connected clients so handyman feed refreshes immediately.
    if (global.io) {
      global.io.emit("request-deleted", { requestId: _id });
    }
    return res.status(200).json({ success: true });
  } catch (e) {
    console.error("DELETE /api/requests/:id error:", e);
    return res.sendStatus(400);
  }
});

/*
  Delete all requests
*/
router.delete("/api/requests", async function (req, res) {
  try {
    await Request.deleteMany({});
    return res.status(200).json({ success: true });
  } catch (err) {
    console.error("DELETE /api/requests error:", err);
    return res.status(500).send(err.toString());
  }
});




module.exports = router;