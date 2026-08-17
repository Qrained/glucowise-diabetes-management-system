// Load environment variables from .env file (if dotenv is installed)
// Priority: .env (local development) > node.js.env (Hostinger production)
const path = require('path');
const fs = require('fs');
try {
  // Prefer .env for local development, fallback to node.js.env for production
  const standardEnvPath = path.join(__dirname, '.env');
  const hostingerEnvPath = path.join(__dirname, 'node.js.env');
  
  if (fs.existsSync(standardEnvPath)) {
    require('dotenv').config({ path: standardEnvPath });
    console.log(`âœ… Loaded local .env from: ${standardEnvPath}`);
  } else if (fs.existsSync(hostingerEnvPath)) {
    require('dotenv').config({ path: hostingerEnvPath });
    console.log(`âœ… Loaded node.js.env from: ${hostingerEnvPath}`);
  } else {
    console.log(`âš ï¸  No .env file found (checked: .env and node.js.env) - using system environment variables`);
  }
} catch (e) {
  console.log('âš ï¸  dotenv not available - using system environment variables');
}

const express = require("express");
const cors = require("cors");

// Helper to lazily load pdf-parse and get a page count from a PDF file.
async function getPdfPages(filePath) {
  try {
    // Supports both CommonJS and ESM exports
    const mod = await import("pdf-parse");
    const pdfFn =
      mod && typeof mod.default === "function"
        ? mod.default
        : typeof mod === "function"
          ? mod
          : null;

    if (!pdfFn) {
      console.error("pdf-parse did not export a function:", mod);
      return null;
    }

    const data = await pdfFn(fs.readFileSync(filePath));
    const pages =
      data.numpages ||
      data.numPages ||
      (data.info && (data.info.Pages || data.info.PageCount));

    return pages && Number.isInteger(pages) ? pages : null;
  } catch (err) {
    console.error("Error reading PDF pages:", err);
    return null;
  }
}
const app = express();
const PORT = process.env.PORT || 3000;
const db = require("./config/db"); // âœ… connect database
const admin = require("firebase-admin");
const multer = require("multer");
const bcrypt = require("bcryptjs");
const crypto = require("crypto");
const { sendNotificationEmail } = require("./utils/mailer");
const { getApprovalEmail, getRejectionEmail, getPasswordResetEmail } = require("./utils/email-templates");

// Initialize Firebase Admin SDK
const serviceAccount = require("./firebase-service-account.json");
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

// âœ… Helper: Capitalize first letter of each word
function toTitleCase(name) {
  if (!name) return "";
  return name
    .toLowerCase()
    .split(" ")
    .map(word => word.charAt(0).toUpperCase() + word.slice(1))
    .join(" ");
}

// âœ… Helper: Log activity to database
async function logActivity(userName, actionType, description = null, userId = null) {
  try {
    // Check if activities table exists, create if not
    try {
      await db.promise().query("SELECT 1 FROM activities LIMIT 1");
    } catch (tableError) {
      // Table doesn't exist, create it
      console.log("âš ï¸ Activities table not found, creating it...");
      await db.promise().query(`
        CREATE TABLE IF NOT EXISTS activities (
          id INT AUTO_INCREMENT PRIMARY KEY,
          user_id INT NULL,
          user_full_name VARCHAR(255) NOT NULL,
          action_type VARCHAR(50) NOT NULL,
          description TEXT,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_created_at (created_at),
          INDEX idx_action_type (action_type)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
      `);
      console.log("âœ… Activities table created");
    }

    const query = `
      INSERT INTO activities (user_id, user_full_name, action_type, description, created_at)
      VALUES (?, ?, ?, ?, NOW())
    `;
    await db.promise().query(query, [userId, userName, actionType, description]);
    console.log(`âœ… Activity logged: ${actionType} by ${userName}`);
  } catch (error) {
    console.error("âŒ Error logging activity:", error);
    console.error("âŒ Error details:", {
      message: error.message,
      code: error.code,
      sqlState: error.sqlState,
      userName,
      actionType
    });
    // Don't throw error - activity logging failure shouldn't break main functionality
  }
}

function formatDoctorRecords(rows, req) {
  const recordMap = new Map();

  rows.forEach(row => {
    if (!recordMap.has(row.id)) {
      recordMap.set(row.id, {
        id: row.id,
        patient_id: row.patient_id,
        visit_date: row.visit_date,
        blood_glucose_mg_dl: row.blood_glucose_mg_dl,
        blood_glucose_mmol_l: row.blood_glucose_mmol_l,
        hba1c_ngsp: row.hba1c_ngsp,
        hba1c_ifcc: row.hba1c_ifcc,
        total_cholesterol: row.total_cholesterol,
        hdl_cholesterol: row.hdl_cholesterol,
        ldl_cholesterol: row.ldl_cholesterol,
        triglycerides: row.triglycerides,
        creatinine: row.creatinine,
        egfr: row.egfr,
        urea: row.urea,
        alt: row.alt,
        ast: row.ast,
        blood_pressure: row.blood_pressure,
        weight: row.weight,
        urine_ketone: row.urine_ketone,
        urine_protein: row.urine_protein,
        urine_glucose: row.urine_glucose,
        notes: row.notes,
        file_path: row.file_path
          ? `${req.protocol}://${req.get('host')}/uploads/doctor_records/${row.file_path}`
          : null,
        created_at: row.created_at,
        updated_at: row.updated_at,
        medications: [],
      });
    }

    if (row.medication_id) {
      const record = recordMap.get(row.id);
      record.medications.push({
        id: row.medication_id,
        medication_name: row.medication_name,
        dosage: row.medication_dosage,
        frequency: row.medication_frequency,
        start_date: row.medication_start_date,
        notes: row.medication_notes,
      });
    }
  });

  return Array.from(recordMap.values());
}

async function fetchNutritionistProfile(nutritionistId, patientUserId = null) {
  if (!Number.isInteger(Number(nutritionistId))) {
    return null;
  }

  const [rows] = await db
    .promise()
    .query(
      `
      SELECT 
        n.id,
        n.full_name,
        n.email,
        n.phone,
        n.qualification,
        n.specializations,
        n.profile_image,
        n.about,
        n.experiences,
        n.gender,
        COALESCE(u.profile_image, n.profile_image) AS profile_image_url,
        COALESCE(AVG(nr.rating), 0) AS average_rating,
        COUNT(nr.id) AS total_reviews
      FROM nutritionists n
      LEFT JOIN users u ON n.email = u.email
      LEFT JOIN nutritionist_reviews nr ON n.id = nr.nutritionist_id
      WHERE n.id = ?
      GROUP BY 
        n.id,
        n.full_name,
        n.email,
        n.phone,
        n.qualification,
        n.specializations,
        n.profile_image,
        n.about,
        n.experiences,
        n.gender,
        u.profile_image
      LIMIT 1
    `,
      [nutritionistId]
    );

  if (rows.length === 0) {
    return null;
  }

  const nutritionist = rows[0];

  const [specializations] = await db
    .promise()
    .query(
      `
      SELECT label
      FROM nutritionist_specializations
      WHERE nutritionist_id = ?
      ORDER BY order_index, id
    `,
      [nutritionistId]
    );

  const [experiences] = await db
    .promise()
    .query(
      `
      SELECT 
        title, 
        subtitle, 
        experience_type, 
        description, 
        start_year, 
        end_year,
        start_date,
        end_date,
        CASE
          WHEN end_date IS NULL AND start_date IS NOT NULL THEN 
            CONCAT(DATE_FORMAT(start_date, '%b %Y'), ' - Present')
          WHEN start_date IS NOT NULL AND end_date IS NOT NULL THEN 
            CONCAT(DATE_FORMAT(start_date, '%b %Y'), ' - ', DATE_FORMAT(end_date, '%b %Y'))
          WHEN start_year IS NOT NULL AND end_year IS NULL THEN 
            CONCAT(start_year, ' - Present')
          WHEN start_year IS NOT NULL AND end_year IS NOT NULL THEN 
            CONCAT(start_year, ' - ', end_year)
          ELSE NULL
        END as duration
      FROM nutritionist_experiences
      WHERE nutritionist_id = ?
      ORDER BY order_index, id
    `,
      [nutritionistId]
    );

  let latestNote = null;
  let latestNoteDate = null;
  let patientNotes = [];
  let patientFeedback = null;

  if (patientUserId) {
    const [noteRows] = await db
      .promise()
      .query(
        `
        SELECT id, note_text, created_at
        FROM nutritionist_patient_notes
        WHERE nutritionist_id = ? AND patient_id = ?
        ORDER BY created_at DESC
      `,
        [nutritionistId, patientUserId]
      );

    patientNotes = noteRows.map((row) => ({
      id: row.id,
      note_text: row.note_text,
      created_at: row.created_at,
    }));

    if (patientNotes.length > 0) {
      latestNote = patientNotes[0].note_text;
      latestNoteDate = patientNotes[0].created_at;
    }

    const [feedbackRows] = await db
      .promise()
      .query(
        `
        SELECT nr.id, nr.rating, nr.review_text, nr.created_at, nr.updated_at, u.full_name AS patient_name
        FROM nutritionist_reviews nr
        LEFT JOIN users u ON nr.patient_id = u.id
        WHERE nr.nutritionist_id = ? AND nr.patient_id = ?
        ORDER BY nr.updated_at DESC
        LIMIT 1
      `,
        [nutritionistId, patientUserId]
      );

    if (feedbackRows.length > 0) {
      patientFeedback = {
        id: feedbackRows[0].id,
        rating: parseFloat(feedbackRows[0].rating),
        review_text: feedbackRows[0].review_text,
        created_at: feedbackRows[0].created_at,
        updated_at: feedbackRows[0].updated_at,
        patient_name: feedbackRows[0].patient_name || null,
      };
    }
  }

  // Note: Removed fallback to review_text as it was incorrectly showing reviews as notes
  // Notes should only come from nutritionist_patient_notes table

  // Parse experiences from JSON column if available, otherwise use experiences table
  let experiencesList = [];
  if (nutritionist.experiences) {
    try {
      experiencesList = JSON.parse(nutritionist.experiences);
    } catch (e) {
      console.error('Error parsing experiences JSON:', e);
      experiencesList = [];
    }
  }
  
  // If no experiences in JSON, use the old experiences table format
  if (experiencesList.length === 0 && experiences.length > 0) {
    experiencesList = experiences.map(row => ({
      title: row.title,
      subtitle: row.subtitle,
      type: row.experience_type,
      description: row.description,
      duration: row.duration,
      start_year: row.start_year,
      end_year: row.end_year,
      start_date: row.start_date,
      end_date: row.end_date,
    }));
  }

  return {
    id: nutritionist.id,
    name: nutritionist.full_name,
    email: nutritionist.email,
    phone: nutritionist.phone,
    qualification: nutritionist.qualification,
    specializations: nutritionist.specializations || "",
    specializations_list: specializations.map(row => row.label),
    experiences: experiencesList,
    rating: parseFloat(nutritionist.average_rating) || 0,
    total_reviews: parseInt(nutritionist.total_reviews) || 0,
    profile_image: nutritionist.profile_image_url || nutritionist.profile_image || null,
    about: nutritionist.about || "",
    latest_note: latestNote,
    latest_note_date: latestNoteDate,
    patient_notes: patientNotes,
    patient_feedback: patientFeedback,
  };
}

// Configure multer for file uploads
// CRITICAL: Path must be absolute in production, not relative to repo
// 
// LOCAL: Backend/uploads/resumes/ (relative to server.js)
// PRODUCTION: /home/<HOSTINGER_USERNAME>/public_html/admin/uploads/resumes/ (absolute server path)
//
// RULE: In production, ADMIN_UPLOADS_PATH MUST be absolute path on server filesystem
//       This is NOT the same as repository folder structure
const getResumeUploadPath = () => {
  const isProduction = process.env.NODE_ENV === "production";
  
  if (isProduction) {
    // PRODUCTION: Must use absolute server path
    // Example: /home/u927612258/public_html/admin/uploads/resumes/
    // This path is on Hostinger server, NOT in repository
    const adminUploadsPath = process.env.ADMIN_UPLOADS_PATH;
    
    if (!adminUploadsPath) {
      throw new Error(
        "âŒ ADMIN_UPLOADS_PATH environment variable is required in production.\n" +
        "Set it to absolute server path: /home/<USERNAME>/public_html/admin/uploads/resumes/"
      );
    }
    
    // Validate it's an absolute path (starts with /)
    if (!path.isAbsolute(adminUploadsPath)) {
      throw new Error(
        "âŒ ADMIN_UPLOADS_PATH must be an absolute path in production.\n" +
        `Current value: ${adminUploadsPath}\n` +
        "Expected: /home/<USERNAME>/public_html/admin/uploads/resumes/"
      );
    }
    
    // Ensure directory exists
    if (!fs.existsSync(adminUploadsPath)) {
      fs.mkdirSync(adminUploadsPath, { recursive: true });
      console.log(`âœ… Created resume upload directory: ${adminUploadsPath}`);
    }
    
    // Set correct permissions (755 for directory)
    try {
      fs.chmodSync(adminUploadsPath, 0o755);
    } catch (err) {
      console.warn(`âš ï¸ Could not set permissions on ${adminUploadsPath}:`, err.message);
    }
    
    console.log(`ðŸ“ Production upload path: ${adminUploadsPath}`);
    return adminUploadsPath;
  } else {
    // LOCAL DEVELOPMENT: Use ADMIN_UPLOADS_PATH if provided, otherwise use relative path
    const adminUploadsPath = process.env.ADMIN_UPLOADS_PATH;
    
    if (adminUploadsPath) {
      // Use configured XAMPP path for local development
      if (!fs.existsSync(adminUploadsPath)) {
        fs.mkdirSync(adminUploadsPath, { recursive: true });
        console.log(`✅ Created resume upload directory: ${adminUploadsPath}`);
      }
      console.log(`🔍 Local upload path (from .env): ${adminUploadsPath}`);
      return adminUploadsPath;
    } else {
      // Fallback to relative path if ADMIN_UPLOADS_PATH not set
      const localPath = path.join(__dirname, "uploads", "resumes");
      if (!fs.existsSync(localPath)) {
        fs.mkdirSync(localPath, { recursive: true });
      }
      console.log(`🔍 Local upload path (fallback): ${localPath}`);
      return localPath;
    }
  }
};

const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    const uploadPath = getResumeUploadPath();
    cb(null, uploadPath);
  },
  filename: function (req, file, cb) {
    const baseName = path.basename(file.originalname, path.extname(file.originalname));
    const uniqueSuffix = Date.now();
    cb(null, `${baseName}-${uniqueSuffix}${path.extname(file.originalname)}`);
  },
});

const upload = multer({
  storage: storage,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
  fileFilter: (req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase();
    if (file.mimetype === "application/pdf" || ext === ".pdf") {
      cb(null, true);
    } else {
      console.error("Rejected file type:", file.mimetype, "for file:", file.originalname);
      cb(new Error("Only PDF files are allowed"), false);
    }
  },
});

// Helper function to get upload path for different upload types
// Uses UPLOADS_BASE_PATH in production, relative path in development
const getUploadPath = (subFolder) => {
  const isProduction = process.env.NODE_ENV === "production";

  if (isProduction && process.env.UPLOADS_BASE_PATH) {
    const uploadPath = path.join(process.env.UPLOADS_BASE_PATH, subFolder);
    if (!fs.existsSync(uploadPath)) {
      fs.mkdirSync(uploadPath, { recursive: true });
    }
    return uploadPath;
  }

  // Local development: relative path
  const localPath = path.join(__dirname, "uploads", subFolder);
  if (!fs.existsSync(localPath)) {
    fs.mkdirSync(localPath, { recursive: true });
  }
  return localPath;
};

// Configure multer for profile images
const profileImageStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const profileImagesDir = getUploadPath("profile_images");
    cb(null, profileImagesDir);
  },
  filename: function (req, file, cb) {
    const userId = req.params.userId;
    const ext = path.extname(file.originalname);
    cb(null, `patient_${userId}_${Date.now()}${ext}`);
  },
});

const uploadProfileImage = multer({
  storage: profileImageStorage,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
  fileFilter: function (req, file, cb) {
    // Accept only image files - check both MIME type and file extension
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    const validMimeTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Check MIME type first
    if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } 
    // Fallback: check file extension if MIME type is missing or incorrect
    else if (validExtensions.includes(ext)) {
      console.log(`âš ï¸ MIME type missing/incorrect (${file.mimetype}), but valid extension (${ext}) - allowing upload`);
      cb(null, true);
    } 
    // Also check if MIME type is in valid list (some browsers send exact MIME types)
    else if (file.mimetype && validMimeTypes.includes(file.mimetype.toLowerCase())) {
      cb(null, true);
    }
    else {
      console.error(`âŒ Rejected file: MIME type="${file.mimetype}", extension="${ext}"`);
      cb(new Error('Only image files are allowed (JPG, PNG, GIF, WEBP)'), false);
    }
  },
});

// Configure multer for nutritionist profile images
const nutritionistProfileImageStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const profileImagesDir = getUploadPath("profile_images");
    cb(null, profileImagesDir);
  },
  filename: function (req, file, cb) {
    const nutritionistId = req.params.nutritionistId || 'unknown';
    const ext = path.extname(file.originalname);
    cb(null, `nutritionist_${nutritionistId}_${Date.now()}${ext}`);
  },
});

const uploadNutritionistProfileImage = multer({
  storage: nutritionistProfileImageStorage,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
  fileFilter: function (req, file, cb) {
    // Accept only image files - check both MIME type and file extension
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    const validMimeTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Check MIME type first
    if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } 
    // Fallback: check file extension if MIME type is missing or incorrect
    else if (validExtensions.includes(ext)) {
      console.log(`âš ï¸ MIME type missing/incorrect (${file.mimetype}), but valid extension (${ext}) - allowing upload`);
      cb(null, true);
    } 
    // Also check if MIME type is in valid list (some browsers send exact MIME types)
    else if (file.mimetype && validMimeTypes.includes(file.mimetype.toLowerCase())) {
      cb(null, true);
    }
    else {
      console.error(`âŒ Rejected file: MIME type="${file.mimetype}", extension="${ext}"`);
      cb(new Error('Only image files are allowed (JPG, PNG, GIF, WEBP)'), false);
    }
  },
});

// Configure multer for doctor record files (PDF and images)
const doctorRecordStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const doctorRecordsDir = getUploadPath("doctor_records");
    cb(null, doctorRecordsDir);
  },
  filename: function (req, file, cb) {
    const patientId = req.body.patient_id || req.params.patientId || 'unknown';
    const ext = path.extname(file.originalname);
    cb(null, `doctor_record_${patientId}_${Date.now()}${ext}`);
  },
});

const uploadDoctorRecordFile = multer({
  storage: doctorRecordStorage,
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB limit
  fileFilter: function (req, file, cb) {
    // Accept PDF and image files
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = ['.jpg', '.jpeg', '.png', '.pdf'];
    
    if (file.mimetype === 'application/pdf' || ext === '.pdf') {
      cb(null, true);
    } else if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } else if (validExtensions.includes(ext)) {
      cb(null, true);
    } else {
      console.error(`âŒ Rejected file: MIME type="${file.mimetype}", extension="${ext}"`);
      cb(new Error('Only PDF and image files are allowed (JPG, PNG, PDF)'), false);
    }
  },
});

// Configure multer for recipe images
const recipeImageStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const recipeImagesDir = getUploadPath("recipe_images");
    cb(null, recipeImagesDir);
  },
  filename: function (req, file, cb) {
    const patientId = req.params.patientId || 'unknown';
    const ext = path.extname(file.originalname);
    cb(null, `recipe_${patientId}_${Date.now()}${ext}`);
  },
});

const uploadRecipeImage = multer({
  storage: recipeImageStorage,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
  fileFilter: function (req, file, cb) {
    // Accept only image files
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    const validMimeTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Check MIME type first
    if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } 
    // Fallback: check file extension if MIME type is missing or incorrect
    else if (validExtensions.includes(ext)) {
      console.log(`âš ï¸ MIME type missing/incorrect (${file.mimetype}), but valid extension (${ext}) - allowing upload`);
      cb(null, true);
    } 
    // Also check if MIME type is in valid list
    else if (file.mimetype && validMimeTypes.includes(file.mimetype.toLowerCase())) {
      cb(null, true);
    }
    else {
      console.error(`âŒ Rejected file: MIME type="${file.mimetype}", extension="${ext}"`);
      cb(new Error('Only image files are allowed (JPG, PNG, GIF, WEBP)'), false);
    }
  },
});

// Configure multer for nutritionist recipe images
const nutritionistRecipeImageStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const recipeImagesDir = getUploadPath("recipe_images");
    cb(null, recipeImagesDir);
  },
  filename: function (req, file, cb) {
    const nutritionistId = req.params.nutritionistId || 'unknown';
    const ext = path.extname(file.originalname);
    cb(null, `recipe_nutritionist_${nutritionistId}_${Date.now()}${ext}`);
  },
});

const uploadNutritionistRecipeImage = multer({
  storage: nutritionistRecipeImageStorage,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
  fileFilter: function (req, file, cb) {
    // Accept only image files
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    const validMimeTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Check MIME type first
    if (file.mimetype && file.mimetype.startsWith('image/')) {
      cb(null, true);
    } 
    // Fallback: check file extension if MIME type is missing or incorrect
    else if (validExtensions.includes(ext)) {
      console.log(`âš ï¸ MIME type missing/incorrect (${file.mimetype}), but valid extension (${ext}) - allowing upload`);
      cb(null, true);
    } 
    // Also check if MIME type is in valid list
    else if (file.mimetype && validMimeTypes.includes(file.mimetype.toLowerCase())) {
      cb(null, true);
    }
    else {
      console.error(`âŒ Rejected file: MIME type="${file.mimetype}", extension="${ext}"`);
      cb(new Error('Only image files are allowed (JPG, PNG, GIF, WEBP)'), false);
    }
  },
});

// Configure multer for chat attachments (images + generic files)
const chatAttachmentStorage = multer.diskStorage({
  destination: function (req, file, cb) {
    const chatDir = getUploadPath("chat_attachments");
    cb(null, chatDir);
  },
  filename: function (req, file, cb) {
    const ext = path.extname(file.originalname);
    const baseName = path.basename(file.originalname, ext);
    cb(null, `${baseName}_${Date.now()}${ext}`);
  },
});

const uploadChatAttachment = multer({
  storage: chatAttachmentStorage,
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB
});

app.use(cors());
app.use(express.json());

// Log all incoming requests for debugging
app.use((req, res, next) => {
  console.log(`ðŸ“¥ ${req.method} ${req.path} - ${new Date().toISOString()}`);
  next();
});
// Serve uploaded files - use production path if available
const uploadsBasePath = process.env.NODE_ENV === "production" && process.env.UPLOADS_BASE_PATH
  ? process.env.UPLOADS_BASE_PATH
  : path.join(__dirname, "uploads");
app.use("/uploads", express.static(uploadsBasePath));

// Ensure all upload directories exist at startup
const uploadDirs = ["profile_images", "doctor_records", "recipe_images", "food_images", "chat_attachments"];
uploadDirs.forEach(dir => {
  getUploadPath(dir); // This creates the directory if it doesn't exist
});

// âœ… Test route
app.get("/", (req, res) => {
  res.send("âœ… Backend is running!");
});

