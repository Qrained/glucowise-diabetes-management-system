const nodemailer = require("nodemailer");
const path = require("path");
const fs = require("fs");

// Manual .env file loader (no dotenv package needed!)
// Priority: .env (local development) > node.js.env (Hostinger production)
function loadEnvFile(filePath) {
  if (fs.existsSync(filePath)) {
    const envContent = fs.readFileSync(filePath, 'utf8');
    const lines = envContent.split('\n');

    lines.forEach(line => {
      line = line.trim();
      // Skip empty lines and comments
      if (!line || line.startsWith('#')) return;

      // Parse KEY=VALUE
      const match = line.match(/^([^=]+)=(.*)$/);
      if (match) {
        const key = match[1].trim();
        const value = match[2].trim();
        // Only set if not already in environment
        if (!process.env[key]) {
          process.env[key] = value;
        }
      }
    });
    return true;
  }
  return false;
}

// Load environment variables
const hostingerEnvPath = path.join(__dirname, '..', 'node.js.env');
const standardEnvPath = path.join(__dirname, '..', '.env');
if (!loadEnvFile(standardEnvPath)) {
  loadEnvFile(hostingerEnvPath);
}

/**
 * Creates email transporter - Uses Ethereal for demo/testing
 * For production, set USE_REAL_SMTP=true in environment variables
 */
async function createEmailTransporter() {
  // Check if we should use real SMTP (production mode)
  const useRealSMTP = process.env.USE_REAL_SMTP === "true" || process.env.NODE_ENV === "production";
  
  if (useRealSMTP) {
    // Use Hostinger SMTP for production
    const smtpConfig = {
      host: process.env.SMTP_HOST,
      port: parseInt(process.env.SMTP_PORT || "587"),
      secure: process.env.SMTP_SECURE === "true" || false,
      auth: {
        user: process.env.SMTP_USER,
        pass: process.env.SMTP_PASSWORD,
      },
    };

    if (!smtpConfig.auth.user || !smtpConfig.auth.pass) {
      console.warn("⚠️ SMTP credentials missing - falling back to Ethereal");
      // Fall through to Ethereal if SMTP not configured
    } else {
      console.log(`📧 Using Hostinger SMTP: ${smtpConfig.host}:${smtpConfig.port}`);
      return nodemailer.createTransport(smtpConfig);
    }
  }

  // Use Ethereal for demo/testing (default)
  console.log("📧 [MAILER] Using Ethereal (test email service) for demo");
  console.log("📧 [MAILER] Creating Ethereal test account...");
  const testAccount = await nodemailer.createTestAccount();
  console.log(`📧 [MAILER] Ethereal account created: ${testAccount.user}`);
  return nodemailer.createTransport({
    host: "smtp.ethereal.email",
    port: 587,
    secure: false,
    auth: {
      user: testAccount.user,
      pass: testAccount.pass,
    },
  });
}

/**
 * Send notification email
 * @param {string} to - Recipient email address
 * @param {string} subject - Email subject
 * @param {string} htmlContent - HTML email content
 * @returns {Promise<string|null>} - Returns preview URL for Ethereal, null for real SMTP
 */
async function sendNotificationEmail(to, subject, htmlContent) {
  console.log(`📧 [MAILER] Starting email send to: ${to}`);
  try {
    console.log(`📧 [MAILER] Creating transporter...`);
    const transporter = await createEmailTransporter();
    console.log(`📧 [MAILER] Transporter created successfully`);
    const appUrl = process.env.APP_URL || "https://admin.glucowise.my";

    // Replace any localhost/IP URLs in email content with production URL
    const sanitizedContent = htmlContent
      .replace(/http:\/\/localhost[^\s"']*/g, appUrl)
      .replace(/http:\/\/192\.168\.[^\s"']*/g, appUrl)
      .replace(/http:\/\/10\.0\.[^\s"']*/g, appUrl);

    console.log(`📧 [MAILER] Sending email...`);
    const info = await transporter.sendMail({
      from: process.env.SMTP_FROM || '"Glucowise Admin" <user@example.com>',
      to,
      subject,
      html: sanitizedContent,
    });
    console.log(`📧 [MAILER] Email sent, messageId: ${info.messageId}`);

    // Get preview URL for Ethereal emails (for demo purposes)
    const previewUrl = nodemailer.getTestMessageUrl(info);
    
    if (previewUrl) {
      console.log(`✅ Test email sent to ${to}`);
      console.log(`📧 Preview URL: ${previewUrl}`);
      return previewUrl; // Return preview URL for demo
    } else {
      console.log(`✅ Email sent to ${to} (Message ID: ${info.messageId})`);
      return null; // Real email sent (no preview URL)
    }
  } catch (error) {
    console.error("❌ [MAILER] Error sending email:", error.message);
    console.error("❌ [MAILER] Full error:", error);
    // Don't throw - just log the error so app doesn't crash
    // This allows demo to continue even if email fails
    console.warn("⚠️ [MAILER] Email sending failed, but continuing...");
    return null; // Return null instead of throwing
  }
}

module.exports = { sendNotificationEmail };
