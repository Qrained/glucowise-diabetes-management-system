export default String.raw`<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>GlucoWise Admin Dashboard</title>
    <style nonce="{{nonce}}">/* ============================================================
   GLUCOWISE ADMIN DASHBOARD Ã¢â‚¬â€ Responsive Design (Final Polished)
   ============================================================ */

/* --- Global Reset --- */
* {
    margin: 0;
    padding: 0;
    box-sizing: border-box;
}

body {
    font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    background-color: #F8F9FB;
    color: #333;
    line-height: 1.6;
}

.dashboard-container {
    display: flex;
    flex-direction: column;
    min-height: 100vh;
    position: relative;
}

/* --- Unified Top Header Bar (Full Width) --- */
.unified-header {
    position: fixed;
    top: 0;
    left: 0;
    right: 0;
    width: 100%;
    background: white;
    border-bottom: 1px solid #E5E7EB;
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 0 32px;
    z-index: 2000;
    box-shadow: 0 1px 2px rgba(0, 0, 0, 0.03);
    height: 80px;
    box-sizing: border-box;
}

.unified-header-left {
    display: flex;
    align-items: center;
    gap: 20px;
    min-width: 240px; /* Match sidebar width */
}

.unified-header-logo {
    display: flex;
    align-items: center;
    gap: 12px;
}

.unified-header-logo-img {
    width: 50px;
    height: 50px;
    border-radius: 6px;
    object-fit: cover;
}

/* Legacy icon style - kept for compatibility */
.unified-header-logo-icon {
    width: 36px;
    height: 36px;
    background: linear-gradient(135deg, #6366F1, #7C3AED);
    border-radius: 10px;
    display: flex;
    align-items: center;
    justify-content: center;
    color: white;
    font-size: 18px;
}

.unified-header-logo-text {
    font-size: 18px;
    font-weight: 700;
    color: #111827;
}

.unified-header-page-title {
    display: none; /* Page title now in content area */
}

.unified-header-center {
    flex: 1;
    max-width: 500px;
    margin: 0 32px;
}

.unified-header-right {
    display: flex;
    align-items: center;
    gap: 20px;
}

/* --- Sidebar --- */
.sidebar {
    width: 240px;
    background-color: #F8F9FB;
    border-right: 1px solid #E5E7EB;
    display: flex;
    flex-direction: column;
    position: fixed;
    top: 80px; /* Start below unified header */
    left: 0;
    height: calc(100vh - 80px);
    z-index: 1600; /* Higher than overlay so it's clickable */
    transform: translateX(0);
    transition: transform 0.3s ease;
    overflow-y: auto;
}

.sidebar-header {
    display: none; /* Removed - logo now in unified header */
}

.sidebar-nav {
    flex: 1;
    padding: 20px 0;
    overflow-y: auto;
    padding-top: 20px;
}

.nav-item {
    display: flex;
    align-items: center;
    padding: 12px 20px;
    margin: 4px 16px;
    color: #6B7280;
    text-decoration: none;
    border-radius: 8px;
    transition: all 0.2s ease;
    font-weight: 500;
}

.nav-item:hover {
    background-color: #F3F4F6;
    color: #374151;
}

.nav-item.active {
    background-color: #EBF4FF;
    color: #2563EB;
    font-weight: 600;
}

.nav-item i {
    margin-right: 12px;
    width: 20px;
    text-align: center;
    font-size: 16px;
}

.sidebar-footer {
    padding: 20px;
    border-top: 1px solid #E5E7EB;
}

.user-profile {
    display: flex;
    align-items: center;
    gap: 12px;
}

.profile-img {
    width: 36px;
    height: 36px;
    border-radius: 50%;
    object-fit: cover;
    border: 2px solid #E5E7EB;
}

.profile-name {
    font-weight: 600;
    font-size: 14px;
    color: #111827;
}

.profile-email {
    font-size: 12px;
    color: #6B7280;
}

/* --- Sidebar Overlay --- */
.sidebar-overlay {
    position: fixed;
    top: 0;
    left: 0;
    width: 100%;
    height: 100%;
    background: rgba(0, 0, 0, 0.4);
    z-index: 1500;
    opacity: 0;
    visibility: hidden;
    transition: opacity 0.3s ease, visibility 0.3s ease;
}

.sidebar-overlay.show {
    opacity: 1;
    visibility: visible;
}

/* --- Main Content --- */
.main-content {
    flex: 1;
    margin-left: 280px;
    margin-top: 80px; /* Account for unified header */
    display: flex;
    flex-direction: column;
    background-color: #F8F9FB;
    min-height: calc(100vh - 80px);
}

/* --- Legacy Header (Deprecated - kept for backward compatibility) --- */
.header {
    display: none; /* Hidden - using unified-header instead */
}

.header.slim {
    display: none; /* Hidden - using unified-header instead */
}

/* Search bar in unified header */
.unified-header .search-bar {
    width: 100%;
}

.search-bar {
    position: relative;
    display: flex;
    align-items: center;
    background: #F9FAFB;
    border-radius: 8px;
    padding: 10px 16px;
    border: 1px solid #D1D5DB;
    transition: border-color 0.2s ease;
}

.search-bar:focus-within {
    border-color: #2563EB;
    box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.1);
}

.search-bar i {
    color: #9CA3AF;
    margin-right: 8px;
    font-size: 16px;
}

.search-bar input {
    border: none;
    background: none;
    outline: none;
    flex: 1;
    font-size: 14px;
    color: #374151;
}

.search-bar input::placeholder {
    color: #9CA3AF;
}

/* --- Header Right --- */
.header-right {
    display: flex;
    align-items: center;
    gap: 20px;
}

/* --- Notifications --- */
.notification-wrapper {
    position: relative;
}

.notification-icon {
    font-size: 20px;
    color: #6B7280;
    cursor: pointer;
    padding: 8px;
    border-radius: 8px;
    transition: background-color 0.2s ease, color 0.2s ease;
    position: relative;
}

.notification-icon:hover {
    background-color: #F3F4F6;
    color: #374151;
}

.notification-badge {
    position: absolute;
    top: 4px;
    right: 4px;
    min-width: 18px;
    height: 18px;
    border-radius: 999px;
    background: #EF4444;
    color: #fff;
    font-size: 11px;
    font-weight: 600;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 0 6px;
    box-shadow: 0 0 0 2px #fff;
}

.notification-dropdown {
    position: absolute;
    top: 42px;
    right: 0;
    width: 340px;
    background: #ffffff;
    border-radius: 12px;
    box-shadow: 0 12px 30px rgba(15, 23, 42, 0.15);
    border: 1px solid #E5E7EB;
    overflow: hidden;
    opacity: 0;
    visibility: hidden;
    transform: translateY(-8px);
    transition: all 0.2s ease;
    z-index: 1200;
}

.notification-dropdown.show {
    opacity: 1;
    visibility: visible;
    transform: translateY(0);
}

.notification-header {
    padding: 12px 16px;
    display: flex;
    justify-content: space-between;
    align-items: center;
    border-bottom: 1px solid #E5E7EB;
    background: #F9FAFB;
}

.notification-header span {
    font-size: 14px;
    font-weight: 600;
    color: #111827;
}

.mark-all-btn {
    border: none;
    background: none;
    color: #2563EB;
    font-size: 12px;
    font-weight: 500;
    cursor: pointer;
}

.mark-all-btn:hover {
    text-decoration: underline;
}

.notification-list {
    max-height: 320px;
    overflow-y: auto;
}

.notification-item {
    padding: 10px 16px;
    display: flex;
    gap: 10px;
    border-bottom: 1px solid #F3F4F6;
    cursor: pointer;
}

.notification-item.unread {
    background-color: #EFF6FF;
}

.notification-icon-dot {
    width: 8px;
    height: 8px;
    border-radius: 999px;
    background: #2563EB;
    margin-top: 6px;
    flex-shrink: 0;
}

.notification-content {
    flex: 1;
}

.notification-title {
    font-size: 13px;
    font-weight: 600;
    color: #111827;
    margin-bottom: 2px;
}

.notification-text {
    font-size: 12px;
    color: #4B5563;
}

.notification-time {
    font-size: 11px;
    color: #9CA3AF;
    margin-top: 4px;
}

.notification-empty {
    padding: 16px;
    font-size: 13px;
    color: #9CA3AF;
    text-align: center;
}

.header-avatar {
    width: 36px;
    height: 36px;
    border-radius: 50%;
    cursor: pointer;
    border: 2px solid #E5E7EB;
    transition: border-color 0.2s ease;
}

.header-avatar:hover {
    border-color: #2563EB;
}

/* --- Mobile Menu Toggle --- */
.menu-toggle {
    display: none;
    background: none;
    border: none;
    color: #111827;
    font-size: 22px;
    cursor: pointer;
    padding: 8px;
    border-radius: 8px;
    transition: background-color 0.2s ease;
}

.menu-toggle:hover {
    background-color: #F3F4F6;
}

/* --- Dropdown Menu --- */
.user-menu {
    position: relative;
}

.user-dropdown {
    position: absolute;
    top: 100%;
    right: 0;
    background: white;
    border-radius: 8px;
    box-shadow: 0 10px 25px rgba(0, 0, 0, 0.1);
    min-width: 200px;
    border: 1px solid #E5E7EB;
    opacity: 0;
    visibility: hidden;
    transform: translateY(-10px);
    transition: all 0.3s ease;
    z-index: 1300;
}

.user-dropdown.show {
    opacity: 1;
    visibility: visible;
    transform: translateY(0);
}

.dropdown-item {
    display: flex;
    align-items: center;
    padding: 12px 16px;
    color: #374151;
    text-decoration: none;
    border-bottom: 1px solid #F3F4F6;
    font-size: 14px;
}

.dropdown-item:last-child {
    border-bottom: none;
}

.dropdown-divider {
    height: 1px;
    background-color: #F3F4F6;
    margin: 4px 0;
}

.dropdown-item:hover {
    background-color: #F9FAFB;
}

.dropdown-item i {
    margin-right: 10px;
    width: 16px;
}

.logout-item {
    color: #DC2626;
}

.logout-item:hover {
    background-color: #FEF2F2;
    color: #991B1B;
}

/* --- Dashboard Content --- */
.dashboard-content {
    padding: 32px;
    background-color: #F8F9FB;
    flex: 1;
}

/* --- Generic page header --- */
.page-header {
    display: flex;
    justify-content: space-between;
    align-items: flex-start;
    margin-bottom: 24px;
    gap: 16px;
}

.page-header-title {
    font-size: 22px;
    font-weight: 700;
    color: #111827;
}

.page-header-subtitle {
    font-size: 13px;
    color: #6B7280;
    margin-top: 4px;
}

.page-header-actions {
    display: flex;
    align-items: center;
    gap: 12px;
}

/* --- Generic card + table layout --- */
.table-card {
    background: #ffffff;
    border-radius: 12px;
    box-shadow: 0 1px 3px rgba(0, 0, 0, 0.08);
    border: 1px solid #E5E7EB;
    overflow: hidden;
}

.table-card-header {
    padding: 14px 18px;
    border-bottom: 1px solid #E5E7EB;
    display: flex;
    justify-content: space-between;
    align-items: center;
}

.table-card-header h3 {
    font-size: 15px;
    font-weight: 600;
    color: #111827;
}

.table-card-body {
    padding: 0;
    overflow-x: auto;
}

.data-table {
    width: 100%;
    border-collapse: collapse;
    font-size: 13px;
}

.data-table thead {
    background-color: #F9FAFB;
}

.data-table th,
.data-table td {
    padding: 10px 14px;
    border-bottom: 1px solid #E5E7EB;
    text-align: left;
    white-space: nowrap;
}

.data-table th {
    font-weight: 600;
    color: #4B5563;
    font-size: 12px;
    text-transform: uppercase;
    letter-spacing: 0.02em;
}

.data-table tbody tr:hover {
    background-color: #F3F4F6;
}

.status-pill {
    display: inline-flex;
    align-items: center;
    padding: 2px 8px;
    border-radius: 999px;
    font-size: 11px;
    font-weight: 600;
}

.status-pill.active {
    background-color: #DCFCE7;
    color: #166534;
}

.status-pill.pending {
    background-color: #FEF3C7;
    color: #92400E;
}

.status-pill.inactive {
    background-color: #F3F4F6;
    color: #4B5563;
}

.badge-muted {
    font-size: 11px;
    color: #9CA3AF;
}

/* --- Stats Grid --- */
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
    box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
    display: flex;
    align-items: center;
    transition: transform 0.2s ease, box-shadow 0.2s ease;
    border: 1px solid #F3F4F6;
}

.stat-card:hover {
    transform: translateY(-2px);
    box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.stat-icon {
    width: 48px;
    height: 48px;
    border-radius: 10px;
    display: flex;
    align-items: center;
    justify-content: center;
    margin-right: 16px;
    font-size: 20px;
    color: #2563EB;
    background-color: #EBF4FF;
}

/* --- Applications Section --- */
.applications-header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 16px 24px;
    background: #FFF7E6;
    border-bottom: 1px solid #E8C98F;
}

.applications-header .header-left {
    display: flex;
    align-items: center;
    gap: 10px;
}

.applications-header h3 {
    font-size: 16px;
    color: #92400E;
    font-weight: 600;
}

.view-all-link {
    color: #2563EB;
    font-size: 14px;
    font-weight: 500;
    text-decoration: none;
}

.view-all-link:hover {
    text-decoration: underline;
}

/* --- Responsive Design --- */
@media (max-width: 1024px) {
    .dashboard-grid {
        grid-template-columns: 1fr;
    }

    .stats-grid {
        grid-template-columns: repeat(2, 1fr);
    }
}

/* --- Tablet & Mobile Sidebar Behavior --- */
@media (max-width: 992px) {
    .menu-toggle {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        margin-right: 8px;
    }

    .unified-header {
        padding: 12px 16px;
    }

    .unified-header-left {
        min-width: auto;
        gap: 16px;
    }

    .unified-header-page-title {
        display: none; /* Hide page title on mobile */
    }

    .unified-header-center {
        display: none; /* Hide search on mobile */
    }

    .sidebar {
        transform: translateX(-100%);
        top: 80px;
        z-index: 1600; /* Ensure sidebar is above overlay on mobile */
    }

    .sidebar.show {
        transform: translateX(0);
    }

    .sidebar-overlay {
        display: none;
        z-index: 1500; /* Below sidebar */
    }

    .sidebar-overlay.show {
        display: block;
    }

    .main-content {
        margin-left: 0;
        margin-top: 80px;
    }

    .stats-grid,
    .dashboard-grid {
        grid-template-columns: 1fr;
    }

    .applications-list .application-item {
        flex-direction: column;
        align-items: flex-start;
        gap: 10px;
    }

    .approve-btn,
    .reject-btn,
    .view-resume-btn {
        width: 100%;
        justify-content: center;
    }
}

@media (max-width: 480px) {
    .unified-header {
        padding: 12px;
        min-height: 56px;
    }

    .unified-header-logo-text {
        font-size: 16px;
    }

    .unified-header-logo-icon {
        width: 32px;
        height: 32px;
        font-size: 16px;
    }

    .sidebar {
        top: 56px;
        height: calc(100vh - 56px);
    }

    .main-content {
        margin-top: 56px;
        min-height: calc(100vh - 56px);
    }

    .dashboard-content {
        padding: 16px;
    }

    .stat-card {
        padding: 20px;
    }
    
    /* Fix applications header alignment on mobile */
    .applications-header {
        flex-direction: column;
        align-items: flex-start;
        gap: 12px;
    }
    
    .applications-header .header-left {
        width: 100%;
    }
    
    .view-all-link {
        align-self: flex-start;
    }
}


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
            grid-template-columns: repeat(4, minmax(0,1fr));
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
            content: '↑ ';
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

        @media (max-width: 1250px) {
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
    
.stats-grid .stat-card{padding:18px;gap:12px}
.gw-pending{text-decoration:none;color:inherit}
.gw-pending .stat-icon{background:#fff2cf;color:#a16207}
.chart-header{flex-wrap:wrap;gap:8px}
#registration-period{font:500 13px Inter,sans-serif;padding:7px 10px;background:white;color:#334155;border:1px solid #dce3eb;border-radius:8px}
.activity-card .activity-list{max-height:280px;padding:4px 10px}
.activity-list .activity-item{padding:8px 10px;align-items:center}
.activity-list .activity-text{overflow-wrap:anywhere}
@media(max-width:550px){.chart-content{padding:12px}.stats-grid{gap:10px}}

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
body{font-family:Inter,Arial,sans-serif}
.exit,.page-header-subtitle a{color:#2563eb;font-weight:600;text-decoration:none}
.exit{padding:9px 14px;background:#eff6ff;border-radius:8px;font-size:14px}
.profile-info,.chart-card,.activity-card,.dashboard-grid>*{min-width:0}
.profile-email,.application-item{overflow-wrap:anywhere}
.chart-content canvas{width:100%;height:100%}
#activity,#trends,#pending{scroll-margin-top:95px}
.activity-item[data-kind=approved] .activity-icon{color:#15803d;background:#dcfce7}
.activity-item[data-kind=rejected] .activity-icon{color:#b91c1c;background:#fee2e2}
@media(max-width:760px){.dashboard-content{padding:14px}.stats-grid{grid-template-columns:1fr}.dashboard-grid{grid-template-columns:minmax(0,1fr)}.main-content{min-width:0}.applications-header{flex-wrap:wrap}.activity-controls{gap:5px}.activity-controls input{width:124px}.unified-header-logo-text{font-size:15px}}
</style></head>
<body>
    <div class="dashboard-container">
        <header class="unified-header">
            <div class="unified-header-left">
                <button class="menu-toggle" aria-label="Toggle menu">
                    <span aria-hidden="true">☰</span>
                </button>
                <div class="unified-header-logo">
                    <img src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAFoAAABaCAYAAAA4qEECAAAizElEQVR4nO2ceZheRZ2o36o627d3pzvdnYWEECDsm1G2yKKACIphiyPDNiggoiIiIkRgog4KyiaDCsowIiAGr4gDiqggIHsQBJIQCCFrd7o7vX7bWWq5fzTMdRa9dEiEeyfv83zP8/3z/er83q9Onao6VQVb2MIWtrCFLWxhC1vYwha2sIUtbGELW9jCFrawhS1sYQtbGB/i7b6At4uFe+x7XMdIbfvQD19l6qSl7siDXtnvvPOam6s8b3MFfidzqXNy6+12Pbur2TwobowQt5VTLfOnA7dsrjL/R4qec/LJrflqY3LTWhLhkEEUiCgXb84y5eYM/k6lvravPYn8zoZzuBiSyI/9qW0rN2eZ/yNr9KyvX1asJE0/6+lH9PSiW4uDI21t6zZnmf8jRbfOnDErzOfyeZsS+h6x1oPda7pHN2eZ/yNF+7idPSz1NEWiSGrJut/ccUf97b6u/+/o7+3/cb1Wc4N9/a5RrbuVK1dcv7nLfNsehm9XB/7BBx/0UGKyEYBSOBxBEC3e3OVu9qbj0ideLj+xZnD3WEW7OMJJAtsmpcgL54SzbthKsdZzzZdmejxx41GzN2zu6znooIPEwMBgAQRaSjCJy4dqxeYud7NUrEsXLgwW+TseXNf6hKrv759YOUP5eWmEBCEAgbAOJR1WCLS2BCZeXda1e1vz7rt3Hzn7hbdS/oEHHlhcUXrXHn7XVtuqQrRNLJjiK2+CxIgZLSr5welH7t+az00xRtJMTXLzPfedePOdt9y//L77NtsDcZOKdguPV0eF8z+yQfvn1qWYg1fAaodF4/mOQIAwFqxDOMAJjJQkUuKEQkgPP60NFUVy1dyO+pXn7bffuIbEe3/4s52rJ3SepQstx/q5yk4TOidJUSgg8iFhoFBCsGfB8ZWDpqNsgvBCVg3W+dw9zzWXJ/5aO9i/QsWDT2b1kQfCx+7/06o/PTS8qdxsMtEn3PbINsuj1itiGR0rpEJnGUpCFIBLNdWhUeKROs3ROjpOMM4hgdDzUOUIWksElXaCqIjvWYp69Bf7lpOPX3Xwm2tOtp137j4jE2bcZCfO3MlTASiLHyik8pC+hwgU1mXsOPrqots+8ZFWFcqZnhM8sWJdPP/ZeiTau2yzPrpscHQwn40OK39gpGrrgw/YgfX/0nPbZX98q342iehjfvr8Ieuc/F4zLM20aYx1hkIUIuKUgVXdDPYNoFONlhJfSJCgBUgUEgUSFAYRKIKJE2jv6MKvFPGyoft30n0f/eHRBw//tfJ3nvuZmevbZ94vumZs4yQICZ4fUsr7WCNxyseFATmZ4C198Ds///gxf2rdaur1XqiSW+975KlreksHyLYu5dmskaH6fZE8H2gzGMcjncng4E5pd/8f9WtLruj++bWPb6yjtyz6iLufOaY3C25KvGKL1TEKKIYhQ2t76Hl1JbG2eF6E5wyezdbkpHxWm3S1Qa4TTqYo2+57clqoxLYN7e+eeWFEMaKyVQe59g5aG/3fevS4Pc93wE1HHb+Ttl7fmff8+N9ruQA6j7/w+43pe37C83IIT4DvyIk8ni+xngLPR/iSXCDwh9fVJpqRtXtOn7xdWyFqPrxsXd/yjlkzVJgTQhik8PGch5W6Fkrz1AQvu2+4r3dmf9/AMfT13Nj26G0LnnnmmexvKvqoOx47pNtrvbPpRS02S1HSUvYD1i19hb61fSjpkMonwDzXpZLrtssH99y94OQ++99cxNOLFvmfvW/FzsNx89hBG56qgtxUOXUy+bZoZJts4L2/mnfQC7/d772fsEK+eNijDz3xxm/3+7vTJr+S2/nJuGPrqUiBsOBpgQqaSKUQXoj0Q2QQjH0PQpwnsAJyTuD5HkngEdoEK/KEwiFFRuoCUD4B9WZHwf1TONTzp3XD/T8UPT3fe+YbX5w/Xlcb3b07/paHZqySlRtSL9cisiaegLIXsHrJMobW9qK8HIGLk5IY+cacacWrbjvnE6Mv/oVYDpg9e3YGPAc895Fv/fjG5fHwBQM96sws6qqIlmgPIXgh39NzTFO6FuDfRa+r5Xe35dJUocFlMTu3ra0dtnM+J/OZkipDOIl1Pk4GJDZgsBnRM2jpi32aqkS1mcPUcsSRDxFIafFQWJdgdIoJolxv7L46RZSP6Cis/eTg5Mq/7nvxZT9//KsXPT0eXxsleuHxC9W1fstlzVxxG500cEA58OlbsZLh7l6kighJ6pNy+qwXvnHWj24bZ/y7v/CxNRI+vdtlP3s07e3+Vj1sXfPAzF2nttSH5vihCXDuKoSwAKKtc9usWCTLUqbapas/+eEh1VG0hfZCJ34QIEWGcA20czhn0A7qTUczgWZWpHvU0j1coS9r5ZUNAX1JntirIMISKvBQNgUvJ4ZC//SLn/7GCVfu9umVpl19HvjYeHLaKNE3Hd1+eDWMjiNp4gSEyicZGqZvVT9Seijh7LQwveiP3zj9R25jCgAs8NxFx/z4hBsWvnj7cXOW2QvkORNtUvK02OdnBxww+xh4SgJN1GynFFQH3O6z1ldbc3q7rSfuIqR0ONdAosh7Eqskng1waKh4WJdidMJsZ7AyxvdGSNIKa/pDHnp1HQ+sDFibbIcqTSBD09Rymw9etzz70Y8bD8bF7B/OvvUru15/4iVvur8/7iH4pQsXBsNywmczL+8ZJxBOEAhN/+r1OGEQfkA5NL9edNwnvruxkv+c28+c98LCD8wrlrLGaS4QTLReob239yyE4A5QqfG2z6zEU3Gy6w65crlYCrQZodbso6Hr1El4vK/BE2v7eHkwpppJnJD45MhHHuVShc58hXIg6CjWmTOjykWHpdz80ZTDO18kbg6gtCCw1pvHQjGjzLpJ7bW8kOs/Op48xi16mZi+W6xyB3hJHRwoqWgOV2mM1lGeJBA6nVrwrxKzxbifzH+JtlWvndZGcwfle1gfOuPacf82Z+/3zDv+eFQh0toKJvhZMKldTVZCkZixOy22ktueeJXLfrWM8+96iVPueIrT7niC37/UDcKR6ZBFrw3ywOohlg5Bf0MwjKNpU7oqKeccaOm0vWTWYazTd3K8bfWHbGvUj/V733/ttdeGbzaHcTcd/cafS+hHImsi8FHSMtg7As4iVEBeJH+66F3lR44Yb+C/wF0HfmTr/GsvnpMLBFJ6pB60GYpt/UMXXfq+Dxzzw7r/rUZjdN/WolMFXyOcwjqFLyyvDqXc+Vwvnzt4B3aenOO1wZRfv9TP9b9fwzbT2rn9sVd47NVRammC8ANafM1Re2zPqXtNp9VPKfsBRdeg1xi0dQ0QTnlnVMq5BnHUmN6csHwisPbN5DGuGu3cpbIug3cb6ZGoAJQEndAcGUVJAUoRCvXgkUcckWyU1f+MELSsfvlLk202VYURBCF+lMMvFOkU5kP73/2rY1de+am7Sza+o7Xdx/ctAou1FonjlfXDeFKwU0eJ7SsRh83spBg6ckXBYM1w7+JuTpw9nVtOns21x85in20ncdeiV+iv1zAiYkDnaJgcxlg8a9YBhEE8vaAyir5rH7brt3qzqYxL9Jk3bj9BS2Y6l+FhiDyLycAag5AKD0tg0+c2RdsMcPde+x1aSpunBPkILypgCmVcoYwtFWlvbVXtOvnqZbMmtZUaA5dODge7nW8QIodDk7qAZT0JW7WV6Wr1sFIwnMW8sE6z25QWXh2sI5Vh9xl5ZpQEsycWsTqlvVygrZJHWkPfkGFDJlDaoNL0RQcip2ozApXge9o3Sdz2ZnMZl+jmlB0mGic7pAUfyHk+WZyAkAilCIV2nR2lTTIDdvlpp5XaBvu/0hnkIq9UQUR5RJRDRDkIC2T5AjPawlkHlqbMX37Lxa/utHV8SdqMMUpgrIe2lpntOUbihK/ct5RvPrSWhc/0QjNmj60n8tK6tXRWKnSWW7CeYCCBZ9YNs+2kCjkCjHS8uDql1ojIUk2z3nzl3y6dlMtUrUvJGCUM0pNvesA3rja6lpiik34kAE8IPAEmyxBCghQghHV4m6TZeNfDT57V5djHq+SQ+RDnKZwnQSqEBCUNfr6FaWb0rF+/5z33XFYu/vCEgZ6PJl3VQ32KCBtzyKwKliaLe+o8/nI3TWM5bvdp7DclTz3u4MW1q5j/i0VMKUnwcmSZZs7WFYSLSfBZ1p9DE5LLalnovOWVo4/sHJSrJzphcdZafKpvNp9x1ejEGumcEeAYm1q2CDE2hHYCtPBkI9Vv+kn8l/jlwYfPbM305/NRSFjMIXz5+kchAgmRRIWRS/N+T2tbGM3wvMvOvvDXfjxavmT9mmbDypTUWTyhOWrXScw/dBbXHr8rO05uY2nvKKsGE/7X42uY1lUiCjXLBxs8ubyPA7ebzN7TOslMyuCox+LVEhn45IRZMUMe8mKfPzzbC9KiEhrjbL1cmtD3ZnMal+hQ5jMB1uLAOSwgAw+kQCEQUor1IwOt4zb75zgnSut7vzTRl50iF+GrACUDXOAhAlC+RAQBOi9NsxzelvpRtbMt3HuHQnTWOcd+74nasPx+vdEY++eFJdMCZy2N1LKst0rnhBKPr+9n1Widj+8+iX86dCeumbsHu3RVWLp6PdI2QGpWDgi6R8fK9rL0pTvPE02nkvdEgQaZkWI2kHb1v9m0xiV6gqdHcbYGYA1YZwmiEKk8nPRBBfiF3O7jdfvn3LX/++e0xOmJvgA/l8MEAhsmeEIiZID1BfkwRIfFF3unv+uKRin/QHlimbaS/MJP991zer4467LVq0dX9qSOFzZo1g7V6G/GvLyhTjVusvvkHC+sGKSrJaCSi9A6YyROWdqzgW2mdqA8n8TAk8syqqKAwOCH4mEpQFi3q5RgrMNpr2879hx5s3mNS/TU0SV9ntU9VsixTrxxeL6H8gVOCoz0cDJ8t3ML1fgVw/FuoZo8OHRehzNRFgZ4gQ8KEBFOeQgFXugxHMkVjbaOs/eaP78/m9h1YX8hemHyhPKkmaXyF0/e//y+Rqyu/+3Ty/n6vS9y0b8t4aw7X+bGP6xiZluJrmKe7qGMtnKBldWMtQ1Y3Buzrp6wa1eeRjzKmoE6i1aGZF4estE06Vn/8CN/OLRDSb2bdQ5nJH5SXDxv3rz0zeY2LtH/eOKJVbRe45BoBPZ10UEuRJEhnUE7f5fDrwm2Hbdl4BPv+/7+lbjxQVsKIQrHngMorJRoPwVl+0b80jWvTdpp/62vuO4xgBlXfHep3uOw9w9F+Z+3RvLE3855305VOfNfppdyL194+DQ+ddAUjt2znQ/tXOZL75/GpELAnB27WN47wvk/f4YzfvIc1z+wjL22qjCtBMv7e1jWS33xemd9TxK4dFmxud3igdb2HaXMOoS1pDEUROXR8eQ2LtFCCBcgXwKBZeylqpKSoFgGoQCJDgptvSY4ejxxXw9OpW/wxAnlYhC2thM4Ac7iECgrkFqBERPCrHnE5A2v/sPLrw9/f3nttWGy6P7PunR0v/ZirtyZ159acPiCwUpUvL2gHNu0KA6Z4XHgrDYCqWnGVY7YzueSI2dx/mHbcuLeFd6/a4GT3tNBNRmhIW369GuF5Q1TQjmDSpqPPHH1fk0Txof7+UQpa0gaqg7+s+NJb9xzHaV05LcqbTghNKl1CC0otOaQnocCjLDEmT7pnJsfbBlP3Ns//OHJYTM+0uuajA2CsYetk2OT1Y6xeWXwQp1sP6FZuyx8+bkvIwTbvvz059rS5pd9azrwPYrCn3vPuw/sSmqVO+KaHlYORtOEwdEaPdUGa6sjdA+PQjbCBD9hz4k++02PcLaG8h2pDtc9siQqmagoZdI0RSl+7tzxSur6gdZoEoA0eHGn4OIl48lv3KKnmKFnA6e7rQoxSJJU4xdC/HKOMS+COAh3fGpodN544k5Ytu6gViUnh+2tZDicHftoLNoZrNE449AGTJaSqzfPfP7CC2eHjdFTsRnGSDIsJV9NmdZVPuCCo7+9bMnyXZ7tH9mBsrcbrbmtKOYrLh+Fzg9CnBIYDLFwWOsoqBy5sFh/+rnJff2jE6dYIdCu/trKe59+4lcv5HbW1HdPtSVJJTaNHjviiO3HNV4Y96TSzafP7d7ntid+E8vKqQ5NZh3OQrm1wmA1xnMS7QViBHvuZxY+fNd18w54U12gsmCvYiHAFnJoKfEsCAdW27EBkRO8Ub21BV/VJ0xa8/IXrY5nGKkwQqJcRpSlRI14Ds4t/OGvWcyTlYMnRpb2XGQnt5WyrVplVihaSnkdFvPWLxSE08o1NzSy/seW28FfvVDe3uZLoe8ExZz/i3WPfbPakB84xPkmn2rB6BAmpHLPeL2NW7Rz0CbihY2kfmIqnWetIoszcvkcUTlPVk9Q1pIGpR2e6h3+AnDB/zWokARZMt2WCqACgjDCKIkUEpEm4MZ6HDgJ1oFSCGWVjKuHSiFDpwQCi7QW3TC4ZjoLoGVC68o1YgL1RsbKppOMEsqXk9DZzPlo4StJ6EsE1jdJ0JWpYLprqSBlRj7LGhNc445Fi87wl7D0eKkVqXE0GuHSSr38zHi9bdTau8kvLXtImeRZlMAIAcaR6IzixAkQSqQaq3uj5M868Jofzvm/BnRGuDgp+plAaMi3VGhmKdVqFZlZRGbAGMgMpAaRGlyqEda2SA0iNchUY2spWUOTZEleAEk2Uttt0iq+dEwvc3evUpSKKFciLLYJUZyCybURe+2iHrX7aVtb6LWU8K3Co4Cvkkceu+TERSuC6n5auj2TzNBMLNYV7j1z3o1vuv/8Bhsl+sYFZzbaTO0maSUOjQN0ZhGeR7G1FScEQoDzi6Vq2HXVKXfd1fJXAwrpdKQGbJaRpTGmJU8ul6dWq5FZPTYW1XZMtjE4rRGZRaYCkVnIHC52JENNRJqSNtOmAzoK/cFnP7ia097bzcXzErbvamAy8/pytH5U6Sn84lMoNYywDmkEyBRJ3bV77iYhhGu62seEZ0JtoDqqGoFtX7gxzjZ6Nel+Wv8kl9QWC09ghMIKQaoz8qUifhThhAAnSP2Od780WPjGXx3EOEfVC1ekRqP712FzeaLOKXgYqtXRMTnGQmYR2iK0GfueWaR2iMQQD1UxtZgk0ww4lgDEQ7VJmcloZjWwoxgsiRCARfprEdEKZH4pgb8S34BzGidyFFz8TEdWu/enz5w2vekac7MUUueTpflH9oxOeX5jfG206AX/cPDwBJIrpREYxt7DOSfRxlCZOAHf80FmWBIaFM54/w/Kn/tr8Wyl88FR7TLX2wcbRpAzpxC1tyO0ozoyQlxvYrUBbRHaIbSF1KDrMbWBIdJajUxohrOErFB8EOdEXzp1nxvvLvCTPxS5dKFlyRpBgMOYgAaTwbTjdCvGVNBOkEhQLnGdvrz6ngVnNgZc3ynOs52JEdSqwppq/uaDDz5Yb4yvt7Q+euf16+4oJvWHUB7OCoQDow0OQaG1jFMGaQ3WIQZc8LUjb/nl3/2lWPdOmPXYemn/kNSb1JcsQTYbVHbYAa9SwTpHtVZjZHiE0ZFRRoZHGBkaZmjDAEMDg6TNBIzApo4BxeKwvfz7fb922zQddO71zOrt+drtW/GLp7twr78tId5g8kN2qRvZfU1SPwidbkUmM4RQlKg+um9B3XXDor+fFLvqqbFJiZ2lXlfPFKpzxt3beIO3JPrq8+Y1y+nopV5WbTgpEFaghSTVTYLAI19uZWxs57BBPhqy+e999NZffeS/i3XdfdclQy3lr/YkpuGqNWrPPY+Oa5S23oagUMD3FNZZkrSJiZukSZNMZ6jXu4FpFjPUsAwHuesO/e1vR3peWf53WVZr+NnwK74XNUM/j5UxXrV7KBpa8bH5hfjd++fL7yk3xE3a5pDWI3Q6m5g3l1193rxmbAdPNYGdkVlDo2HRSXDd+Sefv9HbL97y2jsBzPnJosv7VOGLQhskAikUobJEUUA8OkrSqCOVxPcFedMc7vL16Xee8IGf/tdggnt32eOLk+qNyydFeYwfIgsBLkvJkgRrLCYbu3OllYAFa8lSQ6Y1a4rFHz/590efvGwoaHt1sHEIyvtdi6lVu1um7LEuzt9YtWang6eo3p9dfNpx5SD4A8DRX7x26oNZy9PGL3e1qPqPV1/29yd+5+G5U+Jo5GEdJls7J2hsCJ8s2b3ef/4Hrtxo0W95a4UDZleiy3NJfZH1AoQVWOfQzpKmCcVigVw+Amex1hAHsqWb8OYjf3Tfaf/lX3aOI57/4zfXS/Wltc3RpnMNZKOB0RohBYEBaywNa4hNQpJpallG1ST0+/Jnuf0P/tQCsLlyy2e/dOqRjad/uGD9b269sr74nz//6FZh80IVj2ZbdbR3Nquj39/Qs2ZvKQXN5uAoTmdeMtpdzgYuFkLYht/8nAmzrbXJiKvWBnby5W9FMmyiPSxXH77L4AyrPxPG6bCVgNNoZ3EWkiSlVCxRyOfwrUZYh/FFsRrKG47+6f2XuIX/sTcihHBHvLrk8qHihA+vayaPD9YTgtigkozUxnhYilrgO4EQMQ2b9XUH0fyO0/b82MG3XDs85bENl7R0TLhw9o5bXblkyXPbvxF3mj/8oory9T8sW8+i5d3FIR1c8MvnVsx9Nqt80Wk1pSsaumDxt8559euPf+SgxGueEWuHdQF2JPy3iSsP2Oi2+d/zeqsB/pxDb3n07DWyeJ0UvhDSEEmJGpvnIx/5ZFmNrKnx/AzfM/hKUXCNf51C8oXrjzlm4D/Hu/mUU6LOR577YMXpD+aSdD/luxajpCBzSd1TK5uOX7uO8sIPPPXUa4d/5tLy4hUjX12fqs8cuvdMcdNnP4ZJai8UtD6nY9uZD076u/lH9uW67jLgF3V1oL2onh8xXmVU5ffqCsR3Vl99xtn/9PAJrU3Re4+Kmvs550ir+UGztu19l5+88E9v1c2m3VpxKXL21o/9cz3XcpawKTkh8KUYW91vUvJ5H4EhS6p4yuArUDlJQdeenirMZ6790Nwn/1LsK/fZJ9c+bPLTmn3moFWrYgExwLsWLfJHvvmTub319IKE6F1ZrkxeZJx/1L6c+r49IcuSe55fec8Xb//9Dllp0s6eciAUWlqkF1BxtUf23bp51N3nnjs8/5FDrsjC5Pws0+SEj99ov2DBIT+7YlO42eSbhc7/wQ9KDwa73tHwSkdIEopurIjMWpxNyec8cpFDp1WUtEQSVB6Eqw23J+lX390zdN2ZZ575F5eT7XrC57bZMGona2E7ZObeFUv/Q7HK7Wa8AkoJdFDACUHODLNNVysFz2NNLaNfBygZISUYJXEyR0VsWLpjqz3qoQWfXn7h74+Yl3gDNwuj8jaSqEbxNwdUj5571FFnNjaFl82yK+uMHz006Skb3pX5lb2l04QuxTqHNQ6rY3IRtLYEONtAuIRQ2bGmhAyV1u/utFx05dyT/st8r3NOTD78jF8OyJbDnRQ4FeGkREqHlQFIBSoAFSGVIGNsuC29CCkFUlms7yOUR1k0lu/WoY99YP7Zz3/t/mNnDwUbfpH6jUkKhZfle1rldofMP+CGcc05/zU2y4bOG086sGdWUj3Zb/a/ZJBgwGBxOEDRqGf09Y2C8/A9H4fFGY11Foq5j9SK/P7839107g2/uCH/Hy5WCJeqqFfnWnBB/vU1HhKEjxNj0aW1eCZFGkvgBJ6SSOeQ1mKsQFpB2TRe2r4lO/6B+Wc//+X7j9luiIGbpEwnoT2kyelWpnxhU0qGzbhz9idnHPryxOb6j/mNDa8a4YNRGGdwwiLwiWNLT88gjbpBeBEIiRECYTUmsBPrkb3q5YK5/9Jf33DYGzEdkM97y6RwOPF6Z8VJrBMoIxBmrGtpbIp2McYajLUIm2GERUpHheGH9+gcPuqxBZ9+7pr7P7Zd4kZvtX66m0kyPOkTxOWr5x906+2b2sdm3aL8m0/Pe24q1Y+a5vBKLRXCOJwRGJGBdJD69PZU6e8exRqJL8cGIdYYrDHovNq/no/v+cpj377lqkdu3BmANP1hRQ7/IDBxFTE2eyiswTmNcBnCGJwWiFRizdidop3Dz6puohr57tzp8VG/veSCV758z0k7vpb23W5E8z22KRAqwK/l7tpr+IBLx/7STcvfZEv2+7/z8z03yNItJqrsQtwkExl+qnFWg9U4GxOFTbq6fNpaJb6qE4iUQFgClRKFGpeYwZzTN28tWq47cf9Pr5p57Fd2HrWNz48aTk5lzpPY/5ORUwh8nOdwniLEvrZNMfvHpT+45BYLnHfnRw9qisHvuDDbURqNHwmcDh+d1br7MZ/a/8o3vfpoPPzN9r4ff+OvZ6ww3i0NP5hjUgM6QbgmwmkwoFyKlHW6Jvl0dnrkvZSAmOD1BYWhSgl9jYrN+sjzbtxpUuHaw6edNzh53pc+NdDwr3FC+QBairFFSoDEDBXRN+00Jbv6seu/2e2cE5+6c97pjWzkMl/ZNukcXsGhnFjUoaYfd/GH/mXV5sr/b3rIwBk3/KL9scxea2z+BO0s1iVImyKcRroMhaVQ8SmXNBMrhgmFjEA18ESKLzKkyohUSkEZhElfKrnWUz8++9InOz/yuRsHReV08BBaI3X9tcB3v5g8tfKjpd+5+I++ku7cu0/Zbs2G4Quda5wslFUCRS6XkjPRM+3+1vMWHPfdzbrx/m9+msOiG27wz84mf3nIqIsygSfSJsqmCNHEU4JCuUQUZRS8OpVcQkvZUA5TIlFFyRQlIXQZhaiBi7MloS6+9+rry12rRuJ/0Zl9ZZ9dWpd8/RPb63fvUNpR4nX1JmnPt393z8CS7rXHCqm2kcYRoPFyDUpp+GibP/mkfzr5B69t7rzflmMzBLDfVbfPG7CFKxPJVNJRhHN4gaBQDolCQ95LibwmkV+jEiVMKGpygSaQGZ7MyLk6ka/xG20nfXzfy29d9MLvZu65i/9JCXMh3dbi8cfutfxs0R95tqcb5zSBG7srAk9TTHP3dnnTP/7107/d+7fI+W056scBj37+hIXv++aPXuzJuK6qvPcFsUZYMDmJ9iyplCirUNan1tTYrEkpr2nJW3wfkAbpg7FDhwC37rbjpA9IxBfWNVfzyEvLeWDpKpb1rCMRMX5gCYQC5ZE3GV7if29a6x4XLDhpwWY9R+nPeVvPVHrg/JOWnHjLLUct7m5+Odby3IYnQhdneJ4ikxJPKnzroWVAZiKqzTpZmqDDDJk3RJHAi+xMAXznt0uGF/Wu4+WBVdQao3gywQ8kigiZpCjfYq0ZFY1o/h1fuuufHff+TXN9RxyZKYE5X7vhg32Ju8zkK3sUWgKCMCbyU/JeTOjF5FSMr2JC1SBUDXJexsRCk5JUL53VOX3PXb4R79PjJ78rtAkZBoZI1gjEWFOjfEMusX8sO3nuzy5c+PDblePbjgUe/vKZv5rbkTuklMZXm3ocG0K0kWitSI0isRJjJM4ItPOxFmqJz4am8vvqEz3jiUR4oRVaoDODycZGjFKLtJh6/zypsO1hb5dkeIcdx/aNz5wyIODz+1z+vXuzqvsqxWDfhpdRzATOCYwnSESINYKQjExZQh31dex8dt25f5yVSLzAWHzlcNIRxjzblW/58l0XfOeXm36sNz7eETX6z3HA4xd88nfvUcOHleLqeWFNdmeySEOExE6hjcAaS2oUxilszONCCLdB2PdaX5Aph9C6N6/lRTvQ8r6fvQMkwzukjf5rnPjtG2dUc/Ycq+JTKLqWkBECv0rRMxSE7p1MuPctT1TKa2r1J2XYTCf44tZtlLzm/gVXL3+7r/3PeceLfoOz/vX7u623o19wYXxcrpjkfBXTofxPPvS75O6+uH6D9Qt927bKa35/yRWL3wk1+D/z/4zoNzjh1iv2bwbx/EjqVds3t7vgrmXPHlAdHVm98ts3Pf9OFPwG/8+JBjj82mvDbSYpf/Hi/vihBQsMm2Necwtb2MIWtrCFLWxa/jfI0Pkyu9PkZQAAAABJRU5ErkJggg==" alt="GlucoWise" class="unified-header-logo-img">
                    <span class="unified-header-logo-text">GlucoWise Admin</span>
                </div>
            </div>
                        <div class="unified-header-right">
                <a class="exit" href="/cdn-cgi/access/logout">Sign out</a></div></header>

        <div class="sidebar">
            <nav class="sidebar-nav">
                <a href="/dashboard" class="nav-item active">
                    <span aria-hidden="true">⊞</span>
                    <span>Dashboard</span>
                </a>
                <a class="nav-item" href="#trends">Registration Trends</a>
<a class="nav-item" href="#activity">Recent Activity</a>
<a class="nav-item" href="#pending">Applications</a></nav>
            <div class="sidebar-footer">
                <div class="user-profile">
                    <img src="data:image/png;base64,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" alt="Admin" class="profile-img">
                    <div class="profile-info">
                        <div class="profile-name">Admin</div>
                        <div class="profile-email">{{email}}</div>
                    </div>
                </div>
            </div>
        </div>

        <div class="sidebar-overlay"></div>

        <div class="main-content">
            <div class="dashboard-content">
                <!-- HEADER: Title Left, Subtitle Right (same line like Nutritionists page) -->
                <div class="page-header">
    <div>
        <h1 class="page-header-title">Dashboard</h1>
        <p class="page-header-subtitle">
            <a href="/dashboard">Refresh</a> · Malaysia time
        </p>
    </div>
</div>


                <!-- 3 HORIZONTAL STAT CARDS -->
                <div class="stats-grid">
                    <div class="stat-card">
                        <div class="stat-icon">
                            <span aria-hidden="true">👥</span>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value">{{totalUsers}}</div>
                            <div class="stat-label">Total Users</div>
                        </div>
                    </div>
                    
                    <div class="stat-card">
                        <div class="stat-icon">
                            <span aria-hidden="true">👤</span>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value">{{patients}}</div>
                            <div class="stat-label">Patients</div>
                        </div>
                    </div>
                    
                    <div class="stat-card">
                        <div class="stat-icon">
                            <span aria-hidden="true">🍴</span>
                        </div>
                        <div class="stat-content">
                            <div class="stat-value">{{nutritionists}}</div>
                            <div class="stat-label">Nutritionists</div>
                        </div>
                    </div>
<a class="stat-card gw-pending" href="#pending"><div class="stat-icon"><span aria-hidden="true">▤</span></div><div class="stat-content"><div class="stat-value">{{pendingApplications}}</div><div class="stat-label">Pending Applications</div></div></a>
                </div>

                <!-- CHART + ACTIVITY SIDE BY SIDE -->
                <div class="dashboard-grid">
                    <div id="trends" class="chart-card">
                        <div class="chart-header">
                            <h3>User Registration Trends</h3>
                            <select id="registration-period" aria-label="Registration period"><option value="7">Last 7 days</option><option value="30">Last 30 days</option><option value="12" selected>Last 12 months</option></select>
                        </div>
                        <div class="chart-content">
                            <canvas id="registrationChart" role="img" aria-label="Patient registrations and approved nutritionist registrations by date"></canvas>
                        </div>
                    </div>

                    <div id="activity" class="activity-card">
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
                        <div class="activity-list">{{events}}</div></div></div>
                <div id="pending" class="applications-card">
                    <div class="applications-header">
                        <div class="header-left">
                            <span aria-hidden="true">☑</span>
                            <h3>Pending Nutritionist Applications</h3>
                        </div>
                        <small>Latest five</small>
                    </div>
                    <div class="applications-list">{{pending}}</div></div></div></div></div>
<script nonce="{{nonce}}">
const points = {{series}};
const period = document.querySelector('#registration-period');
const canvas = document.querySelector('#registrationChart');
function plot(){
  const w=canvas.clientWidth,h=canvas.clientHeight,d=devicePixelRatio;
  canvas.width=w*d;canvas.height=h*d;
  const ctx=canvas.getContext('2d');
  ctx.scale(d,d);ctx.font='12px Arial';ctx.textAlign='center';ctx.fillStyle='#52637a';
  const months=period.value==='12', n=Number(period.value);
  const today=new Date(Date.now()+28800000);
  const buckets=Array.from({length:n},(_,i)=>{
    const day=new Date(today);
    if(months){day.setUTCDate(1);day.setUTCMonth(day.getUTCMonth()+i-n+1)}
    else day.setUTCDate(day.getUTCDate()+i-n+1);
    const key=day.toISOString().slice(0,months?7:10);
    const data={patient:0,nutritionist:0,key};
    for(const row of points) if(row.day?.startsWith(key))data[row.role]+=row.n;
    return data;
  });
  const top=Math.max(...buckets.flatMap(b=>[b.patient,b.nutritionist]));
  if(!top){canvas.setAttribute('aria-label','No registrations in this period');ctx.fillText('No registrations in this period',w/2,h/2);return}
  canvas.setAttribute('aria-label',buckets.map(b=>b.key+' '+b.patient+' patients, '+b.nutritionist+' nutritionists').join('. '));
  const x=i=>26+i*(w-50)/(n-1), step=Math.ceil(top/4), y=v=>h-48-v*(h-63)/(step*4);
  for(let i=0;i<=4;i++){ctx.fillText(i*step,11,y(i*step)+4);ctx.fillStyle='#edf1f6';ctx.fillRect(26,y(i*step),w-46,1);ctx.fillStyle='#52637a'}
  buckets.forEach((b,i)=>{if(i%Math.ceil(n*42/w)===0)ctx.fillText(months?new Date(b.key+'-01').toLocaleString('en',{month:'short',timeZone:'UTC'}):b.key.slice(5),x(i),h-30)});
  for(const [role,color,label,offset] of [['patient','#2563eb','● Patients',-52],['nutritionist','#059669','● Nutritionists',42]]){
    ctx.strokeStyle=ctx.fillStyle=color;ctx.lineWidth=2;ctx.beginPath();
    buckets.forEach((b,i)=>ctx.lineTo(x(i),y(b[role])));ctx.stroke();
    buckets.forEach((b,i)=>{ctx.beginPath();ctx.arc(x(i),y(b[role]),3,0,Math.PI*2);ctx.fill()});
    ctx.fillText(label,w/2+offset,h-6);
  }
}
period.onchange=plot;
new ResizeObserver(plot).observe(canvas);
function menu(){for(const el of document.querySelectorAll('.sidebar,.sidebar-overlay'))el.classList.toggle('show')}
document.querySelector('.menu-toggle').onclick=menu;
document.querySelector('.sidebar-overlay').onclick=menu;
document.querySelector('.sidebar-nav').onclick=()=>{if(document.querySelector('.sidebar.show'))menu()};
window.addEventListener('pageshow',e=>{if(e.persisted)location.reload()});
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
      empty.textContent = invalid ? 'End date must be on or after start date.' : rows.length ? 'No matches in the latest 50 activities.' : 'No recent activity.'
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
</script></body></html>
`;
