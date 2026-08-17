/**
 * Professional Email Templates for Glucowise
 * All emails use consistent branding and modern design
 */

const fs = require('fs');
const path = require('path');

const APP_NAME = "Glucowise";
const BRAND_COLOR = "#42A5F5"; // Main blue color
const SUCCESS_COLOR = "#4CAF50"; // Green for success
const WARNING_COLOR = "#FF9800"; // Orange for warnings
const DANGER_COLOR = "#F44336"; // Red for errors

// Load and cache logo as base64
let LOGO_BASE64 = null;
function getLogoBase64() {
  if (!LOGO_BASE64) {
    try {
      // Try multiple possible logo locations
      const possiblePaths = [
        path.join(__dirname, '..', '..', 'assets', 'images', 'glucowise_logo.png'),
        path.join(__dirname, '..', '..', 'glucowise_web', 'assets', 'images', 'glucowise_logo.png'),
      ];
      
      for (const logoPath of possiblePaths) {
        if (fs.existsSync(logoPath)) {
          const logoBuffer = fs.readFileSync(logoPath);
          LOGO_BASE64 = `data:image/png;base64,${logoBuffer.toString('base64')}`;
          console.log(`✅ Logo loaded from: ${logoPath}`);
          break;
        }
      }
      
      if (!LOGO_BASE64) {
        console.warn('⚠️ Logo not found, using text fallback');
      }
    } catch (error) {
      console.error('❌ Error loading logo:', error.message);
    }
  }
  return LOGO_BASE64;
}

/**
 * Base email template with header and footer
 */
function getEmailTemplate(content) {
  const logo = getLogoBase64();
  
  return `
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>${APP_NAME}</title>
    </head>
    <body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f7fa;">
      <table role="presentation" style="width: 100%; border-collapse: collapse;">
        <tr>
          <td align="center" style="padding: 40px 0;">
            <table role="presentation" style="width: 600px; max-width: 90%; border-collapse: collapse; background-color: #ffffff; border-radius: 16px; box-shadow: 0 4px 6px rgba(0, 0, 0, 0.1);">
              
              <!-- Header -->
              <tr>
                <td style="padding: 40px 40px 30px 40px; text-align: center; background: linear-gradient(135deg, ${BRAND_COLOR} 0%, #1976D2 100%); border-radius: 16px 16px 0 0;">
                  ${logo ? `
                    <table role="presentation" style="margin: 0 auto; border-collapse: collapse;">
                      <tr>
                        <td style="vertical-align: middle; padding-right: 15px;">
                          <img src="${logo}" alt="${APP_NAME}" style="width: 50px; height: 50px; display: block;" />
                        </td>
                        <td style="vertical-align: middle;">
                          <h1 style="margin: 0; color: #ffffff; font-size: 32px; font-weight: 700; letter-spacing: -0.5px; white-space: nowrap;">
                            ${APP_NAME}
                          </h1>
                        </td>
                      </tr>
                    </table>
                  ` : `
                    <h1 style="margin: 0; color: #ffffff; font-size: 32px; font-weight: 700; letter-spacing: -0.5px;">
                      🩺 ${APP_NAME}
                    </h1>
                  `}
                  <p style="margin: 8px 0 0 0; color: rgba(255, 255, 255, 0.9); font-size: 14px;">
                    Your Health Management Partner
                  </p>
                </td>
              </tr>

              <!-- Content -->
              <tr>
                <td style="padding: 40px;">
                  ${content}
                </td>
              </tr>

              <!-- Footer -->
              <tr>
                <td style="padding: 30px 40px; background-color: #f9fafb; border-radius: 0 0 16px 16px; border-top: 1px solid #e5e7eb;">
                  <table role="presentation" style="width: 100%;">
                    <tr>
                      <td style="text-align: center;">
                        <p style="margin: 0 0 8px 0; color: #6b7280; font-size: 13px;">
                          This email was sent by ${APP_NAME}
                        </p>
                        <p style="margin: 0; color: #9ca3af; font-size: 12px;">
                          © ${new Date().getFullYear()} ${APP_NAME}. All rights reserved.
                        </p>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>

            </table>
          </td>
        </tr>
      </table>
    </body>
    </html>
  `;
}

