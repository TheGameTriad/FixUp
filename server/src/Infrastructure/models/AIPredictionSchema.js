var mongoose = require("mongoose");
var Schema = mongoose.Schema;

/**
 * Persists every AI pipeline prediction in MongoDB so analytics data
 * survives container restarts and redeployments on Render.
 *
 * Mirrors the columns from analytics.py / SQLite so data is equivalent.
 */
var aiPredictionSchema = new Schema({
  // Core prediction
  inputText:            { type: String, default: null },
  predictedCategory:    { type: String, default: null },
  finalCategory:        { type: String, default: null },
  confidenceScore:      { type: Number, default: null },
  source:               { type: String, default: null }, // "local" | "gemini"
  usedLLM:              { type: Boolean, default: false },

  // Local classifier
  localCategory:        { type: String, default: null },
  localConfidence:      { type: Number, default: null },

  // LLM (DeepSeek/Gemini) output
  geminiCategory:       { type: String, default: null },
  geminiConfidence:     { type: Number, default: null },

  // Urdu summary
  urduSummary:          { type: String, default: null },
  summaryFallback:      { type: Boolean, default: false },

  // Language detection
  detectedLanguage:     { type: String, default: null },
  languageProbability:  { type: Number, default: null },
  languageType:         { type: String, default: null }, // "roman_urdu" | "urdu" | "english"

  // Pipeline observability
  intentType:           { type: String, default: null },
  rejectionStage:       { type: String, default: null },
  inputQualityReason:   { type: String, default: null },
  adaptiveThreshold:    { type: Number, default: null },

  // Transcript (from Whisper, for audio dispatches)
  transcript:           { type: String, default: null },

  // Human feedback / corrections
  userCorrection:       { type: String, default: null },

  timestamp: { type: Date, default: Date.now },
});

// Index for dashboard queries — date range + category breakdowns
aiPredictionSchema.index({ timestamp: -1 });
aiPredictionSchema.index({ finalCategory: 1 });
aiPredictionSchema.index({ source: 1 });

module.exports = mongoose.model("AIPrediction", aiPredictionSchema);
