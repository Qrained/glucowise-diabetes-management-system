<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    header('Location: index.php');
    exit();
}

$adminEmail = $_SESSION['email'] ?? 'user@example.com';
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Settings - Glucowise Admin</title>
    <link rel="stylesheet" href="<?= url('assets/css/admin.css') ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
</head>
<body>
    <div class="dashboard-container">
        <!-- Unified Top Header Bar -->
        <header class="unified-header">
            <div class="unified-header-left">
                <button class="menu-toggle" onclick="toggleSidebar()" aria-label="Toggle menu">
                    <i class="fas fa-bars"></i>
                </button>
                <div class="unified-header-logo">
                    <img src="<?= url('assets/images/glucowise_logo.png') ?>" alt="GlucoWise" class="unified-header-logo-img">
                    <span class="unified-header-logo-text">Glucowise Admin</span>
                </div>
            </div>
                        <div class="unified-header-right">
                <div class="user-menu">
                    <img src="<?= url('assets/images/admin_role.png') ?>" alt="Admin" class="header-avatar" onclick="toggleUserMenu()">
                    <div class="user-dropdown" id="userDropdown">
                        <a href="<?= url('settings.php') ?>" class="dropdown-item">
                            <i class="fas fa-cog"></i>
                            Settings
                        </a>
                        <div class="dropdown-divider"></div>
                        <a href="<?= url('logout.php') ?>" class="dropdown-item logout-item">
                            <i class="fas fa-sign-out-alt"></i>
                            Logout
                        </a>
                    </div>
                </div>
            </div>
        </header>

        <!-- Sidebar -->
        <div class="sidebar">
            <nav class="sidebar-nav">
                <a href="<?= url('dashboard.php') ?>" class="nav-item">
                    <i class="fas fa-th-large"></i>
                    <span>Dashboard</span>
                </a>
                <a href="<?= url('patients.php') ?>" class="nav-item">
                    <i class="fas fa-user"></i>
                    <span>Patients</span>
                </a>
                <a href="<?= url('nutritionists.php') ?>" class="nav-item">
                    <i class="fas fa-user-md"></i>
                    <span>Nutritionists</span>
                </a>
                <a href="<?= url('reports.php') ?>" class="nav-item">
                    <i class="fas fa-chart-bar"></i>
                    <span>Reports</span>
                </a>
                <a href="<?= url('applications.php') ?>" class="nav-item">
                    <i class="fas fa-clipboard-list"></i>
                    <span>Pending Applications</span>
                </a>
                <a href="<?= url('settings.php') ?>" class="nav-item active">
                    <i class="fas fa-cog"></i>
                    <span>Settings</span>
                </a>
            </nav>

            <div class="sidebar-footer">
                <div class="user-profile">
                    <img src="<?= url('assets/images/admin_role.png') ?>" alt="Admin" class="profile-img">
                    <div class="profile-info">
                        <div class="profile-name">Admin</div>
                        <div class="profile-email"><?php echo htmlspecialchars($adminEmail); ?></div>
                    </div>
                </div>
            </div>
        </div>

        <div class="sidebar-overlay" onclick="toggleSidebar()"></div>

        <div class="main-content">
            <div class="dashboard-content">
                <div class="page-header">
                    <div>
                        <div class="page-header-title">Admin Settings</div>
                        <div class="page-header-subtitle">
                            Configure your account and basic system preferences. Advanced options can be added later.
                        </div>
                    </div>
                </div>

                <div class="dashboard-grid">
                    <!-- Account card -->
                    <div class="stat-card" style="flex-direction:column; align-items:flex-start;">
                        <h3 style="font-size:16px; font-weight:600; color:#111827; margin-bottom:10px;">
                            Account
                        </h3>
                        <p style="font-size:13px; color:#6B7280; margin-bottom:16px;">
                            Manage your admin account details.
                        </p>
                        <div style="font-size:13px; color:#374151;">
                            <div style="margin-bottom:6px;"><strong>Email:</strong> <?php echo htmlspecialchars($adminEmail); ?></div>
                            <div style="margin-bottom:6px;"><strong>Role:</strong> Admin</div>
                        </div>
                        <button style="margin-top:16px; padding:8px 14px; border-radius:999px; border:1px solid #D1D5DB; background:#F9FAFB; font-size:13px; cursor:not-allowed; color:#9CA3AF;">
                            Change password (via "Forgot Password" on login)
                        </button>
                    </div>

                    <!-- Preferences card -->
                    <div class="stat-card" style="flex-direction:column; align-items:flex-start;">
                        <h3 style="font-size:16px; font-weight:600; color:#111827; margin-bottom:10px;">
                            Preferences
                        </h3>
                        <p style="font-size:13px; color:#6B7280; margin-bottom:16px;">
                            UI and notification preferences.
                        </p>
                        <div style="width:100%; font-size:13px; color:#374151; display:flex; flex-direction:column; gap:10px;">
                            <label style="display:flex; align-items:center; justify-content:space-between; gap:12px;">
                                <span>Email me when a new nutritionist applies</span>
                                <input type="checkbox" checked disabled>
                            </label>
                            <label style="display:flex; align-items:center; justify-content:space-between; gap:12px;">
                                <span>Show in-app notifications for approvals / rejections</span>
                                <input type="checkbox" checked disabled>
                            </label>
                            <label style="display:flex; align-items:center; justify-content:space-between; gap:12px;">
                                <span>Enable 20-minute auto-logout for inactivity</span>
                                <input type="checkbox" checked disabled>
                            </label>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <script>
        const ADMIN_ID = <?php echo (int)($_SESSION['user_id'] ?? 0); ?>;
    </script>
    <script src="<?= url('assets/js/admin.js') ?>"></script>
    <script src="<?= url('assets/js/session-timeout.js') ?>"></script>
    <script>
        function toggleSidebar() {
            const sidebar = document.querySelector('.sidebar');
            const overlay = document.querySelector('.sidebar-overlay');
            sidebar.classList.toggle('show');
            overlay.classList.toggle('show');
        }
    </script>
</body>
</html>

