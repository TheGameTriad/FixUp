var mongoose = require("mongoose");
var Schema = mongoose.Schema;

const reviewSchema = new Schema({
  datetime: { 
    type: Date, 
    default: () => Date.now() 
  },
  rating: {
    type: Number,
    min: 0,
    max: 5 
  },
  comment: { 
    type: String 
  },
  sender: { 
    type: Schema.Types.ObjectId, 
    refPath: "senderModel",
    required: true
  },
  senderModel: {
    type: String,
    enum: ["Client", "Handyman"],
    default: "Client",
    required: true
  },
  to: {
    type: Schema.Types.ObjectId,
    refPath: "toModel",
    required: true
  },
  toModel: {
    type: String,
    enum: ["Client", "Handyman"],
    default: "Handyman",
    required: true
  }
});

module.exports = mongoose.model("Review", reviewSchema);
