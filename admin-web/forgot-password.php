<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

// Redirect if already logged in as admin
if (isLoggedIn() && $_SESSION['role'] === 'admin') {
    header('Location: dashboard.php');
    exit();
}

$message = '';
$error = '';

// Handle form submission
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $email = trim($_POST['email'] ?? '');

    if (empty($email)) {
        $error = 'Please enter your email address.';
    } else {
        if (sendPasswordResetEmail($email)) {
            $message = 'If this email is registered, password reset instructions have been generated.';
        } else {
            $error = 'Email address not found or an error occurred. Please try again.';
        }
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Forgot Password - Admin Panel</title>
    <link rel="stylesheet" href="<?= url('assets/css/reset-password.css') ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
</head>
<body>
    <div class="reset-container">
        <div class="reset-header">
            <h1>Admin Panel</h1>
        </div>
        
        <div class="reset-card">
            <div class="reset-header-card">
                <h2>Forgot Your Password?</h2>
                <p>Enter your email address and we’ll send you instructions to reset your password.</p>
            </div>
            
            <?php if ($message): ?>
                <div class="success-message">
                    <i class="fas fa-check-circle"></i>
                    <?php echo htmlspecialchars($message); ?>
                </div>
            <?php endif; ?>

            <?php if ($error): ?>
                <div class="error-message">
                    <i class="fas fa-exclamation-circle"></i>
                    <?php echo htmlspecialchars($error); ?>
                </div>
            <?php endif; ?>

            <form method="POST" class="reset-form">
                <div class="form-group">
                    <label for="email">Email Address</label>
                    <div class="input-group">
                        <input type="email" id="email" name="email" placeholder="Enter your email address" required>
                        <i class="fas fa-envelope input-icon"></i>
                    </div>
                </div>
                
                <button type="submit" class="reset-btn">
                    <i class="fas fa-paper-plane"></i>
                    Send Reset Instructions
                </button>
            </form>

            <?php if (isset($_SESSION['dev_reset_link'])): ?>
				<div class="dev-reset-link" style="
					margin-top: 20px;
					background: #eef;
					padding: 12px 14px;
					border-radius: 6px;
					word-break: break-all;
					font-size: 0.95em;
				">
					<strong>Development Reset Link:</strong><br>
					<a href="<?php echo htmlspecialchars($_SESSION['dev_reset_link']); ?>" 
					   target="_blank" 
					   style="color: #0044cc; text-decoration: underline;">
					   Click here to open reset page
					</a>
				</div>
				<?php unset($_SESSION['dev_reset_link']); ?>
			<?php endif; ?>
            
            <div class="reset-footer">
                <a href="<?= url('index.php') ?>" class="back-link">
                    <i class="fas fa-arrow-left"></i>
                    Back to Login
                </a>
            </div>
        </div>
        
        <div class="reset-footer-page">
            <p>© 2025 Admin Panel. All rights reserved.</p>
        </div>
    </div>
</body>
</html>
