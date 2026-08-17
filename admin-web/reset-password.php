<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

// Check if token is valid
$token = $_GET['token'] ?? '';
$email = $_GET['email'] ?? '';

if (empty($token) || empty($email)) {
    header('Location: forgot-password.php');
    exit();
}

// Verify token
if (!verifyResetToken($email, $token)) {
    header('Location: forgot-password.php?error=invalid_token');
    exit();
}

$message = '';
$error = '';

if ($_POST) {
    $newPassword = $_POST['new_password'] ?? '';
    $confirmPassword = $_POST['confirm_password'] ?? '';
    
    if (empty($newPassword) || empty($confirmPassword)) {
        $error = 'Please fill in all fields';
    } elseif ($newPassword !== $confirmPassword) {
        $error = 'Passwords do not match';
    } elseif (strlen($newPassword) < 8) {
        $error = 'Password must be at least 8 characters long';
    } else {
        if (resetPassword($email, $newPassword)) {
            $message = 'Password has been reset successfully. You can now login with your new password.';
            // Clear the token after successful reset
            clearResetToken($email);
        } else {
            $error = 'Error resetting password. Please try again.';
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Reset Password - Admin Panel</title>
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
                <h2>Reset Your Password</h2>
                <p>Please enter and confirm your new password below to reset it.</p>
            </div>
            
            <?php if ($message): ?>
				<div class="success-message">
					<i class="fas fa-check-circle"></i>
					<?php echo htmlspecialchars($message); ?>
				</div>

				<!-- Moved the button below the success box -->
				<div class="success-actions" style="text-align: center; margin-top: 20px;">
					<a href="<?= url('index.php') ?>" class="login-link" 
					   style="display: inline-block; padding: 10px 18px; background-color: #007bff; color: #fff; border-radius: 6px; text-decoration: none; font-weight: 600;">
					   Go to Login
					</a>
				</div>
			<?php endif; ?>

            
            <?php if ($error): ?>
            <div class="error-message">
                <i class="fas fa-exclamation-circle"></i>
                <?php echo htmlspecialchars($error); ?>
            </div>
            <?php endif; ?>
            
            <?php if (!$message): ?>
            <form method="POST" class="reset-form" id="resetForm">
                <div class="form-group">
                    <label for="new_password">New Password</label>
                    <div class="input-group">
                        <input type="password" id="new_password" name="new_password" placeholder="Enter new password" required>
                        <i class="fas fa-eye-slash password-toggle" onclick="togglePassword('new_password')"></i>
                    </div>
                    <div class="password-strength">
                        <div class="strength-bar">
                            <div class="strength-fill" id="strengthFill"></div>
                        </div>
                        <span class="strength-text" id="strengthText">Enter a password</span>
                    </div>
                </div>
                
                <div class="form-group">
                    <label for="confirm_password">Confirm Password</label>
                    <div class="input-group">
                        <input type="password" id="confirm_password" name="confirm_password" placeholder="Confirm new password" required>
                        <i class="fas fa-eye-slash password-toggle" onclick="togglePassword('confirm_password')"></i>
                    </div>
                    <div class="password-match" id="passwordMatch">
                        <i class="fas fa-times"></i>
                        <span>Passwords do not match</span>
                    </div>
                </div>
                
                <button type="submit" class="reset-btn" id="submitBtn" disabled>
                    <i class="fas fa-key"></i>
                    Reset Password
                </button>
            </form>
            <?php endif; ?>
            
            <div class="reset-footer">
                <a href="<?= url('forgot-password.php') ?>" class="back-link">
                    <i class="fas fa-arrow-left"></i>
                    Back to Forgot Password
                </a>
            </div>
        </div>
        
        <div class="reset-footer-page">
            <p>© 2025 Admin Panel. All rights reserved.</p>
        </div>
    </div>

    <script>
        // Password strength checker
        function checkPasswordStrength(password) {
            let strength = 0;
            let strengthText = '';
            let strengthColor = '';
            
            if (password.length >= 8) strength++;
            if (password.match(/[a-z]/)) strength++;
            if (password.match(/[A-Z]/)) strength++;
            if (password.match(/[0-9]/)) strength++;
            if (password.match(/[^a-zA-Z0-9]/)) strength++;
            
            switch (strength) {
                case 0:
                case 1:
                    strengthText = 'Weak';
                    strengthColor = '#dc3545';
                    break;
                case 2:
                case 3:
                    strengthText = 'Medium';
                    strengthColor = '#ffc107';
                    break;
                case 4:
                case 5:
                    strengthText = 'Strong';
                    strengthColor = '#28a745';
                    break;
            }
            
            return { strength, strengthText, strengthColor };
        }
        
        // Update password strength indicator
        function updatePasswordStrength() {
            const password = document.getElementById('new_password').value;
            const strengthBar = document.getElementById('strengthFill');
            const strengthText = document.getElementById('strengthText');
            
            if (password.length === 0) {
                strengthBar.style.width = '0%';
                strengthBar.style.backgroundColor = '#e9ecef';
                strengthText.textContent = 'Enter a password';
                strengthText.style.color = '#6c757d';
                return;
            }
            
            const { strength, strengthText: text, strengthColor } = checkPasswordStrength(password);
            const percentage = (strength / 5) * 100;
            
            strengthBar.style.width = percentage + '%';
            strengthBar.style.backgroundColor = strengthColor;
            strengthText.textContent = text;
            strengthText.style.color = strengthColor;
        }
        
        // Check password match
        function checkPasswordMatch() {
            const password = document.getElementById('new_password').value;
            const confirmPassword = document.getElementById('confirm_password').value;
            const matchDiv = document.getElementById('passwordMatch');
            const submitBtn = document.getElementById('submitBtn');
            
            if (confirmPassword.length === 0) {
                matchDiv.style.display = 'none';
                submitBtn.disabled = true;
                return;
            }
            
            if (password === confirmPassword) {
                matchDiv.innerHTML = '<i class="fas fa-check"></i><span>Passwords match</span>';
                matchDiv.className = 'password-match success';
                submitBtn.disabled = false;
            } else {
                matchDiv.innerHTML = '<i class="fas fa-times"></i><span>Passwords do not match</span>';
                matchDiv.className = 'password-match error';
                submitBtn.disabled = true;
            }
            
            matchDiv.style.display = 'flex';
        }
        
        // Toggle password visibility
        function togglePassword(inputId) {
            const input = document.getElementById(inputId);
            const icon = input.nextElementSibling;
            
            if (input.type === 'password') {
                input.type = 'text';
                icon.classList.remove('fa-eye-slash');
                icon.classList.add('fa-eye');
            } else {
                input.type = 'password';
                icon.classList.remove('fa-eye');
                icon.classList.add('fa-eye-slash');
            }
        }
        
        // Event listeners
        document.getElementById('new_password').addEventListener('input', function() {
            updatePasswordStrength();
            checkPasswordMatch();
        });
        
        document.getElementById('confirm_password').addEventListener('input', checkPasswordMatch);
        
        // Form validation
        document.getElementById('resetForm').addEventListener('submit', function(e) {
            const password = document.getElementById('new_password').value;
            const confirmPassword = document.getElementById('confirm_password').value;
            
            if (password !== confirmPassword) {
                e.preventDefault();
                alert('Passwords do not match!');
                return false;
            }
            
            if (password.length < 8) {
                e.preventDefault();
                alert('Password must be at least 8 characters long!');
                return false;
            }
        });
    </script>
</body>
</html>