// âœ… Internal email endpoint (called by PHP admin panel)
app.post("/api/internal/send-email", async (req, res) => {
  console.log("📧 [INTERNAL] Received internal email request");
  try {
    // Simple internal authentication
    const internalKey = req.headers['x-internal-key'];
    console.log("📧 [INTERNAL] Auth key received:", internalKey ? 'yes' : 'no');
    if (internalKey !== 'glucowise-internal-2024') {
      console.log("📧 [INTERNAL] Unauthorized - invalid key");
      return res.status(401).json({ success: false, error: 'Unauthorized' });
    }

    const { to, subject, htmlContent } = req.body;
    console.log(`📧 [INTERNAL] Sending to: ${to}, Subject: ${subject}`);

    if (!to || !subject || !htmlContent) {
      return res.status(400).json({ success: false, error: 'Missing required fields: to, subject, htmlContent' });
    }

    const previewUrl = await sendNotificationEmail(to, subject, htmlContent);
    console.log(`📧 [INTERNAL] Email sent successfully, preview: ${previewUrl || 'none'}`);

    res.json({
      success: true,
      message: 'Email sent successfully',
      previewUrl: previewUrl || null
    });

  } catch (error) {
    console.error("📧 [INTERNAL] Email error:", error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// âœ… Get all users
app.get("/users", (req, res) => {
  db.query("SELECT * FROM users", (err, results) => {
    if (err) {
      console.error(err);
      res.status(500).send("Error retrieving users");
    } else {
      res.json(results);
    }
  });
});

// âœ… FIXED PATIENT REGISTRATION ENDPOINT - Replace lines 696-774
// This version generates user_code (P1, P2, P3...) for each new patient

app.post("/api/patient/register", async (req, res) => {
  const { fullName, email, password } = req.body;

  // Normalize inputs
  const normalizedName = toTitleCase(fullName);
  const normalizedEmail = (email || "").trim().toLowerCase();

  try {
    // Validate required fields
    if (!normalizedName || !normalizedEmail || !password) {
      return res.status(400).json({ error: "All fields are required" });
    }

    // Check if email already exists (users table is the source of truth)
    const [existingUser] = await db
      .promise()
      .query("SELECT id FROM users WHERE email = ?", [normalizedEmail]);

    if (existingUser.length > 0) {
      return res.status(409).json({ error: "Email already registered" });
    }

    // Hash password before saving
    const hashedPassword = await bcrypt.hash(password, 10);

    // Get a connection for transaction
    const connection = await db.promise().getConnection();

    try {
      // Begin transaction for consistent user + patient creation
      await connection.beginTransaction();

      // âœ… FIX: Generate next patient user_code (P1, P2, P3...)
      const [lastPatient] = await connection.query(
        `SELECT user_code FROM users 
         WHERE user_code LIKE 'P%' 
         ORDER BY CAST(SUBSTRING(user_code, 2) AS UNSIGNED) DESC 
         LIMIT 1`
      );

      let nextNumber = 1;
      if (lastPatient.length > 0 && lastPatient[0].user_code) {
        nextNumber = parseInt(lastPatient[0].user_code.substring(1)) + 1;
      }
      const userCode = 'P' + nextNumber;

      console.log(`âœ… Generated user_code: ${userCode} for patient: ${normalizedName}`);

      // âœ… FIX: Insert into users table WITH user_code
      const [userResult] = await connection.query(
        `INSERT INTO users (user_code, full_name, email, password, role, created_at)
         VALUES (?, ?, ?, ?, 'patient', NOW())`,
        [userCode, normalizedName, normalizedEmail, hashedPassword]
      );

      const userId = userResult.insertId;

      // Insert into patients table (linked by user_id)
      await connection.query(
        `INSERT INTO patients (user_id, full_name, email, password, created_at)
         VALUES (?, ?, ?, ?, NOW())`,
        [userId, normalizedName, normalizedEmail, hashedPassword]
      );

      await connection.commit();

      // âœ… Log activity: Patient registered with user_code
      await logActivity(normalizedName, "patient_registered", `New patient registered with user_code: ${userCode}`, userId);

      return res.json({
        success: true,
        message: "Patient registered successfully",
        user_id: userId,
        id: userId, // Also include as 'id' for compatibility
        user_code: userCode, // âœ… Include user_code in response
        full_name: normalizedName,
        email: normalizedEmail
      });
    } catch (error) {
      await connection.rollback();
      console.error("âŒ Error registering patient:", error);

      // Duplicate key (if a UNIQUE index exists at DB level)
      if (error && (error.code === 'ER_DUP_ENTRY' || error.errno === 1062)) {
        return res.status(409).json({ error: "Email already registered" });
      }

      return res.status(500).json({ error: "Failed to register patient" });
    } finally {
      connection.release();
    }
  } catch (error) {
    console.error("âŒ Error registering patient:", error);
    return res.status(500).json({ error: "Failed to register patient" });
  }
});


// âœ… Patient login
app.post("/api/patient/login", async (req, res) => {
  const { email, password } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();

  try {
    // Validate inputs
    if (!normalizedEmail || !password) {
      console.log("âš ï¸ Login attempt with missing email or password");
      return res.status(400).json({ error: "Email and password are required" });
    }

    console.log(`ðŸ” Attempting login for email: ${normalizedEmail}`);

    // Check database connection
    if (!db || !db.promise) {
      console.error("âŒ Database connection not available");
      return res.status(500).json({ error: "Database connection error" });
    }

    // Look up user by email only
    const [usersByEmail] = await db
      .promise()
      .query(
        `SELECT id, full_name, email, password, role FROM users WHERE email = ? LIMIT 1`,
        [normalizedEmail]
      );

    if (usersByEmail.length === 0) {
      console.log(`âš ï¸ User not found: ${normalizedEmail}`);
      return res.status(401).json({ error: "Invalid email or password" });
    }

    const user = usersByEmail[0];
    console.log(`âœ… User found: ${user.email}, Role: ${user.role}`);

    // Verify password
    if (!user.password) {
      console.error(`âŒ User ${normalizedEmail} has no password hash`);
      return res.status(401).json({ error: "Invalid email or password" });
    }

    const passwordOk = await bcrypt.compare(password, user.password);
    if (!passwordOk) {
      console.log(`âš ï¸ Password mismatch for: ${normalizedEmail}`);
      return res.status(401).json({ error: "Invalid email or password" });
    }

    // Check role after authentication
    if (user.role !== 'patient') {
      console.log(`âš ï¸ Wrong role for patient login: ${user.role} (expected: patient)`);
      return res.status(403).json({ error: "Access denied: Invalid role for this endpoint" });
    }

    console.log(`âœ… Login successful for patient: ${user.full_name} (ID: ${user.id})`);

    // Minimal session payload (JWT can be added later if needed)
    return res.json({
      success: true,
      user: {
        id: user.id,
        full_name: user.full_name,
        email: user.email,
        role: user.role,
      },
    });
  } catch (error) {
    console.error("âŒ Error during patient login:", error);
    console.error("âŒ Error stack:", error.stack);
    console.error("âŒ Email attempted:", normalizedEmail);
    return res.status(500).json({ 
      error: "Failed to login",
      message: error.message,
      details: process.env.NODE_ENV === 'development' ? error.stack : undefined
    });
  }
});

// âœ… Patient reset password (verify token and update password)
app.post("/api/patient/reset-password", async (req, res) => {
  const { email, token, password } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();
  const resetToken = (token || "").trim();

  try {
    if (!normalizedEmail || !resetToken || !password) {
      return res.status(400).json({ error: "Email, token, and password are required" });
    }

    if (password.length < 6) {
      return res.status(400).json({ error: "Password must be at least 6 characters" });
    }

    // Find the reset token
    const [tokens] = await db
      .promise()
      .query(
        `SELECT prt.*, u.id as user_id, u.email, u.role 
         FROM password_reset_tokens prt
         JOIN users u ON prt.user_id = u.id
         WHERE prt.token = ? AND u.email = ? AND prt.used = FALSE
         LIMIT 1`,
        [resetToken, normalizedEmail]
      );

    if (tokens.length === 0) {
      return res.status(400).json({ error: "Invalid or expired reset code" });
    }

    const tokenData = tokens[0];

    // Check if token is expired
    const expiresAt = new Date(tokenData.expires_at);
    if (expiresAt < new Date()) {
      return res.status(400).json({ error: "Reset code has expired" });
    }

    // Check role - only allow patients to reset password via this endpoint
    if (tokenData.role !== 'patient') {
      return res.status(403).json({ error: "Access denied" });
    }

    // Hash the new password
    const hashedPassword = await bcrypt.hash(password, 10);

    // Get a connection for transaction
    const connection = await db.promise().getConnection();

    try {
      // Begin transaction
      await connection.beginTransaction();

      // Update password in users table
      await connection.query(
        `UPDATE users SET password = ? WHERE id = ?`,
        [hashedPassword, tokenData.user_id]
      );

      // Update password in patients table (if exists)
      await connection.query(
        `UPDATE patients SET password = ? WHERE user_id = ?`,
        [hashedPassword, tokenData.user_id]
      );

      // Mark token as used
      await connection.query(
        `UPDATE password_reset_tokens SET used = TRUE WHERE id = ?`,
        [tokenData.id]
      );

      await connection.commit();
      connection.release(); // Release connection back to pool

      // Get user's full name for logging
      const [userData] = await db
        .promise()
        .query("SELECT full_name FROM users WHERE id = ?", [tokenData.user_id]);

      const userName = userData.length > 0 ? userData[0].full_name : "Unknown";

      // âœ… Log activity: Password reset completed
      await logActivity(toTitleCase(userName), "password_reset_completed", "Password reset successfully", tokenData.user_id);

      return res.json({
        success: true,
        message: "Password has been reset successfully",
      });
    } catch (updateError) {
      await connection.rollback();
      connection.release(); // Release connection back to pool
      throw updateError;
    }
  } catch (error) {
    console.error("âŒ Error processing password reset:", error);
    return res.status(500).json({ error: "Failed to reset password" });
  }
});

// âœ… Patient forgot password
app.post("/api/patient/forgot-password", async (req, res) => {
  const { email } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();

  try {
    if (!normalizedEmail) {
      return res.status(400).json({ error: "Email is required" });
    }

    // Check if user exists
    const [usersByEmail] = await db
      .promise()
      .query(
        `SELECT id, full_name, email, role FROM users WHERE email = ? LIMIT 1`,
        [normalizedEmail]
      );

    if (usersByEmail.length === 0) {
      // Don't reveal if email exists or not for security
      return res.json({ 
        success: true, 
        message: "If an account with that email exists, a password reset link has been sent." 
      });
    }

    const user = usersByEmail[0];

    // Check role - only allow patients to reset password via this endpoint
    if (user.role !== 'patient') {
      // Don't reveal role for security
      return res.json({ 
        success: true, 
        message: "If an account with that email exists, a password reset link has been sent." 
      });
    }

    // Generate 6-digit reset code
    const resetToken = Math.floor(100000 + Math.random() * 900000).toString(); // 6-digit code
    const expiresAt = new Date(Date.now() + 900000); // 15 minutes from now

    // Create password_reset_tokens table if it doesn't exist
    try {
      await db.promise().query(`
        CREATE TABLE IF NOT EXISTS password_reset_tokens (
          id INT AUTO_INCREMENT PRIMARY KEY,
          user_id INT NOT NULL,
          token VARCHAR(6) NOT NULL,
          expires_at DATETIME NOT NULL,
          used BOOLEAN DEFAULT FALSE,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_token (token),
          INDEX idx_user_id (user_id),
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
      `);
    } catch (tableError) {
      // Table might already exist, ignore
      console.log("Password reset tokens table check:", tableError.message);
    }

    // Delete any existing unused tokens for this user
    await db.promise().query(
      "DELETE FROM password_reset_tokens WHERE user_id = ? AND used = FALSE",
      [user.id]
    );

    // Insert new reset token
    await db.promise().query(
      `INSERT INTO password_reset_tokens (user_id, token, expires_at) 
       VALUES (?, ?, ?)`,
      [user.id, resetToken, expiresAt]
    );

    // Send password reset email with reset code
    const emailPreviewUrl = await sendNotificationEmail(
      normalizedEmail,
      "🔐 Reset Your Glucowise Password",
      getPasswordResetEmail(toTitleCase(user.full_name), resetToken, normalizedEmail, 'patient')
    );

    console.log("ðŸ“© Password reset email sent:", emailPreviewUrl);

    // âœ… Log activity: Password reset requested
    await logActivity(toTitleCase(user.full_name), "password_reset_requested", "Password reset link sent", user.id);

    return res.json({ 
      success: true, 
      message: "Password reset link has been sent to your email address." 
    });
  } catch (error) {
    console.error("âŒ Error processing forgot password request:", error);
    return res.status(500).json({ error: "Failed to send reset link" });
  }
});

// ✅ Verify password reset code (without resetting password) - PATIENT
app.post("/api/patient/verify-reset-code", async (req, res) => {
  const { email, code } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();
  const resetToken = (code || "").trim();

  try {
    if (!normalizedEmail || !resetToken) {
      return res.status(400).json({ error: "Email and code are required" });
    }

    // Find the token
    const [tokens] = await db
      .promise()
      .query(
        `SELECT prt.*, u.id as user_id, u.email, u.role
         FROM password_reset_tokens prt
         JOIN users u ON prt.user_id = u.id
         WHERE prt.token = ? AND u.email = ? AND prt.used = FALSE
         LIMIT 1`,
        [resetToken, normalizedEmail]
      );

    if (tokens.length === 0) {
      return res.status(400).json({
        error: "Invalid reset code",
        valid: false
      });
    }

    const tokenData = tokens[0];

    // Check if token is expired
    const expiresAt = new Date(tokenData.expires_at);
    const now = new Date();

    if (expiresAt < now) {
      return res.status(400).json({
        error: "Reset code has expired",
        valid: false,
        expired: true
      });
    }

    // Check role - only allow patients
    if (tokenData.role !== 'patient') {
      return res.status(403).json({
        error: "Access denied",
        valid: false
      });
    }

    // Calculate remaining time in seconds
    const remainingSeconds = Math.floor((expiresAt - now) / 1000);

    return res.json({
      valid: true,
      message: "Code is valid",
      remainingSeconds: remainingSeconds
    });
  } catch (error) {
    console.error("❌ Error verifying reset code:", error);
    return res.status(500).json({ error: "Failed to verify code" });
  }
});

// âœ… Get patient profile
app.get("/api/patient/profile/:userId", async (req, res) => {
  const userId = parseInt(req.params.userId);
  
  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  try {
    // Select user profile - date_of_birth column may or may not exist
    let [users] = await db
      .promise()
      .query(
        `SELECT id, full_name, email, profile_image, phone, date_of_birth
         FROM users 
         WHERE id = ? AND role = 'patient' 
         LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    const user = users[0];
    const profileImageUrl = user.profile_image 
      ? `${req.protocol}://${req.get('host')}/uploads/profile_images/${user.profile_image}`
      : null;

    // Handle date_of_birth - MySQL DATE columns are returned as strings (YYYY-MM-DD format)
    // Just return the string directly - no conversion needed
    const dateOfBirth = user.date_of_birth ? String(user.date_of_birth) : null;

    return res.json({
      id: user.id,
      full_name: user.full_name,
      email: user.email,
      profile_image: profileImageUrl,
      phone: user.phone || null,
      date_of_birth: dateOfBirth,
      gender: null, // Column doesn't exist in users table
    });
  } catch (error) {
    console.error("âŒ Error fetching patient profile:", error);
    return res.status(500).json({ error: "Failed to fetch profile" });
  }
});

// âœ… Update patient profile
app.put("/api/patient/profile/:userId", async (req, res) => {
  const userId = parseInt(req.params.userId);
  
  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  const { full_name, email, phone, date_of_birth, gender } = req.body || {};

  // Validate required fields
  if (!full_name || !email) {
    return res.status(400).json({ error: "Full name and email are required" });
  }

  // Validate email format
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  if (!emailRegex.test(email)) {
    return res.status(400).json({ error: "Invalid email format" });
  }

  try {
    // Check if user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Check if email is already taken by another user
    const [existingEmail] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE email = ? AND id != ? LIMIT 1`,
        [email.trim().toLowerCase(), userId]
      );

    if (existingEmail.length > 0) {
      return res.status(409).json({ error: "Email already in use" });
    }

    // Update user profile
    const updateFields = [];
    const updateValues = [];

    if (full_name) {
      updateFields.push('full_name = ?');
      updateValues.push(full_name.trim());
    }

    if (email) {
      updateFields.push('email = ?');
      updateValues.push(email.trim().toLowerCase());
    }

    if (phone !== undefined) {
      updateFields.push('phone = ?');
      updateValues.push(phone ? phone.trim() : null);
    }

    // Add date_of_birth if column exists in database
    // Run SQL migration first: Backend/migrations/add_date_of_birth_to_users.sql
    if (date_of_birth !== undefined) {
      updateFields.push('date_of_birth = ?');
      updateValues.push(date_of_birth || null);
    }

    // if (gender !== undefined) {
    //   updateFields.push('gender = ?');
    //   updateValues.push(gender || null);
    // }

    if (updateFields.length === 0) {
      return res.status(400).json({ error: "No fields to update" });
    }

    updateValues.push(userId);

    await db
      .promise()
      .query(
        `UPDATE users SET ${updateFields.join(', ')} WHERE id = ?`,
        updateValues
      );

    // Also update patients table if it exists (optional, may not have the columns)
    try {
      await db
        .promise()
        .query(
          `UPDATE patients SET ${updateFields.join(', ')} WHERE user_id = ?`,
          updateValues
        );
    } catch (dbError) {
      // Ignore if patients table doesn't have these columns
      console.log("âš ï¸ Could not update patients table (columns may not exist):", dbError.message);
    }

    return res.json({ success: true, message: "Profile updated successfully" });
  } catch (error) {
    console.error("âŒ Error updating patient profile:", error);
    return res.status(500).json({ error: "Failed to update profile" });
  }
});

// âœ… Save patient onboarding data
app.post("/api/patient/onboarding", async (req, res) => {
  const {
    user_id,
    health_goal,
    gender,
    date_of_birth,
    height,
    current_weight,
    goal_weight,
    activity_level,
  } = req.body || {};

  const userId = parseInt(user_id);

  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  try {
    // Check if user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Build update fields for users table
    const updateFields = [];
    const updateValues = [];

    // Update date_of_birth if provided
    if (date_of_birth !== undefined && date_of_birth !== null) {
      updateFields.push('date_of_birth = ?');
      updateValues.push(date_of_birth);
    }

    // Update users table with available fields
    if (updateFields.length > 0) {
      updateValues.push(userId);
      try {
        await db
          .promise()
          .query(
            `UPDATE users SET ${updateFields.join(', ')} WHERE id = ?`,
            updateValues
          );
      } catch (dbError) {
        // If date_of_birth column doesn't exist, continue anyway
        console.log("âš ï¸ Could not update date_of_birth (column may not exist):", dbError.message);
      }
    }

    // Store onboarding data in a JSON field or separate table
    // For now, we'll create/update a patient_onboarding table or use JSON storage
    // Since we don't have a dedicated table, we'll store it in a way that can be retrieved
    // Option 1: Create a patient_onboarding table (recommended for production)
    // Option 2: Store in a JSON column in users table
    // For now, let's try to create a simple storage mechanism

    // Try to insert/update patient onboarding data
    // Note: This assumes a patient_onboarding table exists or we'll create it
    // For simplicity, we'll use a JSON approach or create the table if needed
    
    // Check if patient_onboarding table exists, if not, we'll store in a different way
    // For now, let's use a simple approach: store in a JSON column or create a table
    
    // Since we can't easily check table existence, let's use a try-catch approach
    try {
      // Try to insert/update in a patient_onboarding table
      await db
        .promise()
        .query(
          `INSERT INTO patient_onboarding 
           (user_id, health_goal, gender, date_of_birth, height, current_weight, goal_weight, activity_level, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
           ON DUPLICATE KEY UPDATE
           health_goal = VALUES(health_goal),
           gender = VALUES(gender),
           date_of_birth = VALUES(date_of_birth),
           height = VALUES(height),
           current_weight = VALUES(current_weight),
           goal_weight = VALUES(goal_weight),
           activity_level = VALUES(activity_level),
           updated_at = NOW()`,
          [
            userId,
            health_goal || null,
            gender || null,
            date_of_birth || null,
            height || null,
            current_weight || null,
            goal_weight || null,
            activity_level || null,
          ]
        );
    } catch (tableError) {
      // If table doesn't exist, we'll need to create it
      // For now, log the error and continue
      console.log("âš ï¸ patient_onboarding table may not exist. Creating it...");
      
      // Try to create the table
      try {
        await db
          .promise()
          .query(`
            CREATE TABLE IF NOT EXISTS patient_onboarding (
              user_id INT(11) PRIMARY KEY,
              health_goal VARCHAR(255) DEFAULT NULL,
              gender VARCHAR(50) DEFAULT NULL,
              date_of_birth DATE DEFAULT NULL,
              height DECIMAL(5,2) DEFAULT NULL COMMENT 'Height in cm',
              current_weight DECIMAL(5,2) DEFAULT NULL COMMENT 'Weight in kg',
              goal_weight DECIMAL(5,2) DEFAULT NULL COMMENT 'Weight in kg',
              activity_level VARCHAR(50) DEFAULT NULL,
              created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
              updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
              FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci
          `);
        
        // Now insert the data
        await db
          .promise()
          .query(
            `INSERT INTO patient_onboarding 
             (user_id, health_goal, gender, date_of_birth, height, current_weight, goal_weight, activity_level)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
            [
              userId,
              health_goal || null,
              gender || null,
              date_of_birth || null,
              height || null,
              current_weight || null,
              goal_weight || null,
              activity_level || null,
            ]
          );
      } catch (createError) {
        console.error("âŒ Error creating patient_onboarding table:", createError);
        // Continue anyway - the data will be stored in users table where possible
      }
    }

    // Also log the activity
    const [userData] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [userId]);
    
    if (userData.length > 0) {
      await logActivity(
        userData[0].full_name || 'Patient',
        "onboarding_completed",
        "Patient completed onboarding",
        userId
      );
    }

    return res.json({
      success: true,
      message: "Onboarding data saved successfully",
    });
  } catch (error) {
    console.error("âŒ Error saving onboarding data:", error);
    return res.status(500).json({ error: "Failed to save onboarding data" });
  }
});

// âœ… Get patient onboarding/health data
app.get("/api/patient/:userId/health-data", async (req, res) => {
  const userId = parseInt(req.params.userId);

  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  try {
    // Check if user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id, date_of_birth FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Fetch onboarding data from patient_onboarding table
    try {
      const [onboardingData] = await db
        .promise()
        .query(
          `SELECT health_goal, gender, date_of_birth, height, current_weight, goal_weight, activity_level
           FROM patient_onboarding
           WHERE user_id = ?
           LIMIT 1`,
          [userId]
        );

      if (onboardingData.length > 0) {
        const data = onboardingData[0];
        return res.json({
          health_goal: data.health_goal,
          gender: data.gender,
          date_of_birth: data.date_of_birth ? String(data.date_of_birth) : users[0].date_of_birth ? String(users[0].date_of_birth) : null,
          height: data.height,
          current_weight: data.current_weight,
          goal_weight: data.goal_weight,
          activity_level: data.activity_level,
        });
      } else {
        // Return empty data if no onboarding data exists yet
        return res.json({
          health_goal: null,
          gender: null,
          date_of_birth: users[0].date_of_birth ? String(users[0].date_of_birth) : null,
          height: null,
          current_weight: null,
          goal_weight: null,
          activity_level: null,
        });
      }
    } catch (tableError) {
      // If table doesn't exist, return empty data
      console.log("âš ï¸ patient_onboarding table may not exist:", tableError.message);
      return res.json({
        health_goal: null,
        gender: null,
        date_of_birth: users[0].date_of_birth ? String(users[0].date_of_birth) : null,
        height: null,
        current_weight: null,
        goal_weight: null,
        activity_level: null,
      });
    }
  } catch (error) {
    console.error("âŒ Error fetching health data:", error);
    return res.status(500).json({ error: "Failed to fetch health data" });
  }
});

// âœ… Update patient health goals and metrics
app.put("/api/patient/:userId/health-data", async (req, res) => {
  const userId = parseInt(req.params.userId);

  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  const {
    health_goal,
    height,
    current_weight,
    goal_weight,
    calorie_goal,
    carb_goal,
    protein_goal,
    fat_goal,
  } = req.body || {};

  try {
    // Check if user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Build update fields
    const updateFields = [];
    const updateValues = [];

    if (health_goal !== undefined) {
      updateFields.push('health_goal = ?');
      updateValues.push(health_goal);
    }
    if (height !== undefined) {
      updateFields.push('height = ?');
      updateValues.push(height);
    }
    if (current_weight !== undefined) {
      updateFields.push('current_weight = ?');
      updateValues.push(current_weight);
    }
    if (goal_weight !== undefined) {
      updateFields.push('goal_weight = ?');
      updateValues.push(goal_weight);
    }

    // Try to update patient_onboarding table
    if (updateFields.length > 0) {
      try {
        updateFields.push('updated_at = NOW()');
        updateValues.push(userId);
        
        await db
          .promise()
          .query(
            `UPDATE patient_onboarding SET ${updateFields.join(', ')} WHERE user_id = ?`,
            updateValues
          );
      } catch (tableError) {
        console.log("âš ï¸ Could not update patient_onboarding table:", tableError.message);
      }
    }

    return res.json({
      success: true,
      message: "Health data updated successfully",
    });
  } catch (error) {
    console.error("âŒ Error updating health data:", error);
    return res.status(500).json({ error: "Failed to update health data" });
  }
});

// âœ… Upload patient profile image
app.post("/api/patient/profile/:userId/image", (req, res, next) => {
  uploadProfileImage.single('image')(req, res, (err) => {
    if (err) {
      console.error("âŒ Multer error:", err);
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({ error: "File too large. Maximum size is 5MB." });
        }
        return res.status(400).json({ error: `Upload error: ${err.message}` });
      }
      return res.status(400).json({ error: err.message || "File upload error" });
    }
    next();
  });
}, async (req, res) => {
  const userId = parseInt(req.params.userId);
  
  if (!userId || isNaN(userId)) {
    return res.status(400).json({ error: "Invalid user ID" });
  }

  if (!req.file) {
    return res.status(400).json({ error: "No image file provided" });
  }

  try {
    // Verify user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [userId]
      );

    if (users.length === 0) {
      // Delete uploaded file if user not found
      if (req.file.path) {
        fs.unlinkSync(req.file.path);
      }
      return res.status(404).json({ error: "Patient not found" });
    }

    const filename = req.file.filename;
    const profileImageUrl = `${req.protocol}://${req.get('host')}/uploads/profile_images/${filename}`;

    // Update profile_image in users table
    try {
      await db
        .promise()
        .query(
          `UPDATE users SET profile_image = ? WHERE id = ?`,
          [filename, userId]
        );
    } catch (dbError) {
      console.error("âŒ Database error updating users table:", dbError);
      // Check if column exists
      if (dbError.code === 'ER_BAD_FIELD_ERROR' || dbError.message.includes('Unknown column')) {
        // Delete uploaded file
        if (req.file.path) {
          try {
            fs.unlinkSync(req.file.path);
          } catch (unlinkError) {
            console.error("Error deleting file:", unlinkError);
          }
        }
        return res.status(500).json({ 
          error: "Database column 'profile_image' not found. Please run the SQL updates first.",
          details: "See SQL_UPDATES_NEEDED.md for instructions."
        });
      }
      throw dbError;
    }

    // Also update in patients table if it exists (optional, may not have the column)
    try {
      await db
        .promise()
        .query(
          `UPDATE patients SET profile_image = ? WHERE user_id = ?`,
          [filename, userId]
        );
    } catch (dbError) {
      // Ignore if patients table doesn't have profile_image column
      console.log("âš ï¸ Could not update patients table (column may not exist):", dbError.message);
    }

    return res.json({
      success: true,
      profile_image: profileImageUrl,
      message: "Profile image updated successfully",
    });
  } catch (error) {
    console.error("âŒ Error uploading profile image:", error);
    // Delete uploaded file on error
    if (req.file && req.file.path) {
      try {
        fs.unlinkSync(req.file.path);
      } catch (unlinkError) {
        console.error("Error deleting file:", unlinkError);
      }
    }
    return res.status(500).json({ error: "Failed to upload profile image" });
  }
});

// âœ… Upload nutritionist profile image
app.post("/api/nutritionist/:nutritionistId/profile/image", (req, res, next) => {
  uploadNutritionistProfileImage.single('image')(req, res, (err) => {
    if (err) {
      console.error("âŒ Multer error:", err);
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({ error: "File too large. Maximum size is 5MB." });
        }
        return res.status(400).json({ error: `Upload error: ${err.message}` });
      }
      return res.status(400).json({ error: err.message || "File upload error" });
    }
    next();
  });
}, async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  if (!req.file) {
    return res.status(400).json({ error: "No image file provided" });
  }

  try {
    // Verify nutritionist exists - check nutritionists table first
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id, email FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        // Found user with nutritionist role, now find the nutritionist record by email
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id, email FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      // Delete uploaded file if nutritionist not found
      if (req.file.path) {
        fs.unlinkSync(req.file.path);
      }
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;
    const nutritionistEmail = nutritionists[0].email;
    const filename = req.file.filename;
    const profileImageUrl = `${req.protocol}://${req.get('host')}/uploads/profile_images/${filename}`;

    // Update profile_image in nutritionists table
    try {
      await db
        .promise()
        .query(
          `UPDATE nutritionists SET profile_image = ? WHERE id = ?`,
          [filename, actualNutritionistId]
        );
    } catch (dbError) {
      console.error("âŒ Database error updating nutritionists table:", dbError);
      // Delete uploaded file
      if (req.file.path) {
        try {
          fs.unlinkSync(req.file.path);
        } catch (unlinkError) {
          console.error("Error deleting file:", unlinkError);
        }
      }
      return res.status(500).json({ 
        error: "Database error updating nutritionist profile image",
        details: dbError.message
      });
    }

    // Also update in users table if it exists (optional, may not have the column)
    try {
      await db
        .promise()
        .query(
          `UPDATE users SET profile_image = ? WHERE email = ? AND role = 'nutritionist'`,
          [filename, nutritionistEmail]
        );
    } catch (dbError) {
      // Ignore if users table doesn't have profile_image column or update fails
      console.log("âš ï¸ Could not update users table (column may not exist):", dbError.message);
    }

    return res.json({
      success: true,
      profile_image: profileImageUrl,
      message: "Profile image updated successfully",
    });
  } catch (error) {
    console.error("âŒ Error uploading nutritionist profile image:", error);
    // Delete uploaded file on error
    if (req.file && req.file.path) {
      try {
        fs.unlinkSync(req.file.path);
      } catch (unlinkError) {
        console.error("Error deleting file:", unlinkError);
      }
    }
    return res.status(500).json({ error: "Failed to upload profile image" });
  }
});

// âœ… Get doctor records for a patient
app.get("/api/patient/:patientId/doctor-records", async (req, res) => {
  const patientId = parseInt(req.params.patientId);

  if (!patientId || isNaN(patientId)) {
    return res.status(400).json({ error: "Invalid patient ID" });
  }

  try {
    // Verify user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [patientId]
      );

    if (users.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    const [rows] = await db
      .promise()
      .query(
        `SELECT 
            dr.id,
            dr.patient_id,
            dr.visit_date,
            dr.blood_glucose_mg_dl,
            dr.blood_glucose_mmol_l,
            dr.hba1c_ngsp,
            dr.hba1c_ifcc,
            dr.total_cholesterol,
            dr.hdl_cholesterol,
            dr.ldl_cholesterol,
            dr.triglycerides,
            dr.creatinine,
            dr.egfr,
            dr.urea,
            dr.alt,
            dr.ast,
            dr.blood_pressure,
            dr.weight,
            dr.urine_ketone,
            dr.urine_protein,
            dr.urine_glucose,
            dr.notes,
            dr.file_path,
            dr.created_at,
            dr.updated_at,
            drm.id AS medication_id,
            drm.medication_name,
            drm.dosage AS medication_dosage,
            drm.frequency AS medication_frequency,
            drm.start_date AS medication_start_date,
            drm.notes AS medication_notes
         FROM doctor_records dr
         LEFT JOIN doctor_record_medications drm ON drm.record_id = dr.id
         WHERE dr.patient_id = ?
         ORDER BY dr.visit_date DESC, dr.created_at DESC, drm.id ASC`,
        [patientId]
      );

    return res.json(formatDoctorRecords(rows, req));
  } catch (error) {
    console.error("âŒ Error fetching doctor records:", error);
    return res.status(500).json({ error: "Failed to fetch doctor records" });
  }
});

// âœ… Create a new doctor record
app.post("/api/patient/:patientId/doctor-records", (req, res, next) => {
  uploadDoctorRecordFile.single('file')(req, res, (err) => {
    if (err) {
      console.error("âŒ Multer error:", err);
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({ error: "File too large. Maximum size is 10MB." });
        }
        return res.status(400).json({ error: `Upload error: ${err.message}` });
      }
      return res.status(400).json({ error: err.message || "File upload error" });
    }
    next();
  });
}, async (req, res) => {
  const patientId = parseInt(req.params.patientId);

  if (!patientId || isNaN(patientId)) {
    return res.status(400).json({ error: "Invalid patient ID" });
  }

  const {
    visit_date,
    blood_glucose_mg_dl,
    blood_glucose_mmol_l,
    hba1c_ngsp,           // ADD THIS
    hba1c_ifcc,           // ADD THIS
    total_cholesterol,    // ADD THIS
    hdl_cholesterol,      // ADD THIS
    ldl_cholesterol,      // ADD THIS
    triglycerides,        // ADD THIS
    creatinine,           // ADD THIS
    egfr,                 // ADD THIS
    urea,                 // ADD THIS
    alt,                  // ADD THIS
    ast,                  // ADD THIS
    blood_pressure,
    weight,
    notes,
    urine_ketone,
    urine_protein,
    urine_glucose,
    medications,
  } = req.body;

  try {
    // Validate required fields
    if (!visit_date) {
      return res.status(400).json({ error: "Visit date is required" });
    }

    // Verify user exists and is a patient
    const [users] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient' LIMIT 1`,
        [patientId]
      );

    if (users.length === 0) {
      // Delete uploaded file if user not found
      if (req.file && req.file.path) {
        try {
          fs.unlinkSync(req.file.path);
        } catch (unlinkError) {
          console.error("Error deleting file:", unlinkError);
        }
      }
      return res.status(404).json({ error: "Patient not found" });
    }

    const normalizeString = (value) => {
      if (value === undefined || value === null) return null;
      if (typeof value !== 'string') return value;
      const trimmed = value.trim();
      return trimmed.length === 0 ? null : trimmed;
    };

    let medicationPayload = [];
    if (medications) {
      try {
        const parsed =
          typeof medications === 'string' ? JSON.parse(medications) : medications;
        if (!Array.isArray(parsed)) {
          return res.status(400).json({ error: "Medications field must be an array" });
        }

        medicationPayload = parsed
          .map((item) => ({
            medication_name: normalizeString(item.medication_name ?? item.name),
            dosage: normalizeString(item.dosage),
            frequency: normalizeString(item.frequency),
            start_date: normalizeString(item.start_date),
            notes: normalizeString(item.notes),
          }))
          .filter(
            (med) =>
              med.medication_name ||
              med.dosage ||
              med.frequency ||
              med.start_date ||
              med.notes
          );
      } catch (parseError) {
        return res.status(400).json({ error: "Invalid medications payload" });
      }
    }

    // Prepare file path if file was uploaded
    let filePath = null;
    if (req.file) {
      filePath = req.file.filename;
    }

    // Insert doctor record into database
    const [result] = await db
      .promise()
      .query(
        `INSERT INTO doctor_records 
 (patient_id, visit_date, 
  blood_glucose_mg_dl, blood_glucose_mmol_l,
  hba1c_ngsp, hba1c_ifcc,
  total_cholesterol, hdl_cholesterol, ldl_cholesterol, triglycerides,
  creatinine, egfr, urea,
  alt, ast,
  blood_pressure, weight, 
  urine_ketone, urine_protein, urine_glucose, 
  notes, file_path, created_at)
 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())`,
        [
          patientId,
          visit_date,
          normalizeString(blood_glucose_mg_dl),
          normalizeString(blood_glucose_mmol_l),
          normalizeString(hba1c_ngsp),        // ADD
          normalizeString(hba1c_ifcc),        // ADD
          normalizeString(total_cholesterol), // ADD
          normalizeString(hdl_cholesterol),   // ADD
          normalizeString(ldl_cholesterol),   // ADD
          normalizeString(triglycerides),     // ADD
          normalizeString(creatinine),        // ADD
          normalizeString(egfr),              // ADD
          normalizeString(urea),              // ADD
          normalizeString(alt),               // ADD
          normalizeString(ast),               // ADD
          normalizeString(blood_pressure),
          normalizeString(weight),
          normalizeString(urine_ketone),
          normalizeString(urine_protein),
          normalizeString(urine_glucose),
          normalizeString(notes),
          filePath,
        ]
      );

    const recordId = result.insertId;

    if (medicationPayload.length > 0) {
      for (const med of medicationPayload) {
        await db
          .promise()
          .query(
            `INSERT INTO doctor_record_medications
             (record_id, medication_name, dosage, frequency, start_date, notes, created_at)
             VALUES (?, ?, ?, ?, ?, ?, NOW())`,
            [
              recordId,
              med.medication_name,
              med.dosage,
              med.frequency,
              med.start_date,
              med.notes,
            ]
          );
      }
    }

    // Fetch the created record
    const [records] = await db
      .promise()
      .query(
        `SELECT 
            dr.id,
            dr.patient_id,
            dr.visit_date,
            dr.blood_glucose_mg_dl,
            dr.blood_glucose_mmol_l,
            dr.hba1c_ngsp,
            dr.hba1c_ifcc,
            dr.total_cholesterol,
            dr.hdl_cholesterol,
            dr.ldl_cholesterol,
            dr.triglycerides,
            dr.creatinine,
            dr.egfr,
            dr.urea,
            dr.alt,
            dr.ast,
            dr.blood_pressure,
            dr.weight,
            dr.urine_ketone,
            dr.urine_protein,
            dr.urine_glucose,
            dr.notes,
            dr.file_path,
            dr.created_at,
            dr.updated_at,
            drm.id AS medication_id,
            drm.medication_name,
            drm.dosage AS medication_dosage,
            drm.frequency AS medication_frequency,
            drm.start_date AS medication_start_date,
            drm.notes AS medication_notes
         FROM doctor_records dr
         LEFT JOIN doctor_record_medications drm ON drm.record_id = dr.id
         WHERE dr.id = ?`,
        [recordId]
      );

    if (records.length === 0) {
      return res.status(500).json({ error: "Failed to retrieve created record" });
    }

    const [formattedRecord] = formatDoctorRecords(records, req);

    // Log activity
    await logActivity(
      `Patient ${patientId}`,
      "doctor_record_created",
      `Doctor record created for visit on ${visit_date}`,
      patientId
    );

    // Create notification for assigned nutritionist
    try {
      const nutritionistUserId = await getAssignedNutritionistUserId(patientId);
      if (nutritionistUserId) {
        const [patientInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ?`,
          [patientId]
        );
        const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : 'Patient';
        
        await createNotification(
          nutritionistUserId,
          'nutritionist',
          'progress',
          'New Doctor Record',
          `**${patientName}** uploaded a new doctor record from visit on **${visit_date}**`,
          recordId,
          'doctor_record'
        );
      }
    } catch (notifError) {
      console.error("Error creating notification for doctor record:", notifError);
      // Don't fail the doctor record creation if notification creation fails
    }

    return res.status(201).json(formattedRecord || {});
  } catch (error) {
    console.error("âŒ Error creating doctor record:", error);
    
    // Delete uploaded file on error
    if (req.file && req.file.path) {
      try {
        fs.unlinkSync(req.file.path);
      } catch (unlinkError) {
        console.error("Error deleting file:", unlinkError);
      }
    }

    // Check if table exists
    if (error.code === 'ER_NO_SUCH_TABLE' || error.message.includes("doesn't exist")) {
      return res.status(500).json({ 
        error: "Database table 'doctor_records' not found. Please run the SQL updates first.",
        details: "See SQL_DOCTOR_RECORDS.md for instructions."
      });
    }

    return res.status(500).json({ error: "Failed to create doctor record" });
  }
});

// âœ… Update a doctor record
app.put("/api/patient/:patientId/doctor-records/:recordId", (req, res, next) => {
  uploadDoctorRecordFile.single('file')(req, res, (err) => {
    if (err) {
      console.error("File upload error:", err);
      return res.status(400).json({ error: err.message || "File upload failed" });
    }
    next();
  });
}, async (req, res) => {
  const patientId = Number(req.params.patientId);
  const recordId = Number(req.params.recordId);

  if (!Number.isInteger(patientId) || !Number.isInteger(recordId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    // Verify the record belongs to the patient
    const [existingRecords] = await db
      .promise()
      .query(
        `SELECT id, file_path FROM doctor_records WHERE id = ? AND patient_id = ? LIMIT 1`,
        [recordId, patientId]
      );

    if (existingRecords.length === 0) {
      return res.status(404).json({ error: "Doctor record not found" });
    }

    const {
      visit_date,
      blood_glucose_mg_dl,
      blood_glucose_mmol_l,
      blood_pressure,
      weight,
      urine_ketone,
      urine_protein,
      urine_glucose,
      notes,
      medications,
      hba1c_ngsp,
      hba1c_ifcc,
      total_cholesterol,
      hdl_cholesterol,
      ldl_cholesterol,
      triglycerides,
      creatinine,
      egfr,
      urea,
      alt,
      ast,
    } = req.body;

    // Handle file upload
    let filePath = existingRecords[0].file_path;
    if (req.file) {
      // Delete old file if exists
      if (filePath) {
        const oldFilePath = path.join(getUploadPath("doctor_records"), filePath);
        if (fs.existsSync(oldFilePath)) {
          try {
            fs.unlinkSync(oldFilePath);
          } catch (unlinkError) {
            console.error("Error deleting old file:", unlinkError);
          }
        }
      }
      filePath = req.file.filename;
    }

    // Update the record
    await db.promise().query(
      `UPDATE doctor_records SET
    visit_date = ?,
    blood_glucose_mg_dl = ?,
    blood_glucose_mmol_l = ?,
    blood_pressure = ?,
    weight = ?,
    urine_ketone = ?,
    urine_protein = ?,
    urine_glucose = ?,
    notes = ?,
    file_path = ?,
    hba1c_ngsp = ?,
    hba1c_ifcc = ?,
    total_cholesterol = ?,
    hdl_cholesterol = ?,
    ldl_cholesterol = ?,
    triglycerides = ?,
    creatinine = ?,
    egfr = ?,
    urea = ?,
    alt = ?,
    ast = ?,
    updated_at = NOW()
  WHERE id = ? AND patient_id = ?`,
      [
        visit_date,
        blood_glucose_mg_dl || null,
        blood_glucose_mmol_l || null,
        blood_pressure || null,
        weight || null,
        urine_ketone || null,
        urine_protein || null,
        urine_glucose || null,
        notes || null,
        filePath,
        hba1c_ngsp || null,
        hba1c_ifcc || null,
        total_cholesterol || null,
        hdl_cholesterol || null,
        ldl_cholesterol || null,
        triglycerides || null,
        creatinine || null,
        egfr || null,
        urea || null,
        alt || null,
        ast || null,
        recordId,
        patientId,
      ]
    );

    // Update medications
    // First delete existing medications
    await db.promise().query(
      `DELETE FROM doctor_record_medications WHERE record_id = ?`,
      [recordId]
    );

    // Then insert new medications
    let parsedMeds = [];
    if (medications) {
      try {
        parsedMeds = typeof medications === 'string' ? JSON.parse(medications) : medications;
      } catch (e) {
        console.error("Error parsing medications:", e);
      }
    }

    if (Array.isArray(parsedMeds) && parsedMeds.length > 0) {
      for (const med of parsedMeds) {
        if (med.medication_name) {
          await db.promise().query(
            `INSERT INTO doctor_record_medications (record_id, medication_name, dosage, frequency, start_date, notes)
             VALUES (?, ?, ?, ?, ?, ?)`,
            [
              recordId,
              med.medication_name,
              med.dosage || null,
              med.frequency || null,
              med.start_date || null,
              med.notes || null,
            ]
          );
        }
      }
    }

    // Fetch updated record
    const [records] = await db
      .promise()
      .query(
        `SELECT 
            dr.*,
            drm.id AS medication_id,
            drm.medication_name,
            drm.dosage AS medication_dosage,
            drm.frequency AS medication_frequency,
            drm.start_date AS medication_start_date,
            drm.notes AS medication_notes
         FROM doctor_records dr
         LEFT JOIN doctor_record_medications drm ON drm.record_id = dr.id
         WHERE dr.id = ?`,
        [recordId]
      );

    const [formattedRecord] = formatDoctorRecords(records, req);
    return res.status(200).json(formattedRecord);
  } catch (error) {
    console.error("Error updating doctor record:", error);
    res.status(500).json({ error: "Failed to update doctor record" });
  }
});

// âœ… Delete a doctor record
app.delete("/api/patient/:patientId/doctor-records/:recordId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const recordId = Number(req.params.recordId);

  if (!Number.isInteger(patientId) || !Number.isInteger(recordId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    // Verify the record belongs to the patient
    const [records] = await db
      .promise()
      .query(
        `SELECT id, file_path FROM doctor_records WHERE id = ? AND patient_id = ? LIMIT 1`,
        [recordId, patientId]
      );

    if (records.length === 0) {
      return res.status(404).json({ error: "Doctor record not found" });
    }

    const filePath = records[0].file_path;

    // Delete the record (medications will be deleted via CASCADE)
    await db.promise().query(
      `DELETE FROM doctor_records WHERE id = ? AND patient_id = ?`,
      [recordId, patientId]
    );

    // Delete associated file if exists
    if (filePath) {
      const fullPath = path.join(getUploadPath("doctor_records"), filePath);
      if (fs.existsSync(fullPath)) {
        try {
          fs.unlinkSync(fullPath);
        } catch (unlinkError) {
          console.error("Error deleting file:", unlinkError);
        }
      }
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting doctor record:", error);
    res.status(500).json({ error: "Failed to delete doctor record" });
  }
});

// âœ… Nutritionist reset password
app.post("/api/nutritionist/reset-password", async (req, res) => {
  const { email, token, password } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();
  const resetToken = (token || "").trim();

  try {
    if (!normalizedEmail || !resetToken || !password) {
      return res.status(400).json({ error: "Email, token, and password are required" });
    }

    if (password.length < 6) {
      return res.status(400).json({ error: "Password must be at least 6 characters" });
    }

    // Find the reset token
    const [tokens] = await db
      .promise()
      .query(
        `SELECT prt.*, u.id as user_id, u.email, u.role 
         FROM password_reset_tokens prt
         JOIN users u ON prt.user_id = u.id
         WHERE prt.token = ? AND u.email = ? AND prt.used = FALSE
         LIMIT 1`,
        [resetToken, normalizedEmail]
      );

    if (tokens.length === 0) {
      return res.status(400).json({ error: "Invalid or expired reset code" });
    }

    const tokenData = tokens[0];

    // Check if token is expired
    const expiresAt = new Date(tokenData.expires_at);
    if (expiresAt < new Date()) {
      return res.status(400).json({ error: "Reset code has expired" });
    }

    // Check role - only allow nutritionists to reset password via this endpoint
    if (tokenData.role !== 'nutritionist') {
      return res.status(403).json({ error: "Access denied" });
    }

    // Hash the new password
    const hashedPassword = await bcrypt.hash(password, 10);

    // Get a connection for transaction
    const connection = await db.promise().getConnection();

    try {
      // Begin transaction
      await connection.beginTransaction();

      // Update password in users table
      await connection.query(
        `UPDATE users SET password = ? WHERE id = ?`,
        [hashedPassword, tokenData.user_id]
      );

      // Update password in nutritionists table (if exists)
      // Note: nutritionists table uses email, not user_id
      await connection.query(
        `UPDATE nutritionists SET password = ? WHERE email = ?`,
        [hashedPassword, normalizedEmail]
      );

      // Mark token as used
      await connection.query(
        `UPDATE password_reset_tokens SET used = TRUE WHERE id = ?`,
        [tokenData.id]
      );

      await connection.commit();
      connection.release(); // Release connection back to pool

      // Get user's full name for logging
      const [userData] = await db
        .promise()
        .query("SELECT full_name FROM users WHERE id = ?", [tokenData.user_id]);

      const userName = userData.length > 0 ? userData[0].full_name : "Unknown";

      // âœ… Log activity: Password reset completed
      await logActivity(toTitleCase(userName), "password_reset_completed", "Password reset successfully", tokenData.user_id);

      return res.json({
        success: true,
        message: "Password has been reset successfully",
      });
    } catch (updateError) {
      await connection.rollback();
      connection.release(); // Release connection back to pool
      throw updateError;
    }
  } catch (error) {
    console.error("âŒ Error processing password reset:", error);
    return res.status(500).json({ error: "Failed to reset password" });
  }
});

// âœ… Nutritionist login
app.post("/api/nutritionist/login", async (req, res) => {
  const { email, password } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();

  try {
    // Validate inputs
    if (!normalizedEmail || !password) {
      console.log("âš ï¸ Nutritionist login attempt with missing email or password");
      return res.status(400).json({ error: "Email and password are required" });
    }

    console.log(`ðŸ” Attempting nutritionist login for email: ${normalizedEmail}`);

    // Check database connection
    if (!db || !db.promise) {
      console.error("âŒ Database connection not available");
      return res.status(500).json({ error: "Database connection error" });
    }

    // Look up user by email only
    const [usersByEmail] = await db
      .promise()
      .query(
        `SELECT id, full_name, email, password, role FROM users WHERE email = ? LIMIT 1`,
        [normalizedEmail]
      );

    let user = null;
    let generatedTemporaryPassword = false;

    if (usersByEmail.length === 0) {
      console.warn(`âš ï¸ User ${normalizedEmail} not found in users table. Attempting recovery from nutritionists table.`);

      const [nutritionistsByEmail] = await db
        .promise()
        .query(
          `SELECT id, full_name, email, password, phone, status FROM nutritionists WHERE email = ? LIMIT 1`,
          [normalizedEmail]
        );

      if (nutritionistsByEmail.length === 0) {
        console.error(`âŒ User ${normalizedEmail} not found in nutritionists table either`);
        return res.status(401).json({ error: "Invalid email or password" });
      }

      const nutritionistRecord = nutritionistsByEmail[0];
      const normalizedStatus = (nutritionistRecord.status || "").toLowerCase();

      if (normalizedStatus && normalizedStatus !== "approved") {
        return res.status(403).json({
          status: normalizedStatus,
          error: normalizedStatus === "pending"
            ? "Your application is still under review. Please wait for approval."
            : "Your application status is not approved. Please contact support.",
        });
      }

      let passwordForUser = nutritionistRecord.password;

      if (!passwordForUser) {
        generatedTemporaryPassword = true;
        passwordForUser = await bcrypt.hash("temp_" + Math.random().toString(36).substring(7), 10);

        await db
          .promise()
          .query(
            `UPDATE nutritionists SET password = ? WHERE id = ?`,
            [passwordForUser, nutritionistRecord.id]
          );
      }

      const formattedName = toTitleCase(nutritionistRecord.full_name || "");

      await db
        .promise()
        .query(
          `
          INSERT INTO users (full_name, email, password, phone, role, application_status, created_at)
          VALUES (?, ?, ?, ?, 'nutritionist', 'Approved', NOW())
          ON DUPLICATE KEY UPDATE
            full_name = VALUES(full_name),
            phone = VALUES(phone),
            role = 'nutritionist',
            password = VALUES(password),
            application_status = 'Approved'
        `,
          [formattedName, normalizedEmail, passwordForUser, nutritionistRecord.phone || null]
        );

      const [reloadedUsers] = await db
        .promise()
        .query(
          `SELECT id, full_name, email, password, role FROM users WHERE email = ? LIMIT 1`,
          [normalizedEmail]
        );

      if (reloadedUsers.length === 0) {
        console.error(`âŒ Failed to hydrate users table entry for ${normalizedEmail}`);
        return res.status(500).json({ error: "Failed to recover account. Please contact support." });
      }

      user = reloadedUsers[0];
    } else {
      user = usersByEmail[0];
    }

    if (generatedTemporaryPassword) {
      console.warn(`âš ï¸ User ${normalizedEmail} has no password set. Prompting for password reset.`);
      return res.status(401).json({
        error: "Password not set. Please reset your password using the 'Forgot Password' option.",
        requiresPasswordReset: true,
      });
    }
    
    // Check if password is null or empty
    if (!user.password) {
      console.error(`âŒ User ${normalizedEmail} has no password set`);
      return res.status(401).json({ error: "Password not set. Please reset your password first." });
    }
    
    const passwordOk = await bcrypt.compare(password, user.password);
    if (!passwordOk) {
      console.error(`âŒ Password mismatch for user ${normalizedEmail}`);
      return res.status(401).json({ error: "Invalid email or password" });
    }

    // Check role after authentication
    if (user.role !== 'nutritionist') {
      return res.status(403).json({ error: "Access denied: Invalid role for this endpoint" });
    }

    // Check application status
    const [applicationStatus] = await db
      .promise()
      .query(
        `SELECT application_status, rejection_reason, created_at 
         FROM nutritionist_applications 
         WHERE email = ?
         ORDER BY created_at DESC
         LIMIT 1`,
        [normalizedEmail]
      );

    if (applicationStatus.length === 0) {
      return res.status(403).json({ 
        status: 'not_found',
        error: "No application found. Please sign up first." 
      });
    }

    const application = applicationStatus[0];
    const status = application.application_status.toLowerCase();

    if (status === 'pending') {
      return res.status(403).json({ 
        status: 'pending',
        error: "Your application is still under review. Please wait for approval." 
      });
    }

    if (status === 'rejected') {
      return res.status(403).json({ 
        status: 'rejected',
        error: `Your application was rejected. Reason: ${application.rejection_reason || 'No reason provided'}`,
        rejectionReason: application.rejection_reason
      });
    }

    if (status !== 'approved') {
      return res.status(403).json({ 
        status: 'error',
        error: "Application status is invalid. Please contact support." 
      });
    }

    // Application approved and password verified - login successful
    return res.json({
      success: true,
      user: {
        id: user.id,
        full_name: user.full_name,
        email: user.email,
        role: user.role,
      },
    });
  } catch (error) {
    console.error("âŒ Error during nutritionist login:", error);
    console.error("âŒ Error stack:", error.stack);
    console.error("âŒ Email attempted:", normalizedEmail);
    return res.status(500).json({ 
      error: "Failed to login",
      message: error.message,
      details: process.env.NODE_ENV === 'development' ? error.stack : undefined
    });
  }
});

// âœ… Nutritionist forgot password
app.post("/api/nutritionist/forgot-password", async (req, res) => {
  const { email } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();

  try {
    if (!normalizedEmail) {
      return res.status(400).json({ error: "Email is required" });
    }

    // Check if user exists in users table
    let [usersByEmail] = await db
      .promise()
      .query(
        `SELECT id, full_name, email, role FROM users WHERE email = ? LIMIT 1`,
        [normalizedEmail]
      );

    let user = null;
    let userId = null;

    if (usersByEmail.length === 0) {
      // User doesn't exist in users table - check if they have an approved application
      // If so, create the user record
      const [applications] = await db
        .promise()
        .query(
          `SELECT full_name, email, application_status 
           FROM nutritionist_applications 
           WHERE email = ? 
           ORDER BY created_at DESC 
           LIMIT 1`,
          [normalizedEmail]
        );

      if (applications.length === 0 || applications[0].application_status.toLowerCase() !== 'approved') {
        // Don't reveal if email exists or not for security
        return res.json({ 
          success: true, 
          message: "If an account with that email exists, a password reset code has been sent." 
        });
      }

      // User has approved application but doesn't exist in users table - create user record
      const appData = applications[0];
      const hashedPassword = await bcrypt.hash('temp_' + Math.random().toString(36).substring(7), 10); // Temporary password
      
      const [userResult] = await db
        .promise()
        .query(
          `INSERT INTO users (full_name, email, password, role, created_at)
           VALUES (?, ?, ?, 'nutritionist', NOW())`,
          [toTitleCase(appData.full_name), normalizedEmail, hashedPassword]
        );

      userId = userResult.insertId;
      user = {
        id: userId,
        full_name: appData.full_name,
        email: normalizedEmail,
        role: 'nutritionist'
      };
    } else {
      user = usersByEmail[0];
      userId = user.id;

      // Check role - only allow nutritionists to reset password via this endpoint
      if (user.role !== 'nutritionist') {
        // Don't reveal role for security
        return res.json({ 
          success: true, 
          message: "If an account with that email exists, a password reset code has been sent." 
        });
      }
    }

    // Generate 6-digit reset code
    const resetToken = Math.floor(100000 + Math.random() * 900000).toString(); // 6-digit code
    const expiresAt = new Date(Date.now() + 900000); // 15 minutes from now

    // Create password_reset_tokens table if it doesn't exist
    try {
      await db.promise().query(`
        CREATE TABLE IF NOT EXISTS password_reset_tokens (
          id INT AUTO_INCREMENT PRIMARY KEY,
          user_id INT NOT NULL,
          token VARCHAR(6) NOT NULL,
          expires_at DATETIME NOT NULL,
          used BOOLEAN DEFAULT FALSE,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_token (token),
          INDEX idx_user_id (user_id),
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
      `);
    } catch (tableError) {
      // Table might already exist, ignore
      console.log("Password reset tokens table check:", tableError.message);
    }

    // Delete any existing unused tokens for this user
    await db.promise().query(
      "DELETE FROM password_reset_tokens WHERE user_id = ? AND used = FALSE",
      [userId]
    );

    // Insert new reset token
    await db.promise().query(
      `INSERT INTO password_reset_tokens (user_id, token, expires_at) 
       VALUES (?, ?, ?)`,
      [userId, resetToken, expiresAt]
    );

    // Send password reset email with reset code
    const emailPreviewUrl = await sendNotificationEmail(
      normalizedEmail,
      "🔐 Reset Your Glucowise Password",
      getPasswordResetEmail(toTitleCase(user.full_name), resetToken, normalizedEmail, 'nutritionist')
    );

    console.log("ðŸ“© Password reset email sent:", emailPreviewUrl);

    // âœ… Log activity: Password reset requested
    await logActivity(toTitleCase(user.full_name), "password_reset_requested", "Password reset code sent", userId);

    return res.json({ 
      success: true, 
      message: "Password reset code has been sent to your email address." 
    });
  } catch (error) {
    console.error("âŒ Error processing forgot password request:", error);
    return res.status(500).json({ error: "Failed to send reset code" });
  }
});

// ✅ Verify password reset code (without resetting password) - NUTRITIONIST
app.post("/api/nutritionist/verify-reset-code", async (req, res) => {
  const { email, code } = req.body;
  const normalizedEmail = (email || "").trim().toLowerCase();
  const resetToken = (code || "").trim();

  try {
    if (!normalizedEmail || !resetToken) {
      return res.status(400).json({ error: "Email and code are required" });
    }

    // Find the token
    const [tokens] = await db
      .promise()
      .query(
        `SELECT prt.*, u.id as user_id, u.email, u.role
         FROM password_reset_tokens prt
         JOIN users u ON prt.user_id = u.id
         WHERE prt.token = ? AND u.email = ? AND prt.used = FALSE
         LIMIT 1`,
        [resetToken, normalizedEmail]
      );

    if (tokens.length === 0) {
      return res.status(400).json({
        error: "Invalid reset code",
        valid: false
      });
    }

    const tokenData = tokens[0];

    // Check if token is expired
    const expiresAt = new Date(tokenData.expires_at);
    const now = new Date();

    if (expiresAt < now) {
      return res.status(400).json({
        error: "Reset code has expired",
        valid: false,
        expired: true
      });
    }

    // Check role - only allow nutritionists
    if (tokenData.role !== 'nutritionist') {
      return res.status(403).json({
        error: "Access denied",
        valid: false
      });
    }

    // Calculate remaining time in seconds
    const remainingSeconds = Math.floor((expiresAt - now) / 1000);

    return res.json({
      valid: true,
      message: "Code is valid",
      remainingSeconds: remainingSeconds
    });
  } catch (error) {
    console.error("❌ Error verifying reset code:", error);
    return res.status(500).json({ error: "Failed to verify code" });
  }
});

// âœ… Nutritionist Tasks CRUD
// Helper to resolve nutritionist PK (nutritionists.id) from various inputs
async function resolveNutritionistPk(nutritionistIdFromClient) {
  const idNum = Number(nutritionistIdFromClient);
  if (!Number.isInteger(idNum)) return null;

  // Case 1: Check if provided id is user_id in nutritionists table (most common from app)
  const [byUserId] = await db
    .promise()
    .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [idNum]);
  if (byUserId.length > 0) return byUserId[0].id;

  // Case 2: Fallback to nutritionists.id (for internal use or direct calls)
  const [byId] = await db
    .promise()
    .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [idNum]);
  if (byId.length > 0) return byId[0].id;

  return null;
}
// Returns tasks for a specific nutritionist id
app.get("/api/nutritionist/:nutritionistId/tasks", async (req, res) => {
  const resolvedId = await resolveNutritionistPk(req.params.nutritionistId);
  if (!resolvedId) return res.status(400).json({ error: "Invalid nutritionist id" });

  try {
    const [rows] = await db
      .promise()
      .query(
        `SELECT id, nutritionist_id, title, description, due_at, assigned_to,
                recurrence, recurrence_ends_at, has_reminder, priority,
                is_completed, completed_at, created_at, updated_at
         FROM nutritionist_tasks
         WHERE nutritionist_id = ?
         ORDER BY COALESCE(due_at, created_at) ASC, id DESC`,
        [resolvedId]
      );
    return res.json(rows);
  } catch (error) {
    console.error("âŒ Failed to fetch tasks:", error);
    return res.status(500).json({ error: "Failed to load tasks" });
  }
});

// Create a new task
app.post("/api/nutritionist/:nutritionistId/tasks", async (req, res) => {
  const resolvedId = await resolveNutritionistPk(req.params.nutritionistId);
  const {
    title,
    description = null,
    due_at = null,
    assigned_to = null,
    recurrence = null,
    recurrence_ends_at = null,
    has_reminder = true,
    priority = "medium",
    is_completed = false,
  } = req.body || {};

  if (!title || !resolvedId) {
    return res.status(400).json({ error: "nutritionist_id and title are required" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `INSERT INTO nutritionist_tasks
         (nutritionist_id, title, description, due_at, assigned_to, recurrence,
          recurrence_ends_at, has_reminder, priority, is_completed, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())`,
        [
          resolvedId,
          title,
          description,
          due_at,
          assigned_to,
          recurrence,
          recurrence_ends_at,
          has_reminder ? 1 : 0,
          priority,
          is_completed ? 1 : 0,
        ]
      );

    const [rows] = await db
      .promise()
      .query(
        `SELECT * FROM nutritionist_tasks WHERE id = ? LIMIT 1`,
        [result.insertId]
      );

    return res.status(201).json(rows[0]);
  } catch (error) {
    console.error("âŒ Failed to create task:", error);
    return res.status(500).json({ error: "Failed to create task" });
  }
});

// Update an existing task (full update)
app.put("/api/nutritionist/:nutritionistId/tasks/:taskId", async (req, res) => {
  const resolvedId = await resolveNutritionistPk(req.params.nutritionistId);
  const taskId = Number(req.params.taskId);
  const {
    title,
    description = null,
    due_at = null,
    assigned_to = null,
    recurrence = null,
    recurrence_ends_at = null,
    has_reminder = true,
    priority = "medium",
    is_completed = false,
  } = req.body || {};

  if (!title || !resolvedId || !Number.isInteger(taskId)) {
    return res.status(400).json({ error: "Invalid payload" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `UPDATE nutritionist_tasks
         SET title = ?, description = ?, due_at = ?, assigned_to = ?,
             recurrence = ?, recurrence_ends_at = ?, has_reminder = ?,
             priority = ?, is_completed = ?, updated_at = NOW()
         WHERE id = ? AND nutritionist_id = ?`,
        [
          title,
          description,
          due_at,
          assigned_to,
          recurrence,
          recurrence_ends_at,
          has_reminder ? 1 : 0,
          priority,
          is_completed ? 1 : 0,
          taskId,
          resolvedId,
        ]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Task not found" });
    }

    const [rows] = await db
      .promise()
      .query(`SELECT * FROM nutritionist_tasks WHERE id = ?`, [taskId]);
    return res.json(rows[0]);
  } catch (error) {
    console.error("âŒ Failed to update task:", error);
    return res.status(500).json({ error: "Failed to update task" });
  }
});

// Toggle completion
app.patch("/api/nutritionist/:nutritionistId/tasks/:taskId", async (req, res) => {
  const resolvedId = await resolveNutritionistPk(req.params.nutritionistId);
  const taskId = Number(req.params.taskId);
  const { is_completed } = req.body || {};

  if (!resolvedId || !Number.isInteger(taskId) || typeof is_completed !== 'boolean') {
    return res.status(400).json({ error: "Invalid payload" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `UPDATE nutritionist_tasks
         SET is_completed = ?, completed_at = (CASE WHEN ? = 1 THEN NOW() ELSE NULL END), updated_at = NOW()
         WHERE id = ? AND nutritionist_id = ?`,
        [is_completed ? 1 : 0, is_completed ? 1 : 0, taskId, resolvedId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Task not found" });
    }

    const [rows] = await db
      .promise()
      .query(`SELECT * FROM nutritionist_tasks WHERE id = ?`, [taskId]);
    return res.json(rows[0]);
  } catch (error) {
    console.error("âŒ Failed to toggle completion:", error);
    return res.status(500).json({ error: "Failed to update task" });
  }
});

// Delete a task
// âœ… Meal Plan Templates Endpoints
// Get all meal plan templates for a nutritionist
app.get("/api/nutritionists/:nutritionistId/meal-plan-templates", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  try {
    const [templates] = await db
      .promise()
      .query(
        `SELECT id, name, description, duration_days, target_calories, 
                target_carbs, target_protein, target_fat, assigned_patient_id,
                nutritionist_note, created_at, updated_at
         FROM meal_plan_templates
         WHERE nutritionist_id = ?
         ORDER BY created_at DESC`,
        [nutritionistId]
      );

    // Get entries for each template
    const templatesWithEntries = await Promise.all(
      templates.map(async (template) => {
        const [entries] = await db
          .promise()
          .query(
            `SELECT id, day_number, meal_type, meal_description, calories
             FROM meal_plan_template_entries
             WHERE template_id = ?
             ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
            [template.id]
          );
        return {
          ...template,
          entries: entries || []
        };
      })
    );

    res.json(templatesWithEntries);
  } catch (error) {
    console.error("Error fetching meal plan templates:", error);
    res.status(500).json({ error: "Failed to fetch meal plan templates" });
  }
});