/**
 * Application Approved Email
 */
function getApprovalEmail(fullName) {
  const content = `
    <div style="text-align: center; margin-bottom: 30px;">
      <div style="display: inline-block; background-color: #e8f5e9; border-radius: 50%; padding: 20px; margin-bottom: 20px;">
        <span style="font-size: 48px;">✅</span>
      </div>
      <h2 style="margin: 0 0 10px 0; color: #1f2937; font-size: 28px; font-weight: 700;">
        Congratulations, ${fullName}!
      </h2>
      <p style="margin: 0; color: ${SUCCESS_COLOR}; font-size: 18px; font-weight: 600;">
        Your Application Has Been Approved
      </p>
    </div>

    <div style="background-color: #f0f9ff; border-left: 4px solid ${BRAND_COLOR}; padding: 20px; margin: 30px 0; border-radius: 8px;">
      <p style="margin: 0 0 15px 0; color: #374151; font-size: 15px; line-height: 1.6;">
        We're thrilled to welcome you to the <strong>${APP_NAME}</strong> team of professional nutritionists!
      </p>
      <p style="margin: 0; color: #374151; font-size: 15px; line-height: 1.6;">
        You can now log in to your account and start helping patients achieve their health goals.
      </p>
    </div>

    <div style="margin: 30px 0;">
      <h3 style="margin: 0 0 15px 0; color: #1f2937; font-size: 18px; font-weight: 600;">
        🚀 What's Next?
      </h3>
      <table role="presentation" style="width: 100%; border-collapse: collapse;">
        <tr>
          <td style="padding: 12px 0; border-bottom: 1px solid #e5e7eb;">
            <span style="color: ${BRAND_COLOR}; font-weight: 600; margin-right: 10px;">1.</span>
            <span style="color: #374151; font-size: 14px;">Download the ${APP_NAME} mobile app</span>
          </td>
        </tr>
        <tr>
          <td style="padding: 12px 0; border-bottom: 1px solid #e5e7eb;">
            <span style="color: ${BRAND_COLOR}; font-weight: 600; margin-right: 10px;">2.</span>
            <span style="color: #374151; font-size: 14px;">Log in using your registered email and password</span>
          </td>
        </tr>
        <tr>
          <td style="padding: 12px 0; border-bottom: 1px solid #e5e7eb;">
            <span style="color: ${BRAND_COLOR}; font-weight: 600; margin-right: 10px;">3.</span>
            <span style="color: #374151; font-size: 14px;">Complete your profile and add your specializations</span>
          </td>
        </tr>
        <tr>
          <td style="padding: 12px 0;">
            <span style="color: ${BRAND_COLOR}; font-weight: 600; margin-right: 10px;">4.</span>
            <span style="color: #374151; font-size: 14px;">Start connecting with patients and providing care!</span>
          </td>
        </tr>
      </table>
    </div>

    <div style="background-color: #fef3c7; border-radius: 8px; padding: 16px; margin: 30px 0;">
      <p style="margin: 0; color: #92400e; font-size: 13px; line-height: 1.5;">
        <strong>💡 Tip:</strong> If you haven't set a password yet, use the "Forgot Password" feature in the app to create one.
      </p>
    </div>

    <p style="margin: 30px 0 0 0; color: #6b7280; font-size: 14px; line-height: 1.6;">
      If you have any questions or need assistance, please don't hesitate to contact our support team.
    </p>

    <p style="margin: 20px 0 0 0; color: #374151; font-size: 14px; line-height: 1.6;">
      Best regards,<br>
      <strong>The ${APP_NAME} Admin Team</strong>
    </p>
  `;

  return getEmailTemplate(content);
}

