const encryptionJWTKey = process.env.JWT_SECRET || "dev-fixup-jwt-secret-change-in-prod";

module.exports = encryptionJWTKey;