// Get a single meal plan template
app.get("/api/nutritionists/:nutritionistId/meal-plan-templates/:templateId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const templateId = Number(req.params.templateId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(templateId)) {
    return res.status(400).json({ error: "Invalid IDs" });
  }

  try {
    const [templates] = await db
      .promise()
      .query(
        `SELECT id, name, description, duration_days, target_calories, 
                target_carbs, target_protein, target_fat, assigned_patient_id,
                nutritionist_note, created_at, updated_at
         FROM meal_plan_templates
         WHERE id = ? AND nutritionist_id = ?`,
        [templateId, nutritionistId]
      );

    if (templates.length === 0) {
      return res.status(404).json({ error: "Template not found" });
    }

    // Get meal plan entries for this template
    const [entries] = await db
      .promise()
      .query(
        `SELECT id, day_number, meal_type, meal_description, calories
         FROM meal_plan_template_entries
         WHERE template_id = ?
         ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
        [templateId]
      );

    res.json({
      ...templates[0],
      entries: entries || []
    });
  } catch (error) {
    console.error("Error fetching meal plan template:", error);
    res.status(500).json({ error: "Failed to fetch meal plan template" });
  }
});

// Create a new meal plan template
app.post("/api/nutritionists/:nutritionistId/meal-plan-templates", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  const {
    name,
    description,
    duration_days,
    target_calories,
    target_carbs,
    target_protein,
    target_fat,
    assigned_patient_id,
    nutritionist_note,
    entries,
  } = req.body || {};

  if (!name || !duration_days) {
    return res.status(400).json({ error: "Name and duration_days are required" });
  }

  const connection = await db.promise().getConnection();
  
  try {
    await connection.beginTransaction();

    const [result] = await connection.query(
      `INSERT INTO meal_plan_templates 
       (nutritionist_id, name, description, duration_days, target_calories, 
        target_carbs, target_protein, target_fat, assigned_patient_id, nutritionist_note, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())`,
      [
        nutritionistId,
        name,
        description || null,
        duration_days,
        target_calories || 0,
        target_carbs || 0,
        target_protein || 0,
        target_fat || 0,
        assigned_patient_id || null,
        nutritionist_note || null,
      ]
    );

    const templateId = result.insertId;

    // Insert meal plan entries if provided
    if (Array.isArray(entries) && entries.length > 0) {
      const entryValues = entries.map(entry => [
        templateId,
        entry.day_number,
        entry.meal_type,
        entry.meal_description || '',
        entry.calories || null,
      ]);

      if (entryValues.length > 0) {
        await connection.query(
          `INSERT INTO meal_plan_template_entries 
           (template_id, day_number, meal_type, meal_description, calories)
           VALUES ?`,
          [entryValues]
        );
      }
    }

    await connection.commit();
    connection.release();

    const [newTemplate] = await db
      .promise()
      .query(
        `SELECT * FROM meal_plan_templates WHERE id = ?`,
        [templateId]
      );

    // Get entries for the response
    const [templateEntries] = await db
      .promise()
      .query(
        `SELECT id, day_number, meal_type, meal_description, calories
         FROM meal_plan_template_entries
         WHERE template_id = ?
         ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
        [templateId]
      );

    // Create notification for patient if meal plan is assigned
    if (assigned_patient_id) {
      try {
        const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
        if (resolvedId) {
          const [nutritionistInfo] = await db.promise().query(
            `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
            [resolvedId]
          );
          const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : 'Your Nutritionist';
          
          await createNotification(
            assigned_patient_id,
            'patient',
            'meal_plan',
            'New Meal Plan Assigned',
            `**${nutritionistName}** has assigned you a new meal plan: **${name}**`,
            result.insertId,
            'meal_plan'
          );
        }
      } catch (notifError) {
        console.error("Error creating notification for meal plan assignment:", notifError);
        // Don't fail the meal plan creation if notification creation fails
      }
    }

    res.status(201).json({
      ...newTemplate[0],
      entries: templateEntries || []
    });
  } catch (error) {
    if (connection) {
      await connection.rollback();
      connection.release();
    }
    console.error("Error creating meal plan template:", error);
    res.status(500).json({ error: "Failed to create meal plan template" });
  }
});

// Update a meal plan template
app.put("/api/nutritionists/:nutritionistId/meal-plan-templates/:templateId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const templateId = Number(req.params.templateId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(templateId)) {
    return res.status(400).json({ error: "Invalid IDs" });
  }

  const {
    name,
    description,
    duration_days,
    target_calories,
    target_carbs,
    target_protein,
    target_fat,
    assigned_patient_id,
    nutritionist_note,
    entries,
  } = req.body || {};

  if (!name || !duration_days) {
    return res.status(400).json({ error: "Name and duration_days are required" });
  }

  try {
    // Check if template exists and belongs to nutritionist
    const [existing] = await db
      .promise()
      .query(
        `SELECT id, assigned_patient_id FROM meal_plan_templates 
         WHERE id = ? AND nutritionist_id = ?`,
        [templateId, nutritionistId]
      );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Template not found" });
    }

    const previousAssignedPatientId = existing[0].assigned_patient_id;
    const isNewlyAssigned = assigned_patient_id && assigned_patient_id !== previousAssignedPatientId;

    const connection = await db.promise().getConnection();
    
    try {
      await connection.beginTransaction();

      await connection.query(
        `UPDATE meal_plan_templates 
         SET name = ?, description = ?, duration_days = ?, 
             target_calories = ?, target_carbs = ?, target_protein = ?, target_fat = ?,
             assigned_patient_id = ?, nutritionist_note = ?, updated_at = NOW()
         WHERE id = ? AND nutritionist_id = ?`,
        [
          name,
          description || null,
          duration_days,
          target_calories || 0,
          target_carbs || 0,
          target_protein || 0,
          target_fat || 0,
          assigned_patient_id || null,
          nutritionist_note || null,
          templateId,
          nutritionistId,
        ]
      );

      // Update meal plan entries if provided
      if (Array.isArray(entries)) {
        // Delete existing entries
        await connection.query(
          `DELETE FROM meal_plan_template_entries WHERE template_id = ?`,
          [templateId]
        );

        // Insert new entries
        if (entries.length > 0) {
          const entryValues = entries.map(entry => [
            templateId,
            entry.day_number,
            entry.meal_type,
            entry.meal_description || '',
            entry.calories || null,
          ]);

          await connection.query(
            `INSERT INTO meal_plan_template_entries 
             (template_id, day_number, meal_type, meal_description, calories)
             VALUES ?`,
            [entryValues]
          );
        }
      }

      await connection.commit();
      connection.release();

      const [updated] = await db
        .promise()
        .query(
          `SELECT * FROM meal_plan_templates WHERE id = ?`,
          [templateId]
        );

      // Get entries for the response
      const [templateEntries] = await db
        .promise()
        .query(
          `SELECT id, day_number, meal_type, meal_description, calories
           FROM meal_plan_template_entries
           WHERE template_id = ?
           ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
          [templateId]
        );

    // Create notification for patient if meal plan is newly assigned or reassigned
    if (isNewlyAssigned && assigned_patient_id) {
      try {
        const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
        if (resolvedId) {
          const [nutritionistInfo] = await db.promise().query(
            `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
            [resolvedId]
          );
          const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : 'Your Nutritionist';
          
          await createNotification(
            assigned_patient_id,
            'patient',
            'meal_plan',
            previousAssignedPatientId ? 'Meal Plan Updated' : 'New Meal Plan Assigned',
            `**${nutritionistName}** has ${previousAssignedPatientId ? 'updated' : 'assigned'} your meal plan: **${name}**`,
            templateId,
            'meal_plan'
          );
        }
      } catch (notifError) {
        console.error("Error creating notification for meal plan assignment:", notifError);
        // Don't fail the meal plan update if notification creation fails
      }
    }

      res.json({
        ...updated[0],
        entries: templateEntries || []
      });
    } catch (error) {
      if (connection) {
        await connection.rollback();
        connection.release();
      }
      console.error("Error updating meal plan template:", error);
      res.status(500).json({ error: "Failed to update meal plan template" });
    }
  } catch (error) {
    console.error("Error updating meal plan template:", error);
    res.status(500).json({ error: "Failed to update meal plan template" });
  }
});

// Delete a meal plan template
app.delete("/api/nutritionists/:nutritionistId/meal-plan-templates/:templateId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const templateId = Number(req.params.templateId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(templateId)) {
    return res.status(400).json({ error: "Invalid IDs" });
  }

  try {
    // Check if template exists and belongs to nutritionist
    const [existing] = await db
      .promise()
      .query(
        `SELECT id FROM meal_plan_templates 
         WHERE id = ? AND nutritionist_id = ?`,
        [templateId, nutritionistId]
      );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Template not found" });
    }

    await db
      .promise()
      .query(
        `DELETE FROM meal_plan_templates 
         WHERE id = ? AND nutritionist_id = ?`,
        [templateId, nutritionistId]
      );

    res.status(204).send();
  } catch (error) {
    console.error("Error deleting meal plan template:", error);
    res.status(500).json({ error: "Failed to delete meal plan template" });
  }
});

// Assign a meal plan template to a patient
app.post("/api/nutritionists/:nutritionistId/meal-plan-templates/:templateId/assign", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const templateId = Number(req.params.templateId);
  const { patient_id } = req.body;

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(templateId)) {
    return res.status(400).json({ error: "Invalid IDs" });
  }

  if (!patient_id || !Number.isInteger(Number(patient_id))) {
    return res.status(400).json({ error: "Valid patient_id is required" });
  }

  const patientId = Number(patient_id);

  try {
    // Check if template exists and belongs to nutritionist
    const [template] = await db
      .promise()
      .query(
        `SELECT id, name FROM meal_plan_templates 
         WHERE id = ? AND nutritionist_id = ?`,
        [templateId, nutritionistId]
      );

    if (template.length === 0) {
      return res.status(404).json({ error: "Template not found" });
    }

    // Check if patient exists
    const [patient] = await db
      .promise()
      .query(
        `SELECT id FROM users WHERE id = ? AND role = 'patient'`,
        [patientId]
      );

    if (patient.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Update the template to assign it to the patient
    await db
      .promise()
      .query(
        `UPDATE meal_plan_templates 
         SET assigned_patient_id = ?, updated_at = NOW()
         WHERE id = ? AND nutritionist_id = ?`,
        [patientId, templateId, nutritionistId]
      );

    // Create notification for patient
    try {
      const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
      if (resolvedId) {
        const [nutritionistInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
          [resolvedId]
        );
        const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : 'Your nutritionist';
        
        await createNotification(
          patientId,
          'patient',
          'meal_plan',
          'New Meal Plan Assigned',
          `**${nutritionistName}** has assigned you a new meal plan: **${template[0].name}**`,
          templateId,
          'meal_plan'
        );
      }
    } catch (notifError) {
      console.error("Error creating notification for meal plan assignment:", notifError);
      // Don't fail the assignment if notification creation fails
    }

    res.status(200).json({ 
      success: true, 
      message: "Meal plan assigned successfully" 
    });
  } catch (error) {
    console.error("Error assigning meal plan template:", error);
    res.status(500).json({ error: "Failed to assign meal plan template" });
  }
});

// Get patient's assigned meal plan template
app.get("/api/patients/:patientId/meal-plan-template", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient ID" });
  }

  try {
    const [templates] = await db
      .promise()
      .query(
        `SELECT id, name, description, duration_days, target_calories, 
                target_carbs, target_protein, target_fat, assigned_patient_id,
                nutritionist_id, nutritionist_note, created_at, updated_at
         FROM meal_plan_templates
         WHERE assigned_patient_id = ?
         ORDER BY created_at DESC
         LIMIT 1`,
        [patientId]
      );

    if (templates.length === 0) {
      return res.status(404).json({ error: "No meal plan template assigned" });
    }

    const template = templates[0];

    // Get nutritionist name
    const [nutritionists] = await db
      .promise()
      .query(
        `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
        [template.nutritionist_id]
      );

    // Get meal plan entries
    const [entries] = await db
      .promise()
      .query(
        `SELECT id, day_number, meal_type, meal_description, calories
         FROM meal_plan_template_entries
         WHERE template_id = ?
         ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
        [template.id]
      );

    res.json({
      ...template,
      nutritionist_name: nutritionists.length > 0 ? nutritionists[0].full_name : null,
      entries: entries || []
    });
  } catch (error) {
    console.error("Error fetching patient meal plan template:", error);
    res.status(500).json({ error: "Failed to fetch meal plan template" });
  }
});


// Get ALL meal plan templates assigned to a patient (plural)
app.get("/api/patients/:patientId/meal-plan-templates", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient ID" });
  }

  try {
    const [templates] = await db
      .promise()
      .query(
        `SELECT t.id, t.name, t.description, t.duration_days, t.target_calories, 
                t.target_carbs, t.target_protein, t.target_fat, t.assigned_patient_id,
                t.nutritionist_id, t.nutritionist_note, t.created_at, t.updated_at,
                u.full_name as nutritionist_name
         FROM meal_plan_templates t
         LEFT JOIN users u ON t.nutritionist_id = u.id
         WHERE t.assigned_patient_id = ?
         ORDER BY t.created_at DESC`,
        [patientId]
      );

    // For each template, get the entries
    const templatesWithEntries = await Promise.all(
      templates.map(async (template) => {
        const [entries] = await db
          .promise()
          .query(
            `SELECT id, day_number, meal_type, meal_description, calories
             FROM meal_plan_template_entries
             WHERE template_id = ?
             ORDER BY day_number ASC, FIELD(meal_type, 'Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert') ASC`,
            [template.id]
          );
        
        return {
          ...template,
          entries: entries || []
        };
      })
    );

    res.json(templatesWithEntries);
  } catch (error) {
    console.error("Error fetching patient meal plan templates:", error);
    res.status(500).json({ error: "Failed to fetch meal plan templates" });
  }
});
// âœ… Meal Completion Tracking Endpoints

// Toggle meal completion status
app.post("/api/patients/:patientId/meal-completion/toggle", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const { template_id, day_number, meal_type, week_number } = req.body;

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient ID" });
  }

  if (!template_id || !day_number || !meal_type) {
    return res.status(400).json({ 
      error: "template_id, day_number, and meal_type are required" 
    });
  }

  try {
    const weekNum = week_number || 1;

    // Check if completion record exists
    const [existing] = await db
      .promise()
      .query(
        `SELECT id, is_completed FROM meal_completion_tracking
         WHERE patient_id = ? AND template_id = ? AND day_number = ? 
         AND meal_type = ? AND week_number = ?`,
        [patientId, template_id, day_number, meal_type, weekNum]
      );

    if (existing.length > 0) {
      // Toggle existing record
      const newStatus = !existing[0].is_completed;
      await db
        .promise()
        .query(
          `UPDATE meal_completion_tracking
           SET is_completed = ?, completed_at = ?, updated_at = NOW()
           WHERE id = ?`,
          [newStatus, newStatus ? new Date() : null, existing[0].id]
        );

      res.json({ 
        success: true, 
        is_completed: newStatus,
        message: newStatus ? 'Meal marked as completed' : 'Meal marked as incomplete'
      });
    } else {
      // Create new record as completed
      await db
        .promise()
        .query(
          `INSERT INTO meal_completion_tracking
           (patient_id, template_id, day_number, meal_type, week_number, 
            is_completed, completed_at, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, 1, NOW(), NOW(), NOW())`,
          [patientId, template_id, day_number, meal_type, weekNum]
        );

      res.json({ 
        success: true, 
        is_completed: true,
        message: 'Meal marked as completed'
      });
    }
  } catch (error) {
    console.error("Error toggling meal completion:", error);
    res.status(500).json({ error: "Failed to toggle meal completion" });
  }
});

// Get all completions for a patient's meal plan template
app.get("/api/patients/:patientId/meal-completion/:templateId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const templateId = Number(req.params.templateId);
  const weekNumber = Number(req.query.week_number) || 1;

  if (!Number.isInteger(patientId) || !Number.isInteger(templateId)) {
    return res.status(400).json({ error: "Invalid IDs" });
  }

  try {
    const [completions] = await db
      .promise()
      .query(
        `SELECT day_number, meal_type, is_completed, completed_at, week_number
         FROM meal_completion_tracking
         WHERE patient_id = ? AND template_id = ? AND week_number = ?`,
        [patientId, templateId, weekNumber]
      );

    res.json(completions);
  } catch (error) {
    console.error("Error fetching meal completions:", error);
    res.status(500).json({ error: "Failed to fetch meal completions" });
  }
});

// Get weekly progress summary
app.get("/api/patients/:patientId/meal-completion/:templateId/summary", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const templateId = Number(req.params.templateId);
  const weekNumber = Number(req.query.week_number) || 1;

  if (!Number.isInteger(patientId) || !Number.isInteger(templateId) || !Number.isInteger(weekNumber)) {
    return res.status(400).json({ error: "Invalid parameters" });
  }

  try {
    // Get actual meals in the template
    const [entries] = await db
      .promise()
      .query(
        `SELECT COUNT(DISTINCT CONCAT(day_number, '-', meal_type)) as total_meals
         FROM meal_plan_template_entries
         WHERE template_id = ?`,
        [templateId]
      );

    const totalMeals = entries[0].total_meals;

    // Get completed meals count
    const [completed] = await db
      .promise()
      .query(
        `SELECT COUNT(*) as completed_count
         FROM meal_completion_tracking
         WHERE patient_id = ? AND template_id = ? AND week_number = ? AND is_completed = 1`,
        [patientId, templateId, weekNumber]
      );

    const completedCount = completed[0].completed_count;
    const completionPercentage = totalMeals > 0 
      ? Math.round((completedCount / totalMeals) * 100) 
      : 0;

    // Get daily completion status
    const [dailyStatus] = await db
      .promise()
      .query(
        `SELECT 
           day_number,
           COUNT(*) as total_day_meals,
           SUM(is_completed) as completed_day_meals
         FROM meal_completion_tracking
         WHERE patient_id = ? AND template_id = ? AND week_number = ?
         GROUP BY day_number
         ORDER BY day_number`,
        [patientId, templateId, weekNumber]
      );

    // DAY STREAK CALCULATION
    // A "streak" counts consecutive days (from day 1 onwards) where ALL meals are completed
    let currentStreak = 0;

    // Create a map of day completion status
    const dayCompletionMap = {};
    for (const day of dailyStatus) {
      dayCompletionMap[day.day_number] =
        day.completed_day_meals === day.total_day_meals;
    }

    // Count from day 1 onwards for consecutive completed days
    for (let i = 1; i <= 7; i++) {
      if (dayCompletionMap[i] === true) {
        currentStreak++;
      } else {
        break; // Stop at first incomplete or missing day
      }
    }

    // For debugging
    const todayDayNumber = 0; // Not needed anymore

    res.json({
      total_meals: totalMeals,
      completed_meals: completedCount,
      completion_percentage: completionPercentage,
      current_streak: currentStreak,
      daily_status: dailyStatus,
      week_number: weekNumber,
      today_day_number: todayDayNumber, // For debugging
    });
  } catch (error) {
    console.error("Error fetching completion summary:", error);
    res.status(500).json({ error: "Failed to fetch completion summary" });
  }
});

app.delete("/api/nutritionist/:nutritionistId/tasks/:taskId", async (req, res) => {
  const resolvedId = await resolveNutritionistPk(req.params.nutritionistId);
  const taskId = Number(req.params.taskId);
  if (!resolvedId || !Number.isInteger(taskId)) {
    return res.status(400).json({ error: "Invalid id(s)" });
  }

  try {
    const [result] = await db
      .promise()
      .query(`DELETE FROM nutritionist_tasks WHERE id = ? AND nutritionist_id = ?`, [taskId, resolvedId]);
    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Task not found" });
    }
    return res.status(204).send();
  } catch (error) {
    console.error("âŒ Failed to delete task:", error);
    return res.status(500).json({ error: "Failed to delete task" });
  }
});

// âœ… Submit nutritionist application
app.post("/api/nutritionist/apply", upload.single("resume"), async (req, res) => {
  const {
    fullName,
    email,
    phone,
    qualification,
    fcmToken,
    password,
    about,
    specializations,
    gender,
  } = req.body;

  if (!req.file) {
    return res.status(400).json({ error: "Resume file is required" });
  }

  if (!password || password.trim().length < 6) {
    return res.status(400).json({ error: "Password must be at least 6 characters" });
  }

  // CRITICAL: Store ONLY filename, never full path or URL
  // req.file.filename is already just the filename (set by multer), but sanitize to be safe
  let resumeFileName = path.basename(req.file.filename);
  
  // Additional safety: Remove any path separators (shouldn't happen, but prevent issues)
  resumeFileName = resumeFileName.replace(/[\/\\]/g, '');
  
  // Validate: Should not contain URLs or absolute paths
  if (resumeFileName.includes('http://') || resumeFileName.includes('https://') || 
      resumeFileName.includes('localhost') || resumeFileName.startsWith('/')) {
    console.error("âŒ Invalid resume filename detected (contains URL/path):", resumeFileName);
    return res.status(500).json({ error: "Invalid file name format" });
  }
  
  console.log(`âœ… Storing resume filename (filename only): ${resumeFileName}`);

  try {
    // Check if email or phone already exists in nutritionists table (approved accounts)
    const [existingNutritionists] = await db
      .promise()
      .query("SELECT id, email, phone FROM nutritionists WHERE email = ? OR phone = ?", [email, phone]);

    if (existingNutritionists.length > 0) {
      const existing = existingNutritionists[0];
      if (existing.email === email) return res.status(400).json({ error: "Email already exists" });
      if (existing.phone === phone) return res.status(400).json({ error: "Phone number already exists" });
    }

    // Check for pending or approved applications (prevent duplicates)
    // Allow reapplications only if latest application is rejected
    const [latestApplication] = await db
      .promise()
      .query(
        `
        SELECT application_status 
        FROM nutritionist_applications 
        WHERE email = ? OR phone = ?
        ORDER BY created_at DESC
        LIMIT 1
      `,
        [email, phone]
      );

    if (latestApplication.length > 0) {
      const latestStatus = latestApplication[0].application_status.toLowerCase();
      if (latestStatus === "pending") {
        return res.status(400).json({ error: "You already have a pending application. Please wait for it to be reviewed." });
      }
      if (latestStatus === "approved") {
        return res.status(400).json({ error: "Your application has already been approved. You cannot reapply." });
      }
      // If latest is "rejected", allow reapplication (continue to insert)
    }

    const hashedPassword = await bcrypt.hash(password.trim(), 10);

    // Use transaction to ensure both users and nutritionist_applications are created atomically
    const connection = await db.promise().getConnection();
    
    try {
      await connection.beginTransaction();

      // Insert into users table
      await connection.query(
        `
        INSERT INTO users (full_name, email, password, phone, role, application_status, created_at)
        VALUES (?, ?, ?, ?, 'nutritionist', 'pending', NOW())
        ON DUPLICATE KEY UPDATE
          full_name = VALUES(full_name),
          phone = VALUES(phone),
          role = 'nutritionist',
          password = VALUES(password),
          application_status = 'pending'
      `,
        [toTitleCase(fullName), email, hashedPassword, phone]
      );

      // Insert into nutritionist_applications table
      const query = `
        INSERT INTO nutritionist_applications 
        (full_name, email, phone, qualification, about, specializations, resume_file_name, fcm_token, application_status, gender)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?)
      `;
      const [result] = await connection.query(query, [
        fullName,
        email,
        phone,
        qualification,
        about || null,
        specializations || null,
        resumeFileName,
        fcmToken,
        gender || null,
      ]);

      await connection.commit();

      // âœ… Log activity: Resume submitted
      await logActivity(toTitleCase(fullName), 'resume_submitted', `Resume submitted for verification`, null);

      res.json({
        success: true,
        message: "Application submitted successfully",
        applicationId: result.insertId,
      });
    } catch (err) {
      await connection.rollback();
      console.error("Error submitting application:", err);
      throw err; // Re-throw to be caught by outer catch
    } finally {
      connection.release();
    }
  } catch (err) {
    console.error("Error submitting application:", err);
    res.status(500).json({ error: "Failed to submit application" });
  }
});

// âœ… Check nutritionist application status
app.post("/api/nutritionist/check-status", (req, res) => {
  const { email } = req.body;
  const query = `
    SELECT application_status, rejection_reason, created_at 
    FROM nutritionist_applications 
    WHERE email = ?
    ORDER BY created_at DESC
    LIMIT 1
  `;

  db.query(query, [email], (err, results) => {
    if (err) {
      console.error(err);
      res.status(500).json({ error: "Failed to check application status" });
    } else if (results.length === 0) {
      res.json({ status: "not_found", message: "No application found" });
    } else {
      const application = results[0];
      res.json({
        status: application.application_status,
        rejectionReason: application.rejection_reason,
        appliedAt: application.created_at,
      });
    }
  });
});

// âœ… Validate email or phone before applying
app.post("/api/nutritionist/validate", async (req, res) => {
  const { email, phone } = req.body;

  try {
    if (email) {
      const [nutritionistsByEmail] = await db.promise().query("SELECT id FROM nutritionists WHERE email = ?", [email]);
      if (nutritionistsByEmail.length > 0)
        return res.status(400).json({ field: "email", error: "Email already exists" });
    }

    if (phone) {
      const [nutritionistsByPhone] = await db.promise().query("SELECT id FROM nutritionists WHERE phone = ?", [phone]);
      if (nutritionistsByPhone.length > 0)
        return res.status(400).json({ field: "phone", error: "Phone number already exists" });
    }

    return res.status(200).json({ available: true, message: "Email and phone are available" });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Server error during validation" });
  }
});

// âœ… Admin: Get all applications
app.get("/api/admin/applications", (req, res) => {
  const query = `
    SELECT id, full_name, email, phone, qualification, resume_file_name,
           application_status, created_at, fcm_token
    FROM nutritionist_applications 
    ORDER BY created_at DESC
  `;

  db.query(query, (err, results) => {
    if (err) {
      console.error(err);
      res.status(500).json({ error: "Failed to fetch applications" });
    } else {
      res.json(results);
    }
  });
});

// âœ… Admin: Approve application
app.post("/api/admin/approve-application", async (req, res) => {
  const { applicationId, adminId } = req.body;

  // Use transaction to ensure all updates succeed or all fail
  const connection = await db.promise().getConnection();
  
  try {
    await connection.beginTransaction();

    const [application] = await connection.query("SELECT * FROM nutritionist_applications WHERE id = ?", [applicationId]);

    if (application.length === 0) {
      await connection.rollback();
      return res.status(404).json({ error: "Application not found" });
    }

    const appData = application[0];
    const formattedName = toTitleCase(appData.full_name);

    // Check if user exists in users table
    const [existingUser] = await connection.query("SELECT id, password FROM users WHERE email = ?", [appData.email]);
    
    let nutritionistUserId = null;
    let hashedPasswordForNutritionist = existingUser[0]?.password || null;

    if (existingUser.length > 0) {
      // Update existing user's application status and ensure role/phone are accurate
      nutritionistUserId = existingUser[0].id;
      await connection.query(
        `
        UPDATE users 
        SET application_status = 'Approved', role = 'nutritionist', full_name = ?, phone = ?
        WHERE email = ?
      `,
        [formattedName, appData.phone, appData.email]
      );
    } else {
      // Create user if doesn't exist (shouldn't happen, but safety check)
      if (!hashedPasswordForNutritionist) {
        hashedPasswordForNutritionist = await bcrypt.hash('temp_' + Math.random().toString(36).substring(7), 10);
      }
      const [userResult] = await connection.query(
        `INSERT INTO users (full_name, email, password, phone, role, application_status, created_at)
         VALUES (?, ?, ?, ?, 'nutritionist', 'Approved', NOW())`,
        [formattedName, appData.email, hashedPasswordForNutritionist, appData.phone]
      );
      nutritionistUserId = userResult.insertId;
    }

    // Insert or update nutritionists table (linked by user_id for unified ID structure)
    const [existingNutritionist] = await connection.query(
      "SELECT id FROM nutritionists WHERE email = ? OR user_id = ?", 
      [appData.email, nutritionistUserId]
    );
    
    let nutritionistId = null;
    if (existingNutritionist.length === 0) {
      // Create new nutritionist entry
      if (!hashedPasswordForNutritionist) {
        hashedPasswordForNutritionist = await bcrypt.hash('temp_' + Math.random().toString(36).substring(7), 10);
      }
      const [nutritionistResult] = await connection.query(
        `
        INSERT INTO nutritionists (user_id, full_name, email, password, phone, qualification, status, created_at, gender)
        VALUES (?, ?, ?, ?, ?, ?, 'Approved', NOW(), ?)
      `,
        [nutritionistUserId, formattedName, appData.email, hashedPasswordForNutritionist, appData.phone, appData.qualification, appData.gender || null]
      );
      nutritionistId = nutritionistResult.insertId;
    } else {
      // Update existing nutritionist entry
      nutritionistId = existingNutritionist[0].id;
      await connection.query(
        `
        UPDATE nutritionists 
        SET status = 'Approved', user_id = ?, full_name = ?, phone = ?, qualification = ?, password = COALESCE(?, password), gender = ?
        WHERE id = ?
      `,
        [nutritionistUserId, formattedName, appData.phone, appData.qualification, hashedPasswordForNutritionist, appData.gender || null, nutritionistId]
      );
    }

    // Update applications row with nutritionist_id (now references users.id) and approval metadata
    await connection.query(
      `
      UPDATE nutritionist_applications 
      SET application_status = 'approved', reviewed_at = NOW(), reviewed_by = ?, nutritionist_id = ?
      WHERE id = ?
    `,
      [adminId, nutritionistUserId, applicationId]
    );

    await connection.commit();

    // Send email with properly capitalized name
    console.log(`📧 Sending approval email to: ${appData.email}`);
    const emailPreviewUrl = await sendNotificationEmail(
      appData.email,
      "🎉 Your Glucowise Application has been Approved!",
      getApprovalEmail(formattedName)
    );
    console.log(`📧 Approval email result:`, emailPreviewUrl || 'sent (no preview URL)');

    // Send push notification
    if (appData.fcm_token) {
      await sendPushNotification(appData.fcm_token, {
        title: "Application Approved!",
        body: "Your nutritionist application has been approved. You can now log in to your account.",
        data: { type: "approval", applicationId: String(applicationId), url: emailPreviewUrl || "" },
      });

      await db
        .promise()
        .query(
          `
          INSERT INTO notification_logs (application_id, user_email, notification_type, fcm_token)
          VALUES (?, ?, 'approval', ?)
        `,
          [applicationId, appData.email, appData.fcm_token]
        );
    }

    // âœ… Log activity: Application approved
    await logActivity(formattedName, 'application_approved', `Application approved by admin`, adminId);

    res.json({ success: true, message: "Application approved successfully" });
  } catch (error) {
    await connection.rollback();
    console.error("Error approving application:", error);
    res.status(500).json({ error: "Failed to approve application" });
  } finally {
    connection.release();
  }
});

// âœ… Admin: Reject application
app.post("/api/admin/reject-application", async (req, res) => {
  const { applicationId, adminId, rejectionReason } = req.body;

  try {
    const [application] = await db
      .promise()
      .query("SELECT * FROM nutritionist_applications WHERE id = ?", [applicationId]);

    if (application.length === 0) return res.status(404).json({ error: "Application not found" });

    const appData = application[0];

    // Update nutritionist_applications
    await db
      .promise()
      .query(
        `
        UPDATE nutritionist_applications 
        SET application_status = 'rejected', reviewed_at = NOW(), reviewed_by = ?, rejection_reason = ?
        WHERE id = ?
      `,
        [adminId, rejectionReason, applicationId]
      );

    // Update users table
    await db
      .promise()
      .query(
        `
        UPDATE users 
        SET application_status = 'Rejected'
        WHERE email = ?
      `,
        [appData.email]
      );

    // Send rejection email
    console.log(`📧 Sending rejection email to: ${appData.email}`);
    const emailPreviewUrl = await sendNotificationEmail(
      appData.email,
      "⚠️ Your Glucowise Application Status",
      getRejectionEmail(toTitleCase(appData.full_name), rejectionReason)
    );
    console.log(`📧 Rejection email result:`, emailPreviewUrl || 'sent (no preview URL)');

    // Send push notification
    if (appData.fcm_token) {
      await sendPushNotification(appData.fcm_token, {
        title: "Application Rejected",
        body: `Your nutritionist application has been rejected. Reason: ${rejectionReason}`,
        data: { type: "rejection", applicationId: String(applicationId), url: emailPreviewUrl || "" },
      });

      await db
        .promise()
        .query(
          `
          INSERT INTO notification_logs (application_id, user_email, notification_type, fcm_token)
          VALUES (?, ?, 'rejection', ?)
        `,
          [applicationId, appData.email, appData.fcm_token]
        );
    }

    // âœ… Log activity: Application rejected
    await logActivity(toTitleCase(appData.full_name), 'application_rejected', `Application rejected: ${rejectionReason}`, adminId);

    res.json({ success: true, message: "Application rejected successfully" });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "Failed to reject application" });
  }
});

// âœ… Get all approved nutritionists with ratings (for patient selection)
app.get("/api/nutritionists", async (req, res) => {
  try {
    const [nutritionists] = await db
      .promise()
      .query(
        `
        SELECT 
          u.id as id,
          n.full_name,
          n.email,
          n.phone,
          n.qualification,
          n.specializations,
          n.profile_image,
          n.status,
          n.about,
          COALESCE(u.profile_image, n.profile_image) as profile_image_url,
          COALESCE(AVG(nr.rating), 0) as average_rating,
          COUNT(nr.id) as total_reviews
        FROM nutritionists n
        INNER JOIN users u ON n.user_id = u.id
        LEFT JOIN nutritionist_reviews nr ON n.id = nr.nutritionist_id
        WHERE n.status = 'Approved'
        GROUP BY u.id, n.full_name, n.email, n.phone, n.qualification, n.specializations, n.profile_image, n.status, n.about, u.profile_image
        ORDER BY average_rating DESC, n.full_name ASC
      `
      );

    if (nutritionists.length === 0) {
      return res.json([]);
    }

    const nutritionistIds = nutritionists.map((n) => n.id);

    const [specializationRows] = await db
      .promise()
      .query(
        `
        SELECT nutritionist_id, label, order_index
        FROM nutritionist_specializations
        WHERE nutritionist_id IN (?)
        ORDER BY nutritionist_id, order_index, id
      `,
        [nutritionistIds]
      );

    const [experienceRows] = await db
      .promise()
      .query(
        `
        SELECT nutritionist_id, title, subtitle, experience_type, description, start_year, end_year, order_index
        FROM nutritionist_experiences
        WHERE nutritionist_id IN (?)
        ORDER BY nutritionist_id, order_index, id
      `,
        [nutritionistIds]
      );

    const specializationsMap = new Map();
    specializationRows.forEach((row) => {
      if (!specializationsMap.has(row.nutritionist_id)) {
        specializationsMap.set(row.nutritionist_id, []);
      }
      specializationsMap.get(row.nutritionist_id).push(row.label);
    });

    const experiencesMap = new Map();
    experienceRows.forEach((row) => {
      if (!experiencesMap.has(row.nutritionist_id)) {
        experiencesMap.set(row.nutritionist_id, []);
      }
      experiencesMap.get(row.nutritionist_id).push({
        title: row.title,
        subtitle: row.subtitle,
        type: row.experience_type,
        description: row.description,
        start_year: row.start_year,
        end_year: row.end_year,
      });
    });

    // Format the response
    const formattedNutritionists = nutritionists.map((n) => ({
      id: n.id,
      name: n.full_name,
      email: n.email,
      phone: n.phone,
      qualification: n.qualification,
      specializations: n.specializations || '',
      specializations_list: specializationsMap.get(n.id) || [],
      profile_image: n.profile_image_url || n.profile_image || null,
      rating: parseFloat(n.average_rating) || 0,
      total_reviews: parseInt(n.total_reviews) || 0,
      about: n.about || '',
      experiences: experiencesMap.get(n.id) || [],
    }));

    res.json(formattedNutritionists);
  } catch (error) {
    console.error("Error fetching nutritionists:", error);
    res.status(500).json({ error: "Failed to fetch nutritionists" });
  }
});

// âœ… Get a single nutritionist's own profile
app.get("/api/nutritionist/:nutritionistId/profile", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  try {
    // App sends users.id, need to resolve to nutritionists.id
    // Check user_id first (most common case)
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistId]);

    // If not found by user_id, try nutritionists.id
    if (nutritionists.length === 0) {
      [nutritionists] = await db
        .promise()
        .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);
    }

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;
    const profile = await fetchNutritionistProfile(actualNutritionistId, null);
    
    if (!profile) {
      return res.status(404).json({ error: "Nutritionist profile not found" });
    }

    // Construct full URL for profile_image if it's just a filename
    if (profile.profile_image && !profile.profile_image.startsWith('http')) {
      profile.profile_image = `${req.protocol}://${req.get('host')}/uploads/profile_images/${profile.profile_image}`;
    }

    return res.json(profile);
  } catch (error) {
    console.error("Error fetching nutritionist profile:", error);
    res.status(500).json({ error: "Failed to fetch nutritionist profile" });
  }
});

// âœ… Update nutritionist profile
app.put("/api/nutritionist/profile/:nutritionistId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  
  console.log('ðŸ” PUT Profile - Received ID:', nutritionistId);
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  const { name, phone, qualification, about, specializations, experiences, gender } = req.body;
  console.log('ðŸ“ Update data:', { name, phone, qualification, experiencesCount: experiences?.length });

  try {
    // Verify nutritionist exists - check nutritionists table first
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistId]);

    console.log('ðŸ”Ž Direct ID search result:', nutritionists.length > 0 ? 'Found' : 'Not found');

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      console.log('ðŸ”Ž User ID search result:', users.length > 0 ? `Found: ${users[0]?.email}` : 'Not found');
      
      if (users.length > 0) {
        // Found user with nutritionist role, now find the nutritionist record by email
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
        
        console.log('ðŸ”Ž Nutritionist by email result:', nutritionists.length > 0 ? `Found ID: ${nutritionists[0].id}` : 'Not found');
      }
    }

    if (nutritionists.length === 0) {
      console.log('âŒ Nutritionist not found after all checks');
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;
    console.log('âœ… Using nutritionist ID:', actualNutritionistId);

    // Prepare update fields
    const updates = [];
    const values = [];

    if (name !== undefined) {
      updates.push('full_name = ?');
      values.push(name);
    }
    if (phone !== undefined) {
      updates.push('phone = ?');
      values.push(phone);
    }
    if (qualification !== undefined) {
      updates.push('qualification = ?');
      values.push(qualification);
    }
    if (about !== undefined) {
      updates.push('about = ?');
      values.push(about);
    }
    if (specializations !== undefined) {
      updates.push('specializations = ?');
      values.push(specializations);
    }
    if (experiences !== undefined) {
      updates.push('experiences = ?');
      values.push(JSON.stringify(experiences));
    }
    if (gender !== undefined) {
      updates.push('gender = ?');
      values.push(gender);
    }

    if (updates.length === 0) {
      return res.status(400).json({ error: "No fields to update" });
    }

    values.push(actualNutritionistId);

    // Update nutritionist profile
    await db
      .promise()
      .query(
        `UPDATE nutritionists SET ${updates.join(', ')} WHERE id = ?`,
        values
      );

    // Return updated profile
    const [updated] = await db
      .promise()
      .query(
        `SELECT id, full_name as name, email, phone, qualification, about, specializations, experiences, profile_image, gender
         FROM nutritionists WHERE id = ?`,
        [actualNutritionistId]
      );

    const profile = updated[0];
    
    // Parse experiences JSON if it exists
    if (profile.experiences) {
      try {
        profile.experiences = JSON.parse(profile.experiences);
      } catch (e) {
        profile.experiences = [];
      }
    }

    return res.json({
      success: true,
      message: "Profile updated successfully",
      profile: profile
    });
  } catch (error) {
    console.error("Error updating nutritionist profile:", error);
    res.status(500).json({ error: "Failed to update profile" });
  }
});