/**
 * Application Rejected Email
 */
function getRejectionEmail(fullName, rejectionReason) {
  const content = `
    <div style="text-align: center; margin-bottom: 30px;">
      <div style="display: inline-block; background-color: #fee2e2; border-radius: 50%; padding: 20px; margin-bottom: 20px;">
        <span style="font-size: 48px;">❌</span>
      </div>
      <h2 style="margin: 0 0 10px 0; color: #1f2937; font-size: 28px; font-weight: 700;">
        Application Update
      </h2>
      <p style="margin: 0; color: #6b7280; font-size: 16px;">
        Hi ${fullName},
      </p>
    </div>

    <div style="background-color: #fef2f2; border-left: 4px solid ${DANGER_COLOR}; padding: 20px; margin: 30px 0; border-radius: 8px;">
      <p style="margin: 0 0 15px 0; color: #374151; font-size: 15px; line-height: 1.6;">
        We appreciate your interest in joining the <strong>${APP_NAME}</strong> team. After careful review, we regret to inform you that your application was <strong>not approved</strong> at this time.
      </p>
    </div>

    <div style="margin: 30px 0;">
      <h3 style="margin: 0 0 15px 0; color: #1f2937; font-size: 18px; font-weight: 600;">
        📋 Reason for Rejection
      </h3>
      <div style="background-color: #f9fafb; border: 1px solid #e5e7eb; border-radius: 8px; padding: 20px;">
        <p style="margin: 0; color: #374151; font-size: 14px; line-height: 1.6;">
          ${rejectionReason || 'No specific reason provided'}
        </p>
      </div>
    </div>

    <div style="background-color: #eff6ff; border-radius: 8px; padding: 20px; margin: 30px 0;">
      <h3 style="margin: 0 0 15px 0; color: #1f2937; font-size: 16px; font-weight: 600;">
        🔄 What You Can Do
      </h3>
      <ul style="margin: 0; padding-left: 20px; color: #374151; font-size: 14px; line-height: 1.8;">
        <li>Review and update your qualifications</li>
        <li>Add additional certifications or credentials</li>
        <li>Update your experience and specializations</li>
        <li>Reapply when you've addressed the concerns mentioned above</li>
      </ul>
    </div>

    <div style="background-color: #f0f9ff; border-radius: 8px; padding: 16px; margin: 30px 0; border-left: 3px solid ${BRAND_COLOR};">
      <p style="margin: 0; color: #1e40af; font-size: 13px; line-height: 1.5;">
        <strong>💬 Need Help?</strong> If you have questions about this decision or need guidance on reapplying, please contact our support team.
      </p>
    </div>

    <p style="margin: 30px 0 0 0; color: #6b7280; font-size: 14px; line-height: 1.6;">
      We appreciate your understanding and hope to see your application again in the future.
    </p>

    <p style="margin: 20px 0 0 0; color: #374151; font-size: 14px; line-height: 1.6;">
      Best regards,<br>
      <strong>The ${APP_NAME} Admin Team</strong>
    </p>
  `;

  return getEmailTemplate(content);
}

/**
 * Password Reset Email with Countdown Timer
 */
