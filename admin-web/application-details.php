<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

// Protect page - admin only
if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    header('Location: index.php');
    exit();
}

// Get application ID from URL
$applicationId = isset($_GET['id']) ? (int)$_GET['id'] : 0;

if ($applicationId <= 0) {
    header('Location: applications.php');
    exit();
}

// Fetch application details from database
try {
    $stmt = $pdo->prepare("
        SELECT id, full_name, email, phone, qualification, about, specializations, 
               resume_file_name, application_status, created_at, gender
        FROM nutritionist_applications
        WHERE id = ?
    ");
    $stmt->execute([$applicationId]);
    $application = $stmt->fetch();
    
    if (!$application) {
        header('Location: applications.php');
        exit();
    }
    
    // Format name for proper capitalization
    $application['full_name'] = ucwords(strtolower($application['full_name']));
} catch (PDOException $e) {
    header('Location: applications.php');
    exit();
}

$adminId = $_SESSION['user_id'] ?? 1;
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Application Details - Glucowise Admin</title>
    <link rel="stylesheet" href="<?= url('assets/css/admin.css') ?>">
    <link rel="stylesheet" href="<?= url('assets/css/applications.css') ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
    <style>
        /* FIXED CONSISTENT LAYOUT */
        .application-details-page {
            padding: 32px;
            background-color: #F8F9FB;
            max-width: 1400px;
            margin: 0 auto;
        }

        .details-header {
            background: white;
            border-radius: 12px;
            padding: 24px 32px;
            margin-bottom: 24px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.08);
            border: 1px solid #E5E7EB;
            display: flex;
            justify-content: space-between;
            align-items: flex-start;
            flex-wrap: wrap;
            gap: 20px;
        }

        .details-header-left {
            flex: 1;
            min-width: 250px;
        }

        .details-header-title {
            font-size: 28px;
            font-weight: 700;
            color: #111827;
            margin-bottom: 8px;
            display: flex;
            align-items: center;
            gap: 12px;
            flex-wrap: wrap;
        }

        .details-status-badge {
            display: inline-flex;
            align-items: center;
            padding: 4px 12px;
            border-radius: 999px;
            font-size: 12px;
            font-weight: 600;
            text-transform: uppercase;
        }

        .details-status-badge.pending {
            background-color: #FEF3C7;
            color: #92400E;
        }

        .details-status-badge.approved {
            background-color: #DCFCE7;
            color: #166534;
        }

        .details-status-badge.rejected {
            background-color: #FEE2E2;
            color: #991B1B;
        }

        .details-app-id {
            font-size: 14px;
            color: #6B7280;
            margin-top: 4px;
        }

        .details-header-actions {
            display: flex;
            gap: 12px;
            flex-wrap: wrap;
        }

        .details-action-btn {
            padding: 10px 20px;
            border-radius: 8px;
            font-size: 14px;
            font-weight: 600;
            cursor: pointer;
            border: none;
            transition: all 0.2s ease;
            display: inline-flex;
            align-items: center;
            gap: 8px;
            text-decoration: none;
        }

        .details-action-btn.approve {
            background: #22C55E;
            color: white;
        }

        .details-action-btn.approve:hover {
            background: #16A34A;
        }

        .details-action-btn.reject {
            background: #EF4444;
            color: white;
        }

        .details-action-btn.reject:hover {
            background: #DC2626;
        }

        .details-action-btn.contact {
            background: white;
            color: #374151;
            border: 1px solid #D1D5DB;
        }

        .details-action-btn.contact:hover {
            background: #F9FAFB;
            border-color: #9CA3AF;
        }

        /* FIXED: Two column layout for cards */
        .details-grid {
            display: grid;
            grid-template-columns: 1fr 1fr;
            gap: 24px;
            align-items: start;
        }

        .details-card {
            background: white;
            border-radius: 12px;
            padding: 24px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.08);
            border: 1px solid #E5E7EB;
            height: fit-content;
        }

        .details-card-title {
            font-size: 18px;
            font-weight: 700;
            color: #111827;
            margin-bottom: 20px;
            padding-bottom: 12px;
            border-bottom: 1px solid #E5E7EB;
        }

        /* FIXED: Consistent field layout - NO MORE 2-COLUMN GRID */
        .details-field {
            margin-bottom: 20px;
        }

        .details-field:last-child {
            margin-bottom: 0;
        }

        .details-field-label {
            font-size: 12px;
            font-weight: 600;
            color: #6B7280;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            margin-bottom: 6px;
            display: block;
        }

        .details-field-value {
            font-size: 14px;
            color: #111827;
            line-height: 1.6;
        }

        .details-field-value.empty {
            color: #9CA3AF;
            font-style: italic;
        }

        .details-field-value a {
            color: #2563EB;
            text-decoration: none;
        }

        .details-field-value a:hover {
            text-decoration: underline;
        }

        .document-item {
            display: flex;
            align-items: center;
            gap: 12px;
            padding: 12px;
            background: #F9FAFB;
            border-radius: 8px;
            border: 1px solid #E5E7EB;
            margin-bottom: 12px;
        }

        .document-item:last-child {
            margin-bottom: 0;
        }

        .document-icon {
            width: 40px;
            height: 40px;
            border-radius: 8px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 18px;
            color: white;
            flex-shrink: 0;
        }

        .document-icon.pdf {
            background: #DC2626;
        }

        .document-icon.image {
            background: #2563EB;
        }

        .document-info {
            flex: 1;
            min-width: 0;
        }

        .document-name {
            font-size: 14px;
            font-weight: 600;
            color: #111827;
            margin-bottom: 2px;
            word-break: break-all;
        }

        .document-size {
            font-size: 12px;
            color: #6B7280;
        }

        .document-download {
            padding: 8px;
            background: white;
            border: 1px solid #D1D5DB;
            border-radius: 6px;
            color: #374151;
            cursor: pointer;
            transition: all 0.2s ease;
            flex-shrink: 0;
            text-decoration: none;
            display: inline-flex;
            align-items: center;
            justify-content: center;
        }

        .document-download:hover {
            background: #F9FAFB;
            border-color: #9CA3AF;
        }

        .back-link {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            color: #2563EB;
            text-decoration: none;
            font-size: 14px;
            font-weight: 500;
            margin-bottom: 24px;
            margin-top: 16px; /* Moved down more for better spacing */
            transition: color 0.2s ease;
        }

        .back-link:hover {
            color: #1D4ED8;
            text-decoration: underline;
        }

        /* Responsive Design */
        @media (max-width: 1024px) {
            .details-grid {
                grid-template-columns: 1fr;
            }
        }

        @media (max-width: 768px) {
            .application-details-page {
                padding: 20px 16px;
            }

            .details-header {
                padding: 20px;
            }

            .details-header-title {
                font-size: 24px;
            }

            .details-header-actions {
                width: 100%;
            }

            .details-action-btn {
                flex: 1;
                justify-content: center;
            }
        }
    </style>
