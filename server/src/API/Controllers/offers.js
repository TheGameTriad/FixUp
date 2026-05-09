const express = require('express');
const router = express.Router();

const Offer = require('../../Infrastructure/models/OfferSchema');
const Request = require('../../Infrastructure/models/RequestSchema');
const HandyMan = require('../../Infrastructure/models/HandyManSchema');
const Client = require('../../Infrastructure/models/ClientSchema');
const { verifyUserToken } = require("../middleware/auth");


/* ============================================================
   POST /offers/
   Create a new offer for a job (handyman)
   ============================================================ */
router.post('/', verifyUserToken, async (req, res) => {
  try {
    const { jobId, requestId, handymanId, price, estimatedTime, message } = req.body;
    
    // Use jobId or requestId (both refer to the same thing)
    const actualJobId = jobId || requestId;

    if (!actualJobId || !handymanId || !price || !estimatedTime) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    // Confirm job exists
    const job = await Request.findById(actualJobId);
    if (!job) return res.status(404).json({ error: 'Job not found' });

    const handyman = await HandyMan.findById(handymanId).select("profession");
    if (!handyman) return res.status(404).json({ error: "Handyman not found" });

    // Enforce category lock: handyman can only apply in own profession
    if (
      job.aiCategory &&
      handyman.profession &&
      job.aiCategory.toLowerCase() !== handyman.profession.toLowerCase()
    ) {
      return res.status(403).json({ error: "You can only apply for jobs in your category." });
    }

    // Job must be open or pending (your own logic)
    if (!['pending', 'open'].includes((job.status || "").toLowerCase())) {
      return res.status(409).json({ error: 'Job is not accepting offers.' });
    }

    const offer = new Offer({
      jobId: actualJobId,
      handymanId,
      price,
      estimatedTime,
      message,
      status: 'pending'
    });

    const saved = await offer.save();

    // Populate handyman info with reviews for rating calculation
    const populatedOffer = await Offer.findById(saved._id)
      .populate({
        path: "handymanId",
        select: "firstName lastName email profession area",
        populate: {
          path: "reviews",
          select: "rating"
        }
      })
      .lean();
    
    // Also populate the saved offer for the response
    await saved.populate("handymanId", "firstName lastName email");

    // Emit WebSocket event for new offer
    if (global.io) {
      // Notify the client who owns this job
      if (job.client) {
        global.io.to(`user:${job.client}`).emit("new-offer", {
          offer: populatedOffer,
          jobId: job._id.toString(),
          requestId: job._id.toString(),
        });
      }
      // Notify the handyman who created the offer
      global.io.to(`user:${handymanId}`).emit("offer-created", {
        offer: populatedOffer,
        jobId: job._id.toString(),
        requestId: job._id.toString(),
      });
    }

    return res.status(201).json({ success: true, offer: saved });

  } catch (err) {
    console.error('POST /offers error:', err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});


/* ============================================================
   GET /offers/job/:jobId
   Get all offers on a job (client sees this)
   ============================================================ */
router.get('/job/:jobId', verifyUserToken, async (req, res) => {
  try {
    const offers = await Offer.find({ jobId: req.params.jobId })
      .populate({
        path: 'handymanId',
        select: 'firstName lastName profession area phoneNumber',
        populate: {
          path: 'reviews',
          select: 'rating comment datetime'
        }
      })
      .sort({ createdAt: 1 })
      .lean();

    return res.status(200).json({ success: true, offers });

  } catch (err) {
    console.error('GET /offers/job/:jobId error:', err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

/* ============================================================
   GET /offers/handyman/:id
   Get all offers created by one handyman
   ============================================================ */
router.get('/handyman/:id', verifyUserToken, async (req, res) => {
  try {
    const requester = req.auth?.data?.toString();
    const role = req.auth?.role;
    if (role !== "admin" && requester !== req.params.id) {
      return res.status(403).json({ success: false, error: "Forbidden" });
    }

    const offers = await Offer.find({ handymanId: req.params.id })
      .populate({
        path: "jobId",
        select: "aiCategory aiSummary status address job"
      })
      .sort({ createdAt: -1 })
      .lean();
    return res.status(200).json({ success: true, offers });
  } catch (err) {
    console.error("GET /offers/handyman/:id error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

/* ============================================================
   DELETE /offers/:id
   Delete pending offer by owner handyman
   ============================================================ */
router.delete('/:id', verifyUserToken, async (req, res) => {
  try {
    const offer = await Offer.findById(req.params.id);
    if (!offer) return res.status(404).json({ success: false, error: "Offer not found" });

    const requester = req.auth?.data?.toString();
    const role = req.auth?.role;
    if (role !== "admin" && requester !== offer.handymanId.toString()) {
      return res.status(403).json({ success: false, error: "Forbidden" });
    }
    if (offer.status !== "pending") {
      return res.status(409).json({ success: false, error: "Only pending offers can be deleted" });
    }

    const deleted = await Offer.findByIdAndDelete(offer._id);
    if (global.io && deleted) {
      const job = await Request.findById(offer.jobId).select("client");
      if (job?.client) {
        global.io.to(`user:${job.client}`).emit("offer-deleted", {
          offerId: offer._id.toString(),
          jobId: offer.jobId.toString(),
        });
      }
      global.io.to(`user:${offer.handymanId}`).emit("offer-deleted", {
        offerId: offer._id.toString(),
        jobId: offer.jobId.toString(),
      });
    }

    return res.status(200).json({ success: true });
  } catch (err) {
    console.error("DELETE /offers/:id error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});


/* ============================================================
   POST /offers/accept
   Client accepts an offer
   ============================================================ */
router.post('/accept', verifyUserToken, async (req, res) => {
  try {
    const { offerId, jobId } = req.body;

    if (!offerId || !jobId) {
      return res.status(400).json({ error: 'offerId and jobId required' });
    }

    const offer = await Offer.findById(offerId);
    if (!offer) return res.status(404).json({ error: 'Offer not found' });

    // Reject all other offers on this job
    await Offer.updateMany(
      { jobId },
      { $set: { status: 'rejected' } }
    );

    // Accept chosen one
    offer.status = 'accepted';
    await offer.save();

    // Assign handyman to the request
    const job = await Request.findById(jobId);
    if (!job) return res.status(404).json({ error: 'Job not found' });

    job.handyman = offer.handymanId;
    job.status = 'assigned';
    job.acceptedOffer = offerId;
    await job.save();

    const acceptedHandyman = await HandyMan.findById(offer.handymanId);
    if (acceptedHandyman) {
      if (!acceptedHandyman.requests.includes(job._id)) {
        acceptedHandyman.requests.push(job._id);
        await acceptedHandyman.save();
      }
    }

    // Emit WebSocket event for accepted offer
    if (global.io) {
      // Notify the client
      if (job.client) {
        global.io.to(`user:${job.client}`).emit("offer-accepted", {
          offer,
          job,
          jobId: job._id.toString(),
        });
      }
      // Notify the handyman whose offer was accepted
      global.io.to(`user:${offer.handymanId}`).emit("offer-accepted", {
        offer,
        job,
        jobId: job._id.toString(),
      });
      // Broadcast to all that this job is no longer available
      global.io.emit("job-assigned", {
        jobId: job._id.toString(),
        job,
      });
    }

    return res.status(200).json({ success: true, offer, job });

  } catch (err) {
    console.error('POST /offers/accept error:', err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});


module.exports = router;