function getPasswordResetEmail(fullName, resetCode, email, userRole = 'patient') {
  // Generate a unique ID for this email's countdown
  const countdownId = `countdown-${Date.now()}`;
  
  const content = `
    <div style="text-align: center; margin-bottom: 30px;">
      <div style="display: inline-block; background-color: #dbeafe; border-radius: 50%; padding: 20px; margin-bottom: 20px;">
        <span style="font-size: 48px;">🔐</span>
      </div>
      <h2 style="margin: 0 0 10px 0; color: #1f2937; font-size: 28px; font-weight: 700;">
        Password Reset Request
      </h2>
      <p style="margin: 0; color: #6b7280; font-size: 16px;">
        Hi ${fullName},
      </p>
    </div>

    <div style="background-color: #f0f9ff; border-left: 4px solid ${BRAND_COLOR}; padding: 20px; margin: 30px 0; border-radius: 8px;">
      <p style="margin: 0; color: #374151; font-size: 15px; line-height: 1.6;">
        We received a request to reset the password for your <strong>${APP_NAME}</strong> account.
      </p>
    </div>

    <div style="margin: 30px 0;">
      <h3 style="margin: 0 0 15px 0; color: #1f2937; font-size: 18px; font-weight: 600; text-align: center;">
        Your Reset Code
      </h3>
      <div style="background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); border-radius: 12px; padding: 30px; margin: 20px 0; text-align: center; box-shadow: 0 4px 12px rgba(102, 126, 234, 0.3);">
        <p style="margin: 0; font-size: 42px; font-weight: 700; letter-spacing: 12px; color: #ffffff; font-family: 'Courier New', monospace; text-shadow: 2px 2px 4px rgba(0,0,0,0.2);">
          ${resetCode}
        </p>
      </div>
      
      <!-- Countdown Timer with Visual Warning -->
      <div style="text-align: center; margin: 20px 0;">
        <div style="background-color: #fef2f2; border: 2px solid ${DANGER_COLOR}; border-radius: 8px; padding: 15px; display: inline-block; min-width: 200px;">
          <p style="margin: 0 0 8px 0; color: ${DANGER_COLOR}; font-size: 14px; font-weight: 600;">
            ⚠️ Code expires in:
          </p>
          <div id="${countdownId}" style="font-size: 28px; font-weight: 700; color: ${DANGER_COLOR}; font-family: 'Courier New', monospace; letter-spacing: 2px;">
            15:00
          </div>
          <p style="margin: 8px 0 0 0; color: #9ca3af; font-size: 11px;">
            (Timer updates in real-time)
          </p>
        </div>
      </div>
      
      <script>
        (function() {
          var countdownEl = document.getElementById('${countdownId}');
          if (!countdownEl) return;
          
          // Set expiry time to 15 minutes from now
          var expiryTime = new Date().getTime() + (15 * 60 * 1000);
          
          function updateCountdown() {
            var now = new Date().getTime();
            var timeLeft = expiryTime - now;
            
            if (timeLeft <= 0) {
              countdownEl.innerHTML = 'EXPIRED';
              countdownEl.style.color = '#9CA3AF';
              return;
            }
            
            var minutes = Math.floor(timeLeft / (1000 * 60));
            var seconds = Math.floor((timeLeft % (1000 * 60)) / 1000);
            
            // Pad with zeros
            var minutesStr = minutes < 10 ? '0' + minutes : '' + minutes;
            var secondsStr = seconds < 10 ? '0' + seconds : '' + seconds;
            
            countdownEl.innerHTML = minutesStr + ':' + secondsStr;
            
            // Update every second
            setTimeout(updateCountdown, 1000);
          }
          
          // Start countdown immediately
          updateCountdown();
        })();
      </script>
    </div>

    <div style="margin: 30px 0;">
      <h3 style="margin: 0 0 15px 0; color: #1f2937; font-size: 18px; font-weight: 600;">
        📱 How to Reset Your Password
      </h3>
      <table role="presentation" style="width: 100%; border-collapse: collapse;">
        <tr>
          <td style="padding: 15px; background-color: #f9fafb; border-radius: 8px 8px 0 0; border-bottom: 1px solid #e5e7eb;">
            <div style="display: table; width: 100%;">
              <div style="display: table-cell; vertical-align: middle; width: 40px;">
                <div style="background-color: ${BRAND_COLOR}; color: white; width: 28px; height: 28px; border-radius: 50%; text-align: center; line-height: 28px; font-weight: 600; font-size: 14px;">1</div>
              </div>
              <div style="display: table-cell; vertical-align: middle; padding-left: 12px;">
                <span style="color: #374151; font-size: 14px;">Open the ${APP_NAME} mobile app</span>
              </div>
            </div>
          </td>
        </tr>
        <tr>
          <td style="padding: 15px; background-color: #f9fafb; border-bottom: 1px solid #e5e7eb;">
            <div style="display: table; width: 100%;">
              <div style="display: table-cell; vertical-align: middle; width: 40px;">
                <div style="background-color: ${BRAND_COLOR}; color: white; width: 28px; height: 28px; border-radius: 50%; text-align: center; line-height: 28px; font-weight: 600; font-size: 14px;">2</div>
              </div>
              <div style="display: table-cell; vertical-align: middle; padding-left: 12px;">
                <span style="color: #374151; font-size: 14px;">Tap on "Forgot Password"</span>
              </div>
            </div>
          </td>
        </tr>
        <tr>
          <td style="padding: 15px; background-color: #f9fafb; border-bottom: 1px solid #e5e7eb;">
            <div style="display: table; width: 100%;">
              <div style="display: table-cell; vertical-align: middle; width: 40px;">
                <div style="background-color: ${BRAND_COLOR}; color: white; width: 28px; height: 28px; border-radius: 50%; text-align: center; line-height: 28px; font-weight: 600; font-size: 14px;">3</div>
              </div>
              <div style="display: table-cell; vertical-align: middle; padding-left: 12px;">
                <span style="color: #374151; font-size: 14px;">Enter your email: <strong>${email}</strong></span>
              </div>
            </div>
          </td>
        </tr>
        <tr>
          <td style="padding: 15px; background-color: #f9fafb; border-bottom: 1px solid #e5e7eb;">
            <div style="display: table; width: 100%;">
              <div style="display: table-cell; vertical-align: middle; width: 40px;">
                <div style="background-color: ${BRAND_COLOR}; color: white; width: 28px; height: 28px; border-radius: 50%; text-align: center; line-height: 28px; font-weight: 600; font-size: 14px;">4</div>
              </div>
              <div style="display: table-cell; vertical-align: middle; padding-left: 12px;">
                <span style="color: #374151; font-size: 14px;">Enter the 6-digit code shown above</span>
              </div>
            </div>
          </td>
        </tr>
        <tr>
          <td style="padding: 15px; background-color: #f9fafb; border-radius: 0 0 8px 8px;">
            <div style="display: table; width: 100%;">
              <div style="display: table-cell; vertical-align: middle; width: 40px;">
                <div style="background-color: ${BRAND_COLOR}; color: white; width: 28px; height: 28px; border-radius: 50%; text-align: center; line-height: 28px; font-weight: 600; font-size: 14px;">5</div>
              </div>
              <div style="display: table-cell; vertical-align: middle; padding-left: 12px;">
                <span style="color: #374151; font-size: 14px;">Create your new secure password</span>
              </div>
            </div>
          </td>
        </tr>
      </table>
    </div>

    <div style="background-color: #fef3c7; border-radius: 8px; padding: 16px; margin: 30px 0;">
      <p style="margin: 0; color: #92400e; font-size: 13px; line-height: 1.5;">
        <strong>🔒 Security Note:</strong> If you didn't request this password reset, please ignore this email. Your password will remain unchanged, and your account is secure.
      </p>
    </div>

    <p style="margin: 30px 0 0 0; color: #6b7280; font-size: 14px; line-height: 1.6;">
      Need help? Contact our support team anytime.
    </p>

    <p style="margin: 20px 0 0 0; color: #374151; font-size: 14px; line-height: 1.6;">
      Best regards,<br>
      <strong>The ${APP_NAME} Team</strong>
    </p>
  `;

  return getEmailTemplate(content);
}

module.exports = {
  getApprovalEmail,
  getRejectionEmail,
  getPasswordResetEmail
};