// âœ… Get all patients assigned to a nutritionist (with filter support: pending, approved)
app.get("/api/nutritionist/:nutritionistId/patients", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const filter = req.query.filter || 'all'; // 'all', 'pending', 'approved'
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  try {
    console.log('🔍 GET /api/nutritionist/:nutritionistId/patients - nutritionistId:', nutritionistId, 'filter:', filter);
    
    // App sends users.id, but patient_nutritionist_requests uses users.id for nutritionist_id
    // Strategy: Check if it's a user_id first (most common case), fallback to nutritionists.id
    let nutritionistUserId = null;
    let [nutritionists] = [];
    
    // First, try to look up as user_id in nutritionists table (user_id column)
    [nutritionists] = await db
      .promise()
      .query(`SELECT id, user_id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistId]);
    
    if (nutritionists.length > 0) {
      nutritionistUserId = nutritionists[0].user_id;
      console.log('🔍 Found by user_id:', nutritionistId, '-> nutritionist.id:', nutritionists[0].id, ', user_id:', nutritionistUserId);
    } else {
      // Not found by user_id, try as nutritionists.id
      console.log('🔍 Not found as user_id, trying as nutritionists.id...');
      [nutritionists] = await db
        .promise()
        .query(`SELECT id, user_id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);
      
      if (nutritionists.length > 0) {
        nutritionistUserId = nutritionists[0].user_id;
        console.log('🔍 Found by nutritionists.id:', nutritionistId, '-> user_id:', nutritionistUserId);
      }
    }

    if (!nutritionistUserId) {
      console.log('❌ Nutritionist not found after all lookups');
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    console.log('✅ Using nutritionistUserId:', nutritionistUserId, 'for patient_nutritionist_requests queries');

    let patients = [];
    
    if (filter === 'pending') {
      // Get pending requests with health goal data
      console.log('📋 Fetching pending patients for user_id:', nutritionistUserId);
      [patients] = await db
        .promise()
        .query(
          `
          SELECT
            u.id as user_id,
            u.full_name,
            u.email,
            u.profile_image,
            pnr.id as request_id,
            pnr.status as request_status,
            pnr.created_at as request_created_at,
            po.health_goal,
            po.current_weight,
            po.goal_weight,
            po.height,
            po.gender,
            po.date_of_birth
          FROM patient_nutritionist_requests pnr
          INNER JOIN users u ON pnr.patient_id = u.id
          LEFT JOIN patient_onboarding po ON po.user_id = u.id
          WHERE pnr.nutritionist_id = ? AND pnr.status = 'pending'
          ORDER BY pnr.created_at DESC
        `,
          [nutritionistUserId]
        );
      console.log('📋 Found', patients.length, 'pending patients');
    } else if (filter === 'approved') {
      // Get approved patients (those with approved requests)
      [patients] = await db
        .promise()
        .query(
          `
          SELECT 
            u.id as user_id,
            u.full_name,
            u.email,
            u.profile_image,
            pnr.id as request_id,
            pnr.status as request_status,
            pnr.created_at as request_created_at,
            po.health_goal,
            po.current_weight,
            po.goal_weight,
            po.height,
            po.gender,
            po.date_of_birth,
            TIMESTAMPDIFF(YEAR, po.date_of_birth, CURDATE()) as age,
            (
              SELECT MAX(date) 
              FROM food_diary 
              WHERE patient_id = u.id
            ) as last_log_date,
            (
              SELECT COUNT(*) 
              FROM food_diary 
              WHERE patient_id = u.id 
              AND date = CURDATE()
            ) as today_logs_count
          FROM patient_nutritionist_requests pnr
          INNER JOIN users u ON pnr.patient_id = u.id
          LEFT JOIN patient_onboarding po ON po.user_id = u.id
          WHERE pnr.nutritionist_id = ? AND pnr.status = 'approved'
          ORDER BY u.full_name ASC
        `,
          [nutritionistUserId]
        );
    } else {
      // Get all (both pending and approved)
      [patients] = await db
        .promise()
        .query(
          `
          SELECT 
            u.id as user_id,
            u.full_name,
            u.email,
            u.profile_image,
            pnr.id as request_id,
            pnr.status as request_status,
            pnr.created_at as request_created_at,
            po.health_goal,
            po.current_weight,
            po.goal_weight,
            po.height,
            po.gender,
            po.date_of_birth,
            TIMESTAMPDIFF(YEAR, po.date_of_birth, CURDATE()) as age,
            (
              SELECT MAX(date) 
              FROM food_diary 
              WHERE patient_id = u.id
            ) as last_log_date,
            (
              SELECT COUNT(*) 
              FROM food_diary 
              WHERE patient_id = u.id 
              AND date = CURDATE()
            ) as today_logs_count
          FROM patient_nutritionist_requests pnr
          INNER JOIN users u ON pnr.patient_id = u.id
          LEFT JOIN patient_onboarding po ON po.user_id = u.id
          WHERE pnr.nutritionist_id = ? AND pnr.status IN ('pending', 'approved')
          ORDER BY 
            CASE WHEN pnr.status = 'pending' THEN 0 ELSE 1 END,
            u.full_name ASC
        `,
          [nutritionistUserId]
        );
    }

    // Format the response
    const formattedPatients = patients.map((patient) => {
      // Construct profile image URL
      let profileImageUrl = null;
      if (patient.profile_image && 
          patient.profile_image.trim() !== '' && 
          patient.profile_image !== 'null') {
        profileImageUrl = `${req.protocol}://${req.get('host')}/uploads/profile_images/${patient.profile_image}`;
      }

      // For pending requests, show simple status with health goals
      if (patient.request_status === 'pending') {
        return {
          id: patient.user_id,
          name: patient.full_name,
          email: patient.email,
          profileImage: profileImageUrl,
          requestId: patient.request_id,
          requestStatus: 'pending',
          healthGoal: patient.health_goal,
          currentWeight: patient.current_weight,
          targetWeight: patient.goal_weight,
          height: patient.height,
          gender: patient.gender,
          dateOfBirth: patient.date_of_birth,
          status: 'Pending Request',
          statusColor: '#FF9500', // Orange
          timeAgo: 'Awaiting review',
        };
      }

      // For approved patients, determine status based on last log date
      let status = 'Active';
      let statusColor = '#2DAA60'; // Green
      let timeAgo = 'No recent activity';
      
      if (patient.last_log_date) {
        const lastLogDate = new Date(patient.last_log_date);
        const now = new Date();
        const diffTime = Math.abs(now.getTime() - lastLogDate.getTime());
        const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

        if (diffDays <= 1) {
          status = 'New Update';
          statusColor = '#3C7DFF'; // Blue
          timeAgo = 'Today';
        } else if (diffDays <= 3) {
          status = 'Active';
          statusColor = '#2DAA60'; // Green
          timeAgo = `${diffDays}d ago`;
        } else if (diffDays <= 7) {
          status = 'Needs Review';
          statusColor = '#C9A01A'; // Yellow
          timeAgo = `${diffDays}d ago`;
        } else {
          status = 'Missed Logs';
          statusColor = '#FF3B30'; // Red
          timeAgo = `${diffDays}d ago`;
        }
      } else {
        status = 'New Client';
        statusColor = '#3C7DFF'; // Blue
        timeAgo = 'No logs yet';
      }

      return {
        id: patient.user_id,
        name: patient.full_name,
        email: patient.email,
        profileImage: profileImageUrl,
        requestId: patient.request_id,
        requestStatus: 'approved',
        healthGoal: patient.health_goal,
        currentWeight: patient.current_weight,
        targetWeight: patient.goal_weight, // Map goal_weight to targetWeight for frontend
        height: patient.height,
        gender: patient.gender,
        dateOfBirth: patient.date_of_birth,
        age: patient.age,
        status: status,
        statusColor: statusColor,
        timeAgo: timeAgo,
        todayLogsCount: patient.today_logs_count,
        lastLogDate: patient.last_log_date,
      };
    });

    return res.json(formattedPatients);
  } catch (error) {
    console.error("Error fetching nutritionist patients:", error);
    console.error("Error stack:", error.stack);
    if (error.code === "ER_NO_SUCH_TABLE" && error.message.includes("patient_nutritionist_requests")) {
      return res.status(500).json({
        error: "Database table 'patient_nutritionist_requests' not found. Please run Backend/migrations/create_patient_nutritionist_requests_table.sql.",
      });
    }
    res.status(500).json({ 
      error: "Failed to fetch patients",
      message: error.message,
      details: process.env.NODE_ENV === 'development' ? error.message : undefined
    });
  }
});

// âœ… Get patient progress overview for nutritionist dashboard
app.get("/api/nutritionist/:nutritionistId/patients-progress", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist ID" });
  }

  try {
    // Resolve nutritionist ID
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;

    // Get patients with their meal plans and progress data
    const [patients] = await db
      .promise()
      .query(
        `
        SELECT 
          u.id as user_id,
          u.full_name,
          u.profile_image,
          po.health_goal,
          mpt.name as plan_name,
          mpt.target_calories,
          (
            SELECT MAX(date) 
            FROM food_diary 
            WHERE patient_id = u.id
          ) as last_log_date,
          (
            SELECT SUM(calories_kcal)
            FROM food_diary
            WHERE patient_id = u.id
            AND date >= DATE_SUB(CURDATE(), INTERVAL 7 DAY)
          ) as weekly_calories,
          (
            SELECT COUNT(DISTINCT date)
            FROM food_diary
            WHERE patient_id = u.id
            AND date >= DATE_SUB(CURDATE(), INTERVAL 7 DAY)
          ) as days_logged_this_week
        FROM patients p
        INNER JOIN users u ON p.user_id = u.id
        LEFT JOIN patient_onboarding po ON po.user_id = u.id
        LEFT JOIN meal_plan_templates mpt ON mpt.assigned_patient_id = u.id AND mpt.nutritionist_id = ?
        WHERE p.selected_nutritionist_id = ?
        ORDER BY u.full_name ASC
      `,
        [actualNutritionistId, actualNutritionistId]
      );

    // Format the response with progress data
    const formattedPatients = patients.map((patient) => {
      // Determine status based on activity
      let status = 'Active';
      let statusColor = '#2DAA60';
      let statusBgColor = '#D9F5E5';
      
      const daysLogged = patient.days_logged_this_week || 0;
      
      if (patient.last_log_date) {
        const lastLogDate = new Date(patient.last_log_date);
        const now = new Date();
        const diffDays = Math.ceil(Math.abs(now - lastLogDate) / (1000 * 60 * 60 * 24));

        if (diffDays <= 1 && daysLogged >= 5) {
          status = 'On Track';
          statusColor = '#2DAA60';
          statusBgColor = '#D9F5E5';
        } else if (diffDays <= 3 && daysLogged >= 3) {
          status = 'Stable';
          statusColor = '#3C7DFF';
          statusBgColor = '#E4EEFF';
        } else if (diffDays <= 7) {
          status = 'Review Needed';
          statusColor = '#C9A01A';
          statusBgColor = '#FFF7D6';
        } else {
          status = 'Inactive';
          statusColor = '#FF3B30';
          statusBgColor = '#FFE5E5';
        }
      } else {
        status = 'New';
        statusColor = '#3C7DFF';
        statusBgColor = '#E4EEFF';
      }

      // Calculate weekly progress
      let weeklyProgress = 'No data';
      if (patient.weekly_calories && patient.target_calories && daysLogged > 0) {
        const avgDailyCalories = Math.round(patient.weekly_calories / daysLogged);
        const diff = avgDailyCalories - patient.target_calories;
        if (Math.abs(diff) < 100) {
          weeklyProgress = 'On target';
        } else if (diff > 0) {
          weeklyProgress = `+${diff} kcal/day`;
        } else {
          weeklyProgress = `${diff} kcal/day`;
        }
      } else if (daysLogged === 0) {
        weeklyProgress = 'No logs this week';
      }

      return {
        id: patient.user_id,
        name: patient.full_name,
        plan: patient.plan_name || 'No plan assigned',
        goal: patient.health_goal || 'Not set',
        weeklyProgress: weeklyProgress,
        status: status,
        statusColor: statusColor,
        statusBgColor: statusBgColor,
        daysLogged: daysLogged,
      };
    });

    return res.json(formattedPatients);
  } catch (error) {
    console.error("Error fetching patient progress:", error);
    res.status(500).json({ error: "Failed to fetch patient progress" });
  }
});

app.get("/api/patients/:patientId/selected-nutritionist", async (req, res) => {
  const patientUserId = Number(req.params.patientId);
  if (!Number.isInteger(patientUserId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    // Check for approved request first
    const [approvedRequests] = await db
      .promise()
      .query(
        `SELECT nutritionist_id, id as request_id 
         FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND status = 'approved'
         ORDER BY reviewed_at DESC
         LIMIT 1`,
        [patientUserId]
      );

    if (approvedRequests.length > 0) {
      const nutritionistUserId = approvedRequests[0].nutritionist_id;  // This is users.id
      
      // Convert users.id to nutritionists.id
      const [nutritionistMapping] = await db
        .promise()
        .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistUserId]);
      
      if (nutritionistMapping.length === 0) {
        return res.status(404).json({ error: "Nutritionist not found" });
      }
      
      const nutritionistTableId = nutritionistMapping[0].id;  // This is nutritionists.id
      const profile = await fetchNutritionistProfile(nutritionistTableId, patientUserId);
      
      return res.json({ 
        selectedNutritionist: profile,
        requestStatus: 'approved',
        requestId: approvedRequests[0].request_id
      });
    }

    // Check for pending request
    const [pendingRequests] = await db
      .promise()
      .query(
        `SELECT nutritionist_id, id as request_id 
         FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND status = 'pending'
         ORDER BY created_at DESC
         LIMIT 1`,
        [patientUserId]
      );

    if (pendingRequests.length > 0) {
      const nutritionistUserId = pendingRequests[0].nutritionist_id;  // This is users.id
      
      // Convert users.id to nutritionists.id
      const [nutritionistMapping] = await db
        .promise()
        .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistUserId]);
      
      if (nutritionistMapping.length === 0) {
        return res.status(404).json({ error: "Nutritionist not found" });
      }
      
      const nutritionistTableId = nutritionistMapping[0].id;  // This is nutritionists.id
      const profile = await fetchNutritionistProfile(nutritionistTableId, patientUserId);
      
      return res.json({ 
        selectedNutritionist: profile,
        requestStatus: 'pending',
        requestId: pendingRequests[0].request_id
      });
    }

    // Fallback to old selected_nutritionist_id for backward compatibility
    const [patients] = await db
      .promise()
      .query(
        `SELECT selected_nutritionist_id FROM patients WHERE user_id = ? LIMIT 1`,
        [patientUserId]
      );

    if (patients.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    const selectedId = patients[0].selected_nutritionist_id;

    if (!selectedId) {
      return res.json({ selectedNutritionist: null, requestStatus: null });
    }

    const profile = await fetchNutritionistProfile(selectedId, patientUserId);
    return res.json({ 
      selectedNutritionist: profile,
      requestStatus: 'approved' // Assume approved if using old system
    });
  } catch (error) {
    console.error("Error fetching selected nutritionist:", error);
    res.status(500).json({ error: "Failed to fetch selected nutritionist" });
  }
});

