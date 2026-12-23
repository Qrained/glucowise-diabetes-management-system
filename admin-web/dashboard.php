<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

// Check if user is logged in and is admin
if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    header('Location: index.php');
    exit();
}

// Get dashboard statistics
$stats = getDashboardStats();
$recentActivity = getRecentActivity(50);

// Fetch pending applications
try {
    $stmt = $pdo->prepare("
        SELECT id, full_name, email, phone, qualification, application_status, created_at
        FROM nutritionist_applications
        WHERE application_status = 'pending'
        ORDER BY created_at DESC
        LIMIT 5
    ");
    $stmt->execute();
    $pendingApplications = $stmt->fetchAll();

    // Format all names for proper capitalization
    foreach ($pendingApplications as &$app) {
        $app['full_name'] = ucwords(strtolower($app['full_name']));
    }
    unset($app); // Break reference
} catch (PDOException $e) {
    $pendingApplications = [];
}

// Fetch user registration data for chart (last 12 months)
// Only count patients and nutritionists (exclude admin users)
try {
    $stmt = $pdo->query("
        SELECT 
            DATE_FORMAT(created_at, '%Y-%m') as month,
            DATE_FORMAT(created_at, '%b') as month_name,
            COUNT(*) as count
        FROM users
        WHERE created_at >= DATE_SUB(NOW(), INTERVAL 12 MONTH)
        AND role IN ('patient', 'nutritionist')
        GROUP BY DATE_FORMAT(created_at, '%Y-%m'), DATE_FORMAT(created_at, '%b')
        ORDER BY month ASC
    ");
    $registrationData = $stmt->fetchAll();
    
    // Create arrays for all 12 months (fill missing months with 0)
    $months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    $currentMonth = (int)date('n'); // Current month number (1-12)
    $chartLabels = [];
    $chartData = [];
    
    // Build array of last 12 months
    for ($i = 11; $i >= 0; $i--) {
        $monthIndex = ($currentMonth - $i - 1 + 12) % 12;
        $chartLabels[] = $months[$monthIndex];
        $chartData[] = 0; // Initialize with 0
    }
    
    // Fill in actual data
    foreach ($registrationData as $row) {
        $monthName = $row['month_name'];
        $key = array_search($monthName, $chartLabels);
        if ($key !== false) {
            $chartData[$key] = (int)$row['count'];
        }
    }
    
} catch (PDOException $e) {
    // Fallback to demo data if query fails
    $chartLabels = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    $chartData = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Glucowise Admin Dashboard</title>
    <link rel="stylesheet" href="<?= url('assets/css/admin.css') ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        /* FULL WIDTH LAYOUT - FILLS ENTIRE PAGE */
        .dashboard-content {
            padding: 32px 40px;
            background-color: #F8F9FB;
            max-width: none; /* NO WIDTH RESTRICTION */
            margin: 0;
        }

        /* CONSISTENT HEADER: TITLE LEFT, SUBTITLE RIGHT (like Nutritionists page) */
        .page-header {
            margin-bottom: 32px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 20px;
        }

        .page-header-title {
            font-size: 22px;
            font-weight: 700;
            color: #111827;
            margin: 0;
        }

        .page-header-subtitle {
            font-size: 13px;
            color: #6B7280;
            font-weight: 400;
            margin: 0;
        }

        /* 3-COLUMN HORIZONTAL STATS */
        .stats-grid {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 20px;
            margin-bottom: 32px;
        }

        .stat-card {
            background: white;
            padding: 24px;
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
            border: 1px solid #E5E7EB;
            display: flex;
            align-items: center;
            gap: 16px;
            transition: all 0.2s ease;
            position: relative;
            overflow: hidden;
        }

        .stat-card::before {
            content: '';
            position: absolute;
            top: 0;
            left: 0;
            right: 0;
            height: 3px;
            background: linear-gradient(90deg, #6366F1, #8B5CF6);
            opacity: 0;
            transition: opacity 0.2s ease;
        }

        .stat-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08);
        }

        .stat-card:hover::before {
            opacity: 1;
        }

        .stat-icon {
            width: 56px;
            height: 56px;
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 24px;
            background: linear-gradient(135deg, #EBF4FF, #DBEAFE);
            color: #2563EB;
            flex-shrink: 0;
        }

        .stat-content {
            flex: 1;
        }

        .stat-value {
            font-size: 32px;
            font-weight: 700;
            color: #111827;
            line-height: 1;
            margin-bottom: 6px;
        }

        .stat-label {
            font-size: 13px;
            color: #6B7280;
            font-weight: 500;
            text-transform: uppercase;
            letter-spacing: 0.03em;
        }

        /* TWO-COLUMN LAYOUT: Chart (60%) + Activity (40%) */
        .dashboard-grid {
            display: grid;
            grid-template-columns: 1.5fr 1fr;
            gap: 24px;
            margin-bottom: 32px;
        }

        .chart-card {
            background: white;
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
            border: 1px solid #E5E7EB;
            overflow: hidden;
            transition: box-shadow 0.2s ease;
        }

        .chart-card:hover {
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08);
        }

        .chart-header {
            padding: 20px 24px;
            border-bottom: 1px solid #F3F4F6;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .chart-header h3 {
            font-size: 16px;
            font-weight: 600;
            color: #111827;
            margin: 0;
        }

        .trend-indicator {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            padding: 4px 10px;
            border-radius: 16px;
            font-size: 12px;
            font-weight: 600;
            background: linear-gradient(135deg, #DCFCE7, #BBF7D0);
            color: #166534;
        }

        .trend-indicator::before {
            content: 'â†‘ ';
        }

        .chart-content {
            padding: 24px;
            height: 280px;
        }

        .activity-card {
            background: white;
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
            border: 1px solid #E5E7EB;
            overflow: hidden;
            transition: box-shadow 0.2s ease;
        }

        .activity-card:hover {
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08);
        }

        .activity-header {
            padding: 20px 24px;
            border-bottom: 1px solid #F3F4F6;
        }

        .activity-header h3 {
            font-size: 16px;
            font-weight: 600;
            color: #111827;
            margin: 0;
        }

        .activity-list {
            padding: 8px;
            max-height: 324px;
            overflow-y: auto;
        }

        .activity-item {
            display: flex;
            gap: 12px;
            padding: 12px;
            border-radius: 8px;
            transition: background 0.15s;
            margin-bottom: 2px;
        }

        .activity-item:hover {
            background: #F9FAFB;
        }

        .activity-icon {
            width: 36px;
            height: 36px;
            border-radius: 8px;
            background: linear-gradient(135deg, #EBF4FF, #DBEAFE);
            color: #2563EB;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 14px;
            flex-shrink: 0;
        }

        .activity-content {
            flex: 1;
        }

        .activity-text {
            font-size: 13px;
            color: #374151;
            line-height: 1.5;
            margin-bottom: 2px;
            font-weight: 500;
        }

        .activity-time {
            font-size: 11px;
            color: #9CA3AF;
        }

        .applications-card {
            background: white;
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
            border: 1px solid #E5E7EB;
            overflow: hidden;
        }

        .applications-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding: 20px 24px;
            background: linear-gradient(135deg, #FEF3C7, #FDE68A);
            border-bottom: 1px solid #F59E0B;
        }

        .applications-header .header-left {
            display: flex;
            align-items: center;
            gap: 10px;
        }

        .applications-header .header-left i {
            color: #D97706;
            font-size: 18px;
        }

        .applications-header h3 {
            font-size: 16px;
            color: #78350F;
            font-weight: 600;
            margin: 0;
        }

        .view-all-link {
            color: #2563EB;
            font-size: 13px;
            font-weight: 600;
            text-decoration: none;
        }

        .view-all-link:hover {
            text-decoration: underline;
        }

        .applications-list {
            padding: 8px 16px 16px;
        }

        .application-item {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding: 14px;
            border-radius: 8px;
            transition: background 0.15s;
            margin-bottom: 4px;
        }

        .application-item:hover {
            background: #F9FAFB;
        }

        .application-left {
            display: flex;
            align-items: center;
            gap: 12px;
            flex: 1;
        }

        .application-avatar-placeholder {
            width: 40px;
            height: 40px;
            border-radius: 50%;
            background: linear-gradient(135deg, #EBF4FF, #DBEAFE);
            display: flex;
            align-items: center;
            justify-content: center;
            color: #2563EB;
            font-size: 16px;
            flex-shrink: 0;
        }

        .application-info {
            flex: 1;
        }

        .application-name {
            font-size: 14px;
            font-weight: 600;
            color: #111827;
            margin-bottom: 3px;
        }

        .application-date {
            font-size: 12px;
            color: #6B7280;
        }

        .review-btn {
            padding: 6px 16px;
            background: linear-gradient(135deg, #2563EB, #1D4ED8);
            color: white;
            border: none;
            border-radius: 6px;
            font-size: 12px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.2s;
            text-decoration: none;
            display: inline-block;
        }

        .review-btn:hover {
            transform: translateY(-1px);
            box-shadow: 0 2px 8px rgba(37, 99, 235, 0.3);
        }

        /* Responsive */
        @media (max-width: 1400px) {
            .dashboard-grid {
                grid-template-columns: 1fr;
            }
        }

        @media (max-width: 1024px) {
            .stats-grid {
                grid-template-columns: repeat(2, 1fr);
            }
            .page-header {
                flex-direction: column;
                align-items: flex-start;
            }
        }

        @media (max-width: 768px) {
            .dashboard-content {
                padding: 20px 16px;
            }
            .stats-grid {
                grid-template-columns: 1fr;
            }
            
            /* Ensure Review button stays beside name on mobile */
            .application-item {
                display: flex;
                justify-content: space-between;
                align-items: center;
            }
            
            .application-left {
                flex: 1;
                min-width: 0; /* Allow text truncation if needed */
            }
            
            .review-btn {
                flex-shrink: 0;
                white-space: nowrap;
            }
        }

        .activity-list::-webkit-scrollbar {
            width: 6px;
        }

        .activity-list::-webkit-scrollbar-track {
            background: #F3F4F6;
            border-radius: 3px;
        }

        .activity-list::-webkit-scrollbar-thumb {
            background: #D1D5DB;
            border-radius: 3px;
        }
    </style>
<style>
.activity-card .activity-header,.activity-controls,.activity-pages{display:flex;align-items:center;gap:8px;flex-wrap:wrap}
.activity-card .activity-header{justify-content:space-between;padding:16px 20px}
.activity-controls{min-width:0;align-items:flex-end}
.activity-controls label{display:grid;gap:3px;font:500 11px Inter,sans-serif;color:#475569}
.activity-controls input{min-width:0;width:130px;box-sizing:border-box}
.activity-controls :is(input,button,select){height:34px;box-sizing:border-box}
.activity-controls :is(input,button,select),.activity-pages button{border:1px solid #dce3eb;border-radius:8px;background:white;color:#334155;font:500 12px Inter,sans-serif;padding:7px;cursor:pointer}
.activity-card .activity-list{max-height:none;overflow:visible;padding:4px 10px}
.activity-card .activity-item{padding:7px 10px;align-items:center;overflow-wrap:anywhere}
.activity-card .activity-content{min-width:0}
.activity-pages{padding:8px 18px;border-top:1px solid #eef2f6;font-size:12px;color:#52637a}
.activity-pages span{margin-right:auto}
.activity-pages button:disabled{opacity:.45;cursor:default}
.activity-pages button:enabled:hover{background:#eff6ff;color:#1d4ed8}
.activity-empty{padding:20px;color:#52637a;font-size:14px}
</style></head>
<body>
    <div class="dashboard-container">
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

        <div class="sidebar">
            <nav class="sidebar-nav">
                <a href="<?= url('dashboard.php') ?>" class="nav-item active">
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

        <div class="main-content">
            <div class="dashboard-content">
                <!-- HEADER: Title Left, Subtitle Right (same line like Nutritionists page) -->
                <div class="page-header">
    <div>
        <h1 class="page-header-title">Dashboard</h1>
        <p class="page-header-subtitle">
            Welcome back!
        </p>
    </div>
</div>


                <!-- 3 HORIZONTAL STAT CARDS -->
                <div class="stats-grid">
                    <div class="stat-card">
                        <div class="stat-icon">
                            <i class="fas fa-users"></i>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value"><?php echo number_format($stats['total_users'] ?? 0); ?></div>
                            <div class="stat-label">Total Users</div>
                        </div>
                    </div>
                    
                    <div class="stat-card">
                        <div class="stat-icon">
                            <i class="fas fa-user"></i>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value"><?php echo number_format($stats['patients'] ?? 0); ?></div>
                            <div class="stat-label">Patients</div>
                        </div>
                    </div>
                    
                    <div class="stat-card">
                        <div class="stat-icon">
                            <i class="fas fa-utensils"></i>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value"><?php echo number_format($stats['nutritionists'] ?? 0); ?></div>
                            <div class="stat-label">Nutritionists</div>
                        </div>
                    </div>
                </div>

                <!-- CHART + ACTIVITY SIDE BY SIDE -->
                <div class="dashboard-grid">
                    <div class="chart-card">
                        <div class="chart-header">
                            <h3>User Registration Trends</h3>
                            <div class="trend-indicator">
                                <span>Last 30 days</span>
                            </div>
                        </div>
                        <div class="chart-content">
                            <canvas id="registrationChart"></canvas>
                        </div>
                    </div>

                    <div class="activity-card">
                        <div class="activity-header">
                            <h3>Recent Activity</h3>
                            <div class="activity-controls">
                              <select aria-label="Activity type" id="activity-type">
                                <option value="all">All activity</option>
                                <option value="registration">Registrations</option>
                                <option value="application">Applications</option>
                                <option value="approved">Approvals</option>
                                <option value="rejected">Rejections</option>
                                <option value="other">Other updates</option>
                              </select>
                              <label>Start date<input type="date" id="activity-from"></label>
                              <label>End date<input type="date" id="activity-to"></label>
                              <button type="button" id="activity-clear" aria-label="Clear activity dates">Clear</button>
                            </div>
                        </div>
                        <div class="activity-list">
                            <?php if (empty($recentActivity)): ?>
                                <div class="activity-item">
                                    <div class="activity-content">
                                        <div class="activity-text" style="color: #999; font-style: italic;">No recent activity</div>
                                    </div>
                                </div>
                            <?php else: ?>
                                <?php foreach ($recentActivity as $activity):
                                    $kind = [
                                        'patient_registered'=>'registration', 'nutritionist_registered'=>'registration',
                                        'doctor_registered'=>'registration', 'resume_submitted'=>'application',
                                        'application_approved'=>'approved', 'application_rejected'=>'rejected'
                                    ][$activity['action_type'] ?? ''] ?? 'other';
                                ?>
                                    <div class="activity-item" data-day="<?= htmlspecialchars($activity['activity_day'] ?? '') ?>" data-kind="<?= $kind ?>">
                                        <div class="activity-icon">
                                            <i class="<?php echo htmlspecialchars(str_replace('fa-shield-check', 'fa-check-circle', $activity['icon'])); ?>"></i>
                                        </div>
                                        <div class="activity-content">
                                            <div class="activity-text"><?php echo htmlspecialchars($activity['description']); ?></div>
                                            <div class="activity-time"><?php echo htmlspecialchars($activity['time']); ?></div>
                                        </div>
                                    </div>
                                <?php endforeach; ?>
                            <?php endif; ?>
                        </div>
                    </div>
                </div>

                <!-- PENDING APPLICATIONS -->
                <div class="applications-card">
                    <div class="applications-header">
                        <div class="header-left">
                            <i class="fas fa-clipboard-check"></i>
                            <h3>Pending Nutritionist Applications</h3>
                        </div>
                        <a href="<?= url('applications.php') ?>" class="view-all-link">View All Applications</a>
                    </div>
                    <div class="applications-list">
                        <?php if (empty($pendingApplications)): ?>
                            <div class="application-item">
                                <div class="application-left">
                                    <div class="application-info">
                                        <div class="application-name" style="color: #999; font-style: italic;">No pending applications</div>
                                    </div>
                                </div>
                            </div>
                        <?php else: ?>
                            <?php foreach ($pendingApplications as $app): ?>
                                <div class="application-item">
                                    <div class="application-left">
                                        <div class="application-avatar-placeholder">
                                            <i class="fas fa-user"></i>
                                        </div>
                                        <div class="application-info">
                                            <div class="application-name"><?php echo htmlspecialchars($app['full_name']); ?></div>
                                            <div class="application-date">Applied: <?php echo date('M j, Y', strtotime($app['created_at'])); ?></div>
                                        </div>
                                    </div>
                                    <a href="<?= url('application-details.php?id=' . $app['id']) ?>" class="review-btn">Review</a>
                                </div>
                            <?php endforeach; ?>
                        <?php endif; ?>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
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

        const ctx = document.getElementById('registrationChart');
        if (ctx) {
            const gradient = ctx.getContext('2d').createLinearGradient(0, 0, 0, 250);
            gradient.addColorStop(0, 'rgba(99, 102, 241, 0.2)');
            gradient.addColorStop(1, 'rgba(99, 102, 241, 0.0)');

            new Chart(ctx, {
                type: 'line',
                data: {
                    labels: <?php echo json_encode($chartLabels); ?>,
                    datasets: [{
                        label: 'Patients & Nutritionists',
                        data: <?php echo json_encode($chartData); ?>,
                        borderColor: '#6366F1',
                        backgroundColor: gradient,
                        borderWidth: 2.5,
                        fill: true,
                        tension: 0.4,
                        pointBackgroundColor: '#6366F1',
                        pointBorderColor: '#fff',
                        pointBorderWidth: 2,
                        pointRadius: 4,
                        pointHoverRadius: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: {
                        legend: { display: false },
                        tooltip: {
                            backgroundColor: 'rgba(17, 24, 39, 0.95)',
                            padding: 10,
                            displayColors: false,
                            callbacks: {
                                label: (context) => context.parsed.y + ' registrations'
                            }
                        }
                    },
                    scales: {
                        x: {
                            grid: { display: false },
                            ticks: { color: '#9CA3AF', font: { size: 11 } }
                        },
                        y: {
                            grid: { color: '#F3F4F6' },
                            ticks: { color: '#9CA3AF', font: { size: 11 } },
                            beginAtZero: true
                        }
                    }
                }
            });
        }
    </script>
<script>
// Both sources provide a newest-first window of up to 50 recent events.
document.addEventListener('DOMContentLoaded', () => {
  const list = document.querySelector('.activity-list')
  const type = document.querySelector('#activity-type')
  const from = document.querySelector('#activity-from')
  const to = document.querySelector('#activity-to')
  const clear = document.querySelector('#activity-clear')
  const rows = Array.from(list.querySelectorAll('.activity-item')).filter(row => row.querySelector('.activity-icon'))
  const pager = document.createElement('div')
  pager.className = 'activity-pages'
  pager.innerHTML = '<span aria-live="polite"></span><button type="button">Previous</button><button type="button">Next</button>'
  list.after(pager)
  const [prev, next] = pager.querySelectorAll('button')
  const size = 4
  let start = 0
  function render(offset) {
    start = offset
    const invalid = from.value && to.value && from.value > to.value
    clear.disabled = !from.value && !to.value
    const selected = rows.filter(({dataset: {kind, day}}) =>
      (type.value === 'all' || kind === type.value) &&
      (!from.value || day >= from.value) && (!to.value || day <= to.value))
    const count = selected.length
    list.replaceChildren(...selected.slice(start, start + size))
    if (!count) {
      const empty = document.createElement('p')
      empty.className = 'activity-empty'
      empty.setAttribute('role', 'status')
      empty.textContent = invalid ? 'End date must be on or after start date.' : 'No matches in the latest 50 activities.'
      list.append(empty)
    }
    pager.querySelector('span').textContent = count ? (start + 1) + '–' + Math.min(start + size, count) + ' of ' + count : '0 results'
    prev.disabled = start === 0
    next.disabled = start + size >= count
  }
  prev.onclick = () => render(start - size)
  next.onclick = () => render(start + size)
  type.onchange = from.onchange = to.onchange = () => render(0)
  clear.onclick = () => { from.value = to.value = ''; render(0); from.focus() }
  render(0)
})
</script></body>
</html>
