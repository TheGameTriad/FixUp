const express = require("express");
const router  = express.Router();
const jwt     = require("jsonwebtoken");
const SHA3    = require("sha3");

const Client   = require("../../Infrastructure/models/ClientSchema");
const HandyMan = require("../../Infrastructure/models/HandyManSchema");
const encryptionJWTKey = require("../../Domain/Constants");
const { verifyUserToken } = require("../middleware/auth");

function sanitizeUser(doc) {
  const obj = doc.toObject ? doc.toObject() : { ...doc };
  delete obj.password;
  return obj;
}

function makeToken(id, role, linkedId) {
  const payload = { data: id, role };
  if (linkedId) payload.linkedId = linkedId;
  return jwt.sign(payload, encryptionJWTKey);
}

// ---------------------------------------------------------------------------
// GET /api/auth/role-status
// Returns current role, available roles, and linked profile id.
// Used by the app on startup to populate availableRoles in UserSession.
// ---------------------------------------------------------------------------
router.get("/api/auth/role-status", verifyUserToken, async (req, res) => {
  try {
    const { data: userId, role, linkedId } = req.auth;

    const availableRoles = [role];
    let resolvedLinkedId = linkedId || null;

    if (role === "client") {
      const client = await Client.findById(userId).select("linkedHandymanId").lean();
      if (!client) return res.status(404).json({ success: false, error: "Client not found." });
      if (client.linkedHandymanId) {
        resolvedLinkedId = client.linkedHandymanId.toString();
        availableRoles.push("handyman");
      }
    } else if (role === "handyman") {
      const handyman = await HandyMan.findById(userId).select("linkedClientId").lean();
      if (!handyman) return res.status(404).json({ success: false, error: "Handyman not found." });
      if (handyman.linkedClientId) {
        resolvedLinkedId = handyman.linkedClientId.toString();
        availableRoles.push("client");
      }
    }

    return res.status(200).json({
      success:        true,
      currentRole:    role,
      availableRoles,
      linkedId:       resolvedLinkedId,
    });
  } catch (err) {
    console.error("GET /api/auth/role-status error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

// ---------------------------------------------------------------------------
// POST /api/auth/link-handyman
// Creates a Handyman profile linked to the authenticated client account.
// Required body: { area: String, profession: String }
// The new handyman doc reuses the client's name/email/phone/password.
// ---------------------------------------------------------------------------
router.post("/api/auth/link-handyman", verifyUserToken, async (req, res) => {
  try {
    const { data: clientId, role } = req.auth;

    if (role !== "client") {
      return res.status(403).json({ success: false, error: "Only clients can link a handyman profile." });
    }

    const { area, profession } = req.body;
    if (!area || !profession) {
      return res.status(400).json({ success: false, error: "area and profession are required." });
    }

    const client = await Client.findById(clientId);
    if (!client) return res.status(404).json({ success: false, error: "Client not found." });

    if (client.linkedHandymanId) {
      return res.status(409).json({ success: false, error: "Handyman profile already exists for this account." });
    }

    // Check no handyman account with same email exists from a separate registration
    const existingHandyman = await HandyMan.findOne({ email: client.email });
    if (existingHandyman) {
      // Email already exists as a separate handyman account — link them instead of creating a new one
      if (!existingHandyman.linkedClientId) {
        existingHandyman.linkedClientId = client._id;
        await existingHandyman.save();
      }
      client.linkedHandymanId = existingHandyman._id;
      const token = makeToken(existingHandyman._id, "handyman", clientId);
      existingHandyman.accessToken = token;
      await existingHandyman.save();
      await client.save();

      return res.status(200).json({
        success:   true,
        handyman:  sanitizeUser(existingHandyman),
        token,
        linkedId:  clientId.toString(),
      });
    }

    // Create new handyman profile reusing shared fields
    const handyman = new HandyMan({
      firstName:      client.firstName,
      lastName:       client.lastName,
      email:          client.email,
      phoneNumber:    client.phoneNumber,
      password:       client.password,   // already hashed
      area,
      profession,
      linkedClientId: client._id,
    });

    const token = makeToken(handyman._id, "handyman", clientId);
    handyman.accessToken = token;
    await handyman.save();

    client.linkedHandymanId = handyman._id;
    await client.save();

    return res.status(201).json({
      success:  true,
      handyman: sanitizeUser(handyman),
      token,
      linkedId: clientId.toString(),
    });
  } catch (err) {
    console.error("POST /api/auth/link-handyman error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

// ---------------------------------------------------------------------------
// POST /api/auth/switch-role
// Switches the active role and returns a fresh JWT + profile doc.
// Required body: { targetRole: "client" | "handyman" }
// The linked profile must already exist — use /link-handyman first if not.
// ---------------------------------------------------------------------------
router.post("/api/auth/switch-role", verifyUserToken, async (req, res) => {
  try {
    const { data: currentId, role: currentRole, linkedId } = req.auth;
    const { targetRole } = req.body;

    if (!targetRole || !["client", "handyman"].includes(targetRole)) {
      return res.status(400).json({ success: false, error: "targetRole must be 'client' or 'handyman'." });
    }

    if (targetRole === currentRole) {
      return res.status(400).json({ success: false, error: `Already in ${currentRole} mode.` });
    }

    // Resolve the linked profile id
    let resolvedLinkedId = linkedId;
    if (!resolvedLinkedId) {
      if (currentRole === "client") {
        const client = await Client.findById(currentId).select("linkedHandymanId").lean();
        resolvedLinkedId = client?.linkedHandymanId?.toString();
      } else {
        const handyman = await HandyMan.findById(currentId).select("linkedClientId").lean();
        resolvedLinkedId = handyman?.linkedClientId?.toString();
      }
    }

    if (!resolvedLinkedId) {
      return res.status(404).json({
        success: false,
        error:   "No linked profile found. Register as a handyman first.",
        code:    "NO_LINKED_PROFILE",
      });
    }

    // Load target profile
    let targetDoc;
    if (targetRole === "client") {
      targetDoc = await Client.findById(resolvedLinkedId);
    } else {
      targetDoc = await HandyMan.findById(resolvedLinkedId);
    }

    if (!targetDoc) {
      return res.status(404).json({ success: false, error: "Linked profile not found." });
    }

    const newToken = makeToken(targetDoc._id, targetRole, currentId.toString());
    targetDoc.accessToken = newToken;
    await targetDoc.save();

    return res.status(200).json({
      success:  true,
      token:    newToken,
      role:     targetRole,
      linkedId: currentId.toString(),
      profile:  sanitizeUser(targetDoc),
    });
  } catch (err) {
    console.error("POST /api/auth/switch-role error:", err);
    return res.status(500).json({ success: false, error: err.toString() });
  }
});

module.exports = router;