// âœ… Get rejection information for patient
app.get("/api/patients/:patientId/nutritionist-rejection", async (req, res) => {
  const patientUserId = Number(req.params.patientId);
  if (!Number.isInteger(patientUserId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    // First, check if patient has any approved requests
    const [approvedRequests] = await db
      .promise()
      .query(
        `SELECT id FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND status = 'approved'
         LIMIT 1`,
        [patientUserId]
      );

    // If there's an approved request, don't show rejection
    if (approvedRequests.length > 0) {
      return res.json({ hasRejection: false, rejectionReason: null });
    }

    // Get the most recent rejected request
    const [rejectedRequests] = await db
      .promise()
      .query(
        `SELECT 
          pnr.id,
          pnr.nutritionist_id,
          pnr.rejection_reason,
          pnr.reviewed_at,
          u.full_name as nutritionist_name
         FROM patient_nutritionist_requests pnr
         INNER JOIN users u ON pnr.nutritionist_id = u.id
         WHERE pnr.patient_id = ? AND pnr.status = 'rejected'
         ORDER BY pnr.reviewed_at DESC
         LIMIT 1`,
        [patientUserId]
      );

    if (rejectedRequests.length === 0) {
      return res.json({ hasRejection: false, rejectionReason: null });
    }

    const rejection = rejectedRequests[0];
    return res.json({
      hasRejection: true,
      rejectionReason: rejection.rejection_reason,
      nutritionistName: rejection.nutritionist_name,
      rejectedAt: rejection.reviewed_at
    });
  } catch (error) {
    console.error("Error fetching rejection info:", error);
    res.status(500).json({ error: "Failed to fetch rejection information" });
  }
});

// âœ… Patient selects a nutritionist (creates a request)
app.post("/api/patients/:patientId/select-nutritionist", async (req, res) => {
  const patientUserId = Number(req.params.patientId);
  const nutritionistId = Number(req.body?.nutritionistId);

  if (!Number.isInteger(patientUserId) || !Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    // Check if patient exists
    const [patients] = await db
      .promise()
      .query(`SELECT user_id FROM patients WHERE user_id = ? LIMIT 1`, [patientUserId]);

    if (patients.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Check if nutritionist exists and is approved
    // NOTE: nutritionistId is users.id (from /api/nutritionists), so query by user_id
    const [nutritionists] = await db
      .promise()
      .query(`SELECT id, status, user_id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistId]);

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }
    
    // Use the actual nutritionist table ID for subsequent queries
    const actualNutritionistId = nutritionists[0].id;

    const normalizedStatus = (nutritionists[0].status || "").toLowerCase();
    if (normalizedStatus && normalizedStatus !== "approved") {
      return res.status(400).json({ error: "Nutritionist is not approved yet" });
    }

    // Check if patient has any pending or approved request (with any nutritionist)
    const [existingRequests] = await db
      .promise()
      .query(
        `SELECT id, status, nutritionist_id 
         FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND status IN ('pending', 'approved')
         ORDER BY created_at DESC
         LIMIT 1`,
        [patientUserId]
      );

    if (existingRequests.length > 0) {
      const existingRequest = existingRequests[0];
      if (existingRequest.status === 'pending') {
        return res.status(400).json({ 
          error: "You already have a pending request. Please wait for the nutritionist to respond." 
        });
      } else if (existingRequest.status === 'approved') {
        if (existingRequest.nutritionist_id === nutritionistId) {
          // Already approved with this nutritionist
          const profile = await fetchNutritionistProfile(actualNutritionistId, patientUserId);
          return res.json({ success: true, selectedNutritionist: profile, message: "Already approved" });
        } else {
          return res.status(400).json({ 
            error: "You already have an approved nutritionist. Please cancel the current relationship first." 
          });
        }
      }
    }

    // Check if there's already a pending request with this specific nutritionist
    const [duplicateRequests] = await db
      .promise()
      .query(
        `SELECT id FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND nutritionist_id = ? AND status = 'pending'
         LIMIT 1`,
        [patientUserId, nutritionistId]
      );

    if (duplicateRequests.length > 0) {
      return res.status(400).json({ 
        error: "You already have a pending request with this nutritionist." 
      });
    }

    // Create a new request with status 'pending'
    // Note: nutritionist_id references users.id (not nutritionists.id)
    const [result] = await db
      .promise()
      .query(
        `INSERT INTO patient_nutritionist_requests (patient_id, nutritionist_id, status, created_at)
         VALUES (?, ?, 'pending', NOW())`,
        [patientUserId, nutritionistId]
      );

    const requestId = result.insertId;

    // Get patient info for notification
    const [patientInfo] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [patientUserId]);

    const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : `Patient #${patientUserId}`;

    // Create notification for nutritionist (nutritionistId is already users.id)
    try {
      await createNotification(
        nutritionistId, // This is users.id from frontend
        'nutritionist',
        'request',
        'New Patient Request',
        `**${patientName}** has requested to work with you. Please review their profile and respond.`,
        requestId,
        'patient_request'
      );
    } catch (notifError) {
      console.error("Error creating notification:", notifError);
      // Don't fail the request if notification fails
    }

    await logActivity(
      `Patient #${patientUserId}`,
      "requested_nutritionist",
      `Requested nutritionist ${nutritionistId}`,
      patientUserId
    );

    const profile = await fetchNutritionistProfile(actualNutritionistId, patientUserId);
    res.json({ 
      success: true, 
      selectedNutritionist: profile,
      message: "Request sent. Waiting for nutritionist approval.",
      requestId: requestId
    });
  } catch (error) {
    console.error("Error selecting nutritionist:", error);
    if (error.code === "ER_NO_SUCH_TABLE" && error.message.includes("patient_nutritionist_requests")) {
      return res.status(500).json({
        error: "Database table 'patient_nutritionist_requests' not found. Please run Backend/migrations/create_patient_nutritionist_requests_table.sql.",
      });
    }
    res.status(500).json({ error: "Failed to create nutritionist request" });
  }
});

// âœ… Cancel nutritionist selection (cancels pending request or approved relationship)
app.post("/api/patients/:patientId/cancel-nutritionist", async (req, res) => {
  const patientUserId = Number(req.params.patientId);

  if (!Number.isInteger(patientUserId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    const [patients] = await db
      .promise()
      .query(`SELECT user_id FROM patients WHERE user_id = ? LIMIT 1`, [patientUserId]);

    if (patients.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Cancel any pending or approved requests
    await db
      .promise()
      .query(
        `UPDATE patient_nutritionist_requests 
         SET status = 'rejected', updated_at = NOW() 
         WHERE patient_id = ? AND status IN ('pending', 'approved')`,
        [patientUserId]
      );

    // Also clear selected_nutritionist_id in patients table for backward compatibility
    await db
      .promise()
      .query(
        `UPDATE patients SET selected_nutritionist_id = NULL WHERE user_id = ?`,
        [patientUserId]
      );

    await logActivity(
      `Patient #${patientUserId}`,
      "cancelled_nutritionist",
      `Cancelled nutritionist selection`,
      patientUserId
    );

    res.json({ success: true, message: "Nutritionist selection cancelled" });
  } catch (error) {
    console.error("Error cancelling nutritionist selection:", error);
    res.status(500).json({ error: "Failed to cancel nutritionist selection" });
  }
});

// âœ… Approve patient request
app.post("/api/nutritionist/:nutritionistId/approve-patient/:requestId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const requestId = Number(req.params.requestId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(requestId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    // patient_nutritionist_requests.nutritionist_id uses users.id (NOT nutritionists.id)
    // So we should use nutritionistId directly without conversion
    
    // Verify the request exists and belongs to this nutritionist
    const [requests] = await db
      .promise()
      .query(
        `SELECT id, patient_id, status FROM patient_nutritionist_requests 
         WHERE id = ? AND nutritionist_id = ? LIMIT 1`,
        [requestId, nutritionistId]
      );

    if (requests.length === 0) {
      return res.status(404).json({ error: "Request not found" });
    }

    const request = requests[0];
    
    if (request.status !== 'pending') {
      return res.status(400).json({ error: `Request is already ${request.status}` });
    }

    // Check if patient already has an approved request with another nutritionist
    const [existingApproved] = await db
      .promise()
      .query(
        `SELECT id FROM patient_nutritionist_requests 
         WHERE patient_id = ? AND status = 'approved' AND id != ?
         LIMIT 1`,
        [request.patient_id, requestId]
      );

    if (existingApproved.length > 0) {
      return res.status(400).json({ 
        error: "Patient already has an approved nutritionist" 
      });
    }

    // Update request status to approved
    await db
      .promise()
      .query(
        `UPDATE patient_nutritionist_requests 
         SET status = 'approved', reviewed_at = NOW(), updated_at = NOW()
         WHERE id = ?`,
        [requestId]
      );

    // Update patients table - need to convert user_id to nutritionists.id
    // patients.selected_nutritionist_id uses nutritionists.id (NOT users.id)
    const [nutritionistMapping] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`, [nutritionistId]);
    
    const nutritionistTableId = nutritionistMapping.length > 0 ? nutritionistMapping[0].id : nutritionistId;
    
    await db
      .promise()
      .query(
        `UPDATE patients SET selected_nutritionist_id = ? WHERE user_id = ?`,
        [nutritionistTableId, request.patient_id]
      );

    // Get patient and nutritionist info for notifications
    const [patientInfo] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [request.patient_id]);
    
    const [nutritionistInfo] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [nutritionistId]);

    const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : `Patient #${request.patient_id}`;
    const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : `Nutritionist #${nutritionistId}`;

    // Create notification for patient
    try {
      await createNotification(
        request.patient_id,
        'patient',
        'approval',
        'Request Approved',
        `**${nutritionistName}** has approved your request. You can now access meal plans and communicate with your nutritionist.`,
        requestId,
        'patient_request'
      );
    } catch (notifError) {
      console.error("Error creating notification:", notifError);
    }

    await logActivity(
      `Nutritionist #${nutritionistId}`,
      "approved_patient",
      `Approved patient ${request.patient_id}`,
      nutritionistId
    );

    res.json({ success: true, message: "Patient request approved" });
  } catch (error) {
    console.error("Error approving patient request:", error);
    res.status(500).json({ error: "Failed to approve patient request" });
  }
});

// âœ… Reject patient request
app.post("/api/nutritionist/:nutritionistId/reject-patient/:requestId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const requestId = Number(req.params.requestId);
  const rejectionReason = req.body?.rejectionReason?.trim();

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(requestId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  if (!rejectionReason || rejectionReason.length === 0) {
    return res.status(400).json({ error: "Rejection reason is required" });
  }

  try {
    // patient_nutritionist_requests.nutritionist_id uses users.id (NOT nutritionists.id)
    // So we should use nutritionistId directly without conversion
    
    // Verify the request exists and belongs to this nutritionist
    const [requests] = await db
      .promise()
      .query(
        `SELECT id, patient_id, status FROM patient_nutritionist_requests 
         WHERE id = ? AND nutritionist_id = ? LIMIT 1`,
        [requestId, nutritionistId]
      );

    if (requests.length === 0) {
      return res.status(404).json({ error: "Request not found" });
    }

    const request = requests[0];
    
    if (request.status !== 'pending') {
      return res.status(400).json({ error: `Request is already ${request.status}` });
    }

    // Update request status to rejected with reason
    await db
      .promise()
      .query(
        `UPDATE patient_nutritionist_requests 
         SET status = 'rejected', rejection_reason = ?, reviewed_at = NOW(), updated_at = NOW()
         WHERE id = ?`,
        [rejectionReason, requestId]
      );

    // Clear the old selected_nutritionist_id field for backward compatibility
    await db
      .promise()
      .query(
        `UPDATE patients 
         SET selected_nutritionist_id = NULL 
         WHERE user_id = ?`,
        [request.patient_id]
      );

    // Get patient and nutritionist info for notifications
    const [patientInfo] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [request.patient_id]);
    
    const [nutritionistInfo] = await db
      .promise()
      .query(`SELECT full_name FROM users WHERE id = ? LIMIT 1`, [nutritionistId]);

    const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : `Patient #${request.patient_id}`;
    const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : `Nutritionist #${nutritionistId}`;

    // Create notification for patient
    try {
      await createNotification(
        request.patient_id,
        'patient',
        'rejection',
        'Request Rejected',
        `**${nutritionistName}** has rejected your request. Reason: ${rejectionReason}`,
        requestId,
        'patient_request'
      );
    } catch (notifError) {
      console.error("Error creating notification:", notifError);
    }

    await logActivity(
      `Nutritionist #${nutritionistId}`,
      "rejected_patient",
      `Rejected patient ${request.patient_id}: ${rejectionReason}`,
      nutritionistId
    );

    res.json({ success: true, message: "Patient request rejected" });
  } catch (error) {
    console.error("Error rejecting patient request:", error);
    res.status(500).json({ error: "Failed to reject patient request" });
  }
});

// âœ… Get patient request details (for viewing profile before decision)
app.get("/api/nutritionist/:nutritionistId/patient-request/:requestId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const requestId = Number(req.params.requestId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(requestId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    // Get request with patient info
    const [requests] = await db
      .promise()
      .query(
        `SELECT 
          pnr.id as request_id,
          pnr.patient_id,
          pnr.status,
          pnr.rejection_reason,
          pnr.created_at,
          u.full_name,
          u.email,
          u.profile_image
         FROM patient_nutritionist_requests pnr
         INNER JOIN users u ON pnr.patient_id = u.id
         WHERE pnr.id = ? AND pnr.nutritionist_id = ?
         LIMIT 1`,
        [requestId, nutritionistId]
      );

    if (requests.length === 0) {
      return res.status(404).json({ error: "Request not found" });
    }

    const request = requests[0];
    
    // Get patient profile image URL
    let profileImageUrl = null;
    if (request.profile_image && 
        request.profile_image.trim() !== '' && 
        request.profile_image !== 'null') {
      profileImageUrl = `${req.protocol}://${req.get('host')}/uploads/profile_images/${request.profile_image}`;
    }

    // Get patient health info (if available)
    // This would need to be expanded based on your patient data structure
    const [patientData] = await db
      .promise()
      .query(`SELECT * FROM patients WHERE user_id = ? LIMIT 1`, [request.patient_id]);

    res.json({
      requestId: request.request_id,
      patientId: request.patient_id,
      patientName: request.full_name,
      patientEmail: request.email,
      profileImage: profileImageUrl,
      status: request.status,
      rejectionReason: request.rejection_reason,
      createdAt: request.created_at,
      // Add more patient health info here as needed
    });
  } catch (error) {
    console.error("Error fetching patient request:", error);
    res.status(500).json({ error: "Failed to fetch patient request" });
  }
});

/**
 * Resolves nutritionist identifiers to the unified users.id
 * With the reorganized database, nutritionist IDs now match users.id directly
 * This function validates that the nutritionist exists in both tables
 */
async function resolveNutritionistIdentifiers(nutritionistId) {
  if (!Number.isInteger(nutritionistId)) {
    return { resolvedId: null, identifiers: [] };
  }

  // First, check if this is a valid user with nutritionist role
  const [users] = await db
    .promise()
    .query(
      `SELECT u.id, u.email 
       FROM users u 
       INNER JOIN nutritionists n ON n.user_id = u.id 
       WHERE u.id = ? AND u.role = 'nutritionist' 
       LIMIT 1`,
      [nutritionistId]
    );

  if (users.length > 0) {
    // ID matches users.id directly (new structure)
    return {
      resolvedId: users[0].id,
      identifiers: [users[0].id],
    };
  }

  // Fallback: Check if nutritionistId refers to old nutritionists.id
  // This provides backward compatibility during migration
  const [nutritionists] = await db
    .promise()
    .query(
      `SELECT n.user_id 
       FROM nutritionists n 
       WHERE n.id = ? AND n.user_id IS NOT NULL 
       LIMIT 1`,
      [nutritionistId]
    );

  if (nutritionists.length > 0 && nutritionists[0].user_id) {
    const resolvedId = nutritionists[0].user_id;
    return {
      resolvedId,
      identifiers: Array.from(new Set([nutritionistId, resolvedId])),
    };
  }

  return { resolvedId: null, identifiers: [] };
}

app.get("/api/patients/:patientId/nutritionists/:nutritionistId/notes", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    const { resolvedId, identifiers } = await resolveNutritionistIdentifiers(nutritionistId);

    if (!resolvedId) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const placeholders = identifiers.map(() => "?").join(", ");
    const params = [patientId, ...identifiers];

    const [rows] = await db
      .promise()
      .query(
        `
        SELECT id, note_text, created_at
        FROM nutritionist_patient_notes
        WHERE patient_id = ? AND nutritionist_id IN (${placeholders})
        ORDER BY created_at DESC
      `,
        params
      );

    return res.json(rows);
  } catch (error) {
    console.error("Error fetching patient notes:", error);
    res.status(500).json({ error: "Failed to fetch notes" });
  }
});

app.post(
  "/api/patients/:patientId/nutritionists/:nutritionistId/notes",
  async (req, res) => {
    const patientId = Number(req.params.patientId);
    const nutritionistId = Number(req.params.nutritionistId);
    const noteText = (req.body?.note_text || "").trim();

    if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid identifiers provided" });
    }

    if (!noteText) {
      return res.status(400).json({ error: "note_text is required" });
    }

    try {
      const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);

      if (!resolvedId) {
        return res.status(404).json({ error: "Nutritionist not found" });
      }

      const [result] = await db.promise().query(
        `
          INSERT INTO nutritionist_patient_notes (patient_id, nutritionist_id, note_text)
          VALUES (?, ?, ?)
        `,
        [patientId, resolvedId, noteText]
      );

      const insertedId = result.insertId;
      const [rows] = await db
        .promise()
        .query(
          `
            SELECT id, note_text, created_at
            FROM nutritionist_patient_notes
            WHERE id = ?
          `,
          [insertedId]
        );

      if (rows.length === 0) {
        return res.status(500).json({ error: "Failed to retrieve created note" });
      }

      // Create notification for patient
      try {
        const [nutritionistInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
          [resolvedId]
        );
        const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : 'Your Nutritionist';
        const notePreview = noteText.length > 50 
          ? noteText.substring(0, 50) + '...' 
          : noteText;
        
        await createNotification(
          patientId,
          'patient',
          'note',
          'New Note from Nutritionist',
          `**${nutritionistName}** left you a note: "${notePreview}"`,
          insertedId,
          'note'
        );
      } catch (notifError) {
        console.error("Error creating notification:", notifError);
        // Don't fail the note creation if notification creation fails
      }

      return res.status(201).json(rows[0]);
    } catch (error) {
      console.error("Error creating patient note:", error);
      res.status(500).json({ error: "Failed to create note" });
    }
  }
);

app.get("/api/patients/:patientId/nutritionists/:nutritionistId/feedback", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    const [rows] = await db
      .promise()
      .query(
        `
        SELECT nr.id, nr.rating, nr.review_text, nr.created_at, nr.updated_at, u.full_name AS patient_name
        FROM nutritionist_reviews nr
        LEFT JOIN users u ON nr.patient_id = u.id
        WHERE nr.patient_id = ? AND nr.nutritionist_id = ?
        LIMIT 1
      `,
        [patientId, nutritionistId]
      );

    if (rows.length === 0) {
      return res.json({ feedback: null });
    }

    const feedback = rows[0];
    return res.json({
      feedback: {
        id: feedback.id,
        rating: parseFloat(feedback.rating),
        review_text: feedback.review_text,
        created_at: feedback.created_at,
        updated_at: feedback.updated_at,
        patient_name: feedback.patient_name || null,
      },
    });
  } catch (error) {
    console.error("Error fetching patient feedback:", error);
    res.status(500).json({ error: "Failed to fetch feedback" });
  }
});

app.post("/api/patients/:patientId/nutritionists/:nutritionistId/feedback", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const nutritionistId = Number(req.params.nutritionistId);
  const rating = Number(req.body?.rating);
  const message = (req.body?.message || "").trim();

  console.log(`📝 Submitting feedback: patientId=${patientId}, nutritionistId=${nutritionistId}, rating=${rating}`);

  if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  if (!rating || rating < 1 || rating > 5) {
    return res.status(400).json({ error: "Rating must be between 1 and 5" });
  }

  if (!message) {
    return res.status(400).json({ error: "Feedback message is required" });
  }

  try {
    await db
      .promise()
      .query(
        `
        INSERT INTO nutritionist_reviews (nutritionist_id, patient_id, rating, review_text, created_at, updated_at)
        VALUES (?, ?, ?, ?, NOW(), NOW())
        ON DUPLICATE KEY UPDATE
          rating = VALUES(rating),
          review_text = VALUES(review_text),
          updated_at = NOW()
      `,
        [nutritionistId, patientId, rating, message]
      );

    console.log(`✅ Feedback saved successfully for patient ${patientId} -> nutritionist ${nutritionistId}`);

    const [rows] = await db
      .promise()
      .query(
        `
        SELECT nr.id, nr.rating, nr.review_text, nr.created_at, nr.updated_at, u.full_name AS patient_name
        FROM nutritionist_reviews nr
        LEFT JOIN users u ON nr.patient_id = u.id
        WHERE nr.patient_id = ? AND nr.nutritionist_id = ?
        LIMIT 1
      `,
        [patientId, nutritionistId]
      );

    if (rows.length === 0) {
      return res.status(500).json({ error: "Unable to load saved feedback" });
    }

    const feedback = rows[0];
    console.log(`📋 Retrieved feedback:`, { id: feedback.id, rating: feedback.rating, patient_name: feedback.patient_name });
    
    return res.json({
      feedback: {
        id: feedback.id,
        rating: parseFloat(feedback.rating),
        review_text: feedback.review_text,
        created_at: feedback.created_at,
        updated_at: feedback.updated_at,
        patient_name: feedback.patient_name || null,
      },
    });
  } catch (error) {
    console.error("Error saving feedback:", error);
    res.status(500).json({ error: "Failed to save feedback" });
  }
});

// ==========================
// Patient â†” Nutritionist Chat
// ==========================

// Get all nutritionist contacts a patient has messaged with
app.get("/api/patients/:patientId/messages/contacts", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    const [rows] = await db
      .promise()
      .query(
        `
        SELECT
          n.id AS nutritionist_id,
          n.full_name AS nutritionist_name,
          n.profile_image,
          -- Last message text
          (
            SELECT
              CASE
                WHEN m2.message_text IS NOT NULL AND m2.message_text <> '' THEN m2.message_text
                WHEN m2.attachment_type = 'image' THEN 'Photo'
                WHEN m2.attachment_type = 'file' THEN COALESCE(m2.attachment_name, 'File')
                ELSE ''
              END
            FROM patient_nutritionist_messages m2
            WHERE m2.patient_id = ? AND m2.nutritionist_id = n.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_message,
          -- Last message type (for icons in UI)
          (
            SELECT
              CASE
                WHEN m2.message_text IS NOT NULL AND m2.message_text <> '' THEN 'text'
                WHEN m2.attachment_type = 'image' THEN 'image'
                WHEN m2.attachment_type = 'file' THEN 'file'
                ELSE NULL
              END
            FROM patient_nutritionist_messages m2
            WHERE m2.patient_id = ? AND m2.nutritionist_id = n.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_message_type,
          -- Last message time
          (
            SELECT m2.created_at
            FROM patient_nutritionist_messages m2
            WHERE m2.patient_id = ? AND m2.nutritionist_id = n.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_message_at,
          -- Unread count (messages from nutritionist to patient)
          (
            SELECT COUNT(*)
            FROM patient_nutritionist_messages m2
            WHERE m2.patient_id = ?
              AND m2.nutritionist_id = n.id
              AND m2.sender_role = 'nutritionist'
              AND m2.is_read = 0
          ) AS unread_count
        FROM nutritionists n
        WHERE EXISTS (
          SELECT 1
          FROM patient_nutritionist_messages m3
          WHERE m3.patient_id = ?
            AND m3.nutritionist_id = n.id
        )
        ORDER BY last_message_at DESC
      `,
        // 5 placeholders above: last_message, last_message_type, last_message_at,
        // unread_count, and EXISTS(m3.patient_id = ?)
        [patientId, patientId, patientId, patientId, patientId]
      );

    res.json(rows);
  } catch (error) {
    console.error("Error fetching patient message contacts:", error);
    res.status(500).json({ error: "Failed to fetch message contacts" });
  }
});

// Get messages in a patient â†" nutritionist conversation (patient view)
app.get(
  "/api/patients/:patientId/nutritionists/:nutritionistId/messages",
  async (req, res) => {
    const patientId = Number(req.params.patientId);
    const nutritionistId = Number(req.params.nutritionistId);

    if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid identifiers provided" });
    }

    try {
      // Resolve nutritionist ID to ensure consistency with how messages are stored
      const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
      const effectiveNutritionistId = resolvedId || nutritionistId;

      // Mark nutritionist â†' patient messages as read
      await db
        .promise()
        .query(
          `
          UPDATE patient_nutritionist_messages
          SET is_read = 1, read_at = NOW()
          WHERE patient_id = ?
            AND nutritionist_id = ?
            AND sender_role = 'nutritionist'
            AND is_read = 0
        `,
          [patientId, effectiveNutritionistId]
        );

      const [rows] = await db
        .promise()
        .query(
          `
          SELECT
            id,
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages,
            created_at,
            is_read,
            read_at
          FROM patient_nutritionist_messages
          WHERE patient_id = ? AND nutritionist_id = ?
          ORDER BY created_at ASC, id ASC
        `,
          [patientId, effectiveNutritionistId]
        );

      res.json({ messages: rows });
    } catch (error) {
      console.error("Error fetching conversation messages:", error);
      res.status(500).json({ error: "Failed to fetch messages" });
    }
  }
);

// Upload attachment for a patient message
app.post(
  "/api/patients/:patientId/messages/attachments",
  (req, res, next) => {
    uploadChatAttachment.single("file")(req, res, (err) => {
      if (err) {
        console.error("âŒ Chat attachment upload error:", err);
        if (err instanceof multer.MulterError) {
          return res.status(400).json({ error: err.message });
        }
        return res.status(400).json({ error: err.message || "Upload error" });
      }
      next();
    });
  },
  async (req, res) => {
    const patientId = Number(req.params.patientId);

    if (!Number.isInteger(patientId)) {
      return res.status(400).json({ error: "Invalid patient id" });
    }

    if (!req.file) {
      return res.status(400).json({ error: "No file provided" });
    }

    const file = req.file;
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = [".jpg", ".jpeg", ".png", ".gif", ".webp"];
    const validMimeTypes = ["image/jpeg", "image/png", "image/gif", "image/webp"];
    const mime = (file.mimetype || "").toLowerCase();

    const isImage =
      mime.startsWith("image/") ||
      validExtensions.includes(ext) ||
      validMimeTypes.includes(mime);

    // Try to detect PDF page count (be lenient: extension OR name OR mime mentions pdf)
    let attachmentPages = null;
    const nameLower = file.originalname.toLowerCase();
    const isPdf =
      ext === ".pdf" ||
      nameLower.endsWith(".pdf") ||
      mime.includes("pdf");

    console.log("CHAT UPLOAD DEBUG", {
      originalName: file.originalname,
      ext,
      mime,
      isImage,
      isPdf,
    });

    if (!isImage && isPdf) {
      attachmentPages = await getPdfPages(file.path);
    }

    return res.json({
      attachment_type: isImage ? "image" : "file",
      attachment_url: `/uploads/chat_attachments/${file.filename}`,
      attachment_name: file.originalname,
      attachment_size: file.size,
      attachment_mime: file.mimetype,
      attachment_pages: attachmentPages,
    });
  }
);

// Send message as a patient to a nutritionist
app.post(
  "/api/patients/:patientId/nutritionists/:nutritionistId/messages",
  async (req, res) => {
    console.log('Patient message endpoint hit');
    console.log('Request params:', req.params);
    console.log('Request body:', req.body);

    const patientId = Number(req.params.patientId);
    const nutritionistId = Number(req.params.nutritionistId);
    const messageText = (req.body?.message || "").trim();

    if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid identifiers provided" });
    }

    const hasAttachment =
      !!req.body.attachment_type ||
      !!req.body.attachment_url ||
      !!req.body.attachment_name;

    if (!messageText && !hasAttachment) {
      return res.status(400).json({ error: "message is required" });
    }

    try {
      // Resolve nutritionist ID to ensure consistency
      const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
      const effectiveNutritionistId = resolvedId || nutritionistId;

      console.log('Patient sending message:', {
        patientId,
        nutritionistId,
        effectiveNutritionistId,
        messageText: messageText.substring(0, 50),
        hasAttachment,
        body: req.body
      });

      const [result] = await db
        .promise()
        .query(
          `
          INSERT INTO patient_nutritionist_messages (
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages
          )
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `,
          [
            patientId,
            effectiveNutritionistId,
            "patient",
            messageText,
            req.body.attachment_type || null,
            req.body.attachment_url || null,
            req.body.attachment_name || null,
            req.body.attachment_size || null,
            req.body.attachment_mime || null,
            req.body.attachment_pages || null,
          ]
        );

      console.log('Message inserted successfully, ID:', result.insertId);

      const insertedId = result.insertId;
      const [rows] = await db
        .promise()
        .query(
          `
          SELECT
            id,
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages,
            created_at,
            is_read,
            read_at
          FROM patient_nutritionist_messages
          WHERE id = ?
        `,
          [insertedId]
        );

      if (rows.length === 0) {
        return res.status(500).json({ error: "Failed to load created message" });
      }

      // Create notification for nutritionist
      try {
        console.log('ðŸ”” Creating notification for nutritionist:', {
          nutritionistId,
          patientId,
          messageId: insertedId
        });
        
        // Convert nutritionist table ID to user ID
        // First check if nutritionistId is already a user ID
        let [userCheck] = await db.promise().query(
          `SELECT id, email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`,
          [nutritionistId]
        );
        
        let nutritionistUserId = nutritionistId;
        
        // If not found, it's a nutritionists table ID, need to find the user ID
        if (userCheck.length === 0) {
          console.log('ðŸ”” nutritionistId', nutritionistId, 'not found in users table, checking nutritionists table...');
          const [nutritionistRow] = await db.promise().query(
            `SELECT id, email FROM nutritionists WHERE id = ? LIMIT 1`,
            [nutritionistId]
          );
          
          if (nutritionistRow.length > 0) {
            console.log('ðŸ”” Found nutritionist in nutritionists table:', nutritionistRow[0].email);
            const [userRow] = await db.promise().query(
              `SELECT id, email FROM users WHERE email = ? AND role = 'nutritionist' LIMIT 1`,
              [nutritionistRow[0].email]
            );
            
            if (userRow.length > 0) {
              nutritionistUserId = userRow[0].id;
              console.log('âœ… Converted nutritionist table ID', nutritionistId, 'to user ID', nutritionistUserId);
            } else {
              console.error('âŒ ERROR: Could not find user with email', nutritionistRow[0].email, 'and role nutritionist');
              console.error('âŒ Notification will be created with nutritionist table ID', nutritionistId, 'which may be wrong!');
            }
          } else {
            console.error('âŒ ERROR: nutritionistId', nutritionistId, 'not found in nutritionists table either!');
            console.error('âŒ Notification will be created with ID', nutritionistId, 'which may be wrong!');
          }
        } else {
          console.log('âœ… nutritionistId', nutritionistId, 'is already a user ID, using directly');
        }
        
        const [patientInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ?`,
          [patientId]
        );
        const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : 'Patient';
        const messagePreview = messageText.length > 50 
          ? messageText.substring(0, 50) + '...' 
          : messageText;
        
        console.log('ðŸ”” About to create notification with:', {
          nutritionistUserId,
          role: 'nutritionist',
          type: 'messages',
          title: `New message from ${patientName}`,
          content: `From **${patientName}**: "${messagePreview}"`,
          relatedId: patientId, // Store patientId for navigation
          relatedType: 'message'
        });
        
        const notifId = await createNotification(
          nutritionistUserId,
          'nutritionist',
          'messages',
          `New message from ${patientName}`,
          `From **${patientName}**: "${messagePreview}"`,
          patientId, // Store patientId instead of messageId for easier navigation
          'message'
        );
        
        console.log('âœ… Notification created successfully with ID:', notifId, 'for user_id:', nutritionistUserId);
        
        // Verify the notification was actually created
        const [verifyNotif] = await db.promise().query(
          `SELECT id, user_id, user_role, type, title FROM notifications WHERE id = ?`,
          [notifId]
        );
        console.log('âœ… Verification - Notification in DB:', verifyNotif[0]);
      } catch (notifError) {
        console.error("âŒ ERROR creating notification:", notifError);
        console.error("âŒ Error stack:", notifError.stack);
        console.error("âŒ Error message:", notifError.message);
        // Don't fail the message send if notification creation fails
      }

      console.log('Message sent successfully, returning response');
      res.status(201).json({ message: rows[0] });
    } catch (error) {
      console.error("Error sending patient message:", error);
      console.error("Error stack:", error.stack);
      console.error("Request body:", req.body);
      console.error("Request params:", req.params);
      res.status(500).json({ 
        error: "Failed to send message",
        details: error.message 
      });
    }
  }
);

// Edit a message (patient)
app.put("/api/patients/:patientId/messages/:messageId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const messageId = Number(req.params.messageId);
  const newMessage = (req.body?.message || "").trim();

  if (!Number.isInteger(patientId) || !Number.isInteger(messageId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  if (!newMessage) {
    return res.status(400).json({ error: "Message text is required" });
  }

  try {
    // Verify the message belongs to this patient
    const [existing] = await db.promise().query(
      `SELECT id, sender_role, attachment_type FROM patient_nutritionist_messages 
       WHERE id = ? AND patient_id = ? AND sender_role = 'patient'`,
      [messageId, patientId]
    );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Message not found or unauthorized" });
    }

    // Only allow editing text messages (not attachments)
    if (existing[0].attachment_type) {
      return res.status(400).json({ error: "Cannot edit messages with attachments" });
    }

    // Update the message
    await db.promise().query(
      `UPDATE patient_nutritionist_messages SET message_text = ?, updated_at = NOW() WHERE id = ?`,
      [newMessage, messageId]
    );

    res.json({ success: true, id: messageId, message_text: newMessage });
  } catch (error) {
    console.error("Error editing patient message:", error);
    res.status(500).json({ error: "Failed to edit message" });
  }
});

// Delete a message (patient)
app.delete("/api/patients/:patientId/messages/:messageId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const messageId = Number(req.params.messageId);

  if (!Number.isInteger(patientId) || !Number.isInteger(messageId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    // Verify the message belongs to this patient
    const [existing] = await db.promise().query(
      `SELECT id FROM patient_nutritionist_messages 
       WHERE id = ? AND patient_id = ? AND sender_role = 'patient'`,
      [messageId, patientId]
    );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Message not found or unauthorized" });
    }

    // Delete the message
    await db.promise().query(
      `DELETE FROM patient_nutritionist_messages WHERE id = ?`,
      [messageId]
    );

    res.json({ success: true });
  } catch (error) {
    console.error("Error deleting patient message:", error);
    res.status(500).json({ error: "Failed to delete message" });
  }
});

// ==========================
// Nutritionist-side Messaging
// ==========================

// Get all patient contacts a nutritionist has messaged with
app.get(
  "/api/nutritionist/:nutritionistId/messages/contacts",
  async (req, res) => {
    const nutritionistId = Number(req.params.nutritionistId);

    if (!Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid nutritionist id" });
    }

    try {
      const { resolvedId, identifiers } =
        await resolveNutritionistIdentifiers(nutritionistId);

      if (!resolvedId || identifiers.length === 0) {
        return res.json([]);
      }

      // Build a simple comma-separated list of numeric IDs for IN (...)
      const idList = identifiers.join(", ");

      const [rows] = await db
        .promise()
        .query(
          `
          SELECT
            u.id AS patient_id,
            u.full_name AS patient_name,
            u.profile_image,
          -- Last message text
          (
            SELECT
              CASE
                WHEN m2.message_text IS NOT NULL AND m2.message_text <> '' THEN m2.message_text
                WHEN m2.attachment_type = 'image' THEN 'Photo'
                WHEN m2.attachment_type = 'file' THEN COALESCE(m2.attachment_name, 'File')
                ELSE ''
              END
            FROM patient_nutritionist_messages m2
            WHERE m2.nutritionist_id IN (${idList})
              AND m2.patient_id = u.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_message,
          -- Last attachment pages (for files)
          (
            SELECT m2.attachment_pages
            FROM patient_nutritionist_messages m2
            WHERE m2.nutritionist_id IN (${idList})
              AND m2.patient_id = u.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_attachment_pages,
          -- Last message type (for icons in UI)
          (
            SELECT
              CASE
                WHEN m2.message_text IS NOT NULL AND m2.message_text <> '' THEN 'text'
                WHEN m2.attachment_type = 'image' THEN 'image'
                WHEN m2.attachment_type = 'file' THEN 'file'
                ELSE NULL
              END
            FROM patient_nutritionist_messages m2
            WHERE m2.nutritionist_id IN (${idList})
              AND m2.patient_id = u.id
            ORDER BY m2.created_at DESC, m2.id DESC
            LIMIT 1
          ) AS last_message_type,
            -- Last message time
            (
              SELECT m2.created_at
              FROM patient_nutritionist_messages m2
              WHERE m2.nutritionist_id IN (${idList})
                AND m2.patient_id = u.id
              ORDER BY m2.created_at DESC, m2.id DESC
              LIMIT 1
            ) AS last_message_at,
            -- Unread count (messages from patient to nutritionist)
            (
              SELECT COUNT(*)
              FROM patient_nutritionist_messages m2
              WHERE m2.nutritionist_id IN (${idList})
                AND m2.patient_id = u.id
                AND m2.sender_role = 'patient'
                AND m2.is_read = 0
            ) AS unread_count
          FROM users u
          WHERE EXISTS (
            SELECT 1
            FROM patient_nutritionist_messages m3
            WHERE m3.nutritionist_id IN (${idList})
              AND m3.patient_id = u.id
          )
          ORDER BY last_message_at DESC
        `
        );

      res.json(rows);
    } catch (error) {
      console.error("Error fetching nutritionist message contacts:", error);
      res.status(500).json({ error: "Failed to fetch message contacts" });
    }
  }
);

// Upload attachment for a nutritionist message
app.post(
  "/api/nutritionist/:nutritionistId/messages/attachments",
  (req, res, next) => {
    uploadChatAttachment.single("file")(req, res, (err) => {
      if (err) {
        console.error("âŒ Chat attachment upload error:", err);
        if (err instanceof multer.MulterError) {
          return res.status(400).json({ error: err.message });
        }
        return res.status(400).json({ error: err.message || "Upload error" });
      }
      next();
    });
  },
  async (req, res) => {
    const nutritionistId = Number(req.params.nutritionistId);

    if (!Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid nutritionist id" });
    }

    if (!req.file) {
      return res.status(400).json({ error: "No file provided" });
    }

    const file = req.file;
    const ext = path.extname(file.originalname).toLowerCase();
    const validExtensions = [".jpg", ".jpeg", ".png", ".gif", ".webp"];
    const validMimeTypes = ["image/jpeg", "image/png", "image/gif", "image/webp"];
    const mime = (file.mimetype || "").toLowerCase();

    const isImage =
      mime.startsWith("image/") ||
      validExtensions.includes(ext) ||
      validMimeTypes.includes(mime);

    // Try to detect PDF page count (be lenient: extension OR name OR mime mentions pdf)
    let attachmentPages = null;
    const nameLower = file.originalname.toLowerCase();
    const isPdf =
      ext === ".pdf" ||
      nameLower.endsWith(".pdf") ||
      mime.includes("pdf");

    console.log("CHAT UPLOAD DEBUG", {
      originalName: file.originalname,
      ext,
      mime,
      isImage,
      isPdf,
    });

    if (!isImage && isPdf) {
      attachmentPages = await getPdfPages(file.path);
    }

    return res.json({
      attachment_type: isImage ? "image" : "file",
      attachment_url: `/uploads/chat_attachments/${file.filename}`,
      attachment_name: file.originalname,
      attachment_size: file.size,
      attachment_mime: file.mimetype,
      attachment_pages: attachmentPages,
    });
  }
);

// Get messages in a nutritionist â†” patient conversation (nutritionist view)
app.get(
  "/api/nutritionist/:nutritionistId/patients/:patientId/messages",
  async (req, res) => {
    const nutritionistId = Number(req.params.nutritionistId);
    const patientId = Number(req.params.patientId);

    if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid identifiers provided" });
    }

    try {
      const { resolvedId } =
        await resolveNutritionistIdentifiers(nutritionistId);

      if (!resolvedId) {
        return res.status(404).json({ error: "Nutritionist not found" });
      }

      // Mark patient â†’ nutritionist messages as read
      await db
        .promise()
        .query(
          `
          UPDATE patient_nutritionist_messages
          SET is_read = 1, read_at = NOW()
          WHERE patient_id = ?
            AND nutritionist_id = ?
            AND sender_role = 'patient'
            AND is_read = 0
        `,
          [patientId, resolvedId]
        );

      const [rows] = await db
        .promise()
        .query(
          `
          SELECT
            id,
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages,
            created_at,
            is_read,
            read_at
          FROM patient_nutritionist_messages
          WHERE patient_id = ? AND nutritionist_id = ?
          ORDER BY created_at ASC, id ASC
        `,
          [patientId, resolvedId]
        );

      res.json({ messages: rows });
    } catch (error) {
      console.error("Error fetching nutritionist conversation messages:", error);
      res.status(500).json({ error: "Failed to fetch messages" });
    }
  }
);

// Send message as a nutritionist to a patient
app.post(
  "/api/nutritionist/:nutritionistId/patients/:patientId/messages",
  async (req, res) => {
    const nutritionistId = Number(req.params.nutritionistId);
    const patientId = Number(req.params.patientId);
    const messageText = (req.body?.message || "").trim();

    if (!Number.isInteger(patientId) || !Number.isInteger(nutritionistId)) {
      return res.status(400).json({ error: "Invalid identifiers provided" });
    }

    const hasAttachment =
      !!req.body.attachment_type ||
      !!req.body.attachment_url ||
      !!req.body.attachment_name;

    if (!messageText && !hasAttachment) {
      return res.status(400).json({ error: "message is required" });
    }

    try {
      const { resolvedId } =
        await resolveNutritionistIdentifiers(nutritionistId);

      if (!resolvedId) {
        return res.status(404).json({ error: "Nutritionist not found" });
      }

      const [result] = await db
        .promise()
        .query(
          `
          INSERT INTO patient_nutritionist_messages (
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages
          )
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `,
          [
            patientId,
            resolvedId,
            "nutritionist",
            messageText,
            req.body.attachment_type || null,
            req.body.attachment_url || null,
            req.body.attachment_name || null,
            req.body.attachment_size || null,
            req.body.attachment_mime || null,
            req.body.attachment_pages || null,
          ]
        );

      const insertedId = result.insertId;
      const [rows] = await db
        .promise()
        .query(
          `
          SELECT
            id,
            patient_id,
            nutritionist_id,
            sender_role,
            message_text,
            attachment_type,
            attachment_url,
            attachment_name,
            attachment_size,
            attachment_mime,
            attachment_pages,
            created_at,
            is_read,
            read_at
          FROM patient_nutritionist_messages
          WHERE id = ?
        `,
          [insertedId]
        );

      if (rows.length === 0) {
        return res.status(500).json({ error: "Failed to load created message" });
      }

      // Create notification for patient
      try {
        const [nutritionistInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ? AND role = 'nutritionist'`,
          [resolvedId]
        );
        const nutritionistName = nutritionistInfo.length > 0 ? nutritionistInfo[0].full_name : 'Your Nutritionist';
        const messagePreview = messageText.length > 50 
          ? messageText.substring(0, 50) + '...' 
          : messageText;
        
        await createNotification(
          patientId,
          'patient',
          'messages',
          `New message from ${nutritionistName}`,
          `**${nutritionistName}**: "${messagePreview}"`,
          resolvedId, // Store nutritionist user ID for navigation
          'message'
        );
      } catch (notifError) {
        console.error("Error creating notification:", notifError);
        // Don't fail the message send if notification creation fails
      }

      res.status(201).json({ message: rows[0] });
    } catch (error) {
      console.error("Error sending nutritionist message:", error);
      res.status(500).json({ error: "Failed to send message" });
    }
  }
);

// Edit a message (nutritionist)
app.put("/api/nutritionist/:nutritionistId/messages/:messageId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const messageId = Number(req.params.messageId);
  const newMessage = (req.body?.message || "").trim();

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(messageId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  if (!newMessage) {
    return res.status(400).json({ error: "Message text is required" });
  }

  try {
    const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);

    if (!resolvedId) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    // Verify the message belongs to this nutritionist
    const [existing] = await db.promise().query(
      `SELECT id, sender_role, attachment_type FROM patient_nutritionist_messages 
       WHERE id = ? AND nutritionist_id = ? AND sender_role = 'nutritionist'`,
      [messageId, resolvedId]
    );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Message not found or unauthorized" });
    }

    // Only allow editing text messages (not attachments)
    if (existing[0].attachment_type) {
      return res.status(400).json({ error: "Cannot edit messages with attachments" });
    }

    // Update the message
    await db.promise().query(
      `UPDATE patient_nutritionist_messages SET message_text = ?, updated_at = NOW() WHERE id = ?`,
      [newMessage, messageId]
    );

    res.json({ success: true, id: messageId, message_text: newMessage });
  } catch (error) {
    console.error("Error editing nutritionist message:", error);
    res.status(500).json({ error: "Failed to edit message" });
  }
});

