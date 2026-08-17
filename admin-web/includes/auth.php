<?php
require_once __DIR__ . '/config.php';
// =====================
// Authentication helpers
// =====================

function isLoggedIn() {
    // Check if session exists and is not expired
    if (!isset($_SESSION['user_id']) || empty($_SESSION['user_id'])) {
        return false;
    }
    
    // Check for session timeout (20 minutes = 1200 seconds)
    $timeout_duration = 20 * 60; // 20 minutes in seconds
    
    if (isset($_SESSION['last_activity']) && (time() - $_SESSION['last_activity']) > $timeout_duration) {
        // Session has expired due to inactivity
        session_destroy();
        return false;
    }
    
    // Update last activity time
    $_SESSION['last_activity'] = time();
    return true;
}

function login($email, $password, $role) {
    global $pdo;

    try {
        // Authenticate by email + password only; role is validated after
        $stmt = $pdo->prepare("SELECT * FROM users WHERE email = ?");
        $stmt->execute([$email]);
        $user = $stmt->fetch(PDO::FETCH_ASSOC);

        if ($user && password_verify($password, $user['password']) && $user['role'] === $role) {
            $_SESSION['user_id'] = $user['id'];
            $_SESSION['email']   = $user['email'];
            $_SESSION['full_name'] = $user['full_name'] ?? '';
            $_SESSION['role']    = $user['role'];
            $_SESSION['last_activity'] = time(); // Set initial activity time
            return true;
        }
        return false;
    } catch (PDOException $e) {
        error_log("Login error: " . $e->getMessage());
        return false;
    }
}

function logout() {
    global $BASE_URL;
    session_destroy();
    header('Location: ' . $BASE_URL . 'index.php');
    exit();
}

function requireLogin() {
    global $BASE_URL;
    if (!isLoggedIn()) {
        header('Location: ' . $BASE_URL . 'index.php');
        exit();
    }
}

function requireRole($requiredRole) {
    global $BASE_URL;
    requireLogin();
    if ($_SESSION['role'] !== $requiredRole) {
        header('Location: ' . $BASE_URL . 'index.php');
        exit();
    }
}

// =====================
// Password reset helpers
// =====================

function generateResetToken() {
    return bin2hex(random_bytes(32));
}

/**
 * Sends a password reset email (or dev link) to the given user email.
 */
function sendPasswordResetEmail($email) {
    global $pdo;

    try {
        // Only allow admin reset for this portal
        $stmt = $pdo->prepare("SELECT * FROM users WHERE email = ? AND role = 'admin'");
        $stmt->execute([$email]);
        $user = $stmt->fetch(PDO::FETCH_ASSOC);

        if (!$user) {
            return false; // No admin account found
        }

        // Generate secure token + expiry
        $token   = generateResetToken();
        $expires = date('Y-m-d H:i:s', strtotime('+1 hour'));

        // Save token + expiry in DB
        $stmt = $pdo->prepare("UPDATE users SET reset_token = ?, reset_token_expires = ? WHERE email = ?");
        $stmt->execute([$token, $expires, $email]);

        // Build reset link using BASE_URL
        global $BASE_URL;
        $resetLink = rtrim($BASE_URL, '/') . "/reset-password.php?token=$token&email=" . urlencode($email);

        // ---------- DEV MODE ----------
        // Since you don't have real email yet, show link on screen
        $_SESSION['dev_reset_link'] = $resetLink;

        // ---------- OPTIONAL REAL EMAIL ----------
        // If later you want to send actual emails (Mailtrap / SMTP), uncomment and configure:
        /*
        $subject = "Password Reset Instructions";
        $message = "Hello,\n\nClick the link below to reset your password:\n$resetLink\n\n"
                 . "This link will expire in 1 hour.\n\nGlucoWise Admin Panel";
        $headers = "From: user@example.com\r\n";
        mail($email, $subject, $message, $headers);
        */

        return true;
    } catch (PDOException $e) {
        error_log("sendPasswordResetEmail error: " . $e->getMessage());
        return false;
    }
}

/**
 * Verify that a token is valid and not expired.
 */
function verifyResetToken($email, $token) {
    global $pdo;

    try {
        $stmt = $pdo->prepare("
            SELECT * FROM users
            WHERE email = ? 
              AND reset_token = ?
              AND reset_token_expires > NOW()
        ");
        $stmt->execute([$email, $token]);
        $user = $stmt->fetch(PDO::FETCH_ASSOC);

        return $user !== false;
    } catch (PDOException $e) {
        error_log("verifyResetToken error: " . $e->getMessage());
        return false;
    }
}

/**
 * Reset password and clear the token.
 */
function resetPassword($email, $newPassword) {
    global $pdo;

    try {
        $hashedPassword = password_hash($newPassword, PASSWORD_BCRYPT);

        $stmt = $pdo->prepare("
            UPDATE users 
            SET password = ?, reset_token = NULL, reset_token_expires = NULL 
            WHERE email = ?
        ");
        return $stmt->execute([$hashedPassword, $email]);
    } catch (PDOException $e) {
        error_log("resetPassword error: " . $e->getMessage());
        return false;
    }
}

/**
 * Clear reset token (in case of cancel or completion).
 */
function clearResetToken($email) {
    global $pdo;

    try {
        $stmt = $pdo->prepare("UPDATE users SET reset_token = NULL, reset_token_expires = NULL WHERE email = ?");
        $stmt->execute([$email]);
        return true;
    } catch (PDOException $e) {
        error_log("clearResetToken error: " . $e->getMessage());
        return false;
    }
}
?>
