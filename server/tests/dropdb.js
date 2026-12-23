// Drops the test database before each `npm test` run.
// Only local databases are allowed, so real data can't be wiped by mistake.
const mongoose = require('mongoose');

const mongoURI = process.env.MONGODB_URI || 'mongodb://localhost:27017/serverTestDB';

if (!/^mongodb:\/\/(localhost|127\.0\.0\.1)(:\d+)?\//.test(mongoURI)) {
    console.error('Refusing to drop a database that is not on this machine.');
    process.exit(1);
}

mongoose
    .connect(mongoURI, { useNewUrlParser: true, useUnifiedTopology: true })
    .then(() => mongoose.connection.db.dropDatabase())
    .then(() => {
        console.log('Dropped the local test database.');
        process.exit(0);
    })
    .catch((err) => {
        console.error('Failed to drop the test database:', err.message);
        process.exit(1);
    });
