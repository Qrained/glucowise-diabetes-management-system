<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

// Protect page - admin only
if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    header('Location: index.php');
    exit();
}

// Initial fetch of all applications
try {
    $stmt = $pdo->query("
        SELECT id, full_name, email, phone, qualification, resume_file_name, application_status, created_at, gender 
        FROM nutritionist_applications 
        ORDER BY created_at DESC
        LIMIT 500
    ");
    $applications = $stmt->fetchAll();
    
    // Format all names for proper capitalization
    foreach ($applications as &$app) {
        $app['full_name'] = ucwords(strtolower($app['full_name']));
    }
    unset($app);
} catch (PDOException $e) {
    $applications = [];
}

// Get counts for each status
try {
    $counts = $pdo->query("
        SELECT 
            application_status,
            COUNT(*) as count
        FROM nutritionist_applications
        GROUP BY application_status
    ")->fetchAll(PDO::FETCH_KEY_PAIR);
    
    $allCount = array_sum($counts);
    $pendingCount = $counts['pending'] ?? 0;
    $approvedCount = $counts['approved'] ?? 0;
    $rejectedCount = $counts['rejected'] ?? 0;
} catch (PDOException $e) {
    $allCount = $pendingCount = $approvedCount = $rejectedCount = 0;
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Applications - Glucowise Admin</title>
    <link rel="stylesheet" href="<?= url('assets/css/admin.css') ?>">
    <link rel="stylesheet" href="<?= url('assets/css/applications.css') ?>?v=<?php echo time(); ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
    <style>
        /* Enhanced Filter Section */
        .filter-container {
            background: white;
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 24px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
        }
        
        .filter-row {
            display: grid;
            grid-template-columns: 1fr auto;
            gap: 20px;
            margin-bottom: 20px;
        }
        
        /* Status Tabs */
        .status-tabs {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
        }
        
        .status-tab {
            padding: 10px 20px;
            border: 2px solid #e5e7eb;
            border-radius: 8px;
            background: white;
            color: #6b7280;
            font-size: 14px;
            font-weight: 500;
            cursor: pointer;
            transition: all 0.2s;
            text-decoration: none;
            display: inline-flex;
            align-items: center;
            gap: 8px;
        }
        
        .status-tab:hover {
            border-color: #10b981;
            color: #10b981;
            transform: translateY(-1px);
        }
        
        .status-tab.active {
            background: #10b981;
            border-color: #10b981;
            color: white;
        }
        
        .status-count {
            background: rgba(0, 0, 0, 0.1);
            padding: 2px 8px;
            border-radius: 12px;
            font-size: 12px;
            font-weight: 600;
        }
        
        .status-tab.active .status-count {
            background: rgba(255, 255, 255, 0.2);
        }
        
        /* Date Filter Row */
        .date-filter-row {
            display: grid;
            grid-template-columns: 1fr 1fr auto;
            gap: 16px;
            align-items: end;
        }
        
        .filter-group {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        
        .filter-label {
            font-size: 14px;
            font-weight: 500;
            color: #6b7280;
        }
        
        .filter-input {
            padding: 10px 14px;
            border: 1px solid #d1d5db;
            border-radius: 8px;
            font-size: 14px;
            color: #1f2937;
            transition: all 0.2s;
        }
        
        .filter-input:focus {
            outline: none;
            border-color: #10b981;
            box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.1);
        }
        
        .filter-actions {
            display: flex;
            gap: 12px;
        }
        
        .btn-filter {
            padding: 10px 20px;
            border: none;
            border-radius: 8px;
            font-size: 14px;
            font-weight: 500;
            cursor: pointer;
            transition: all 0.2s;
            display: inline-flex;
            align-items: center;
            gap: 8px;
            text-decoration: none;
        }
        
        .btn-primary {
            background: #10b981;
            color: white;
        }
        
        .btn-primary:hover {
            background: #059669;
            transform: translateY(-1px);
            box-shadow: 0 4px 12px rgba(16, 185, 129, 0.3);
        }
        
        .btn-secondary {
            background: #f3f4f6;
            color: #6b7280;
        }
        
        .btn-secondary:hover {
            background: #e5e7eb;
        }
        
        /* Search Enhancement */
        .search-section {
            margin-bottom: 24px;
        }
        
        .search-bar-enhanced {
            position: relative;
            max-width: 500px;
        }
        
        .search-bar-enhanced i {
            position: absolute;
            left: 14px;
            top: 50%;
            transform: translateY(-50%);
            color: #9ca3af;
        }
        
        .search-bar-enhanced input {
            width: 100%;
            padding: 12px 14px 12px 42px;
            border: 1px solid #d1d5db;
            border-radius: 8px;
            font-size: 14px;
            transition: all 0.2s;
        }
        
        .search-bar-enhanced input:focus {
            outline: none;
            border-color: #10b981;
            box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.1);
        }
        
        /* Active Filters Display */
        .active-filters {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
            margin-top: 16px;
        }
        
        .filter-chip {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 6px 12px;
            background: #dbeafe;
            color: #1e40af;
            border-radius: 6px;
            font-size: 13px;
            font-weight: 500;
        }
        
        /* Responsive Design */
        @media (max-width: 768px) {
            .date-filter-row {
                grid-template-columns: 1fr;
            }
            
            .filter-actions {
                width: 100%;
            }
            
            .btn-filter {
                flex: 1;
            }
            
            .status-tabs {
                width: 100%;
            }
            
            .status-tab {
                flex: 1;
                justify-content: center;
            }
        }
    </style>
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

        <!-- Main Content -->
        <div class="main-content">
            <div class="dashboard-content">
                <div class="page-header">
                    <div>
                        <div class="page-header-title">Nutritionist Applications</div>
                        <div class="page-header-subtitle">
                            Review and manage applications from nutritionists
                        </div>
                    </div>
                </div>

                <!-- Status Filter Tabs -->
                <div class="filter-container">
                    <div class="status-tabs">
                        <button class="status-tab active" data-status="all" onclick="filterByStatus('all')">
                            <i class="fas fa-list"></i>
                            All
                            <span class="status-count" id="countAll"><?php echo $allCount; ?></span>
                        </button>
                        <button class="status-tab" data-status="pending" onclick="filterByStatus('pending')">
                            <i class="fas fa-clock"></i>
                            Pending
                            <span class="status-count" id="countPending"><?php echo $pendingCount; ?></span>
                        </button>
                        <button class="status-tab" data-status="approved" onclick="filterByStatus('approved')">
                            <i class="fas fa-check-circle"></i>
                            Approved
                            <span class="status-count" id="countApproved"><?php echo $approvedCount; ?></span>
                        </button>
                        <button class="status-tab" data-status="rejected" onclick="filterByStatus('rejected')">
                            <i class="fas fa-times-circle"></i>
                            Rejected
                            <span class="status-count" id="countRejected"><?php echo $rejectedCount; ?></span>
                        </button>
                    </div>
                </div>

                <!-- Search and Date Filters -->
                <div class="filter-container" style="margin-top: 20px;">
                    <div style="display: grid; grid-template-columns: 1fr auto auto auto 100px; gap: 12px; align-items: end;">
                        <div class="filter-group">
                            <label class="filter-label">Search</label>
                            <div style="position: relative;">
                                <i class="fas fa-search" style="position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: #9CA3AF;"></i>
                                <input type="text" id="searchInput" class="filter-input" placeholder="Search by name, email or qualification..." style="padding-left: 40px;">
                            </div>
                        </div>
                        <div class="filter-group">
                            <label class="filter-label">Gender</label>
                            <select id="genderFilter" class="filter-input">
                                <option value="">All Genders</option>
                                <option value="Male">Male</option>
                                <option value="Female">Female</option>
                            </select>
                        </div>
                        <div class="filter-group">
                            <label class="filter-label">From Date</label>
                            <input type="date" id="dateFrom" class="filter-input">
                        </div>
                        <div class="filter-group">
                            <label class="filter-label">To Date</label>
                            <input type="date" id="dateTo" class="filter-input">
                        </div>
                        <button onclick="clearFilters()" class="btn-filter btn-secondary">
                            <i class="fas fa-times"></i>
                            Clear
                        </button>
                    </div>
                </div>

                <!-- Actions Bar -->
                <div style="display: flex; justify-content: space-between; align-items: center; margin: 20px 0; flex-wrap: wrap; gap: 12px;">
                    <div style="display: flex; gap: 12px;">
                        <button onclick="exportToCSV()" class="btn-filter btn-primary">
                            <i class="fas fa-download"></i>
                            Export CSV
                        </button>
                        <button onclick="printReport()" class="btn-filter btn-secondary">
                            <i class="fas fa-print"></i>
                            Print Report
                        </button>
                    </div>
                    <div style="padding: 8px 16px; background: #F3F4F6; border-radius: 8px; font-size: 14px; font-weight: 600; color: #374151;">
                        Total: <span id="totalCount"><?php echo count($applications); ?></span> applications
                    </div>
                </div>

                <!-- Table Card -->
                <div class="table-card" style="position: relative;">
                    <div class="loading-overlay" id="loadingOverlay" style="display: none; position: absolute; top: 0; left: 0; right: 0; bottom: 0; background: rgba(255, 255, 255, 0.9); align-items: center; justify-content: center; z-index: 10; border-radius: 12px;">
                        <div style="border: 3px solid #E5E7EB; border-top: 3px solid #10B981; border-radius: 50%; width: 40px; height: 40px; animation: spin 1s linear infinite;"></div>
                    </div>
                    
                    <div class="table-card-body">
                        <table class="data-table" id="applicationsTable">
                            <thead>
                                <tr>
                                    <th style="width: 60px;">No.</th>
                                    <th>Name</th>
                                    <th>Gender</th>
                                    <th>Email</th>
                                    <th>Phone</th>
                                    <th>Qualification</th>
                                    <th style="width: 100px;">Status</th>
                                    <th style="width: 140px;">Applied Date</th>
                                    <th style="width: 120px;">Actions</th>
                                </tr>
                            </thead>
                            <tbody id="tableBody">
                                <?php if (empty($applications)): ?>
                                    <tr>
                                        <td colspan="9" style="padding:32px; text-align:center; color:#9CA3AF;">
                                            No applications found.
                                        </td>
                                    </tr>
                                <?php else: ?>
                                    <?php 
                                    $counter = 1;
                                    foreach ($applications as $app): ?>
                                        <tr>
                                            <td><?php echo $counter++; ?></td>
                                            <td><?php echo htmlspecialchars($app['full_name']); ?></td>
                                            <td><?php echo htmlspecialchars($app['gender'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($app['email']); ?></td>
                                            <td><?php echo htmlspecialchars($app['phone'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($app['qualification'] ?? '-'); ?></td>
                                            <td>
                                                <?php
                                                $statusClass = strtolower($app['application_status']);
                                                $statusColors = [
                                                    'pending' => 'background: #FEF3C7; color: #92400E;',
                                                    'approved' => 'background: #DCFCE7; color: #166534;',
                                                    'rejected' => 'background: #FEE2E2; color: #991B1B;'
                                                ];
                                                $style = $statusColors[$statusClass] ?? '';
                                                ?>
                                                <span style="padding: 4px 12px; border-radius: 12px; font-size: 12px; font-weight: 600; text-transform: capitalize; <?php echo $style; ?>">
                                                    <?php echo htmlspecialchars(ucfirst($app['application_status'])); ?>
                                                </span>
                                            </td>
                                            <td><?php echo $app['created_at'] ? date('M j, Y', strtotime($app['created_at'])) : '-'; ?></td>
                                            <td>
                                                <a href="<?= url('application-details.php?id=' . $app['id']) ?>" style="padding: 6px 12px; background: #3B82F6; color: white; border-radius: 6px; font-size: 13px; text-decoration: none; display: inline-flex; align-items: center; gap: 6px;">
                                                    <i class="fas fa-eye"></i>
                                                    View
                                                </a>
                                            </td>
                                        </tr>
                                    <?php endforeach; ?>
                                <?php endif; ?>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <script>
        const ADMIN_ID = <?php echo (int)($_SESSION['user_id'] ?? 0); ?>;
        
        function toggleSidebar() {
            const sidebar = document.querySelector('.sidebar');
            const overlay = document.querySelector('.sidebar-overlay');
            sidebar.classList.toggle('show');
            overlay.classList.toggle('show');
        }

        function toggleUserMenu() {
            const dropdown = document.getElementById('userDropdown');
            if (dropdown) {
                dropdown.classList.toggle('show');
            }
        }

        // Close user menu when clicking outside
        document.addEventListener('click', function(e) {
            const dropdown = document.getElementById('userDropdown');
            const userMenu = document.querySelector('.user-menu');
            
            if (dropdown && userMenu && !userMenu.contains(e.target)) {
                dropdown.classList.remove('show');
            }
        });

        // Enhanced Real-time Search
        const searchInput = document.getElementById('searchInput');
        const applicationsList = document.getElementById('applicationsList');
        const totalCount = document.getElementById('totalCount');

        if (searchInput && applicationsList) {
            searchInput.addEventListener('input', function() {
                const term = this.value.toLowerCase().trim();
                const cards = applicationsList.querySelectorAll('.application-card');
                let visibleCount = 0;

                cards.forEach(card => {
                    const name = card.getAttribute('data-name') || '';
                    const email = card.getAttribute('data-email') || '';
                    const qualification = card.getAttribute('data-qualification') || '';
                    
                    // Enhanced search: matches name, email, and qualification
                    const nameWords = name.split(' ');
                    const termWords = term.split(' ');
                    
                    const matches = termWords.every(searchWord => 
                        name.includes(searchWord) || 
                        email.includes(searchWord) ||
                        qualification.includes(searchWord) ||
                        nameWords.some(nameWord => nameWord.startsWith(searchWord))
                    );

                    if (matches) {
                        card.style.display = '';
                        visibleCount++;
                    } else {
                        card.style.display = 'none';
                    }
                });

                // Update total count
                if (totalCount) {
                    totalCount.textContent = visibleCount;
                }

                // Show no results message
                const existingNoResults = document.getElementById('no-results-message');
                if (visibleCount === 0 && term !== '') {
                    if (!existingNoResults) {
                        const noResults = document.createElement('div');
                        noResults.id = 'no-results-message';
                        noResults.style.cssText = 'text-align: center; padding: 40px; color: #9ca3af;';
                        noResults.innerHTML = '<i class="fas fa-search" style="font-size: 48px; margin-bottom: 16px; display: block;"></i><p>No applications match your search criteria.</p>';
                        applicationsList.appendChild(noResults);
                    }
                } else {
                    if (existingNoResults) {
                        existingNoResults.remove();
                    }
                }
            });

            // Clear search on Escape key
            searchInput.addEventListener('keydown', function(e) {
                if (e.key === 'Escape') {
                    this.value = '';
                    this.dispatchEvent(new Event('input'));
                    this.blur();
                }
            });
        }

        // Approve Application
        async function approveApplication(applicationId) {
            if (!confirm('Are you sure you want to approve this application?')) {
                return;
            }

            try {
                const response = await fetch('<?= url('approve-application.php') ?>', {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify({
                        application_id: applicationId,
                        admin_id: ADMIN_ID
                    })
                });

                const data = await response.json();
                
                if (data.success) {
                    alert('Application approved successfully!');
                    location.reload();
                } else {
                    alert('Error: ' + (data.error || 'Failed to approve application'));
                }
            } catch (error) {
                console.error('Error:', error);
                alert('Failed to approve application. Please try again.');
            }
        }

        // Reject Application
        async function rejectApplication(applicationId) {
            if (!confirm('Are you sure you want to reject this application?')) {
                return;
            }

            try {
                const response = await fetch('<?= url('reject-application.php') ?>', {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify({
                        application_id: applicationId,
                        admin_id: ADMIN_ID
                    })
                });

                const data = await response.json();
                
                if (data.success) {
                    alert('Application rejected successfully!');
                    location.reload();
                } else {
                    alert('Error: ' + (data.error || 'Failed to reject application'));
                }
            } catch (error) {
                console.error('Error:', error);
                alert('Failed to reject application. Please try again.');
            }
        }

        // State management
        let allApplications = <?php echo json_encode($applications); ?>;
        let currentFilters = {
            status: 'all',
            search: '',
            gender: '',
            dateFrom: '',
            dateTo: ''
        };

        // Initialize
        document.addEventListener('DOMContentLoaded', function() {
            document.getElementById('searchInput').addEventListener('input', debounce(handleSearch, 500));
            document.getElementById('genderFilter').addEventListener('change', handleSearch);
            document.getElementById('dateFrom').addEventListener('change', handleSearch);
            document.getElementById('dateTo').addEventListener('change', handleSearch);
        });

        function debounce(func, wait) {
            let timeout;
            return function executedFunction(...args) {
                const later = () => {
                    clearTimeout(timeout);
                    func(...args);
                };
                clearTimeout(timeout);
                timeout = setTimeout(later, wait);
            };
        }

        // Filter by status tabs
        function filterByStatus(status) {
            // Update active tab
            document.querySelectorAll('.status-tab').forEach(tab => {
                tab.classList.remove('active');
            });
            event.target.closest('.status-tab').classList.add('active');
            
            currentFilters.status = status;
            handleSearch();
        }

        // Handle search with all filters - REAL-TIME DATABASE SEARCH
        async function handleSearch() {
            const search = document.getElementById('searchInput').value.trim();
            const gender = document.getElementById('genderFilter').value;
            const dateFrom = document.getElementById('dateFrom').value;
            const dateTo = document.getElementById('dateTo').value;
            
            currentFilters.search = search;
            currentFilters.gender = gender;
            currentFilters.dateFrom = dateFrom;
            currentFilters.dateTo = dateTo;
            
            document.getElementById('loadingOverlay').style.display = 'flex';
            
            try {
                const params = new URLSearchParams();
                if (search) params.append('search', search);
                if (gender) params.append('gender', gender);
                params.append('status', currentFilters.status);
                if (dateFrom) params.append('date_from', dateFrom);
                if (dateTo) params.append('date_to', dateTo);
                
                const response = await fetch(`<?= url('api/search-applications.php') ?>?${params.toString()}`);
                const result = await response.json();
                
                if (result.success) {
                    allApplications = result.data;
                    renderTable(result.data);
                    updateCounts(result.counts);
                    document.getElementById('totalCount').textContent = result.count;
                } else {
                    alert('Failed to search applications. Please try again.');
                }
            } catch (error) {
                console.error('Search error:', error);
                alert('An error occurred while searching. Please try again.');
            } finally {
                document.getElementById('loadingOverlay').style.display = 'none';
            }
        }

        function renderTable(data) {
            const tbody = document.getElementById('tableBody');
            
            if (data.length === 0) {
                tbody.innerHTML = `
                    <tr>
                        <td colspan="9" style="padding:32px; text-align:center; color:#9CA3AF;">
                            No applications match your search criteria.
                        </td>
                    </tr>
                `;
                return;
            }
            
            let html = '';
            data.forEach((app, index) => {
                const statusClass = (app.application_status || 'pending').toLowerCase();
                const statusColors = {
                    'pending': 'background: #FEF3C7; color: #92400E;',
                    'approved': 'background: #DCFCE7; color: #166534;',
                    'rejected': 'background: #FEE2E2; color: #991B1B;'
                };
                const style = statusColors[statusClass] || '';
                
                let joinDate = '-';
                if (app.formatted_date) {
                    joinDate = app.formatted_date;
                } else if (app.created_at) {
                    const date = new Date(app.created_at);
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                    joinDate = `${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}`;
                }
                
                html += `
                    <tr>
                        <td>${index + 1}</td>
                        <td>${escapeHtml(app.full_name || '-')}</td>
                        <td>${escapeHtml(app.gender || '-')}</td>
                        <td>${escapeHtml(app.email || '-')}</td>
                        <td>${escapeHtml(app.phone || '-')}</td>
                        <td>${escapeHtml(app.qualification || '-')}</td>
                        <td><span style="padding: 4px 12px; border-radius: 12px; font-size: 12px; font-weight: 600; text-transform: capitalize; ${style}">${escapeHtml(app.application_status || 'Pending')}</span></td>
                        <td>${joinDate}</td>
                        <td>
                            <a href="<?= url('application-details.php?id=') ?>${app.id}" style="padding: 6px 12px; background: #3B82F6; color: white; border-radius: 6px; font-size: 13px; text-decoration: none; display: inline-flex; align-items: center; gap: 6px;">
                                <i class="fas fa-eye"></i> View
                            </a>
                        </td>
                    </tr>
                `;
            });
            
            tbody.innerHTML = html;
        }

        function updateCounts(counts) {
            document.getElementById('countAll').textContent = counts.total || 0;
            document.getElementById('countPending').textContent = counts.pending || 0;
            document.getElementById('countApproved').textContent = counts.approved || 0;
            document.getElementById('countRejected').textContent = counts.rejected || 0;
        }

        function clearFilters() {
            document.getElementById('searchInput').value = '';
            document.getElementById('genderFilter').value = '';
            document.getElementById('dateFrom').value = '';
            document.getElementById('dateTo').value = '';
            currentFilters.status = 'all';
            
            // Reset active tab
            document.querySelectorAll('.status-tab').forEach(tab => {
                tab.classList.remove('active');
            });
            document.querySelector('[data-status="all"]').classList.add('active');
            
            handleSearch();
        }

        function exportToCSV() {
            let csv = 'No.,Name,Gender,Email,Phone,Qualification,Status,Applied Date\n';
            
            allApplications.forEach((app, index) => {
                let joinDate = '-';
                if (app.formatted_date) {
                    joinDate = app.formatted_date;
                } else if (app.created_at) {
                    const date = new Date(app.created_at);
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                    joinDate = `${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}`;
                }
                
                const row = [
                    index + 1,
                    app.full_name || '-',
                    app.gender || '-',
                    app.email || '-',
                    app.phone || '-',
                    app.qualification || '-',
                    app.application_status || '-',
                    joinDate
                ];
                csv += row.map(val => `"${val}"`).join(',') + '\n';
            });
            
            const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
            const link = document.createElement('a');
            const url = URL.createObjectURL(blob);
            
            link.setAttribute('href', url);
            link.setAttribute('download', `applications_report_${new Date().toISOString().split('T')[0]}.csv`);
            link.style.visibility = 'hidden';
            
            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);
        }

        function printReport() {
            const filterInfo = [];
            if (currentFilters.status !== 'all') filterInfo.push(`Status: ${currentFilters.status}`);
            if (currentFilters.search) filterInfo.push(`Search: "${currentFilters.search}"`);
            if (currentFilters.gender) filterInfo.push(`Gender: ${currentFilters.gender}`);
            if (currentFilters.dateFrom) filterInfo.push(`From: ${currentFilters.dateFrom}`);
            if (currentFilters.dateTo) filterInfo.push(`To: ${currentFilters.dateTo}`);
            
            let printContent = `
                <!DOCTYPE html>
                <html>
                <head>
                    <title>Applications Report - Glucowise</title>
                    <style>
                        @page { size: A4 landscape; margin: 20mm; }
                        * { margin: 0; padding: 0; box-sizing: border-box; }
                        body { 
                            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                            font-size: 10pt;
                            line-height: 1.4;
                            color: #333;
                        }
                        .header {
                            text-align: center;
                            margin-bottom: 30px;
                            border-bottom: 3px solid #10B981;
                            padding-bottom: 20px;
                        }
                        .header h1 {
                            font-size: 24pt;
                            color: #1F2937;
                            margin-bottom: 5px;
                        }
                        .header .subtitle {
                            font-size: 12pt;
                            color: #6B7280;
                        }
                        .meta-info {
                            background: #F3F4F6;
                            padding: 15px;
                            border-radius: 8px;
                            margin-bottom: 25px;
                            display: flex;
                            justify-content: space-between;
                            flex-wrap: wrap;
                        }
                        .meta-info div { margin: 5px 0; }
                        .meta-label { font-weight: 600; color: #374151; }
                        table { width: 100%; border-collapse: collapse; margin-bottom: 20px; }
                        th, td { border: 1px solid #D1D5DB; padding: 10px 8px; text-align: left; }
                        th {
                            background: #F9FAFB;
                            font-weight: 700;
                            color: #1F2937;
                            font-size: 9pt;
                            text-transform: uppercase;
                            letter-spacing: 0.5px;
                        }
                        tr:nth-child(even) { background: #F9FAFB; }
                        .status-badge {
                            padding: 3px 10px;
                            border-radius: 10px;
                            font-size: 9pt;
                            font-weight: 600;
                            display: inline-block;
                        }
                        .status-badge.approved { background: #DCFCE7; color: #166534; }
                        .status-badge.pending { background: #FEF3C7; color: #92400E; }
                        .status-badge.rejected { background: #FEE2E2; color: #991B1B; }
                        .footer {
                            margin-top: 30px;
                            text-align: center;
                            font-size: 9pt;
                            color: #9CA3AF;
                            border-top: 1px solid #E5E7EB;
                            padding-top: 15px;
                        }
                    </style>
                </head>
                <body>
                    <div class="header">
                        <div style="display: flex; align-items: center; justify-content: center; gap: 15px; margin-bottom: 10px;">
                            <img src="<?= url('assets/images/glucowise_logo.png') ?>" alt="GlucoWise Logo" style="height: 50px; width: auto;">
                            <h1 style="margin: 0;">GlucoWise Nutritionists</h1>
                        </div>
                        <div class="subtitle">Nutritionist Applications Report</div>
                    </div>
                    
                    <div class="meta-info">
                        <div><span class="meta-label">Generated:</span> ${new Date().toLocaleString()}</div>
                        <div><span class="meta-label">Total Records:</span> ${allApplications.length}</div>
                        ${filterInfo.length > 0 ? `<div style="width: 100%; margin-top: 10px;"><span class="meta-label">Filters Applied:</span> ${filterInfo.join(' | ')}</div>` : ''}
                    </div>
                    
                    <table>
                        <thead>
                            <tr>
                                <th style="width: 40px;">No.</th>
                                <th>Applicant Name</th>
                                <th>Gender</th>
                                <th>Email Address</th>
                                <th>Phone Number</th>
                                <th>Qualification</th>
                                <th style="width: 80px;">Status</th>
                                <th style="width: 100px;">Applied Date</th>
                            </tr>
                        </thead>
                        <tbody>
            `;
            
            allApplications.forEach((app, index) => {
                const statusClass = (app.application_status || 'pending').toLowerCase();
                
                let joinDate = '-';
                if (app.formatted_date) {
                    joinDate = app.formatted_date;
                } else if (app.created_at) {
                    const date = new Date(app.created_at);
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                    joinDate = `${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}`;
                }
                
                printContent += `
                    <tr>
                        <td style="text-align: center;">${index + 1}</td>
                        <td>${escapeHtml(app.full_name || '-')}</td>
                        <td>${escapeHtml(app.gender || '-')}</td>
                        <td>${escapeHtml(app.email || '-')}</td>
                        <td>${escapeHtml(app.phone || '-')}</td>
                        <td>${escapeHtml(app.qualification || '-')}</td>
                        <td><span class="status-badge ${statusClass}">${escapeHtml(app.application_status || 'Pending')}</span></td>
                        <td>${joinDate}</td>
                    </tr>
                `;
            });
            
            printContent += `
                        </tbody>
                    </table>
                    
                    <div class="footer">
                        <p>This is a system-generated report from Glucowise Admin Panel</p>
                        <p>© ${new Date().getFullYear()} Glucowise. All rights reserved.</p>
                    </div>
                </body>
                </html>
            `;
            
            const printWindow = window.open('', '', 'width=1000,height=600');
            printWindow.document.write(printContent);
            printWindow.document.close();
            printWindow.focus();
            
            setTimeout(() => {
                printWindow.print();
            }, 500);
        }

        function escapeHtml(text) {
            const map = {
                '&': '&amp;',
                '<': '&lt;',
                '>': '&gt;',
                '"': '&quot;',
                "'": '&#039;'
            };
            return String(text).replace(/[&<>"']/g, m => map[m]);
        }
    </script>
    <script src="<?= url('assets/js/admin.js') ?>"></script>
    <script src="<?= url('assets/js/session-timeout.js') ?>"></script>
</body>
</html>