// Delete a message (nutritionist)
app.delete("/api/nutritionist/:nutritionistId/messages/:messageId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const messageId = Number(req.params.messageId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(messageId)) {
    return res.status(400).json({ error: "Invalid identifiers provided" });
  }

  try {
    const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);

    if (!resolvedId) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    // Verify the message belongs to this nutritionist
    const [existing] = await db.promise().query(
      `SELECT id FROM patient_nutritionist_messages 
       WHERE id = ? AND nutritionist_id = ? AND sender_role = 'nutritionist'`,
      [messageId, resolvedId]
    );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Message not found or unauthorized" });
    }

    // Delete the message
    await db.promise().query(
      `DELETE FROM patient_nutritionist_messages WHERE id = ?`,
      [messageId]
    );

    res.json({ success: true });
  } catch (error) {
    console.error("Error deleting nutritionist message:", error);
    res.status(500).json({ error: "Failed to delete message" });
  }
});

// âœ… Upload recipe image
app.post("/api/patients/:patientId/recipes/image", (req, res, next) => {
  uploadRecipeImage.single('image')(req, res, (err) => {
    if (err) {
      console.error("âŒ Multer error:", err);
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({ error: "File too large. Maximum size is 5MB." });
        }
        return res.status(400).json({ error: `Upload error: ${err.message}` });
      }
      return res.status(400).json({ error: err.message || "File upload error" });
    }
    next();
  });
}, async (req, res) => {
  const patientId = Number(req.params.patientId);
  
  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  if (!req.file) {
    return res.status(400).json({ error: "No image file provided" });
  }

  try {
    // Verify patient exists
    const [patients] = await db
      .promise()
      .query(`SELECT user_id FROM patients WHERE user_id = ? LIMIT 1`, [patientId]);

    if (patients.length === 0) {
      // Delete uploaded file if patient not found
      if (req.file.path) {
        fs.unlinkSync(req.file.path);
      }
      return res.status(404).json({ error: "Patient not found" });
    }

    const filename = req.file.filename;
    // Return full URL for immediate use, but we'll store only filename in DB
    const imageUrl = `${req.protocol}://${req.get('host')}/uploads/recipe_images/${filename}`;

    return res.json({
      success: true,
      imageUrl: imageUrl,
      filename: filename,
      message: "Recipe image uploaded successfully",
    });
  } catch (error) {
    console.error("âŒ Error uploading recipe image:", error);
    // Delete uploaded file on error
    if (req.file && req.file.path) {
      try {
        fs.unlinkSync(req.file.path);
      } catch (unlinkError) {
        console.error("Error deleting file:", unlinkError);
      }
    }
    res.status(500).json({ error: "Failed to upload recipe image" });
  }
});

// ==================== INGREDIENT HELPERS ====================

/**
 * Get or create an ingredient by name
 * Returns the ingredient ID
 */
async function getOrCreateIngredient(name) {
  if (!name || !name.trim()) {
    return null;
  }

  const normalizedName = name.trim().toLowerCase();

  // Try to find existing ingredient
  const [existing] = await db
    .promise()
    .query(`SELECT id FROM ingredients WHERE name = ? LIMIT 1`, [normalizedName]);

  if (existing.length > 0) {
    return existing[0].id;
  }

  // Create new ingredient
  const [result] = await db
    .promise()
    .query(
      `INSERT INTO ingredients (name, created_at, updated_at) VALUES (?, NOW(), NOW())`,
      [normalizedName]
    );

  return result.insertId;
}

// ==================== PATIENT RECIPES ====================

// âœ… Get all recipes for a patient
app.get("/api/patients/:patientId/recipes", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.patient_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.patient_id = ?
        ORDER BY r.created_at DESC
      `,
        [patientId]
      );

    // Get ingredients for each recipe
    const recipesWithIngredients = await Promise.all(
      recipes.map(async (recipe) => {
        const [ingredients] = await db
          .promise()
          .query(
            `
            SELECT 
              ri.id, 
              COALESCE(i.name, ri.name) as name,
              ri.amount, 
              ri.unit, 
              ri.sort_order,
              ri.ingredient_id,
              ri.is_optional
            FROM recipe_ingredients ri
            LEFT JOIN ingredients i ON ri.ingredient_id = i.id
            WHERE ri.recipe_id = ?
            ORDER BY ri.sort_order ASC, ri.id ASC
          `,
            [recipe.id]
          );

        return {
          ...recipe,
          ingredients: ingredients || [],
        };
      })
    );

    return res.json(recipesWithIngredients);
  } catch (error) {
    console.error("Error fetching recipes:", error);
    res.status(500).json({ error: "Failed to fetch recipes" });
  }
});

// âœ… Get a single recipe by ID
app.get("/api/patients/:patientId/recipes/:recipeId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(patientId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.patient_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.id = ? AND r.patient_id = ?
        LIMIT 1
      `,
        [recipeId, patientId]
      );

    if (recipes.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    const recipe = recipes[0];

    // Get ingredients for the recipe
    const [ingredients] = await db
      .promise()
      .query(
        `
        SELECT 
          ri.id, 
          COALESCE(i.name, ri.name) as name,
          ri.amount, 
          ri.unit, 
          ri.sort_order,
          ri.ingredient_id,
          ri.is_optional
        FROM recipe_ingredients ri
        LEFT JOIN ingredients i ON ri.ingredient_id = i.id
        WHERE ri.recipe_id = ?
        ORDER BY ri.sort_order ASC, ri.id ASC
      `,
        [recipeId]
      );

    return res.json({
      ...recipe,
      ingredients: ingredients || [],
    });
  } catch (error) {
    console.error("Error fetching recipe:", error);
    res.status(500).json({ error: "Failed to fetch recipe" });
  }
});

// âœ… Create a recipe for a patient
app.post("/api/patients/:patientId/recipes", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const {
    title,
    photoUrl,
    mealType,
    prepTimeMinutes,
    servings,
    instructions,
    calories,
    protein,
    carbs,
    fat,
    ingredients,
  } = req.body || {};

  if (!title || typeof title !== "string" || !title.trim()) {
    return res.status(400).json({ error: "Recipe title is required" });
  }

  const connection = await db.promise().getConnection();
  
  try {
    await connection.beginTransaction();

    const [recipeResult] = await connection.query(
      `
        INSERT INTO recipes (
          patient_id,
          title,
          meal_type,
          photo_url,
          prep_time_minutes,
          servings,
          instructions,
          calories_kcal,
          protein_g,
          carbs_g,
          fat_g,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
      `,
      [
        patientId,
        title.trim(),
        mealType || null,
        photoUrl || null,
        prepTimeMinutes ?? null,
        servings ?? null,
        instructions || null,
        calories ?? null,
        protein ?? null,
        carbs ?? null,
        fat ?? null,
      ]
    );

    const recipeId = recipeResult.insertId;

    if (Array.isArray(ingredients) && ingredients.length > 0) {
      const values = [];
      for (let index = 0; index < ingredients.length; index++) {
        const ing = ingredients[index];
        if (!ing || !ing.name) {
          continue;
        }

        const ingredientName = String(ing.name).trim();
        const isOptional = ing.is_optional === true || ing.is_optional === 1;
        const ingredientId = await getOrCreateIngredient(ingredientName);

        if (ingredientId) {
          values.push([
            recipeId,
            ingredientId,
            ingredientName, // Keep name for backward compatibility
            ing.amount != null ? String(ing.amount) : null,
            ing.unit != null ? String(ing.unit) : null,
            index,
            isOptional ? 1 : 0,
          ]);
        }
      }

      if (values.length > 0) {
        await connection.query(
          `
            INSERT INTO recipe_ingredients (
              recipe_id,
              ingredient_id,
              name,
              amount,
              unit,
              sort_order,
              is_optional
            )
            VALUES ?
          `,
          [values]
        );
      }
    }

    await connection.commit();

    res.json({
      success: true,
      recipe: {
        id: recipeId,
        patient_id: patientId,
        title: title.trim(),
        meal_type: mealType || null,
        photo_url: photoUrl || null,
        prep_time_minutes: prepTimeMinutes ?? null,
        servings: servings ?? null,
        instructions: instructions || null,
        calories_kcal: calories ?? null,
        protein_g: protein ?? null,
        carbs_g: carbs ?? null,
        fat_g: fat ?? null,
      },
    });
  } catch (error) {
    await connection.rollback();
    console.error("Error creating recipe:", error);
    res.status(500).json({ error: "Failed to create recipe" });
  } finally {
    connection.release();
  }
});

// âœ… Update a recipe for a patient
app.put("/api/patients/:patientId/recipes/:recipeId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(patientId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const {
    title,
    photoUrl,
    mealType,
    prepTimeMinutes,
    servings,
    instructions,
    calories,
    protein,
    carbs,
    fat,
    ingredients,
  } = req.body || {};

  if (!title || typeof title !== "string" || !title.trim()) {
    return res.status(400).json({ error: "Recipe title is required" });
  }

  // Get a connection for transaction (declare outside try for catch access)
  let connection;
  try {
    // Verify recipe belongs to patient
    const [existing] = await db
      .promise()
      .query(
        `
        SELECT id FROM recipes
        WHERE id = ? AND patient_id = ?
        LIMIT 1
      `,
        [recipeId, patientId]
      );

    if (existing.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    // Get a connection for transaction
    connection = await db.promise().getConnection();

    // Begin transaction
    await connection.beginTransaction();

    // Update recipe
    await connection.query(
      `
        UPDATE recipes SET
          title = ?,
          meal_type = ?,
          photo_url = ?,
          prep_time_minutes = ?,
          servings = ?,
          instructions = ?,
          calories_kcal = ?,
          protein_g = ?,
          carbs_g = ?,
          fat_g = ?,
          updated_at = NOW()
        WHERE id = ? AND patient_id = ?
      `,
      [
        title.trim(),
        mealType || null,
        photoUrl || null,
        prepTimeMinutes ?? null,
        servings ?? null,
        instructions || null,
        calories ?? null,
        protein ?? null,
        carbs ?? null,
        fat ?? null,
        recipeId,
        patientId,
      ]
    );

    // Delete existing ingredients
    await connection.query(`DELETE FROM recipe_ingredients WHERE recipe_id = ?`, [recipeId]);

    // Insert new ingredients
    if (Array.isArray(ingredients) && ingredients.length > 0) {
      const values = [];
      for (let index = 0; index < ingredients.length; index++) {
        const ing = ingredients[index];
        if (!ing || !ing.name) {
          continue;
        }

        const ingredientName = String(ing.name).trim();
        const ingredientId = await getOrCreateIngredient(ingredientName);

        if (ingredientId) {
          values.push([
            recipeId,
            ingredientId,
            ingredientName, // Keep name for backward compatibility
            ing.amount != null ? String(ing.amount) : null,
            ing.unit != null ? String(ing.unit) : null,
            index,
          ]);
        }
      }

      if (values.length > 0) {
        await connection.query(
          `
            INSERT INTO recipe_ingredients (
              recipe_id,
              ingredient_id,
              name,
              amount,
              unit,
              sort_order
            )
            VALUES ?
          `,
          [values]
        );
      }
    }

    await connection.commit();
    connection.release(); // Release connection back to pool

    // Fetch updated recipe
    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.patient_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.id = ? AND r.patient_id = ?
        LIMIT 1
      `,
        [recipeId, patientId]
      );

    const recipe = recipes[0];

    // Get ingredients
    const [ingredientsList] = await db
      .promise()
      .query(
        `
        SELECT 
          ri.id, 
          COALESCE(i.name, ri.name) as name,
          ri.amount, 
          ri.unit, 
          ri.sort_order,
          ri.ingredient_id,
          ri.is_optional
        FROM recipe_ingredients ri
        LEFT JOIN ingredients i ON ri.ingredient_id = i.id
        WHERE ri.recipe_id = ?
        ORDER BY ri.sort_order ASC, ri.id ASC
      `,
        [recipeId]
      );

    return res.json({
      success: true,
      recipe: {
        ...recipe,
        ingredients: ingredientsList || [],
      },
    });
  } catch (error) {
    // Rollback and release connection if it exists
    if (connection) {
      try {
        await connection.rollback();
        connection.release();
      } catch (_) {}
    }
    console.error("Error updating recipe:", error);
    res.status(500).json({ error: "Failed to update recipe" });
  }
});

// âœ… Delete a recipe for a patient
app.delete("/api/patients/:patientId/recipes/:recipeId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(patientId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    // First verify the recipe belongs to the patient
    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT id FROM recipes
        WHERE id = ? AND patient_id = ?
        LIMIT 1
      `,
        [recipeId, patientId]
      );

    if (recipes.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    // Delete the recipe (ingredients will be deleted via CASCADE)
    await db.promise().query(
      `
      DELETE FROM recipes
      WHERE id = ? AND patient_id = ?
    `,
      [recipeId, patientId]
    );

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting recipe:", error);
    res.status(500).json({ error: "Failed to delete recipe" });
  }
});

// ==================== NUTRITIONIST RECIPES ====================
// NOTE: Nutritionist recipe endpoints have been removed.
// Nutritionists now create meal plan templates instead of recipes.
// Patients handle recipe preparation independently.

// âœ… Upload nutritional resource image
app.post("/api/nutritionist/:nutritionistId/nutritional-resources/image", (req, res, next) => {
  uploadNutritionistRecipeImage.single('image')(req, res, (err) => {
    if (err) {
      console.error("âŒ Multer error:", err);
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({ error: "File too large. Maximum size is 5MB." });
        }
        return res.status(400).json({ error: `Upload error: ${err.message}` });
      }
      return res.status(400).json({ error: err.message || "File upload error" });
    }
    next();
  });
}, async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  
  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist id" });
  }

  if (!req.file) {
    return res.status(400).json({ error: "No image file provided" });
  }

  try {
    // Verify nutritionist exists - check nutritionists table first
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        // Found user with nutritionist role, now find the nutritionist record by email
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      // Delete uploaded file if nutritionist not found
      if (req.file.path) {
        fs.unlinkSync(req.file.path);
      }
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    // Use the actual nutritionist ID from the nutritionists table
    const actualNutritionistId = nutritionists[0].id;

    const filename = req.file.filename;
    const imageUrl = `${req.protocol}://${req.get('host')}/uploads/recipe_images/${filename}`;

    return res.json({
      success: true,
      imageUrl: imageUrl,
      filename: filename,
      message: "Nutritional resource image uploaded successfully",
    });
  } catch (error) {
    console.error("âŒ Error uploading nutritional resource image:", error);
    if (req.file && req.file.path) {
      try {
        fs.unlinkSync(req.file.path);
      } catch (unlinkError) {
        console.error("Error deleting file:", unlinkError);
      }
    }
    res.status(500).json({ error: "Failed to upload nutritional resource image" });
  }
});

// NOTE: All nutritionist recipe endpoints have been removed.
// Nutritionists now create meal plan templates instead of recipes.
// The following endpoints were removed:
// - POST /api/nutritionist/:nutritionistId/recipes
// - GET /api/nutritionist/:nutritionistId/recipes/:recipeId
// - GET /api/nutritionist/:nutritionistId/recipes
// - PUT /api/nutritionist/:nutritionistId/recipes/:recipeId
// - DELETE /api/nutritionist/:nutritionistId/recipes/:recipeId
// - POST /api/nutritionist/:nutritionistId/recipes/:recipeId/assign-to-patient/:patientId

// Removed endpoint placeholder (was: app.post("/api/nutritionist/:nutritionistId/recipes", async (req, res) => {
/*
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist id" });
  }

  const {
    title,
    photoUrl,
    mealType,
    prepTimeMinutes,
    servings,
    instructions,
    calories,
    protein,
    carbs,
    fat,
    ingredients,
  } = req.body || {};

  if (!title || typeof title !== "string" || !title.trim()) {
    return res.status(400).json({ error: "Recipe title is required" });
  }

  try {
    // Verify nutritionist exists and get actual nutritionist ID
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        // Found user with nutritionist role, now find the nutritionist record by email
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    // Use the actual nutritionist ID from the nutritionists table
    const actualNutritionistId = nutritionists[0].id;

    // Get a connection for transaction
    const connection = await db.promise().getConnection();
    
    try {
      await connection.beginTransaction();

      const [recipeResult] = await connection.query(
        `
          INSERT INTO recipes (
            nutritionist_id,
            patient_id,
            title,
            meal_type,
            photo_url,
            prep_time_minutes,
            servings,
            instructions,
            calories_kcal,
            protein_g,
            carbs_g,
            fat_g,
            created_at,
            updated_at
          )
          VALUES (?, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
        `,
        [
          actualNutritionistId,
          title.trim(),
          mealType || null,
          photoUrl || null,
          prepTimeMinutes ?? null,
          servings ?? null,
          instructions || null,
          calories ?? null,
          protein ?? null,
          carbs ?? null,
          fat ?? null,
        ]
      );

      const recipeId = recipeResult.insertId;

      if (Array.isArray(ingredients) && ingredients.length > 0) {
        const values = [];
        for (let index = 0; index < ingredients.length; index++) {
          const ing = ingredients[index];
          if (!ing || !ing.name) {
            continue;
          }

          const ingredientName = String(ing.name).trim();
          const ingredientId = await getOrCreateIngredient(ingredientName);

          if (ingredientId) {
            values.push([
              recipeId,
              ingredientId,
              ingredientName, // Keep name for backward compatibility
              ing.amount != null ? String(ing.amount) : null,
              ing.unit != null ? String(ing.unit) : null,
              index,
            ]);
          }
        }

        if (values.length > 0) {
          await connection.query(
            `
              INSERT INTO recipe_ingredients (
                recipe_id,
                ingredient_id,
                name,
                amount,
                unit,
                sort_order
              )
              VALUES ?
            `,
            [values]
          );
        }
      }

      await connection.commit();
      connection.release();

      res.json({
        success: true,
        recipe: {
          id: recipeId,
          nutritionist_id: nutritionistId,
          patient_id: null,
          title: title.trim(),
          meal_type: null,
          photo_url: photoUrl || null,
          prep_time_minutes: prepTimeMinutes ?? null,
          servings: servings ?? null,
          instructions: instructions || null,
          calories_kcal: calories ?? null,
          protein_g: protein ?? null,
          carbs_g: carbs ?? null,
          fat_g: fat ?? null,
        },
      });
    } catch (error) {
      await connection.rollback();
      connection.release();
      throw error;
    }
  } catch (error) {
    console.error("Error creating recipe:", error);
    res.status(500).json({ error: "Failed to create recipe" });
  }
});
*/

// âœ… Get a single nutritionist recipe by ID
app.get("/api/nutritionist/:nutritionistId/recipes/:recipeId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    // Verify nutritionist exists and get actual nutritionist ID
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;

    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.nutritionist_id,
          r.patient_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.id = ? AND r.nutritionist_id = ? AND r.patient_id IS NULL
        LIMIT 1
      `,
        [recipeId, actualNutritionistId]
      );

    if (recipes.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    const recipe = recipes[0];

    // Get ingredients for the recipe
    const [ingredients] = await db
      .promise()
      .query(
        `
        SELECT 
          ri.id, 
          COALESCE(i.name, ri.name) as name,
          ri.amount, 
          ri.unit, 
          ri.sort_order,
          ri.ingredient_id,
          ri.is_optional
        FROM recipe_ingredients ri
        LEFT JOIN ingredients i ON ri.ingredient_id = i.id
        WHERE ri.recipe_id = ?
        ORDER BY ri.sort_order ASC, ri.id ASC
      `,
        [recipeId]
      );

    return res.json({
      ...recipe,
      ingredients: ingredients || [],
    });
  } catch (error) {
    console.error("Error fetching nutritionist recipe:", error);
    res.status(500).json({ error: "Failed to fetch recipe" });
  }
});

// âœ… Get all recipes for a nutritionist
app.get("/api/nutritionist/:nutritionistId/recipes", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist id" });
  }

  try {
    // Verify nutritionist exists and get actual nutritionist ID
    let [nutritionists] = await db
      .promise()
      .query(`SELECT id FROM nutritionists WHERE id = ? LIMIT 1`, [nutritionistId]);

    // If not found in nutritionists table, check if it's a user ID and find corresponding nutritionist
    if (nutritionists.length === 0) {
      const [users] = await db
        .promise()
        .query(`SELECT email FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`, [nutritionistId]);
      
      if (users.length > 0) {
        const userEmail = users[0].email;
        [nutritionists] = await db
          .promise()
          .query(`SELECT id FROM nutritionists WHERE email = ? LIMIT 1`, [userEmail]);
      }
    }

    if (nutritionists.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const actualNutritionistId = nutritionists[0].id;

    const [recipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.nutritionist_id,
          r.patient_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.nutritionist_id = ? AND r.patient_id IS NULL
        ORDER BY r.created_at DESC
      `,
        [actualNutritionistId]
      );

    // Get ingredients for each recipe
    const recipesWithIngredients = await Promise.all(
      recipes.map(async (recipe) => {
        const [ingredients] = await db
          .promise()
          .query(
            `
            SELECT 
              ri.id, 
              COALESCE(i.name, ri.name) as name,
              ri.amount, 
              ri.unit, 
              ri.sort_order,
              ri.ingredient_id,
              ri.is_optional
            FROM recipe_ingredients ri
            LEFT JOIN ingredients i ON ri.ingredient_id = i.id
            WHERE ri.recipe_id = ?
            ORDER BY ri.sort_order ASC, ri.id ASC
          `,
            [recipe.id]
          );

        return {
          ...recipe,
          ingredients: ingredients || [],
        };
      })
    );

    return res.json(recipesWithIngredients);
  } catch (error) {
    console.error("Error fetching nutritionist recipes:", error);
    res.status(500).json({ error: "Failed to fetch recipes" });
  }
});

// âœ… Update a recipe for a nutritionist
app.put("/api/nutritionist/:nutritionistId/recipes/:recipeId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const { nutritionist_id } = await resolveNutritionistIdentifiers(nutritionistId);

    // Verify ownership
    const [existing] = await db
      .promise()
      .query(`SELECT id FROM recipes WHERE id = ? AND nutritionist_id = ? LIMIT 1`, [recipeId, nutritionist_id]);

    if (existing.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    const {
      title,
      photoUrl,
      mealType,
      prepTimeMinutes,
      servings,
      instructions,
      calories,
      protein,
      carbs,
      fat,
      ingredients,
    } = req.body;

    // Update recipe
    await db.promise().query(
      `UPDATE recipes SET
        title = ?,
        photo_url = ?,
        meal_type = ?,
        prep_time_minutes = ?,
        servings = ?,
        instructions = ?
      WHERE id = ?`,
      [title, photoUrl || null, mealType || null, prepTimeMinutes || null, servings || null, instructions || null, recipeId]
    );

    // Update or insert nutrition
    await db.promise().query(`DELETE FROM recipe_nutrition WHERE recipe_id = ?`, [recipeId]);
    if (calories || protein || carbs || fat) {
      await db.promise().query(
        `INSERT INTO recipe_nutrition (recipe_id, calories, protein, carbs, fat) VALUES (?, ?, ?, ?, ?)`,
        [recipeId, calories || null, protein || null, carbs || null, fat || null]
      );
    }

    // Update ingredients
    await db.promise().query(`DELETE FROM recipe_ingredients WHERE recipe_id = ?`, [recipeId]);
    if (Array.isArray(ingredients) && ingredients.length > 0) {
      for (const ing of ingredients) {
        await db.promise().query(
          `INSERT INTO recipe_ingredients (recipe_id, name, amount, unit, is_optional) VALUES (?, ?, ?, ?, ?)`,
          [recipeId, ing.name, ing.amount || null, ing.unit || null, ing.is_optional || false]
        );
      }
    }

    // Fetch updated recipe
    const [recipes] = await db.promise().query(
      `SELECT r.*, rn.calories, rn.protein, rn.carbs, rn.fat
       FROM recipes r
       LEFT JOIN recipe_nutrition rn ON rn.recipe_id = r.id
       WHERE r.id = ?`,
      [recipeId]
    );

    const [recipeIngredients] = await db.promise().query(
      `SELECT * FROM recipe_ingredients WHERE recipe_id = ?`,
      [recipeId]
    );

    const recipe = recipes[0];
    recipe.nutrition = {
      calories: recipe.calories,
      protein: recipe.protein,
      carbs: recipe.carbs,
      fat: recipe.fat,
    };
    recipe.ingredients = recipeIngredients;

    res.status(200).json({ recipe });
  } catch (error) {
    console.error("Error updating nutritionist recipe:", error);
    res.status(500).json({ error: "Failed to update recipe" });
  }
});

// âœ… Delete a recipe for a nutritionist
app.delete("/api/nutritionist/:nutritionistId/recipes/:recipeId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const recipeId = Number(req.params.recipeId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(recipeId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    // Resolve nutritionist ID (handles both old and new ID structure)
    const { resolvedId } = await resolveNutritionistIdentifiers(nutritionistId);
    
    if (!resolvedId) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    // Verify the recipe belongs to the nutritionist
    const [recipes] = await db
      .promise()
      .query(
        `SELECT id FROM recipes WHERE id = ? AND nutritionist_id = ? LIMIT 1`,
        [recipeId, resolvedId]
      );

    if (recipes.length === 0) {
      return res.status(404).json({ error: "Recipe not found" });
    }

    // Delete the recipe (ingredients will be deleted via CASCADE)
    await db.promise().query(
      `DELETE FROM recipes WHERE id = ? AND nutritionist_id = ?`,
      [recipeId, resolvedId]
    );

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting nutritionist recipe:", error);
    res.status(500).json({ error: "Failed to delete recipe" });
  }
});

// âœ… Assign/Copy nutritionist recipe to a patient
app.post("/api/nutritionist/:nutritionistId/recipes/:recipeId/assign-to-patient/:patientId", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);
  const recipeId = Number(req.params.recipeId);
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(nutritionistId) || !Number.isInteger(recipeId) || !Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  // Get a connection for transaction (declare outside try for catch access)
  let connection;
  try {
    // Verify nutritionist owns the recipe
    const [nutritionistRecipes] = await db
      .promise()
      .query(
        `
        SELECT 
          id, title, meal_type, photo_url, prep_time_minutes, servings,
          instructions, calories_kcal, protein_g, carbs_g, fat_g
        FROM recipes
        WHERE id = ? AND nutritionist_id = ? AND patient_id IS NULL
        LIMIT 1
      `,
        [recipeId, nutritionistId]
      );

    if (nutritionistRecipes.length === 0) {
      return res.status(404).json({ error: "Recipe not found or not owned by nutritionist" });
    }

    // Verify patient exists
    const [patients] = await db
      .promise()
      .query(`SELECT user_id FROM patients WHERE user_id = ? LIMIT 1`, [patientId]);

    if (patients.length === 0) {
      return res.status(404).json({ error: "Patient not found" });
    }

    // Get a connection for transaction
    connection = await db.promise().getConnection();

    // Begin transaction
    await connection.beginTransaction();

    const recipe = nutritionistRecipes[0];

    // Create a copy of the recipe for the patient
    const [newRecipeResult] = await connection.query(
      `
        INSERT INTO recipes (
          patient_id,
          nutritionist_id,
          title,
          meal_type,
          photo_url,
          prep_time_minutes,
          servings,
          instructions,
          calories_kcal,
          protein_g,
          carbs_g,
          fat_g,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
      `,
      [
        patientId,
        nutritionistId, // Keep reference to original creator
        recipe.title,
        recipe.meal_type,
        recipe.photo_url,
        recipe.prep_time_minutes,
        recipe.servings,
        recipe.instructions,
        recipe.calories_kcal,
        recipe.protein_g,
        recipe.carbs_g,
        recipe.fat_g,
      ]
    );

    const newRecipeId = newRecipeResult.insertId;

    // Copy ingredients
    const [ingredients] = await connection.query(
      `
        SELECT 
          ri.ingredient_id,
          COALESCE(i.name, ri.name) as name,
          ri.amount, 
          ri.unit, 
          ri.sort_order
        FROM recipe_ingredients ri
        LEFT JOIN ingredients i ON ri.ingredient_id = i.id
        WHERE ri.recipe_id = ?
        ORDER BY ri.sort_order ASC, ri.id ASC
      `,
      [recipeId]
    );

    if (ingredients.length > 0) {
      const values = ingredients.map((ing, index) => [
        newRecipeId,
        ing.ingredient_id, // Use ingredient_id if available
        ing.name, // Keep name for backward compatibility
        ing.amount,
        ing.unit,
        ing.sort_order ?? index,
      ]);

      await connection.query(
        `
          INSERT INTO recipe_ingredients (
            recipe_id,
            ingredient_id,
            name,
            amount,
            unit,
            sort_order
          )
          VALUES ?
        `,
        [values]
      );
    }

    await connection.commit();
    connection.release(); // Release connection back to pool

    // Fetch the new recipe with ingredients
    const [newRecipes] = await db
      .promise()
      .query(
        `
        SELECT 
          r.id,
          r.patient_id,
          r.nutritionist_id,
          r.title,
          r.meal_type,
          r.photo_url,
          r.prep_time_minutes,
          r.servings,
          r.instructions,
          r.calories_kcal,
          r.protein_g,
          r.carbs_g,
          r.fat_g,
          r.created_at,
          r.updated_at
        FROM recipes r
        WHERE r.id = ?
        LIMIT 1
      `,
        [newRecipeId]
      );

    const [newIngredients] = await db
      .promise()
      .query(
        `
        SELECT id, name, amount, unit, sort_order
        FROM recipe_ingredients
        WHERE recipe_id = ?
        ORDER BY sort_order ASC, id ASC
      `,
        [newRecipeId]
      );

    res.json({
      success: true,
      message: "Recipe assigned to patient successfully",
      recipe: {
        ...newRecipes[0],
        ingredients: newIngredients || [],
      },
    });
  } catch (error) {
    // Rollback and release connection if it exists
    if (connection) {
      try {
        await connection.rollback();
        connection.release();
      } catch (_) {}
    }
    console.error("Error assigning recipe to patient:", error);
    res.status(500).json({ error: "Failed to assign recipe to patient" });
  }
});

// ========== Nutritional Resources Endpoints ==========

// âœ… Get all nutritional resources (with optional filters)
app.get("/api/nutritional-resources", async (req, res) => {
  try {
    const { category, isActive } = req.query;
    
    let query = `
      SELECT 
        id,
        title,
        type,
        description,
        description_delta as descriptionDelta,
        content,
        content_delta as contentDelta,
        category,
        image_url as imageUrl,
        sets_reps as setsReps,
        video_url as videoUrl,
        is_active as isActive,
        created_at as createdAt,
        updated_at as updatedAt
      FROM nutritional_resources
      WHERE 1=1
    `;
    const params = [];

    if (category) {
      query += ` AND category = ?`;
      params.push(category);
    }

    if (isActive !== undefined) {
      query += ` AND is_active = ?`;
      params.push(isActive === '1' || isActive === 'true' ? 1 : 0);
    }

    query += ` ORDER BY created_at DESC`;

    const [resources] = await db.promise().query(query, params);

    return res.json(resources);
  } catch (error) {
    console.error("Error fetching nutritional resources:", error);
    res.status(500).json({ error: "Failed to fetch nutritional resources" });
  }
});

// âœ… Get a single nutritional resource by ID
app.get("/api/nutritional-resources/:resourceId", async (req, res) => {
  const resourceId = Number(req.params.resourceId);

  if (!Number.isInteger(resourceId)) {
    return res.status(400).json({ error: "Invalid resource ID" });
  }

      try {
        const [resources] = await db
          .promise()
          .query(
            `
        SELECT 
          id,
          title,
          type,
          description,
          description_delta as descriptionDelta,
          content,
          content_delta as contentDelta,
          category,
          image_url as imageUrl,
          sets_reps as setsReps,
          video_url as videoUrl,
          is_active as isActive,
          created_at as createdAt,
          updated_at as updatedAt
        FROM nutritional_resources
        WHERE id = ?
      `,
            [resourceId]
          );

    if (resources.length === 0) {
      return res.status(404).json({ error: "Resource not found" });
    }

    return res.json({ resource: resources[0] });
  } catch (error) {
    console.error("Error fetching nutritional resource:", error);
    res.status(500).json({ error: "Failed to fetch nutritional resource" });
  }
});

