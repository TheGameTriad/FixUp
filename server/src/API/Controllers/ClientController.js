var express = require("express");
const { Mongoose } = require("mongoose");
const router = express.Router();
var SHA3 = require('sha3');
const jwt = require('jsonwebtoken');
var encryptionJWTKey = require('../../Domain/Constants.js');

const Client = require("../../Infrastructure/models/ClientSchema");
const Request = require("../../Infrastructure/models/RequestSchema");
const HandyMan = require("../../Infrastructure/models/HandyManSchema");
const Review = require("../../Infrastructure/models/ReviewSchema");
const { verifyUserToken, ensureSelfOrAdminFromParam } = require("../middleware/auth");

//Sign Up Client
router.post('/api/clients', async function (req, res) {
    const hash = new SHA3.SHA3(512);
    hash.update(req.body.password);
    await Client.findOne({ email: req.body.email }, (err, client) => {
        if (err) return res.status(500).send(err);
        if (client === null) {
            const newClient = new Client({
                firstName: req.body.firstName,
                lastName: req.body.lastName,
                email: req.body.email,
                phoneNumber: req.body.phoneNumber,
                address: req.body.address,
                password: hash.digest('hex'),
                accessToken: jwt.sign({ data: req.body.email, role: "client" }, encryptionJWTKey)
            })
            newClient.save(function (err, client) {
                if (err) {
                    return res.status(400).send('Details are not filled correctly.');
                }
                return res.status(201).json(client);
            });
        } else {
            return res.status(400).send('A client with that email already exists.');
        }
    })
})

//Get all clients
router.get("/api/clients", function (req, res, next) {
    Client.find({}, function (err, clients) {
        if (err) {
            return next(err);
        }
        res.status(200).json({ clients: clients });
    });
});

//Get a specific client
router.get("/api/clients/:id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res, next) {
    Client.findById(req.params.id).populate("requests")
        .then((clientFound) => {
            if (clientFound) {
                res.status(200).json(clientFound);
            } else {
                res.send("No such client exists!");
            }
        })
        .catch((err) => {
            return res.send(err);
        });
});

//Update client profile details
router.put("/api/clients/:id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res) {
    Client.findById(req.params.id, (err, client) => {
        if (err) { return res.status(500).send(err); }
        if (!client) {
            return res.status(404).send('Client could not be found.');
        }
    }).then((client) => {
        client.firstName = req.body.firstName;
        client.lastName = req.body.lastName;
        client.phoneNumber = req.body.phoneNumber;
        client.address = req.body.address;
        client.save(() => {
            return res.status(200).json(client);
        });
    }).catch((err) => {
        return res.status(500).send('Please fill in all the fields.');
    })
});

//Update client password via PATCH
router.patch("/api/clients/:id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res) {
    Client.findById(req.params.id, (err, client) => {
        if (!client) {
            return res.send('Client could not be found.');
        }
        client.firstName = req.body.firstName || client.firstName;
        client.lastName = req.body.lastName || client.lastName;
        client.password = new SHA3.SHA3(512).update(req.body.password).digest("hex") || client.password;
        client.phoneNumber = req.body.phoneNumber || client.phoneNumber;
        client.address = req.body.address || client.address;
        client.save(() => {
            return res.status(200).json(client);
        });
    }).catch((err) => {
        return res.status(500).send(err);
    });
});

//Delete all clients
router.delete("/api/clients", async function (req, res) {
    await Client.collection
        .deleteMany({})
        .then(() => {
            res.status(204).send("All clients deleted successfully.");
        })
        .catch((err) => {
            res.send(err);
        });
});

//Delete a specific client
router.delete("/api/clients/:id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res) {
    Client.findByIdAndRemove(req.params.id, { useFindAndModify: false })
        .then((client) => {
            if (client == null) {
                return res.status(404).send('Client could not be found.')
            }
            res.status(204).json(`User with id ${req.params.id} successfully deleted.`);
        })
        .catch((err) => {
            console.log(err);
            return res.send('Client could not be deleted.');
        });
});

//Get all requests that a client has made (Client must exist and verified)
router.get("/api/clients/:id/requests", verifyUserToken, ensureSelfOrAdminFromParam("id"), async (req, res) => {
    try {
        // Find client by ID and populate the requests
        const client = await Client.findById(req.params.id)
            .populate({
                path: 'requests',
                populate: [
                    { path: 'handyman', select: 'firstName lastName email phoneNumber' },
                    { path: 'acceptedOffer' } // If you want offer details as well
                ]
            });

        if (!client) {
            return res.status(404).send('Client was not found.');
        }

        // Log client and requests for debugging
        console.log("Client Details:", client);
        console.log("Associated Requests:");
        client.requests.forEach((request, index) => {
            console.log(`Request #${index + 1}:`, request);
        });

        // Send back full client details including populated requests
        return res.status(200).json(client);

    } catch (err) {
        console.error("Error fetching client requests:", err);
        return res.status(400).send(err);
    }
});


//Get a specific request of a specific client
router.get("/api/clients/:id/requests/:rq_id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res) {
    Client.find({ _id: req.params.id }, { requests: req.params.rq_id }, { _id: 0, requests: 1 })
        .populate("requests")
        .exec((err, client) => {
            let result = client[0].requests;
            if (err) {
                return res.send(err);
            }
            return res.status(200).json(result[0]);
        });
});

//Delete specific request in specific handyman
router.delete("/api/clients/:id/requests/:rq_id", verifyUserToken, ensureSelfOrAdminFromParam("id"), function (req, res) {
    Client.findById(req.params.id, (err, client) => {
        if (err) {
            return res.status(500).send(err);
        }
        if (client == null) {
            return res.status(404).send("Client does not exist.");
        }
        Request.findByIdAndRemove(
            req.params.rq_id,
            { useFindAndModify: false },
            (err, request) => {
                if (err) return res.status(500).send(err);
                if (!request) return res.status(404).send("Request does not exist.");
                res.status(204).json(`Request deleted of client ${req.params.id}`);
            }
        );
    });
});

//Create a review for a specific client
router.post("/api/clients/:id/reviews", async function (req, res) {
    try {
        const review = new Review({
            rating: req.body.rating,
            comment: req.body.comment || "",
            sender: req.body.sender,
            senderModel: "Handyman",
            to: req.params.id,
            toModel: "Client",
        });

        const savedReview = await review.save();

        const client = await Client.findById(req.params.id);
        if (!client) {
            await Review.findByIdAndDelete(savedReview._id);
            return res.status(404).send("Client not found.");
        }

        if (!client.reviews.includes(savedReview._id)) {
            client.reviews.push(savedReview._id);
            await client.save();
        }

        if (global.io) {
            global.io.to(`user:${client._id}`).emit("review-added", {
                review: savedReview,
                clientId: client._id.toString(),
            });
        }

        return res.status(201).json(savedReview);
    } catch (err) {
        console.error("Error creating client review:", err);
        return res.status(500).json({ error: err.message || "Failed to create review" });
    }
});

//Retrieve all reviews made to specific client
router.get("/api/clients/:id/reviews", verifyUserToken, ensureSelfOrAdminFromParam("id"), async function (req, res) {
    try {
        const client = await Client.findById(req.params.id)
            .populate("reviews")
            .select("reviews");

        if (!client) {
            return res.status(404).json({ error: "Client not found" });
        }

        return res.status(200).json(client.reviews || []);
    } catch (err) {
        console.error("Error fetching client reviews:", err);
        return res.status(500).json({ error: err.message || "Failed to fetch reviews" });
    }
});


module.exports = router;
