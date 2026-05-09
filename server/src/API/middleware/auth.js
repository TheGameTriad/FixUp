const jwt = require("jsonwebtoken");
const encryptionJWTKey = require("../../Domain/Constants");

function verifyUserToken(req, res, next) {
  const raw = req.headers.authorization || "";
  const token = raw.startsWith("Bearer ") ? raw.slice(7) : "";
  if (!token) {
    return res.status(401).json({ success: false, error: "Missing auth token" });
  }

  try {
    const decoded = jwt.verify(token, encryptionJWTKey);
    req.auth = decoded;
    return next();
  } catch (error) {
    return res.status(401).json({ success: false, error: "Invalid token" });
  }
}

function ensureSelfOrAdminFromParam(paramName = "id") {
  return function guard(req, res, next) {
    const userId   = req.auth?.data?.toString();
    const linkedId = req.auth?.linkedId?.toString();
    const role     = req.auth?.role;
    const target   = req.params[paramName]?.toString();
    // Allow access if admin, current profile matches, or linked profile matches
    // (handles role-switched tokens where data is the active role's id)
    if (role === "admin" || userId === target || linkedId === target) return next();
    return res.status(403).json({ success: false, error: "Forbidden" });
  };
}

module.exports = {
  verifyUserToken,
  ensureSelfOrAdminFromParam,
};

