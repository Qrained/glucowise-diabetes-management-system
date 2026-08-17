<?php
session_start();
require_once 'includes/config.php';
require_once 'includes/auth.php';

if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    header('Location: index.php');
    exit();
}

// Fetch nutritionists (from nutritionists table if exists, else from users)
try {
    $stmt = $pdo->query("
        SELECT id, full_name, email, phone, qualification, status, created_at, gender
        FROM nutritionists
        ORDER BY created_at DESC
        LIMIT 500
    ");
    $nutritionists = $stmt->fetchAll();

    // Format all names for proper capitalization
    foreach ($nutritionists as &$n) {
        if (!empty($n['full_name'])) {
            $n['full_name'] = ucwords(strtolower($n['full_name']));
        }
    }
    unset($n); // Break reference
} catch (PDOException $e) {
    $nutritionists = [];
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Nutritionists - Glucowise Admin</title>
    <link rel="stylesheet" href="<?= url('assets/css/admin.css') ?>">
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" rel="stylesheet">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
    <style>
        /* Enhanced Modern Styles */
        .filter-container {
            background: white;
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 24px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.08);
            border: 1px solid #E5E7EB;
        }
        
        .filter-grid {
            display: grid;
            grid-template-columns: 1fr auto auto 100px;
            gap: 12px;
            align-items: end;
        }
        
        .filter-field {
            display: flex;
            flex-direction: column;
            gap: 6px;
        }
        
        .filter-label {
            font-size: 12px;
            font-weight: 600;
            color: #6B7280;
            text-transform: uppercase;
            letter-spacing: 0.05em;
        }
        
        .filter-input, .date-input {
            padding: 10px 12px;
            border: 1px solid #D1D5DB;
            border-radius: 8px;
            font-size: 14px;
            font-family: 'Inter', sans-serif;
            transition: all 0.2s ease;
        }
        
        .filter-input:focus, .date-input:focus {
            outline: none;
            border-color: #3B82F6;
            box-shadow: 0 0 0 3px rgba(59, 130, 246, 0.1);
        }
        
        .search-field {
            position: relative;
        }
        
        .search-field i {
            position: absolute;
            left: 12px;
            top: 38px;
            color: #9CA3AF;
            pointer-events: none;
        }
        
        .search-field input {
            padding-left: 40px;
            width: 100%;
        }
        
        .btn {
            padding: 10px 16px;
            border: none;
            border-radius: 8px;
            font-size: 14px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.2s ease;
            display: inline-flex;
            align-items: center;
            gap: 8px;
            justify-content: center;
        }
        
        .btn-primary {
            background: #3B82F6;
            color: white;
        }
        
        .btn-primary:hover {
            background: #2563EB;
            transform: translateY(-1px);
            box-shadow: 0 4px 12px rgba(59, 130, 246, 0.3);
        }
        
        .btn-secondary {
            background: #F3F4F6;
            color: #374151;
        }
        
        .btn-secondary:hover {
            background: #E5E7EB;
        }
        
        .btn-clear {
            background: #FEF3C7;
            color: #92400E;
        }
        
        .btn-clear:hover {
            background: #FDE68A;
        }
        
        .actions-bar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 20px;
            flex-wrap: wrap;
            gap: 12px;
        }
        
        .actions-left {
            display: flex;
            gap: 12px;
        }
        
        .count-badge {
            padding: 8px 16px;
            background: #F3F4F6;
            border-radius: 8px;
            font-size: 14px;
            font-weight: 600;
            color: #374151;
        }
        
        .loading-overlay {
            display: none;
            position: absolute;
            top: 0;
            left: 0;
            right: 0;
            bottom: 0;
            background: rgba(255, 255, 255, 0.9);
            align-items: center;
            justify-content: center;
            z-index: 10;
            border-radius: 12px;
        }
        
        .loading-overlay.show {
            display: flex;
        }
        
        .spinner {
            border: 3px solid #E5E7EB;
            border-top: 3px solid #3B82F6;
            border-radius: 50%;
            width: 40px;
            height: 40px;
            animation: spin 1s linear infinite;
        }
        
        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }
        
        .status-badge {
            padding: 4px 12px;
            border-radius: 12px;
            font-size: 12px;
            font-weight: 600;
            text-transform: capitalize;
        }
        
        .status-badge.approved {
            background: #DCFCE7;
            color: #166534;
        }
        
        .status-badge.pending {
            background: #FEF3C7;
            color: #92400E;
        }
        
        .status-badge.rejected {
            background: #FEE2E2;
            color: #991B1B;
        }
        
        /* Responsive Design */
        @media (max-width: 1024px) {
            .filter-grid {
                grid-template-columns: 1fr;
            }
            
            .actions-bar {
                flex-direction: column;
                align-items: stretch;
            }
            
            .actions-left {
                flex-wrap: wrap;
            }
        }
        
        @media (max-width: 640px) {
            .filter-container {
                padding: 16px;
            }
            
            .btn {
                width: 100%;
            }
        }
        
        /* Print Styles */
        @media print {
            .sidebar, .unified-header, .filter-container, .actions-bar, .btn {
                display: none !important;
            }
            
            .main-content {
                margin-left: 0 !important;
                padding: 20px !important;
            }
            
            .table-card {
                box-shadow: none !important;
                border: 1px solid #ddd !important;
            }
            
            body {
                background: white !important;
            }
        }
    </style>