</head>
<body>
    <div class="dashboard-container">
        <!-- Sidebar -->
        <div class="sidebar">
            <div class="sidebar-header">
                <div class="logo">
                    <div class="logo-icon">
                        <i class="fas fa-leaf"></i>
                    </div>
                    <span class="logo-text">Glucowise Admin</span>
                </div>
            </div>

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
                <a href="<?= url('applications.php') ?>" class="nav-item active">
                    <i class="fas fa-clipboard-list"></i>
                    <span>Pending Applications</span>
                </a>
                <a href="<?= url('settings.php') ?>" class="nav-item">
                    <i class="fas fa-cog"></i>
                    <span>Settings</span>
                </a>
            </nav>

            <div class="sidebar-footer">
                <div class="user-profile">
                    <img src="<?= url('assets/images/admin_role.png') ?>" alt="Admin" class="profile-img">
                    <div class="profile-info">
                        <div class="profile-name">Admin</div>
                        <div class="profile-email"><?php echo htmlspecialchars($_SESSION['email'] ?? 'user@example.com'); ?></div>
                    </div>
                </div>
            </div>
        </div>

        <div class="sidebar-overlay" onclick="toggleSidebar()"></div>

        <!-- Simplified Top Header Bar (Matching other pages) -->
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

        <!-- Main Content -->
        <div class="main-content">
            <div class="application-details-page">
                <a href="<?= url('applications.php') ?>" class="back-link">
                    <i class="fas fa-arrow-left"></i>
                    Back to Applications
                </a>

                <!-- Header Section -->
                <div class="details-header">
                    <div class="details-header-left">
                        <div class="details-header-title">
                            <?php echo htmlspecialchars($application['full_name']); ?>
                            <span class="details-status-badge <?php echo strtolower($application['application_status']); ?>">
                                <?php echo htmlspecialchars(strtoupper($application['application_status'])); ?>
                            </span>
                        </div>
                        <div class="details-app-id">
                            Application ID: #APP<?php echo str_pad($application['id'], 5, '0', STR_PAD_LEFT); ?>
                        </div>
                    </div>
                    <div class="details-header-actions">
                        <?php if ($application['application_status'] === 'pending'): ?>
                            <button class="details-action-btn approve" onclick="approveApplication(<?php echo $application['id']; ?>)">
                                <i class="fas fa-check"></i>
                                Approve Application
                            </button>
                            <button class="details-action-btn reject" onclick="rejectApplication(<?php echo $application['id']; ?>)">
                                <i class="fas fa-times"></i>
                                Reject Application
                            </button>
                        <?php endif; ?>
                        <a href="mailto:<?php echo htmlspecialchars($application['email']); ?>" class="details-action-btn contact">
                            <i class="fas fa-envelope"></i>
                            Contact Applicant
                        </a>
                    </div>
                </div>

                <!-- Two Column Layout -->
                <div class="details-grid">
                    <!-- Left Column -->
                    <div>
                        <!-- Personal Information Card -->
                        <div class="details-card">
                            <h3 class="details-card-title">Personal Information</h3>
                            
                            <div class="details-field">
                                <span class="details-field-label">Full Name</span>
                                <div class="details-field-value"><?php echo htmlspecialchars($application['full_name']); ?></div>
                            </div>
                            
                            <div class="details-field">
                                <span class="details-field-label">Email Address</span>
                                <div class="details-field-value">
                                    <a href="mailto:<?php echo htmlspecialchars($application['email']); ?>">
                                        <?php echo htmlspecialchars($application['email']); ?>
                                    </a>
                                </div>
                            </div>
                            
                            <div class="details-field">
                                <span class="details-field-label">Phone Number</span>
                                <div class="details-field-value">
                                    <?php echo htmlspecialchars($application['phone'] ?? '-'); ?>
                                </div>
                            </div>
                            
                            <div class="details-field">
                                <span class="details-field-label">Gender</span>
                                <div class="details-field-value">
                                    <?php echo htmlspecialchars($application['gender'] ?? '-'); ?>
                                </div>
                            </div>
                            
                            <div class="details-field">
                                <span class="details-field-label">Date of Submission</span>
                                <div class="details-field-value">
                                    <?php echo $application['created_at'] ? date('F j, Y', strtotime($application['created_at'])) : '-'; ?>
                                </div>
                            </div>
                        </div>

                        <!-- Professional Background Card -->
                        <div class="details-card" style="margin-top: 24px;">
                            <h3 class="details-card-title">Professional Background</h3>
                            
                            <div class="details-field">
                                <span class="details-field-label">Qualification</span>
                                <div class="details-field-value">
                                    <?php echo htmlspecialchars($application['qualification'] ?? '-'); ?>
                                </div>
                            </div>
                            
                            <?php if (!empty($application['specializations'])): ?>
                                <div class="details-field">
                                    <span class="details-field-label">Specializations</span>
                                    <div class="details-field-value">
                                        <?php echo htmlspecialchars($application['specializations']); ?>
                                    </div>
                                </div>
                            <?php endif; ?>
                            
                            <?php if (!empty($application['about'])): ?>
                                <div class="details-field">
                                    <span class="details-field-label">About / Bio</span>
                                    <div class="details-field-value"><?php echo nl2br(htmlspecialchars(trim($application['about']))); ?></div>
                                </div>
                            <?php endif; ?>
                        </div>
                    </div>

                    <!-- Right Column -->
                    <div>
                        <!-- Application Specifics Card -->
                        <div class="details-card">
                            <h3 class="details-card-title">Application Specifics</h3>
                            
                            <div class="details-field">
                                <span class="details-field-label">Date of Submission</span>
                                <div class="details-field-value">
                                    <?php echo $application['created_at'] ? date('F j, Y', strtotime($application['created_at'])) : '-'; ?>
                                </div>
                            </div>
                            
                            <div class="details-field">
                                <span class="details-field-label">Application Status</span>
                                <div class="details-field-value">
                                    <span class="details-status-badge <?php echo strtolower($application['application_status']); ?>" style="display: inline-flex;">
                                        <?php echo htmlspecialchars(ucfirst($application['application_status'])); ?>
                                    </span>
                                </div>
                            </div>
                        </div>

                        <!-- Uploaded Documents Card -->
                        <div class="details-card" style="margin-top: 24px;">
                            <h3 class="details-card-title">Uploaded Documents</h3>
                            <?php if (!empty($application['resume_file_name'])): ?>
                                <?php
                                $fileExt = strtolower(pathinfo($application['resume_file_name'], PATHINFO_EXTENSION));
                                $isPdf = $fileExt === 'pdf';
                                $fileSize = 'N/A';
                                ?>
                                <div class="document-item">
                                    <div class="document-icon <?php echo $isPdf ? 'pdf' : 'image'; ?>">
                                        <i class="fas <?php echo $isPdf ? 'fa-file-pdf' : 'fa-file-image'; ?>"></i>
                                    </div>
                                    <div class="document-info">
                                        <div class="document-name"><?php echo htmlspecialchars($application['resume_file_name']); ?></div>
                                        <div class="document-size"><?php echo htmlspecialchars($fileSize); ?></div>
                                    </div>
                                    <a href="<?= uploads_url('resumes/' . $application['resume_file_name']) ?>" 
                                       target="_blank" 
                                       class="document-download" 
                                       title="Download Resume">
                                        <i class="fas fa-download"></i>
                                    </a>
                                </div>
                            <?php else: ?>
                                <div class="details-field-value empty">No documents uploaded</div>
                            <?php endif; ?>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <script>
        const ADMIN_ID = <?php echo (int)$adminId; ?>;
        const APPLICATION_ID = <?php echo (int)$applicationId; ?>;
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

        // FIXED: Approve Application Function
        function approveApplication(applicationId) {
            if (confirm('Are you sure you want to approve this application?')) {
                // Show loading state
                const btn = event.target.closest('button');
                const originalHTML = btn.innerHTML;
                btn.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Approving...';
                btn.disabled = true;

                fetch('<?= url("api/approve-application.php") ?>', {
                    method: 'POST',
                    credentials: 'same-origin', // Include session cookie
                    headers: {
                        'Content-Type': 'application/json'
                    },
                    body: JSON.stringify({
                        applicationId: applicationId,
                        adminId: ADMIN_ID
                    })
                })
                .then(response => response.json())
                .then(data => {
                    if (data.success) {
                        alert('Ã¢Å“â€œ Application approved successfully!');
                        window.location.href = '<?= url("applications.php") ?>';
                    } else {
                        alert('Error: ' + (data.message || data.error || 'Failed to approve application'));
                        btn.innerHTML = originalHTML;
                        btn.disabled = false;
                    }
                })
                .catch(error => {
                    console.error('Error:', error);
                    alert('Error: ' + error.message);
                    btn.innerHTML = originalHTML;
                    btn.disabled = false;
                });
            }
        }

        // FIXED: Reject Application Function
        function rejectApplication(applicationId) {
            const reason = prompt('Please provide a reason for rejection (optional):');
            if (reason !== null) {
                // Show loading state
                const btn = event.target.closest('button');
                const originalHTML = btn.innerHTML;
                btn.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Rejecting...';
                btn.disabled = true;

                fetch('<?= url("api/reject-application.php") ?>', {
                    method: 'POST',
                    credentials: 'same-origin', // Include session cookie
                    headers: {
                        'Content-Type': 'application/json'
                    },
                    body: JSON.stringify({
                        applicationId: applicationId,
                        adminId: ADMIN_ID,
                        rejectionReason: reason || ''
                    })
                })
                .then(response => response.json())
                .then(data => {
                    if (data.success) {
                        alert('Ã¢Å“â€œ Application rejected successfully!');
                        window.location.href = '<?= url("applications.php") ?>';
                    } else {
                        alert('Error: ' + (data.message || data.error || 'Failed to reject application'));
                        btn.innerHTML = originalHTML;
                        btn.disabled = false;
                    }
                })
                .catch(error => {
                    console.error('Error:', error);
                    alert('Error: ' + error.message);
                    btn.innerHTML = originalHTML;
                    btn.disabled = false;
                });
            }
        }
    </script>
</body>
</html>