// âœ… Create a new nutritional resource
app.post("/api/nutritional-resources", async (req, res) => {
  const {
    nutritionistId,
    title,
    type,
    description,
    descriptionDelta,
    content,
    contentDelta,
    category,
    imageUrl,
    setsReps,
    videoUrl,
    isActive,
  } = req.body || {};

  if (!title || typeof title !== "string" || !title.trim()) {
    return res.status(400).json({ error: "Title is required" });
  }

  if (!type || !['article', 'tip', 'infographic', 'guide', 'reference', 'exercise'].includes(type)) {
    return res.status(400).json({ error: "Valid type is required" });
  }

  // Validate category based on type
  const educationCategories = ['Diet', 'Monitoring', 'Lifestyle', 'Medical', 'Cultural'];
  const exerciseCategories = ['Upper Body', 'Lower Body', 'Core', 'Cardio', 'Flexibility', 'Balance', 'Full Body'];
  const validCategories = type === 'exercise' ? exerciseCategories : educationCategories;
  
  if (!category || !validCategories.includes(category)) {
    return res.status(400).json({ error: "Valid category is required" });
  }

  if (!description && !content) {
    return res.status(400).json({ error: "Description or content is required" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO nutritional_resources (
          title,
          type,
          description,
          description_delta,
          content,
          content_delta,
          category,
          image_url,
          sets_reps,
          video_url,
          is_active
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `,
        [
          title.trim(),
          type,
          description?.trim() || null,
          descriptionDelta?.trim() || null,
          content?.trim() || null,
          contentDelta?.trim() || null,
          category,
          imageUrl?.trim() || null,
          setsReps?.trim() || null,
          videoUrl?.trim() || null,
          isActive !== undefined ? (isActive ? 1 : 0) : 1,
        ]
      );

    const resourceId = result.insertId;

    // Fetch the created resource
    const [resources] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          title,
          type,
          description,
          description_delta as descriptionDelta,
          content,
          content_delta as contentDelta,
          category,
          image_url as imageUrl,
          sets_reps as setsReps,
          video_url as videoUrl,
          is_active as isActive,
          created_at as createdAt,
          updated_at as updatedAt
        FROM nutritional_resources
        WHERE id = ?
      `,
        [resourceId]
      );

    // Create notifications for all patients assigned to this nutritionist
    try {
      // Get nutritionist user ID
      const [nutritionistRows] = await db.promise().query(
        `SELECT id, email FROM nutritionists WHERE id = ? LIMIT 1`,
        [nutritionistId]
      );
      
      if (nutritionistRows.length > 0) {
        const [userRows] = await db.promise().query(
          `SELECT id, full_name FROM users WHERE email = ? AND role = 'nutritionist' LIMIT 1`,
          [nutritionistRows[0].email]
        );
        
        if (userRows.length > 0) {
          const nutritionistUserId = userRows[0].id;
          const nutritionistName = userRows[0].full_name || 'Your Nutritionist';
          
          // Get all patients assigned to this nutritionist
          const [patientRows] = await db.promise().query(
            `SELECT user_id FROM patients WHERE selected_nutritionist_id = ?`,
            [nutritionistId]
          );
          
          // Determine notification type and title based on resource type
          let notificationType = 'note';
          let notificationTitle = 'New Educational Resource';
          
          if (type === 'exercise' || type === 'reference') {
            notificationType = type === 'exercise' ? 'task' : 'note';
            notificationTitle = type === 'exercise' ? 'New Exercise Recommendation' : 'New Reference Material';
          } else {
            notificationTitle = 'New Educational Resource';
          }
          
          // Create notification for each assigned patient
          for (const patientRow of patientRows) {
            try {
              await createNotification(
                patientRow.user_id,
                'patient',
                notificationType,
                notificationTitle,
                `**${nutritionistName}** has shared: **${title}**`,
                resourceId,
                'nutritional_resource'
              );
            } catch (notifError) {
              console.error(`Error creating notification for patient ${patientRow.user_id}:`, notifError);
              // Continue with other patients even if one fails
            }
          }
        }
      }
    } catch (notifError) {
      console.error("Error creating notifications for nutritional resource:", notifError);
      // Don't fail the resource creation if notification creation fails
    }

    return res.status(201).json({ resource: resources[0] });
  } catch (error) {
    console.error("Error creating nutritional resource:", error);
    res.status(500).json({ error: "Failed to create nutritional resource" });
  }
});

// âœ… Update a nutritional resource
app.put("/api/nutritional-resources/:resourceId", async (req, res) => {
  const resourceId = Number(req.params.resourceId);

  if (!Number.isInteger(resourceId)) {
    return res.status(400).json({ error: "Invalid resource ID" });
  }

  const {
    title,
    type,
    description,
    descriptionDelta,
    content,
    contentDelta,
    category,
    imageUrl,
    setsReps,
    videoUrl,
    isActive,
  } = req.body || {};

  try {
    // Check if resource exists
    const [existing] = await db
      .promise()
      .query(`SELECT id FROM nutritional_resources WHERE id = ?`, [resourceId]);

    if (existing.length === 0) {
      return res.status(404).json({ error: "Resource not found" });
    }

    // Build update query dynamically
    const updates = [];
    const params = [];

    if (title !== undefined) {
      if (typeof title !== "string" || !title.trim()) {
        return res.status(400).json({ error: "Title must be a non-empty string" });
      }
      updates.push("title = ?");
      params.push(title.trim());
    }

    if (type !== undefined) {
      if (!['article', 'tip', 'infographic', 'guide', 'reference', 'exercise'].includes(type)) {
        return res.status(400).json({ error: "Invalid type" });
      }
      updates.push("type = ?");
      params.push(type);
    }

    if (description !== undefined) {
      updates.push("description = ?");
      params.push(description?.trim() || null);
    }

    if (descriptionDelta !== undefined) {
      updates.push("description_delta = ?");
      params.push(descriptionDelta?.trim() || null);
    }

    if (content !== undefined) {
      updates.push("content = ?");
      params.push(content?.trim() || null);
    }

    if (contentDelta !== undefined) {
      updates.push("content_delta = ?");
      params.push(contentDelta?.trim() || null);
    }

    if (category !== undefined) {
      // To validate category, we need to know the type
      // If type is being updated, use the new type; otherwise fetch current type
      let currentType = type;
      if (!currentType) {
        const [resource] = await db
          .promise()
          .query(`SELECT type FROM nutritional_resources WHERE id = ?`, [resourceId]);
        currentType = resource[0]?.type;
      }
      
      const educationCategories = ['Diet', 'Monitoring', 'Lifestyle', 'Medical', 'Cultural'];
      const exerciseCategories = ['Upper Body', 'Lower Body', 'Core', 'Cardio', 'Flexibility', 'Balance', 'Full Body'];
      const validCategories = currentType === 'exercise' ? exerciseCategories : educationCategories;
      
      if (!validCategories.includes(category)) {
        return res.status(400).json({ error: "Invalid category" });
      }
      updates.push("category = ?");
      params.push(category);
    }

    if (imageUrl !== undefined) {
      updates.push("image_url = ?");
      params.push(imageUrl?.trim() || null);
    }

    if (setsReps !== undefined) {
      updates.push("sets_reps = ?");
      params.push(setsReps?.trim() || null);
    }

    if (videoUrl !== undefined) {
      updates.push("video_url = ?");
      params.push(videoUrl?.trim() || null);
    }

    if (isActive !== undefined) {
      updates.push("is_active = ?");
      params.push(isActive ? 1 : 0);
    }

    if (updates.length === 0) {
      return res.status(400).json({ error: "No fields to update" });
    }

    params.push(resourceId);

    await db
      .promise()
      .query(
        `UPDATE nutritional_resources SET ${updates.join(", ")} WHERE id = ?`,
        params
      );

    // Fetch the updated resource
    const [resources] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          title,
          type,
          description,
          description_delta as descriptionDelta,
          content,
          content_delta as contentDelta,
          category,
          image_url as imageUrl,
          sets_reps as setsReps,
          video_url as videoUrl,
          is_active as isActive,
          created_at as createdAt,
          updated_at as updatedAt
        FROM nutritional_resources
        WHERE id = ?
      `,
        [resourceId]
      );

    return res.json({ resource: resources[0] });
  } catch (error) {
    console.error("Error updating nutritional resource:", error);
    res.status(500).json({ error: "Failed to update nutritional resource" });
  }
});

// âœ… Delete a nutritional resource
app.delete("/api/nutritional-resources/:resourceId", async (req, res) => {
  const resourceId = Number(req.params.resourceId);

  if (!Number.isInteger(resourceId)) {
    return res.status(400).json({ error: "Invalid resource ID" });
  }

  try {
    // Check if resource exists
    const [existing] = await db
      .promise()
      .query(`SELECT id FROM nutritional_resources WHERE id = ?`, [resourceId]);

    if (existing.length === 0) {
      return res.status(404).json({ error: "Resource not found" });
    }

    // Delete the resource (CASCADE will handle shared_nutritional_resources)
    await db
      .promise()
      .query(`DELETE FROM nutritional_resources WHERE id = ?`, [resourceId]);

    return res.status(204).send();
  } catch (error) {
    console.error("Error deleting nutritional resource:", error);
    res.status(500).json({ error: "Failed to delete nutritional resource" });
  }
});

// âœ… Food Diary Endpoints

// Get food diary entries for a patient by date
app.get("/api/patients/:patientId/food-diary", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const date = req.query.date; // Expected format: YYYY-MM-DD

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  if (!date) {
    return res.status(400).json({ error: "Date parameter is required" });
  }

  try {
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT 
          fd.id,
          fd.patient_id,
          fd.recipe_id,
          fd.meal_type,
          fd.date,
          fd.title,
          fd.photo_url,
          fd.servings,
          fd.calories_kcal,
          fd.protein_g,
          fd.carbs_g,
          fd.fat_g,
          fd.created_at,
          fd.updated_at
        FROM food_diary fd
        WHERE fd.patient_id = ? AND fd.date = ?
        ORDER BY 
          CASE fd.meal_type
            WHEN 'Breakfast' THEN 1
            WHEN 'Lunch' THEN 2
            WHEN 'Dinner' THEN 3
            WHEN 'Snack' THEN 4
            WHEN 'Dessert' THEN 5
            WHEN 'Drinks' THEN 6
            ELSE 7
          END,
          fd.created_at ASC
      `,
        [patientId, date]
      );

    return res.json(entries);
  } catch (error) {
    console.error("Error fetching food diary entries:", error);
    res.status(500).json({ error: "Failed to fetch food diary entries" });
  }
});

// Add food diary entry
app.post("/api/patients/:patientId/food-diary", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const {
    recipe_id,
    meal_type,
    date,
    title,
    photo_url,
    servings,
    calories_kcal,
    protein_g,
    carbs_g,
    fat_g,
  } = req.body || {};

  if (!meal_type || !date || !title) {
    return res.status(400).json({
      error: "meal_type, date, and title are required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO food_diary (
          patient_id,
          recipe_id,
          meal_type,
          date,
          title,
          photo_url,
          servings,
          calories_kcal,
          protein_g,
          carbs_g,
          fat_g,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
      `,
        [
          patientId,
          recipe_id || null,
          meal_type,
          date,
          title,
          photo_url || null,
        servings ?? null,
          calories_kcal ?? null,
          protein_g ?? null,
          carbs_g ?? null,
          fat_g ?? null,
        ]
      );

    const entryId = result.insertId;

    // Fetch the created entry
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT 
          fd.id,
          fd.patient_id,
          fd.recipe_id,
          fd.meal_type,
          fd.date,
          fd.title,
          fd.photo_url,
          fd.servings,
          fd.calories_kcal,
          fd.protein_g,
          fd.carbs_g,
          fd.fat_g,
          fd.created_at,
          fd.updated_at
        FROM food_diary fd
        WHERE fd.id = ?
      `,
        [entryId]
      );

    // Create notification for assigned nutritionist
    try {
      const nutritionistUserId = await getAssignedNutritionistUserId(patientId);
      if (nutritionistUserId) {
        const [patientInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ?`,
          [patientId]
        );
        const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : 'Patient';
        const mealTypeLabel = meal_type.charAt(0).toUpperCase() + meal_type.slice(1);
        
        await createNotification(
          nutritionistUserId,
          'nutritionist',
          'progress',
          'New Food Diary Entry',
          `**${patientName}** logged a **${mealTypeLabel}** meal: **${title}**`,
          entryId,
          'food_diary'
        );
      }
    } catch (notifError) {
      console.error("Error creating notification for food diary:", notifError);
      // Don't fail the food diary creation if notification creation fails
    }

    return res.status(201).json({
      success: true,
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error creating food diary entry:", error);
    res.status(500).json({ error: "Failed to create food diary entry" });
  }
});

// Update servings/macros/meal_type/date of an existing food diary entry
app.put("/api/patients/:patientId/food-diary/:entryId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const entryId = Number(req.params.entryId);

  if (!Number.isInteger(patientId) || !Number.isInteger(entryId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const {
    servings,
    calories_kcal,
    protein_g,
    carbs_g,
    fat_g,
    meal_type,
    date,
  } = req.body || {};

  if (
    servings == null ||
    calories_kcal == null ||
    protein_g == null ||
    carbs_g == null ||
    fat_g == null
  ) {
    return res.status(400).json({
      error: "servings, calories_kcal, protein_g, carbs_g, and fat_g are required",
    });
  }

  try {
    // Build dynamic UPDATE query based on what fields are provided
    const updateFields = [
      'servings = ?',
      'calories_kcal = ?',
      'protein_g = ?',
      'carbs_g = ?',
      'fat_g = ?',
    ];
    const updateValues = [
      servings,
      calories_kcal,
      protein_g,
      carbs_g,
      fat_g,
    ];

    // Add meal_type if provided
    if (meal_type) {
      updateFields.push('meal_type = ?');
      updateValues.push(meal_type);
    }

    // Add date if provided
    if (date) {
      updateFields.push('date = ?');
      updateValues.push(date);
    }

    // Always update updated_at
    updateFields.push('updated_at = NOW()');

    // Add WHERE clause values
    updateValues.push(entryId, patientId);

    const [result] = await db
      .promise()
      .query(
        `
        UPDATE food_diary
        SET ${updateFields.join(', ')}
        WHERE id = ? AND patient_id = ?
      `,
        updateValues
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Entry not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error updating food diary entry:", error);
    res.status(500).json({ error: "Failed to update food diary entry" });
  }
});

// Delete food diary entry
app.delete("/api/patients/:patientId/food-diary/:entryId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const entryId = Number(req.params.entryId);

  if (!Number.isInteger(patientId) || !Number.isInteger(entryId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        DELETE FROM food_diary
        WHERE id = ? AND patient_id = ?
      `,
        [entryId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Entry not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting food diary entry:", error);
    res.status(500).json({ error: "Failed to delete food diary entry" });
  }
});

// ==================== Body Measurements Routes ====================

// Get body measurements by date range
app.get("/api/patients/:patientId/body-measurements", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const startDate = req.query.startDate; // Expected format: YYYY-MM-DD
  const endDate = req.query.endDate; // Expected format: YYYY-MM-DD

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  if (!startDate || !endDate) {
    return res.status(400).json({ error: "startDate and endDate parameters are required" });
  }

  try {
    const [measurements] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          patient_id,
          date,
          waist,
          hips,
          chest,
          upper_arms_left,
          upper_arms_right,
          thighs_left,
          thighs_right,
          created_at,
          updated_at
        FROM body_measurements
        WHERE patient_id = ? AND date BETWEEN ? AND ?
        ORDER BY date DESC
      `,
        [patientId, startDate, endDate]
      );

    return res.json({ measurements });
  } catch (error) {
    console.error("Error fetching body measurements:", error);
    res.status(500).json({ error: "Failed to fetch body measurements" });
  }
});

// Add body measurement
app.post("/api/patients/:patientId/body-measurements", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const {
    date,
    waist,
    hips,
    chest,
    upper_arms_left,
    upper_arms_right,
    thighs_left,
    thighs_right,
  } = req.body || {};

  if (!date) {
    return res.status(400).json({
      error: "date is required",
    });
  }

  try {
    // Check if measurement already exists for this date
    const [existing] = await db
      .promise()
      .query(
        `SELECT id FROM body_measurements WHERE patient_id = ? AND date = ?`,
        [patientId, date]
      );

    if (existing.length > 0) {
      return res.status(400).json({
        error: "Measurement already exists for this date. Use PUT to update.",
      });
    }

    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO body_measurements (
          patient_id,
          date,
          waist,
          hips,
          chest,
          upper_arms_left,
          upper_arms_right,
          thighs_left,
          thighs_right,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
      `,
        [
          patientId,
          date,
          waist ?? null,
          hips ?? null,
          chest ?? null,
          upper_arms_left ?? null,
          upper_arms_right ?? null,
          thighs_left ?? null,
          thighs_right ?? null,
        ]
      );

    const measurementId = result.insertId;

    // Fetch the created measurement
    const [measurements] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          patient_id,
          date,
          waist,
          hips,
          chest,
          upper_arms_left,
          upper_arms_right,
          thighs_left,
          thighs_right,
          created_at,
          updated_at
        FROM body_measurements
        WHERE id = ?
      `,
        [measurementId]
      );

    return res.status(201).json({
      success: true,
      measurement: measurements[0],
    });
  } catch (error) {
    console.error("Error creating body measurement:", error);
    res.status(500).json({ error: "Failed to create body measurement" });
  }
});

// Update body measurement
app.put("/api/patients/:patientId/body-measurements/:measurementId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const measurementId = Number(req.params.measurementId);

  if (!Number.isInteger(patientId) || !Number.isInteger(measurementId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const {
    date,
    waist,
    hips,
    chest,
    upper_arms_left,
    upper_arms_right,
    thighs_left,
    thighs_right,
  } = req.body || {};

  if (!date) {
    return res.status(400).json({
      error: "date is required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        UPDATE body_measurements
        SET
          date = ?,
          waist = ?,
          hips = ?,
          chest = ?,
          upper_arms_left = ?,
          upper_arms_right = ?,
          thighs_left = ?,
          thighs_right = ?,
          updated_at = NOW()
        WHERE id = ? AND patient_id = ?
      `,
        [
          date,
          waist ?? null,
          hips ?? null,
          chest ?? null,
          upper_arms_left ?? null,
          upper_arms_right ?? null,
          thighs_left ?? null,
          thighs_right ?? null,
          measurementId,
          patientId,
        ]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Measurement not found" });
    }

    // Fetch the updated measurement
    const [measurements] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          patient_id,
          date,
          waist,
          hips,
          chest,
          upper_arms_left,
          upper_arms_right,
          thighs_left,
          thighs_right,
          created_at,
          updated_at
        FROM body_measurements
        WHERE id = ?
      `,
        [measurementId]
      );

    return res.status(200).json({
      success: true,
      measurement: measurements[0],
    });
  } catch (error) {
    console.error("Error updating body measurement:", error);
    res.status(500).json({ error: "Failed to update body measurement" });
  }
});

// Delete body measurement
app.delete("/api/patients/:patientId/body-measurements/:measurementId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const measurementId = Number(req.params.measurementId);

  if (!Number.isInteger(patientId) || !Number.isInteger(measurementId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        DELETE FROM body_measurements
        WHERE id = ? AND patient_id = ?
      `,
        [measurementId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Measurement not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting body measurement:", error);
    res.status(500).json({ error: "Failed to delete body measurement" });
  }
});

// âœ… Weight Log Endpoints

// Get weight entries by date range
app.get("/api/patients/:patientId/weight-log", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { startDate, endDate } = req.query;

  if (!startDate || !endDate) {
    return res.status(400).json({
      error: "startDate and endDate query parameters are required",
    });
  }

  try {
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT 
          wl.id, 
          wl.patient_id, 
          wl.date, 
          wl.weight, 
          wl.created_at, 
          wl.updated_at,
          po.height
        FROM weight_log wl
        LEFT JOIN patient_onboarding po ON wl.patient_id = po.user_id
        WHERE wl.patient_id = ? AND wl.date BETWEEN ? AND ?
        ORDER BY wl.date DESC
      `,
        [patientId, startDate, endDate]
      );

    return res.status(200).json(entries);
  } catch (error) {
    console.error("Error fetching weight entries:", error);
    res.status(500).json({ error: "Failed to fetch weight entries" });
  }
});

// Add weight entry
app.post("/api/patients/:patientId/weight-log", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { date, weight } = req.body || {};

  if (!date) {
    return res.status(400).json({
      error: "date is required",
    });
  }

  if (!weight || weight <= 0) {
    return res.status(400).json({
      error: "weight must be a positive number",
    });
  }

  try {
    // Check if entry already exists for this date
    const [existing] = await db
      .promise()
      .query(
        `SELECT id FROM weight_log WHERE patient_id = ? AND date = ?`,
        [patientId, date]
      );

    if (existing.length > 0) {
      return res.status(400).json({
        error: "Weight entry already exists for this date. Use PUT to update.",
      });
    }

    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO weight_log (
          patient_id,
          date,
          weight,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, NOW(), NOW())
      `,
        [patientId, date, weight]
      );

    const weightId = result.insertId;

    // Fetch the created entry
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date, weight, created_at, updated_at
        FROM weight_log
        WHERE id = ?
      `,
        [weightId]
      );

    return res.status(201).json({
      success: true,
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error creating weight entry:", error);
    res.status(500).json({ error: "Failed to create weight entry" });
  }
});

// Update weight entry
app.put("/api/patients/:patientId/weight-log/:weightId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const weightId = Number(req.params.weightId);

  if (!Number.isInteger(patientId) || !Number.isInteger(weightId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const { date, weight } = req.body || {};

  if (!date) {
    return res.status(400).json({ error: "date is required" });
  }

  if (!weight || weight <= 0) {
    return res.status(400).json({
      error: "weight must be a positive number",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        UPDATE weight_log
        SET date = ?, weight = ?, updated_at = NOW()
        WHERE id = ? AND patient_id = ?
      `,
        [date, weight, weightId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Weight entry not found" });
    }

    // Fetch the updated entry
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date, weight, created_at, updated_at
        FROM weight_log
        WHERE id = ?
      `,
        [weightId]
      );

    return res.status(200).json({
      success: true,
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error updating weight entry:", error);
    res.status(500).json({ error: "Failed to update weight entry" });
  }
});

// Delete weight entry
app.delete("/api/patients/:patientId/weight-log/:weightId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const weightId = Number(req.params.weightId);

  if (!Number.isInteger(patientId) || !Number.isInteger(weightId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        DELETE FROM weight_log
        WHERE id = ? AND patient_id = ?
      `,
        [weightId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Weight entry not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting weight entry:", error);
    res.status(500).json({ error: "Failed to delete weight entry" });
  }
});

// âœ… Glucose Log Endpoints

// Get glucose entries by date range
app.get("/api/patient/:patientId/glucose", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { start_date, end_date } = req.query;

  if (!start_date || !end_date) {
    return res.status(400).json({
      error: "start_date and end_date query parameters are required",
    });
  }

  try {
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date_time, glucose, glucose_type, notes, created_at, updated_at
        FROM glucose_log
        WHERE patient_id = ? AND DATE(date_time) BETWEEN ? AND ?
        ORDER BY date_time DESC
      `,
        [patientId, start_date, end_date]
      );

    return res.status(200).json(entries);
  } catch (error) {
    console.error("Error fetching glucose entries:", error);
    res.status(500).json({ error: "Failed to fetch glucose entries" });
  }
});

// Add glucose entry
app.post("/api/patient/:patientId/glucose", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { date_time, glucose, glucose_type, notes } = req.body || {};

  if (!date_time) {
    return res.status(400).json({
      error: "date_time is required",
    });
  }

  if (!glucose || glucose <= 0) {
    return res.status(400).json({
      error: "glucose must be a positive number",
    });
  }

  if (!glucose_type) {
    return res.status(400).json({
      error: "glucose_type is required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO glucose_log (
          patient_id,
          date_time,
          glucose,
          glucose_type,
          notes,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, NOW(), NOW())
      `,
        [patientId, date_time, glucose, glucose_type, notes || null]
      );

    const glucoseId = result.insertId;

    // Fetch the created entry
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date_time, glucose, glucose_type, notes, created_at, updated_at
        FROM glucose_log
        WHERE id = ?
      `,
        [glucoseId]
      );

    // Create notification for assigned nutritionist
    try {
      const nutritionistUserId = await getAssignedNutritionistUserId(patientId);
      if (nutritionistUserId) {
        const [patientInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ?`,
          [patientId]
        );
        const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : 'Patient';
        const glucoseValue = glucose;
        const glucoseTypeLabel = glucoseType === 'fasting' ? 'Fasting' : glucoseType === 'postprandial' ? 'Postprandial' : 'Random';
        
        await createNotification(
          nutritionistUserId,
          'nutritionist',
          'progress',
          'New Glucose Reading',
          `**${patientName}** logged a **${glucoseTypeLabel}** glucose reading of **${glucoseValue} mg/dL**`,
          glucoseId,
          'glucose_log'
        );
      }
    } catch (notifError) {
      console.error("Error creating notification for glucose log:", notifError);
      // Don't fail the glucose log creation if notification creation fails
    }

    return res.status(201).json({
      success: true,
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error creating glucose entry:", error);
    res.status(500).json({ error: "Failed to create glucose entry" });
  }
});

