var express = require("express");
const router = express.Router();
var Client = require("../../Infrastructure/models/ClientSchema");
var HandyMan = require("../../Infrastructure/models/HandyManSchema");
const SHA3 = require("sha3");
const jwt = require("jsonwebtoken");
var encryptionJWTKey = require("../../Domain/Constants.js");

function sanitizeUser(userDoc) {
  const user = userDoc.toObject ? userDoc.toObject() : userDoc;
  delete user.password;
  return user;
}

//Sign In client
router.post("/api/auth/signin/clients", async function (req, res) {
  const hash = new SHA3.SHA3(512);
  hash.update(req.body.password || "");
  var email = req.body.email;
  var enteredPassword = hash.digest("hex");

  await Client.findOne({ email: email }, async (err, client) => {
    if (err) return res.status(500).json({ success: false, error: err.toString() });
    if (!client) {
      return res.status(404).json({ success: false, error: "There is no such account." });
    }

    if (enteredPassword !== client.password) {
      return res.status(401).json({ success: false, error: "Password does not match." });
    }

    client.accessToken = jwt.sign(
      {
        data: client._id,
        role: "client",
      },
      encryptionJWTKey
    );
    client.save(function (saveErr, savedClient) {
      if (saveErr) {
        return res.status(400).json({ success: false, error: saveErr.toString() });
      }
      return res.status(200).json(sanitizeUser(savedClient));
    });
  });
});

//Sign in Handyman
router.post('/api/auth/signin/handymen', async function (req, res) {
    const hash = new SHA3.SHA3(512);
    hash.update(req.body.password || "");
    var email = req.body.email;
    var enteredPassword = hash.digest('hex');

    await HandyMan.findOne({email: email}, (err, handyman) => {
        console.log(!handyman ? 'no handyman found' : 'handyman found');
        console.log('handyman found : ', handyman);
        if (err) return res.status(500).json(err);
        if (!handyman){
            return res.status(404).json({error: 'There is no such account.'});
        }
        else {
            if (enteredPassword !== handyman.password) {
                return res.status(401).json({error: 'Password does not match.'})
            }
            handyman.accessToken = jwt.sign({
                data: handyman._id,
                role: "handyman"
              }, encryptionJWTKey);
            handyman.save(function (saveErr, savedHandyman) {
                if (saveErr) {
                    return res.status(400).json({ success: false, error: saveErr.toString() });
                }
                return res.status(200).json(sanitizeUser(savedHandyman));
            });
        }
    });
})

module.exports = router;