</head>
<body>
    <div class="dashboard-container">
        <!-- Simplified Top Header Bar (No Search, No Notifications) -->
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
                <a href="<?= url('nutritionists.php') ?>" class="nav-item active">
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
                <div class="page-header">
                    <div>
                        <div class="page-header-title">Nutritionists Management</div>
                        <div class="page-header-subtitle">
                            Manage and view all approved nutritionists
                        </div>
                    </div>
                </div>

                <!-- Enhanced Filter Container -->
                <div class="filter-container">
                    <div class="filter-grid">
                        <div class="filter-field search-field">
                            <label class="filter-label">Search</label>
                            <i class="fas fa-search"></i>
                            <input type="text" id="searchInput" class="filter-input" placeholder="Search by name, email, phone or qualification...">
                        </div>
                        <div class="filter-field">
                            <label class="filter-label">Gender</label>
                            <select id="genderFilter" class="filter-input">
                                <option value="">All Genders</option>
                                <option value="Male">Male</option>
                                <option value="Female">Female</option>
                            </select>
                        </div>
                        <div class="filter-field">
                            <label class="filter-label">From Date</label>
                            <input type="date" id="dateFrom" class="date-input">
                        </div>
                        <div class="filter-field">
                            <label class="filter-label">To Date</label>
                            <input type="date" id="dateTo" class="date-input">
                        </div>
                        <button onclick="clearFilters()" class="btn btn-clear">
                            <i class="fas fa-times"></i>
                            Clear
                        </button>
                    </div>
                </div>

                <!-- Actions Bar -->
                <div class="actions-bar">
                    <div class="actions-left">
                        <button onclick="exportToCSV()" class="btn btn-primary">
                            <i class="fas fa-download"></i>
                            Export CSV
                        </button>
                        <button onclick="printReport()" class="btn btn-secondary">
                            <i class="fas fa-print"></i>
                            Print Report
                        </button>
                    </div>
                    <div class="count-badge">
                        Total: <span id="totalCount"><?php echo count($nutritionists); ?></span> nutritionists
                    </div>
                </div>

                <!-- Table Card -->
                <div class="table-card" style="position: relative;">
                    <div class="loading-overlay" id="loadingOverlay">
                        <div class="spinner"></div>
                    </div>
                    
                    <div class="table-card-body">
                        <table class="data-table" id="nutritionistsTable">
                            <thead>
                                <tr>
                                    <th style="width: 60px;">No.</th>
                                    <th>Name</th>
                                    <th>Gender</th>
                                    <th>Email</th>
                                    <th>Phone</th>
                                    <th>Qualification</th>
                                    <th style="width: 100px;">Status</th>
                                    <th style="width: 140px;">Joined Date</th>
                                </tr>
                            </thead>
                            <tbody id="tableBody">
                                <?php if (empty($nutritionists)): ?>
                                    <tr>
                                        <td colspan="8" style="padding:32px; text-align:center; color:#9CA3AF;">
                                            No nutritionists found in the system.
                                        </td>
                                    </tr>
                                <?php else: ?>
                                    <?php 
                                    $counter = 1;
                                    foreach ($nutritionists as $n): ?>
                                        <tr>
                                            <td><?php echo $counter++; ?></td>
                                            <td><?php echo htmlspecialchars($n['full_name'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($n['gender'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($n['email'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($n['phone'] ?? '-'); ?></td>
                                            <td><?php echo htmlspecialchars($n['qualification'] ?? '-'); ?></td>
                                            <td>
                                                <span class="status-badge <?php echo strtolower($n['status'] ?? 'pending'); ?>">
                                                    <?php echo htmlspecialchars(ucfirst($n['status'] ?? 'Pending')); ?>
                                                </span>
                                            </td>
                                            <td><?php echo $n['created_at'] ? date('M j, Y', strtotime($n['created_at'])) : '-'; ?></td>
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

        // State management
        let allNutritionists = <?php echo json_encode($nutritionists); ?>;
        let currentFilters = {
            search: '',
            gender: '',
            dateFrom: '',
            dateTo: ''
        };

        // Initialize - Dynamic Database Search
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
                if (dateFrom) params.append('date_from', dateFrom);
                if (dateTo) params.append('date_to', dateTo);
                
                const response = await fetch(`<?= url('api/search-nutritionists.php') ?>?${params.toString()}`);
                const result = await response.json();
                
                if (result.success) {
                    allNutritionists = result.data;
                    renderTable(result.data);
                    document.getElementById('totalCount').textContent = result.count;
                } else {
                    alert('Failed to search nutritionists. Please try again.');
                }
            } catch (error) {
                console.error('Search error:', error);
                alert('An error occurred while searching. Please try again.');
            } finally {
                document.getElementById('loadingOverlay').style.display = 'none';
            }
        }

        // Render table with data
        function renderTable(data) {
            const tbody = document.getElementById('tableBody');
            
            if (data.length === 0) {
                tbody.innerHTML = `
                    <tr>
                        <td colspan="8" style="padding:32px; text-align:center; color:#9CA3AF;">
                            No nutritionists match your search criteria.
                        </td>
                    </tr>
                `;
                return;
            }
            
            let html = '';
            data.forEach((nutritionist, index) => {
                const status = (nutritionist.status || 'pending').toLowerCase();
                const statusClass = status === 'approved' ? 'approved' : (status === 'pending' ? 'pending' : 'rejected');
                
                html += `
                    <tr>
                        <td>${index + 1}</td>
                        <td>${escapeHtml(nutritionist.full_name || '-')}</td>
                        <td>${escapeHtml(nutritionist.gender || '-')}</td>
                        <td>${escapeHtml(nutritionist.email || '-')}</td>
                        <td>${escapeHtml(nutritionist.phone || '-')}</td>
                        <td>${escapeHtml(nutritionist.qualification || '-')}</td>
                        <td><span class="status-badge ${statusClass}">${escapeHtml(status.charAt(0).toUpperCase() + status.slice(1))}</span></td>
                        <td>${nutritionist.formatted_date || '-'}</td>
                    </tr>
                `;
            });
            
            tbody.innerHTML = html;
        }

        // Clear all filters
        function clearFilters() {
            document.getElementById('searchInput').value = '';
            document.getElementById('genderFilter').value = '';
            document.getElementById('dateFrom').value = '';
            document.getElementById('dateTo').value = '';
            handleSearch();
        }

        // Export to CSV
        function exportToCSV() {
            let csv = 'No.,Name,Gender,Email,Phone,Qualification,Status,Joined Date\n';
            
            allNutritionists.forEach((nutritionist, index) => {
                let joinDate = '-';
                if (nutritionist.formatted_date) {
                    joinDate = nutritionist.formatted_date;
                } else if (nutritionist.created_at) {
                    const date = new Date(nutritionist.created_at);
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                    joinDate = `${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}`;
                }
                
                const row = [
                    index + 1,
                    nutritionist.full_name || '-',
                    nutritionist.gender || '-',
                    nutritionist.email || '-',
                    nutritionist.phone || '-',
                    nutritionist.qualification || '-',
                    (nutritionist.status || 'Pending').charAt(0).toUpperCase() + (nutritionist.status || 'pending').slice(1),
                    joinDate
                ];
                csv += row.map(val => `"${val}"`).join(',') + '\n';
            });
            
            const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
            const link = document.createElement('a');
            const url = URL.createObjectURL(blob);
            
            link.setAttribute('href', url);
            link.setAttribute('download', `nutritionists_report_${new Date().toISOString().split('T')[0]}.csv`);
            link.style.visibility = 'hidden';
            
            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);
        }

        // Print Report - PROFESSIONAL FORMAT
        function printReport() {
            const filterInfo = [];
            if (currentFilters.search) filterInfo.push(`Search: "${currentFilters.search}"`);
            if (currentFilters.dateFrom) filterInfo.push(`From: ${currentFilters.dateFrom}`);
            if (currentFilters.dateTo) filterInfo.push(`To: ${currentFilters.dateTo}`);
            
            let printContent = `
                <!DOCTYPE html>
                <html>
                <head>
                    <title>Nutritionists Report - Glucowise</title>
                    <style>
                        @page { size: A4; margin: 20mm; }
                        * { margin: 0; padding: 0; box-sizing: border-box; }
                        body { 
                            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                            font-size: 11pt;
                            line-height: 1.4;
                            color: #333;
                        }
                        .header {
                            text-align: center;
                            margin-bottom: 30px;
                            border-bottom: 3px solid #3B82F6;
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
                        .meta-info div {
                            margin: 5px 0;
                        }
                        .meta-label {
                            font-weight: 600;
                            color: #374151;
                        }
                        table {
                            width: 100%;
                            border-collapse: collapse;
                            margin-bottom: 20px;
                        }
                        th, td {
                            border: 1px solid #D1D5DB;
                            padding: 12px 10px;
                            text-align: left;
                        }
                        th {
                            background: #F9FAFB;
                            font-weight: 700;
                            color: #1F2937;
                            font-size: 10pt;
                            text-transform: uppercase;
                            letter-spacing: 0.5px;
                        }
                        tr:nth-child(even) {
                            background: #F9FAFB;
                        }
                        .footer {
                            text-align: center;
                            margin-top: 30px;
                            padding-top: 20px;
                            border-top: 1px solid #E5E7EB;
                            font-size: 9pt;
                            color: #6B7280;
                        }
                        .status-badge {
                            padding: 4px 12px;
                            border-radius: 12px;
                            font-size: 10px;
                            font-weight: 600;
                            text-transform: capitalize;
                        }
                        .status-badge.approved {
                            background: #DCFCE7;
                            color: #166534;
                        }
                        .status-badge.pending {
                            background: #FEF3C7;
                            color: #92400E;
                        }
                        .status-badge.rejected {
                            background: #FEE2E2;
                            color: #991B1B;
                        }
                    </style>
                </head>
                <body>
                    <div class="header">
                        <div style="display: flex; align-items: center; justify-content: center; gap: 15px; margin-bottom: 10px;">
                            <img src="<?= url('assets/images/glucowise_logo.png') ?>" alt="GlucoWise Logo" style="height: 50px; width: auto;">
                            <h1 style="margin: 0;">GlucoWise Nutritionists</h1>
                        </div>
                        <div class="subtitle">Comprehensive Nutritionists Directory</div>
                    </div>
                    <div class="meta-info">
                        <div><span class="meta-label">Generated:</span> ${new Date().toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric' })}</div>
                        <div><span class="meta-label">Time:</span> ${new Date().toLocaleTimeString()}</div>
                        <div><span class="meta-label">Total Records:</span> ${allNutritionists.length}</div>
                        ${filterInfo.length > 0 ? `<div style="width:100%; margin-top:10px;"><span class="meta-label">Filters Applied:</span> ${filterInfo.join(' | ')}</div>` : ''}
                    </div>
                    <table>
                        <thead>
                            <tr>
                                <th style="width: 40px;">No.</th>
                                <th>Name</th>
                                <th>Gender</th>
                                <th>Email</th>
                                <th>Phone</th>
                                <th>Qualification</th>
                                <th style="width: 80px;">Status</th>
                                <th style="width: 100px;">Joined Date</th>
                            </tr>
                        </thead>
                        <tbody>
            `;
            
            allNutritionists.forEach((nutritionist, index) => {
                let joinDate = '-';
                if (nutritionist.formatted_date) {
                    joinDate = nutritionist.formatted_date;
                } else if (nutritionist.created_at) {
                    const date = new Date(nutritionist.created_at);
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                    joinDate = `${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}`;
                }
                
                const status = (nutritionist.status || 'pending').toLowerCase();
                const statusClass = status === 'approved' ? 'approved' : (status === 'pending' ? 'pending' : 'rejected');
                
                printContent += `
                    <tr>
                        <td>${index + 1}</td>
                        <td>${escapeHtml(nutritionist.full_name || '-')}</td>
                        <td>${escapeHtml(nutritionist.gender || '-')}</td>
                        <td>${escapeHtml(nutritionist.email || '-')}</td>
                        <td>${escapeHtml(nutritionist.phone || '-')}</td>
                        <td>${escapeHtml(nutritionist.qualification || '-')}</td>
                        <td><span class="status-badge ${statusClass}">${escapeHtml(status.charAt(0).toUpperCase() + status.slice(1))}</span></td>
                        <td>${joinDate}</td>
                    </tr>
                `;
            });
            
            printContent += `
                        </tbody>
                    </table>
                    <div class="footer">
                        <p>Glucowise Admin Panel - Nutritionists Management System</p>
                        <p>This document is confidential and intended for authorized personnel only</p>
                    </div>
                </body>
                </html>
            `;
            
            const printWindow = window.open('', '', 'height=800,width=1000');
            printWindow.document.write(printContent);
            printWindow.document.close();
            printWindow.focus();
            setTimeout(() => {
                printWindow.print();
            }, 500);
        }

        // HTML escape function
        function escapeHtml(text) {
            const div = document.createElement('div');
            div.textContent = text;
            return div.innerHTML;
        }
    </script>
</body>
</html>