// Update glucose entry
app.put("/api/patient/:patientId/glucose/:glucoseId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const glucoseId = Number(req.params.glucoseId);

  if (!Number.isInteger(patientId) || !Number.isInteger(glucoseId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const { date_time, glucose, glucose_type, notes } = req.body || {};

  if (!date_time) {
    return res.status(400).json({ error: "date_time is required" });
  }

  if (!glucose || glucose <= 0) {
    return res.status(400).json({
      error: "glucose must be a positive number",
    });
  }

  if (!glucose_type) {
    return res.status(400).json({
      error: "glucose_type is required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        UPDATE glucose_log
        SET date_time = ?, glucose = ?, glucose_type = ?, notes = ?, updated_at = NOW()
        WHERE id = ? AND patient_id = ?
      `,
        [date_time, glucose, glucose_type, notes || null, glucoseId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Glucose entry not found" });
    }

    // Fetch the updated entry
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date_time, glucose, glucose_type, notes, created_at, updated_at
        FROM glucose_log
        WHERE id = ?
      `,
        [glucoseId]
      );

    return res.status(200).json({
      success: true,
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error updating glucose entry:", error);
    res.status(500).json({ error: "Failed to update glucose entry" });
  }
});

// Delete glucose entry
app.delete("/api/patient/:patientId/glucose/:glucoseId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const glucoseId = Number(req.params.glucoseId);

  if (!Number.isInteger(patientId) || !Number.isInteger(glucoseId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        DELETE FROM glucose_log
        WHERE id = ? AND patient_id = ?
      `,
        [glucoseId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Glucose entry not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting glucose entry:", error);
    res.status(500).json({ error: "Failed to delete glucose entry" });
  }
});

// =====================================
// HbA1c Tracking API Endpoints
// =====================================

app.get("/api/patient/:patientId/hba1c", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { start_date, end_date } = req.query;

  try {
    let query = 'SELECT * FROM hba1c_entries WHERE patient_id = ?';
    let params = [patientId];

    if (start_date && end_date) {
      query += ' AND date_time BETWEEN ? AND ?';
      params.push(start_date, end_date);
    }

    query += ' ORDER BY date_time DESC';

    const [entries] = await db.promise().query(query, params);

    return res.status(200).json(entries);
  } catch (error) {
    console.error("Error fetching HbA1c entries:", error);
    res.status(500).json({ error: "Failed to fetch HbA1c entries" });
  }
});

app.get("/api/patient/:patientId/hba1c/latest", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  try {
    const [entries] = await db
      .promise()
      .query(
        `SELECT * FROM hba1c_entries 
         WHERE patient_id = ? 
         ORDER BY date_time DESC 
         LIMIT 1`,
        [patientId]
      );

    if (entries.length === 0) {
      return res.status(404).json({ error: "No HbA1c readings found" });
    }

    return res.status(200).json(entries[0]);
  } catch (error) {
    console.error("Error fetching latest HbA1c:", error);
    res.status(500).json({ error: "Failed to fetch latest HbA1c" });
  }
});

app.post("/api/patient/:patientId/hba1c", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { date_time, hba1c_ngsp, hba1c_ifcc, notes } = req.body || {};

  if (!hba1c_ngsp && !hba1c_ifcc) {
    return res.status(400).json({
      error: "At least one HbA1c value must be provided",
    });
  }

  if (!date_time) {
    return res.status(400).json({
      error: "date_time is required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `INSERT INTO hba1c_entries 
         (patient_id, date_time, hba1c_ngsp, hba1c_ifcc, notes, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, NOW(), NOW())`,
        [patientId, date_time, hba1c_ngsp || null, hba1c_ifcc || null, notes || null]
      );

    const hba1cId = result.insertId;

    const [entries] = await db
      .promise()
      .query(
        `SELECT * FROM hba1c_entries WHERE id = ?`,
        [hba1cId]
      );

    return res.status(201).json({
      success: true,
      message: "HbA1c entry added successfully",
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error adding HbA1c entry:", error);
    res.status(500).json({ error: "Failed to add HbA1c entry" });
  }
});

app.put("/api/patient/:patientId/hba1c/:hba1cId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const hba1cId = Number(req.params.hba1cId);

  if (!Number.isInteger(patientId) || !Number.isInteger(hba1cId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const { date_time, hba1c_ngsp, hba1c_ifcc, notes } = req.body || {};

  if (!date_time) {
    return res.status(400).json({
      error: "date_time is required",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `UPDATE hba1c_entries 
         SET date_time = ?, 
             hba1c_ngsp = ?, 
             hba1c_ifcc = ?, 
             notes = ?,
             updated_at = NOW()
         WHERE id = ? AND patient_id = ?`,
        [date_time, hba1c_ngsp || null, hba1c_ifcc || null, notes || null, hba1cId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "HbA1c entry not found" });
    }

    const [entries] = await db
      .promise()
      .query(
        `SELECT * FROM hba1c_entries WHERE id = ?`,
        [hba1cId]
      );

    return res.status(200).json({
      success: true,
      message: "HbA1c entry updated successfully",
      entry: entries[0],
    });
  } catch (error) {
    console.error("Error updating HbA1c entry:", error);
    res.status(500).json({ error: "Failed to update HbA1c entry" });
  }
});

app.delete("/api/patient/:patientId/hba1c/:hba1cId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const hba1cId = Number(req.params.hba1cId);

  if (!Number.isInteger(patientId) || !Number.isInteger(hba1cId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `DELETE FROM hba1c_entries 
         WHERE id = ? AND patient_id = ?`,
        [hba1cId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "HbA1c entry not found" });
    }

    return res.status(200).json({
      success: true,
      message: "HbA1c entry deleted successfully",
    });
  } catch (error) {
    console.error("Error deleting HbA1c entry:", error);
    res.status(500).json({ error: "Failed to delete HbA1c entry" });
  }
});

// Exercise Log API Endpoints

// Get exercise entries by date range
app.get("/api/patients/:patientId/exercises", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { startDate, endDate } = req.query;

  if (!startDate || !endDate) {
    return res.status(400).json({
      error: "startDate and endDate query parameters are required",
    });
  }

  try {
    const [entries] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date, name, type, duration_minutes, calories_burned, created_at, updated_at
        FROM exercise_log
        WHERE patient_id = ? AND date BETWEEN ? AND ?
        ORDER BY date DESC, created_at DESC
      `,
        [patientId, startDate, endDate]
      );

    return res.status(200).json(entries);
  } catch (error) {
    console.error("Error fetching exercise entries:", error);
    res.status(500).json({ error: "Failed to fetch exercise entries" });
  }
});

// Add exercise entry
app.post("/api/patients/:patientId/exercises", async (req, res) => {
  const patientId = Number(req.params.patientId);

  if (!Number.isInteger(patientId)) {
    return res.status(400).json({ error: "Invalid patient id" });
  }

  const { name, type, date, durationMinutes, caloriesBurned } = req.body || {};

  if (!name || !name.trim()) {
    return res.status(400).json({
      error: "Exercise name is required",
    });
  }

  if (!date) {
    return res.status(400).json({
      error: "Date is required",
    });
  }

  if (!durationMinutes || durationMinutes <= 0) {
    return res.status(400).json({
      error: "Duration must be a positive number",
    });
  }

  if (!caloriesBurned || caloriesBurned <= 0) {
    return res.status(400).json({
      error: "Calories burned must be a positive number",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO exercise_log (patient_id, date, name, type, duration_minutes, calories_burned)
        VALUES (?, ?, ?, ?, ?, ?)
      `,
        [
          patientId,
          date,
          name.trim(),
          type || 'other',
          durationMinutes,
          caloriesBurned,
        ]
      );

    const [entry] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date, name, type, duration_minutes, calories_burned, created_at, updated_at
        FROM exercise_log
        WHERE id = ?
      `,
        [result.insertId]
      );

    // Create notification for assigned nutritionist
    try {
      const nutritionistUserId = await getAssignedNutritionistUserId(patientId);
      if (nutritionistUserId) {
        const [patientInfo] = await db.promise().query(
          `SELECT full_name FROM users WHERE id = ?`,
          [patientId]
        );
        const patientName = patientInfo.length > 0 ? patientInfo[0].full_name : 'Patient';
        
        await createNotification(
          nutritionistUserId,
          'nutritionist',
          'progress',
          'New Exercise Log',
          `**${patientName}** logged exercise: **${name}** (${durationMinutes} min, ${caloriesBurned} cal)`,
          result.insertId,
          'exercise_log'
        );
      }
    } catch (notifError) {
      console.error("Error creating notification for exercise log:", notifError);
      // Don't fail the exercise log creation if notification creation fails
    }

    return res.status(201).json({ entry: entry[0] });
  } catch (error) {
    console.error("Error adding exercise entry:", error);
    res.status(500).json({ error: "Failed to add exercise entry" });
  }
});

// Update exercise entry
app.put("/api/patients/:patientId/exercises/:exerciseId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const exerciseId = Number(req.params.exerciseId);

  if (!Number.isInteger(patientId) || !Number.isInteger(exerciseId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  const { name, type, date, durationMinutes, caloriesBurned } = req.body || {};

  if (!name || !name.trim()) {
    return res.status(400).json({ error: "Exercise name is required" });
  }

  if (!date) {
    return res.status(400).json({ error: "Date is required" });
  }

  if (!durationMinutes || durationMinutes <= 0) {
    return res.status(400).json({
      error: "Duration must be a positive number",
    });
  }

  if (!caloriesBurned || caloriesBurned <= 0) {
    return res.status(400).json({
      error: "Calories burned must be a positive number",
    });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        UPDATE exercise_log
        SET name = ?, type = ?, date = ?, duration_minutes = ?, calories_burned = ?
        WHERE id = ? AND patient_id = ?
      `,
        [
          name.trim(),
          type || 'other',
          date,
          durationMinutes,
          caloriesBurned,
          exerciseId,
          patientId,
        ]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Exercise entry not found" });
    }

    const [entry] = await db
      .promise()
      .query(
        `
        SELECT id, patient_id, date, name, type, duration_minutes, calories_burned, created_at, updated_at
        FROM exercise_log
        WHERE id = ?
      `,
        [exerciseId]
      );

    return res.status(200).json({ entry: entry[0] });
  } catch (error) {
    console.error("Error updating exercise entry:", error);
    res.status(500).json({ error: "Failed to update exercise entry" });
  }
});

// Delete exercise entry
app.delete("/api/patients/:patientId/exercises/:exerciseId", async (req, res) => {
  const patientId = Number(req.params.patientId);
  const exerciseId = Number(req.params.exerciseId);

  if (!Number.isInteger(patientId) || !Number.isInteger(exerciseId)) {
    return res.status(400).json({ error: "Invalid identifiers" });
  }

  try {
    const [result] = await db
      .promise()
      .query(
        `
        DELETE FROM exercise_log
        WHERE id = ? AND patient_id = ?
      `,
        [exerciseId, patientId]
      );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: "Exercise entry not found" });
    }

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("Error deleting exercise entry:", error);
    res.status(500).json({ error: "Failed to delete exercise entry" });
  }
});

// âœ… Food Search Endpoints

// Configuration: Set to 'api' to use Edamam API, 'database' to use SQL database
const FOOD_SEARCH_MODE = process.env.FOOD_SEARCH_MODE || 'api'; // 'api' or 'database'

// Edamam API credentials (get from https://developer.edamam.com/)
const EDAMAM_APP_ID = process.env.EDAMAM_APP_ID || '';
const EDAMAM_APP_KEY = process.env.EDAMAM_APP_KEY || '';

// Helper function to search Edamam API
// Note: Edamam API has a hard maximum limit of 20 results per request (no pagination)
async function searchEdamamAPI(query, limit = 20) {
  if (!EDAMAM_APP_ID || !EDAMAM_APP_KEY) {
    throw new Error('Edamam API credentials not configured');
  }

  const url = `https://api.edamam.com/api/food-database/v2/parser`;
  const params = new URLSearchParams({
    app_id: EDAMAM_APP_ID,
    app_key: EDAMAM_APP_KEY,
    ingr: query,
    limit: Math.min(limit, 20).toString(), // Edamam max is 20
  });

  const response = await fetch(`${url}?${params}`);
  
  if (!response.ok) {
    if (response.status === 401) {
      throw new Error('Invalid Edamam API credentials');
    }
    if (response.status === 429) {
      throw new Error('Edamam API rate limit exceeded');
    }
    throw new Error(`Edamam API error: ${response.status}`);
  }

  const data = await response.json();
  
  // Transform Edamam response to our format
  const foods = (data.hints || []).map((hint) => {
    const food = hint.food;
    const nutrients = food.nutrients || {};
    const image = food.image || null;
    
    return {
      id: food.foodId || `edamam_${food.foodId}`,
      name: food.label || 'Unknown',
      serving_size: '100g', // Edamam default
      calories_per_serving: Math.round(nutrients.ENERC_KCAL || 0),
      carbs_per_serving: Math.round((nutrients.CHOCDF || 0) * 10) / 10,
      protein_per_serving: Math.round((nutrients.PROCNT || 0) * 10) / 10,
      fat_per_serving: Math.round((nutrients.FAT || 0) * 10) / 10,
      photo_url: image || null,
      category: food.category || 'General',
      source: 'edamam', // Mark as from API
    };
  });

  return foods;
}

// Helper function to search SQL database
async function searchDatabase(query, limit, req) {
  const searchTerm = `%${query.trim()}%`;
  const [foods] = await db
    .promise()
    .query(
      `
      SELECT 
        id,
        name,
        serving_size,
        calories_per_serving,
        carbs_per_serving,
        protein_per_serving,
        fat_per_serving,
        photo_url,
        category
      FROM foods
      WHERE name LIKE ?
      ORDER BY 
        CASE 
          WHEN name LIKE ? THEN 1
          WHEN name LIKE ? THEN 2
          ELSE 3
        END,
        name ASC
      LIMIT ?
    `,
      [
        searchTerm,
        `${query.trim()}%`,
        `%${query.trim()}%`,
        limit,
      ]
    );

  return foods.map((food) => ({
    ...food,
    photo_url: food.photo_url
      ? food.photo_url.startsWith('http')
          ? food.photo_url
          : `${req.protocol}://${req.get('host')}/uploads/food_images/${food.photo_url}`
      : null,
    source: 'database',
  }));
}

// Search foods by name (tries API first, falls back to database)
app.get("/api/foods/search", async (req, res) => {
  const query = req.query.q || '';
  const limit = parseInt(req.query.limit) || 50;

  if (!query || query.trim().length === 0) {
    return res.json([]);
  }

  try {
    let foods = [];

    // Try API first if configured
    if (FOOD_SEARCH_MODE === 'api' && EDAMAM_APP_ID && EDAMAM_APP_KEY) {
      try {
        console.log(`ðŸ” Searching Edamam API for: ${query}`);
        const apiFoods = await searchEdamamAPI(query, 20); // Edamam max is 20
        console.log(`âœ… Found ${apiFoods.length} foods from Edamam API`);
        
        // If user wants more than 20, supplement with database results
        if (limit > 20 && apiFoods.length < limit) {
          console.log(`ðŸ” Supplementing with database results...`);
          const dbFoods = await searchDatabase(query, limit - apiFoods.length, req);
          // Combine results, prioritizing API results
          foods = [...apiFoods, ...dbFoods];
          console.log(`âœ… Total: ${foods.length} foods (${apiFoods.length} from API, ${dbFoods.length} from database)`);
        } else {
          foods = apiFoods;
        }
      } catch (apiError) {
        console.warn(`âš ï¸ Edamam API failed: ${apiError.message}, falling back to database`);
        // Fall back to database
        foods = await searchDatabase(query, limit, req);
        console.log(`âœ… Found ${foods.length} foods from database`);
      }
    } else {
      // Use database directly
      console.log(`ðŸ” Searching database for: ${query}`);
      foods = await searchDatabase(query, limit, req);
      console.log(`âœ… Found ${foods.length} foods from database`);
    }

    return res.json(foods);
  } catch (error) {
    console.error("Error searching foods:", error);
    res.status(500).json({ error: "Failed to search foods" });
  }
});

// Get a specific food by ID (works for both API and database foods)
app.get("/api/foods/:foodId", async (req, res) => {
  const foodId = req.params.foodId;

  // Check if it's an Edamam food ID
  if (foodId.startsWith('edamam_')) {
    // For Edamam foods, we'd need to search again or cache
    // For now, return 404 - in production you might want to cache results
    return res.status(404).json({ error: "Food not found" });
  }

  // Database food
  const numericId = Number(foodId);
  if (!Number.isInteger(numericId)) {
    return res.status(400).json({ error: "Invalid food id" });
  }

  try {
    const [foods] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          name,
          serving_size,
          calories_per_serving,
          carbs_per_serving,
          protein_per_serving,
          fat_per_serving,
          photo_url,
          category
        FROM foods
        WHERE id = ?
        LIMIT 1
      `,
        [numericId]
      );

    if (foods.length === 0) {
      return res.status(404).json({ error: "Food not found" });
    }

    const food = foods[0];
    // Format photo URL if it exists
    if (food.photo_url && !food.photo_url.startsWith('http')) {
      food.photo_url = `${req.protocol}://${req.get('host')}/uploads/food_images/${food.photo_url}`;
    }

    return res.json(food);
  } catch (error) {
    console.error("Error fetching food:", error);
    res.status(500).json({ error: "Failed to fetch food" });
  }
});

// âœ… Barcode Food Lookup Endpoints

// Helper function to fetch food from OpenFoodFacts API
async function fetchFoodFromOpenFoodFacts(barcode) {
  try {
    const url = `https://world.openfoodfacts.org/api/v0/product/${barcode}.json`;
    const response = await fetch(url);
    
    if (!response.ok) {
      throw new Error(`OpenFoodFacts API error: ${response.status}`);
    }
    
    const data = await response.json();
    
    // Check if product was found
    if (data.status !== 1 || !data.product) {
      return null; // Product not found
    }
    
    const product = data.product;
    const nutriments = product.nutriments || {};
    
    // Helper function to normalize any base value to per-100g
    // Handles cases like per-25g, per-75g, etc.
    const normalizeToPer100g = (value, baseAmount) => {
      if (value == null || baseAmount == null || baseAmount === 0) return null;
      // Formula: per_100g = (per_Xg / X) * 100
      return Math.round((value / baseAmount) * 100 * 100) / 100;
    };
    
    // Extract per-100g values (always try to get these for flexible calculations)
    // Calories per 100g
    let caloriesPer100g = null;
    if (nutriments['energy-kcal_100g'] != null) {
      caloriesPer100g = Math.round(nutriments['energy-kcal_100g'] * 100) / 100;
    } else if (nutriments['energy_100g'] != null) {
      // Convert kJ to kcal (1 kcal = 4.184 kJ)
      caloriesPer100g = Math.round((nutriments['energy_100g'] / 4.184) * 100) / 100;
    } else {
      // Check for other base values (per-25g, per-75g, etc.) and normalize
      // OpenFoodFacts may provide these in different formats
      const energyKeys = Object.keys(nutriments).filter(k => 
        k.includes('energy') && (k.includes('_25g') || k.includes('_75g') || k.includes('_50g'))
      );
      if (energyKeys.length > 0) {
        const key = energyKeys[0];
        const baseAmount = parseFloat(key.match(/_(\d+)g/)?.[1] || '100');
        let energyValue = nutriments[key];
        if (key.includes('energy_') && !key.includes('kcal')) {
          // Convert kJ to kcal
          energyValue = energyValue / 4.184;
        }
        caloriesPer100g = normalizeToPer100g(energyValue, baseAmount);
      }
    }
    
    // Carbs per 100g
    let carbsPer100g = null;
    if (nutriments['carbohydrates_100g'] != null) {
      carbsPer100g = Math.round(nutriments['carbohydrates_100g'] * 100) / 100;
    } else {
      // Check for other base values
      const carbsKeys = Object.keys(nutriments).filter(k => 
        k.includes('carbohydrates') && (k.includes('_25g') || k.includes('_75g') || k.includes('_50g'))
      );
      if (carbsKeys.length > 0) {
        const key = carbsKeys[0];
        const baseAmount = parseFloat(key.match(/_(\d+)g/)?.[1] || '100');
        carbsPer100g = normalizeToPer100g(nutriments[key], baseAmount);
      }
    }
    
    // Protein per 100g
    let proteinPer100g = null;
    if (nutriments['proteins_100g'] != null) {
      proteinPer100g = Math.round(nutriments['proteins_100g'] * 100) / 100;
    } else {
      // Check for other base values
      const proteinKeys = Object.keys(nutriments).filter(k => 
        k.includes('proteins') && (k.includes('_25g') || k.includes('_75g') || k.includes('_50g'))
      );
      if (proteinKeys.length > 0) {
        const key = proteinKeys[0];
        const baseAmount = parseFloat(key.match(/_(\d+)g/)?.[1] || '100');
        proteinPer100g = normalizeToPer100g(nutriments[key], baseAmount);
      }
    }
    
    // Fat per 100g
    let fatPer100g = null;
    if (nutriments['fat_100g'] != null) {
      fatPer100g = Math.round(nutriments['fat_100g'] * 100) / 100;
    } else {
      // Check for other base values
      const fatKeys = Object.keys(nutriments).filter(k => 
        k.includes('fat') && !k.includes('saturated') && (k.includes('_25g') || k.includes('_75g') || k.includes('_50g'))
      );
      if (fatKeys.length > 0) {
        const key = fatKeys[0];
        const baseAmount = parseFloat(key.match(/_(\d+)g/)?.[1] || '100');
        fatPer100g = normalizeToPer100g(nutriments[key], baseAmount);
      }
    }
    
    // Extract per-serving values (prefer *_serving fields, fallback to *_100g)
    // Calories (energy)
    let caloriesPerServing = null;
    if (nutriments['energy-kcal_serving'] != null) {
      caloriesPerServing = Math.round(nutriments['energy-kcal_serving']);
    } else if (nutriments['energy_serving'] != null) {
      // Convert kJ to kcal (1 kcal = 4.184 kJ)
      caloriesPerServing = Math.round(nutriments['energy_serving'] / 4.184);
    } else if (caloriesPer100g != null) {
      // Fallback: use per-100g value (treat 1 serving = 100g)
      caloriesPerServing = Math.round(caloriesPer100g);
    }
    
    // Carbohydrates per serving
    let carbsPerServing = null;
    if (nutriments['carbohydrates_serving'] != null) {
      carbsPerServing = Math.round(nutriments['carbohydrates_serving'] * 10) / 10;
    } else if (carbsPer100g != null) {
      // Fallback: use per-100g value
      carbsPerServing = Math.round(carbsPer100g * 10) / 10;
    }
    
    // Protein per serving
    let proteinPerServing = null;
    if (nutriments['proteins_serving'] != null) {
      proteinPerServing = Math.round(nutriments['proteins_serving'] * 10) / 10;
    } else if (proteinPer100g != null) {
      // Fallback: use per-100g value
      proteinPerServing = Math.round(proteinPer100g * 10) / 10;
    }
    
    // Fat per serving
    let fatPerServing = null;
    if (nutriments['fat_serving'] != null) {
      fatPerServing = Math.round(nutriments['fat_serving'] * 10) / 10;
    } else if (fatPer100g != null) {
      // Fallback: use per-100g value
      fatPerServing = Math.round(fatPer100g * 10) / 10;
    }
    
    // Determine serving size
    let servingSize = '100g'; // Default
    if (product.serving_size) {
      servingSize = product.serving_size;
    } else if (product.serving_quantity && product.serving_unit) {
      servingSize = `${product.serving_quantity} ${product.serving_unit}`;
    } else if (caloriesPer100g != null && !nutriments['energy-kcal_serving'] && !nutriments['energy_serving']) {
      // If we only have per-100g values, default to 100g serving
      servingSize = '100g';
    }
    
    return {
      name: product.product_name || product.product_name_en || product.abbreviated_product_name || 'Unknown Product',
      serving_size: servingSize,
      calories_per_serving: caloriesPerServing || 0,
      carbs_per_serving: carbsPerServing || 0,
      protein_per_serving: proteinPerServing || 0,
      fat_per_serving: fatPerServing || 0,
      calories_per_100g: caloriesPer100g,
      carbs_per_100g: carbsPer100g,
      protein_per_100g: proteinPer100g,
      fat_per_100g: fatPer100g,
      photo_url: product.image_url || product.image_front_url || null,
      category: product.categories_tags?.[0]?.replace('en:', '') || 'General',
      source: 'openfoodfacts',
    };
  } catch (error) {
    console.error('Error fetching from OpenFoodFacts:', error);
    throw error;
  }
}

// Get food by barcode
app.get("/api/foods/barcode/:barcode", async (req, res) => {
  const barcode = req.params.barcode;
  
  if (!barcode || barcode.trim().length === 0) {
    return res.status(400).json({ error: "Barcode is required" });
  }
  
  try {
    // Step 1: Check database first
    let dbFoods;
    try {
      [dbFoods] = await db
        .promise()
        .query(
        `
        SELECT 
          id,
          name,
          serving_size,
          calories_per_serving,
          carbs_per_serving,
          protein_per_serving,
          fat_per_serving,
          calories_per_100g,
          carbs_per_100g,
          protein_per_100g,
          fat_per_100g,
          photo_url,
          category,
          barcode
        FROM foods
        WHERE barcode = ?
        LIMIT 1
      `,
        [barcode]
      );
    } catch (dbError) {
      // Handle database connection errors
      if (dbError.message && dbError.message.includes('closed state')) {
        console.error("âŒ Database connection is closed. Attempting to reconnect...");
        return res.status(503).json({ 
          error: "Database connection error. Please try again in a moment.",
          retry: true 
        });
      }
      throw dbError; // Re-throw other database errors
    }
    
    if (dbFoods.length > 0) {
      const food = dbFoods[0];
      // Format photo URL if it exists
      if (food.photo_url && !food.photo_url.startsWith('http')) {
        food.photo_url = `${req.protocol}://${req.get('host')}/uploads/food_images/${food.photo_url}`;
      }
      console.log(`âœ… Found food in database for barcode: ${barcode}`);
      return res.json({
        ...food,
        source: 'database',
      });
    }
    
    // Step 2: Try OpenFoodFacts API
    console.log(`ðŸ” Searching OpenFoodFacts for barcode: ${barcode}`);
    const openFoodFactsData = await fetchFoodFromOpenFoodFacts(barcode);
    
    if (openFoodFactsData) {
      // Save to database for future lookups
      const [result] = await db
        .promise()
        .query(
          `
          INSERT INTO foods (
            name,
            serving_size,
            calories_per_serving,
            carbs_per_serving,
            protein_per_serving,
            fat_per_serving,
            calories_per_100g,
            carbs_per_100g,
            protein_per_100g,
            fat_per_100g,
            photo_url,
            category,
            barcode,
            created_at,
            updated_at
          )
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
        `,
          [
            openFoodFactsData.name,
            openFoodFactsData.serving_size,
            openFoodFactsData.calories_per_serving,
            openFoodFactsData.carbs_per_serving,
            openFoodFactsData.protein_per_serving,
            openFoodFactsData.fat_per_serving,
            openFoodFactsData.calories_per_100g || null,
            openFoodFactsData.carbs_per_100g || null,
            openFoodFactsData.protein_per_100g || null,
            openFoodFactsData.fat_per_100g || null,
            openFoodFactsData.photo_url,
            openFoodFactsData.category,
            barcode,
          ]
        );
      
      const foodId = result.insertId;
      
      // Fetch the saved food
      const [savedFoods] = await db
        .promise()
        .query(
          `
          SELECT 
            id,
            name,
            serving_size,
            calories_per_serving,
            carbs_per_serving,
            protein_per_serving,
            fat_per_serving,
            calories_per_100g,
            carbs_per_100g,
            protein_per_100g,
            fat_per_100g,
            photo_url,
            category,
            barcode
          FROM foods
          WHERE id = ?
        `,
          [foodId]
        );
      
      const savedFood = savedFoods[0];
      // Format photo URL if it exists
      if (savedFood.photo_url && !savedFood.photo_url.startsWith('http')) {
        savedFood.photo_url = `${req.protocol}://${req.get('host')}/uploads/food_images/${savedFood.photo_url}`;
      }
      console.log(`âœ… Found food from OpenFoodFacts and saved to database for barcode: ${barcode}`);
      
      return res.json({
        ...savedFood,
        source: 'openfoodfacts',
      });
    }
    
    // Step 3: Product not found
    return res.status(404).json({
      error: "Product not found",
      barcode: barcode,
      message: "This barcode was not found in our database or OpenFoodFacts. You can add it manually.",
    });
  } catch (error) {
    console.error("Error fetching food by barcode:", error);
    
    // Provide more specific error messages for connection issues
    if (error.message && error.message.includes('closed state')) {
      return res.status(503).json({ 
        error: "Database connection error. Please try again in a moment.",
        retry: true 
      });
    }
    
    res.status(500).json({ 
      error: "Failed to fetch food by barcode",
      message: error.message 
    });
  }
});

// Save manually entered food with barcode
app.post("/api/foods/barcode/:barcode/manual", async (req, res) => {
  const barcode = req.params.barcode;
  const {
    name,
    serving_size,
    calories_per_serving,
    carbs_per_serving,
    protein_per_serving,
    fat_per_serving,
    calories_per_100g,
    carbs_per_100g,
    protein_per_100g,
    fat_per_100g,
    photo_url,
    category,
  } = req.body || {};
  
  if (!barcode || barcode.trim().length === 0) {
    return res.status(400).json({ error: "Barcode is required" });
  }
  
  if (!name || name.trim().length === 0) {
    return res.status(400).json({ error: "Food name is required" });
  }
  
  // Helper function to parse serving size and extract numeric value
  // Handles formats like "25g", "75ml", "100g", "325ml", etc.
  const parseServingSizeNumeric = (servingSizeStr) => {
    if (!servingSizeStr) return null;
    // Extract number from string (handles formats like "25g", "75ml", "100 g", etc.)
    const match = servingSizeStr.toString().match(/(\d+\.?\d*)/);
    return match ? parseFloat(match[1]) : null;
  };
  
  // Helper function to normalize per-serving values to per-100g
  // Formula: per_100g = (per_serving / serving_size_numeric) * 100
  const calculatePer100g = (perServing, servingSizeNumeric) => {
    if (perServing == null || servingSizeNumeric == null || servingSizeNumeric === 0) {
      return null;
    }
    return Math.round((perServing / servingSizeNumeric) * 100 * 100) / 100;
  };
  
  // Calculate per-100g values from serving size and per-serving values
  // This handles cases where labels show "per 25g" or "per 75g" instead of "per 100g"
  const servingSizeNumeric = parseServingSizeNumeric(serving_size);
  
  let calculatedCaloriesPer100g = calories_per_100g;
  let calculatedCarbsPer100g = carbs_per_100g;
  let calculatedProteinPer100g = protein_per_100g;
  let calculatedFatPer100g = fat_per_100g;
  
  // If per-100g values not provided, calculate from per-serving values
  if (servingSizeNumeric != null) {
    if (!calculatedCaloriesPer100g && calories_per_serving != null) {
      calculatedCaloriesPer100g = calculatePer100g(calories_per_serving, servingSizeNumeric);
    }
    if (!calculatedCarbsPer100g && carbs_per_serving != null) {
      calculatedCarbsPer100g = calculatePer100g(carbs_per_serving, servingSizeNumeric);
    }
    if (!calculatedProteinPer100g && protein_per_serving != null) {
      calculatedProteinPer100g = calculatePer100g(protein_per_serving, servingSizeNumeric);
    }
    if (!calculatedFatPer100g && fat_per_serving != null) {
      calculatedFatPer100g = calculatePer100g(fat_per_serving, servingSizeNumeric);
    }
  }
  
  try {
    // Check if barcode already exists
    const [existing] = await db
      .promise()
      .query(
        `SELECT id FROM foods WHERE barcode = ?`,
        [barcode]
      );
    
    if (existing.length > 0) {
      return res.status(400).json({
        error: "Food with this barcode already exists",
        food_id: existing[0].id,
      });
    }
    
    // Insert new food
    const [result] = await db
      .promise()
      .query(
        `
        INSERT INTO foods (
          name,
          serving_size,
          calories_per_serving,
          carbs_per_serving,
          protein_per_serving,
          fat_per_serving,
          calories_per_100g,
          carbs_per_100g,
          protein_per_100g,
          fat_per_100g,
          photo_url,
          category,
          barcode,
          created_at,
          updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())
      `,
        [
          name.trim(),
          serving_size || '100g',
          calories_per_serving || 0,
          carbs_per_serving || 0,
          protein_per_serving || 0,
          fat_per_serving || 0,
          calculatedCaloriesPer100g || null,
          calculatedCarbsPer100g || null,
          calculatedProteinPer100g || null,
          calculatedFatPer100g || null,
          photo_url || null,
          category || 'General',
          barcode,
        ]
      );
    
    const foodId = result.insertId;
    
    // Fetch the created food
    const [foods] = await db
      .promise()
      .query(
        `
        SELECT 
          id,
          name,
          serving_size,
          calories_per_serving,
          carbs_per_serving,
          protein_per_serving,
          fat_per_serving,
          calories_per_100g,
          carbs_per_100g,
          protein_per_100g,
          fat_per_100g,
          photo_url,
          category,
          barcode
        FROM foods
        WHERE id = ?
      `,
          [foodId]
        );
    
    const food = foods[0];
    // Format photo URL if it exists
    if (food.photo_url && !food.photo_url.startsWith('http')) {
      food.photo_url = `${req.protocol}://${req.get('host')}/uploads/food_images/${food.photo_url}`;
    }
    
    console.log(`âœ… Saved manual food entry for barcode: ${barcode}`);
    return res.status(201).json({
      ...food,
      source: 'manual',
    });
  } catch (error) {
    console.error("Error saving manual food entry:", error);
    res.status(500).json({ error: "Failed to save manual food entry" });
  }
});

// âœ… Get reviews for a specific nutritionist
app.get("/api/nutritionists/:nutritionistId/reviews", async (req, res) => {
  const nutritionistId = Number(req.params.nutritionistId);

  if (!Number.isInteger(nutritionistId)) {
    return res.status(400).json({ error: "Invalid nutritionist id" });
  }

  try {
    console.log(`🔍 Fetching reviews for nutritionist ID: ${nutritionistId}`);
    
    // First, get the nutritionist's record to handle both user_id and nutritionist.id
    // Check nutritionists.id FIRST (what the app sends from /api/nutritionists), then fallback to user_id
    let [nutritionistRecord] = await db
      .promise()
      .query(
        `SELECT id FROM nutritionists WHERE id = ? LIMIT 1`,
        [nutritionistId]
      );

    // If not found by nutritionists.id, try as user_id (for backward compatibility)
    if (nutritionistRecord.length === 0) {
      [nutritionistRecord] = await db
        .promise()
        .query(
          `SELECT id FROM nutritionists WHERE user_id = ? LIMIT 1`,
          [nutritionistId]
        );
    }

    if (nutritionistRecord.length === 0) {
      console.log(`⚠️ No nutritionist found for ID: ${nutritionistId}`);
      return res.json([]);
    }

    const actualNutritionistId = nutritionistRecord[0].id;
    console.log(`🔄 [REVIEWS DEBUG] Input ID: ${nutritionistId} -> Mapped to nutritionist.id: ${actualNutritionistId}`);
    
    const [rows] = await db
      .promise()
      .query(
        `
        SELECT 
          nr.id,
          nr.rating,
          nr.review_text,
          nr.created_at,
          COALESCE(u.full_name, CONCAT('Patient #', nr.patient_id)) AS patient_name,
          u.profile_image AS patient_profile_image
        FROM nutritionist_reviews nr
        LEFT JOIN users u ON nr.patient_id = u.id
        WHERE nr.nutritionist_id = ?
        ORDER BY nr.created_at DESC
      `,
        [actualNutritionistId]
      );

    console.log(`✅ [REVIEWS DEBUG] Found ${rows.length} reviews for nutritionist.id=${actualNutritionistId}`);
    if (rows.length > 0) {
      console.log('📝 First review:', { 
        id: rows[0].id, 
        rating: rows[0].rating, 
        patient_name: rows[0].patient_name,
        created_at: rows[0].created_at
      });
    }

    res.json(rows);
  } catch (error) {
    console.error("Error fetching nutritionist reviews:", error);
    res.status(500).json({ error: "Failed to fetch reviews" });
  }
});

// âœ… Helper: Send push notifications
async function sendPushNotification(fcmToken, payload) {
  try {
    const stringData = {};
    if (payload.data) {
      for (const key in payload.data) {
        stringData[key] = String(payload.data[key]);
      }
    }

    const message = {
      token: fcmToken,
      notification: { title: payload.title, body: payload.body },
      data: stringData,
    };

    const response = await admin.messaging().send(message);
    console.log("Successfully sent message:", response);
    return response;
  } catch (error) {
    console.error("Error sending message:", error);
    throw error;
  }
}

// âœ… Helper: Get assigned nutritionist user ID for a patient
// With reorganized IDs, selected_nutritionist_id now directly references users.id
async function getAssignedNutritionistUserId(patientId) {
  try {
    // Get the patient's selected nutritionist ID (now directly references users.id)
    const [patientRows] = await db.promise().query(
      `SELECT selected_nutritionist_id FROM patients WHERE user_id = ? LIMIT 1`,
      [patientId]
    );
    
    if (patientRows.length === 0 || !patientRows[0].selected_nutritionist_id) {
      return null;
    }
    
    const nutritionistUserId = patientRows[0].selected_nutritionist_id;
    
    // Verify this is a valid nutritionist user
    const [userRows] = await db.promise().query(
      `SELECT id FROM users WHERE id = ? AND role = 'nutritionist' LIMIT 1`,
      [nutritionistUserId]
    );
    
    if (userRows.length === 0) {
      // Fallback: Try to resolve via nutritionists table (backward compatibility)
      const [nutritionistRows] = await db.promise().query(
        `SELECT user_id FROM nutritionists WHERE id = ? AND user_id IS NOT NULL LIMIT 1`,
        [nutritionistUserId]
      );
      
      if (nutritionistRows.length > 0) {
        return nutritionistRows[0].user_id;
      }
      return null;
    }
    
    return userRows[0].id;
  } catch (error) {
    console.error("Error getting assigned nutritionist:", error);
    return null;
  }
}

// âœ… Helper: Create notification in database
async function createNotification(userId, userRole, type, title, content, relatedId = null, relatedType = null) {
  try {
    console.log('ðŸ”” createNotification called:', {
      userId,
      userRole,
      type,
      title,
      contentLength: content.length,
      relatedId,
      relatedType
    });
    
    const [result] = await db.promise().query(
      `INSERT INTO notifications (user_id, user_role, type, title, content, related_id, related_type, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, NOW())`,
      [userId, userRole, type, title, content, relatedId, relatedType]
    );
    
    console.log('ðŸ”” Notification inserted with ID:', result.insertId, 'for user_id:', userId);
    return result.insertId;
  } catch (error) {
    console.error("âŒ Error creating notification:", error);
    console.error("âŒ Error details:", {
      message: error.message,
      stack: error.stack,
      userId,
      userRole
    });
    throw error;
  }
}

// =====================
// NOTIFICATIONS API ENDPOINTS
// =====================
const ALLOWED_NOTIFICATION_ROLES = ['patient', 'nutritionist', 'admin'];

// âœ… Get notifications for a user (patient or nutritionist)
app.get("/api/:role/:userId/notifications", async (req, res) => {
  const userId = Number(req.params.userId);
  const role = req.params.role; // 'patient', 'nutritionist' or 'admin'

  if (!Number.isInteger(userId) || !ALLOWED_NOTIFICATION_ROLES.includes(role)) {
    return res.status(400).json({ error: "Invalid user ID or role" });
  }

  try {
    const { type, unread_only } = req.query;
    let query = `
      SELECT 
        id,
        type,
        title,
        content,
        related_id,
        related_type,
        is_read,
        read_at,
        created_at
      FROM notifications
      WHERE user_id = ? AND user_role = ?
    `;
    const params = [userId, role];

    if (unread_only === 'true') {
      query += ` AND is_read = 0`;
    }

    if (type) {
      query += ` AND type = ?`;
      params.push(type);
    }

    query += ` ORDER BY created_at DESC LIMIT 100`;

    const [notifications] = await db.promise().query(query, params);

    console.log(`ðŸ“¬ Fetching notifications for user ${userId} (${role}):`, {
      count: notifications.length,
      query: query.substring(0, 100) + '...',
      params,
      userId,
      role
    });
    
    // Also check if there are any notifications for this user in the database at all
    const [allNotifications] = await db.promise().query(
      `SELECT id, user_id, user_role, type, title FROM notifications WHERE user_role = ? LIMIT 10`,
      [role]
    );
    console.log(`ðŸ“¬ Sample notifications in database for role ${role}:`, allNotifications.map(n => ({
      id: n.id,
      user_id: n.user_id,
      type: n.type,
      title: n.title
    })));
    
    // Check specifically for this user_id
    const [userNotifications] = await db.promise().query(
      `SELECT id, user_id, user_role, type, title, is_read FROM notifications WHERE user_id = ? AND user_role = ?`,
      [userId, role]
    );
    console.log(`ðŸ“¬ Notifications specifically for user_id ${userId} (${role}):`, userNotifications.length, userNotifications);

    // Format time ago for each notification
    const formattedNotifications = notifications.map(notification => {
      const createdAt = new Date(notification.created_at);
      const now = new Date();
      const diffMs = now - createdAt;
      const diffMins = Math.floor(diffMs / 60000);
      const diffHours = Math.floor(diffMs / 3600000);
      const diffDays = Math.floor(diffMs / 86400000);

      let timeAgo = '';
      if (diffMins < 1) {
        timeAgo = 'Just now';
      } else if (diffMins < 60) {
        timeAgo = `${diffMins} ${diffMins === 1 ? 'minute' : 'minutes'} ago`;
      } else if (diffHours < 24) {
        timeAgo = `${diffHours} ${diffHours === 1 ? 'hour' : 'hours'} ago`;
      } else if (diffDays < 7) {
        timeAgo = `${diffDays} ${diffDays === 1 ? 'day' : 'days'} ago`;
      } else {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        timeAgo = `${months[createdAt.getMonth()]} ${createdAt.getDate()}, ${createdAt.getFullYear()}`;
      }

      return {
        ...notification,
        timeAgo,
        isRead: Boolean(notification.is_read),
      };
    });

    console.log(`âœ… Returning ${formattedNotifications.length} notifications for user ${userId} (${role})`);
    if (formattedNotifications.length > 0) {
      console.log('ðŸ“‹ First notification sample:', {
        id: formattedNotifications[0].id,
        title: formattedNotifications[0].title,
        isRead: formattedNotifications[0].isRead,
        type: formattedNotifications[0].type,
        user_id: userId,
        user_role: role
      });
    } else {
      console.log('âš ï¸ WARNING: No notifications found for user_id', userId, 'role', role);
      console.log('âš ï¸ Check if notifications exist in DB with different user_id');
    }

    res.json(formattedNotifications);
  } catch (error) {
    console.error("Error fetching notifications:", error);
    res.status(500).json({ error: "Failed to fetch notifications" });
  }
});

// âœ… TEST ENDPOINT: Get all notifications (for debugging)
app.get("/api/debug/notifications", async (req, res) => {
  try {
    const [allNotifs] = await db.promise().query(
      `SELECT id, user_id, user_role, type, title, content, is_read, created_at 
       FROM notifications 
       ORDER BY created_at DESC 
       LIMIT 20`
    );
    console.log('ðŸ” DEBUG: All notifications in database:', allNotifs.length);
    res.json({ 
      total: allNotifs.length,
      notifications: allNotifs 
    });
  } catch (error) {
    console.error("Error in debug endpoint:", error);
    res.status(500).json({ error: "Failed to fetch notifications" });
  }
});

// âœ… Mark notification as read
app.put("/api/:role/:userId/notifications/:notificationId/read", async (req, res) => {
  const userId = Number(req.params.userId);
  const role = req.params.role;
  const notificationId = Number(req.params.notificationId);

  if (!Number.isInteger(userId) || !Number.isInteger(notificationId) || !ALLOWED_NOTIFICATION_ROLES.includes(role)) {
    return res.status(400).json({ error: "Invalid parameters" });
  }

  try {
    await db.promise().query(
      `UPDATE notifications 
       SET is_read = 1, read_at = NOW() 
       WHERE id = ? AND user_id = ? AND user_role = ?`,
      [notificationId, userId, role]
    );

    res.json({ success: true, message: "Notification marked as read" });
  } catch (error) {
    console.error("Error marking notification as read:", error);
    res.status(500).json({ error: "Failed to mark notification as read" });
  }
});

// âœ… Mark all notifications as read
app.put("/api/:role/:userId/notifications/read-all", async (req, res) => {
  const userId = Number(req.params.userId);
  const role = req.params.role;

  if (!Number.isInteger(userId) || !ALLOWED_NOTIFICATION_ROLES.includes(role)) {
    return res.status(400).json({ error: "Invalid user ID or role" });
  }

  try {
    await db.promise().query(
      `UPDATE notifications 
       SET is_read = 1, read_at = NOW() 
       WHERE user_id = ? AND user_role = ? AND is_read = 0`,
      [userId, role]
    );

    res.json({ success: true, message: "All notifications marked as read" });
  } catch (error) {
    console.error("Error marking all notifications as read:", error);
    res.status(500).json({ error: "Failed to mark all notifications as read" });
  }
});

// âœ… Get unread notification count
app.get("/api/:role/:userId/notifications/unread-count", async (req, res) => {
  const userId = Number(req.params.userId);
  const role = req.params.role;

  if (!Number.isInteger(userId) || !ALLOWED_NOTIFICATION_ROLES.includes(role)) {
    return res.status(400).json({ error: "Invalid user ID or role" });
  }

  try {
    const [result] = await db.promise().query(
      `SELECT COUNT(*) as count 
       FROM notifications 
       WHERE user_id = ? AND user_role = ? AND is_read = 0`,
      [userId, role]
    );

    res.json({ unreadCount: result[0].count });
  } catch (error) {
    console.error("Error fetching unread count:", error);
    res.status(500).json({ error: "Failed to fetch unread count" });
  }
});

// Health check endpoint (for deployment verification)
app.get("/health", (req, res) => {
  res.json({
    status: "ok",
    timestamp: new Date().toISOString(),
    environment: process.env.NODE_ENV || "development"
  });
});

// ✅ Change password for Patient
app.post("/api/patient/change-password", async (req, res) => {
  const { userId, email, currentPassword, newPassword } = req.body;

  if (!userId || !currentPassword || !newPassword) {
    return res.status(400).json({ error: "Missing required fields" });
  }

  if (newPassword.trim().length < 8) {
    return res.status(400).json({ error: "New password must be at least 8 characters" });
  }

  try {
    // Get user from database
    const [users] = await db.promise().query(
      "SELECT id, password FROM users WHERE id = ? AND role = 'patient'",
      [userId]
    );

    if (users.length === 0) {
      return res.status(404).json({ error: "User not found" });
    }

    const user = users[0];

    // Verify current password
    const isMatch = await bcrypt.compare(currentPassword, user.password);
    if (!isMatch) {
      return res.status(401).json({ error: "Current password is incorrect" });
    }

    // Hash new password
    const hashedNewPassword = await bcrypt.hash(newPassword, 10);

    // Update password
    await db.promise().query(
      "UPDATE users SET password = ? WHERE id = ?",
      [hashedNewPassword, userId]
    );

    // Log activity
    await logActivity(email || 'Patient', 'password_changed', 'Password changed successfully', userId);

    res.json({ success: true, message: "Password updated successfully" });
  } catch (error) {
    console.error("Error changing password:", error);
    res.status(500).json({ error: "Failed to change password" });
  }
});

// ✅ Change password for Nutritionist
app.post("/api/nutritionist/change-password", async (req, res) => {
  const { userId, email, currentPassword, newPassword } = req.body;

  if (!userId || !currentPassword || !newPassword) {
    return res.status(400).json({ error: "Missing required fields" });
  }

  if (newPassword.trim().length < 8) {
    return res.status(400).json({ error: "New password must be at least 8 characters" });
  }

  try {
    // Get user from database (users table for nutritionist)
    const [users] = await db.promise().query(
      "SELECT id, password, email FROM users WHERE id = ? AND role = 'nutritionist'",
      [userId]
    );

    if (users.length === 0) {
      return res.status(404).json({ error: "Nutritionist not found" });
    }

    const user = users[0];

    // Verify current password
    const isMatch = await bcrypt.compare(currentPassword, user.password);
    if (!isMatch) {
      return res.status(401).json({ error: "Current password is incorrect" });
    }

    // Hash new password
    const hashedNewPassword = await bcrypt.hash(newPassword, 10);

    // Update password in users table
    await db.promise().query(
      "UPDATE users SET password = ? WHERE id = ?",
      [hashedNewPassword, userId]
    );

    // Also update in nutritionists table if exists
    await db.promise().query(
      "UPDATE nutritionists SET password = ? WHERE user_id = ?",
      [hashedNewPassword, userId]
    );

    // Log activity
    await logActivity(user.email || email || 'Nutritionist', 'password_changed', 'Password changed successfully', userId);

    res.json({ success: true, message: "Password updated successfully" });
  } catch (error) {
    console.error("Error changing password:", error);
    res.status(500).json({ error: "Failed to change password" });
  }
});

app.get("/health/db", async (req, res) => {
  try {
    await db.promise().query("SELECT 1");
    res.json({ db: "connected" });
  } catch (err) {
    res.status(500).json({ db: "error", message: err.message });
  }
});


app.listen(PORT, "0.0.0.0", () => {
  console.log(`Server running on port ${PORT}`);
  console.log(`Health check: http://localhost:${PORT}/health`);
  if (process.env.NODE_ENV === "production") {
    console.log(`âœ… Production mode: Using Hostinger DB and SMTP`);
    console.log(`ðŸ“ Upload path: ${process.env.ADMIN_UPLOADS_PATH || "NOT SET"}`);
  }
});
