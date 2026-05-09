const express = require("express");
const axios = require("axios");
const FormData = require("form-data");
const multer = require("multer");
const { verifyUserToken } = require("../middleware/auth");

const router = express.Router();
const upload = multer({ storage: multer.memoryStorage() });

const AI_BASE_URL = process.env.AI_API_URL || "http://localhost:8000";

router.post("/api/ai/dispatch-text", verifyUserToken, async (req, res) => {
  try {
    const text = req.body?.text || "";
    if (!text.trim()) {
      return res.status(400).json({ success: false, error: "text is required" });
    }
    const response = await axios.post(
      `${AI_BASE_URL}/dispatch_text/`,
      { text },
      { timeout: 60000 }
    );
    return res.status(200).json(response.data);
  } catch (error) {
    const status = error.response?.status || 500;
    const body = error.response?.data;
    const message = body?.detail || body?.error || error.message;
    return res.status(status).json(
      body && typeof body === "object" ? body : { success: false, error: message }
    );
  }
});

router.post("/api/ai/dispatch-audio", verifyUserToken, upload.single("file"), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: "Audio file is required" });
    }
    const form = new FormData();
    form.append("file", req.file.buffer, {
      filename: req.file.originalname || "audio.webm",
      contentType: req.file.mimetype || "audio/webm",
    });

    const response = await axios.post(`${AI_BASE_URL}/dispatch_job/`, form, {
      headers: form.getHeaders(),
      maxBodyLength: Infinity,
      timeout: 120000,
    });
    return res.status(200).json(response.data);
  } catch (error) {
    const status = error.response?.status || 500;
    const body = error.response?.data;
    const message = body?.detail || body?.error || error.message;
    return res.status(status).json(
      body && typeof body === "object" ? body : { success: false, error: message }
    );
  }
});

router.post("/api/ai/chat", verifyUserToken, async (req, res) => {
  try {
    const query = req.body?.query?.trim();
    if (!query) {
      return res.status(400).json({ success: false, error: "query is required" });
    }
    const role = req.auth?.role || "client";
    const response = await axios.post(
      `${AI_BASE_URL}/chat`,
      { query, role },
      { timeout: 30000 }
    );
    return res.status(200).json(response.data);
  } catch (error) {
    const status = error.response?.status || 500;
    const body = error.response?.data;
    const message = body?.detail || body?.error || error.message;
    return res.status(status).json(
      body && typeof body === "object" ? body : { success: false, error: message }
    );
  }
});

router.get("/api/ai/stats", verifyUserToken, async (req, res) => {
  try {
    const response = await axios.get(`${AI_BASE_URL}/admin/stats`, { timeout: 15000 });
    return res.status(200).json(response.data);
  } catch (error) {
    const status = error.response?.status || 500;
    const body = error.response?.data;
    return res.status(status).json(body || { success: false, error: error.message });
  }
});

router.get("/api/ai/calibration", verifyUserToken, async (req, res) => {
  try {
    const response = await axios.get(`${AI_BASE_URL}/admin/calibration`, { timeout: 15000 });
    return res.status(200).json(response.data);
  } catch (error) {
    const status = error.response?.status || 500;
    const body = error.response?.data;
    return res.status(status).json(body || { success: false, error: error.message });
  }
});

module.exports = router;

