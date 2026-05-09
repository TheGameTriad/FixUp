const mongoose = require('mongoose')
const Schema = mongoose.Schema

const OfferSchema = new Schema({
  jobId: { type: Schema.Types.ObjectId, ref: 'Request', required: true },
  handymanId: { type: Schema.Types.ObjectId, ref: 'Handyman', required: true },
  price: { type: Number, required: true },
  estimatedTime: { type: String, required: true }, // e.g. "2 hours"
  message: { type: String, default: '' }, // optional short note
  status: { type: String, enum: ['pending','accepted','rejected'], default: 'pending' },
  createdAt: { type: Date, default: Date.now }
})

module.exports = mongoose.model('Offer', OfferSchema)
