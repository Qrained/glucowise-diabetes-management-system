<?php
/**
 * Search Applications API
 * Handles real-time database search with filters
 */

session_start();
header('Content-Type: application/json');
require_once __DIR__ . '/../includes/config.php';
require_once __DIR__ . '/../includes/auth.php';

// Check authentication
if (!isLoggedIn() || $_SESSION['role'] !== 'admin') {
    http_response_code(401);
    echo json_encode(['success' => false, 'error' => 'Authentication required']);
    exit;
}

try {
    // Get filter parameters
    $search = isset($_GET['search']) ? trim($_GET['search']) : '';
    $gender = isset($_GET['gender']) ? trim($_GET['gender']) : '';
    $status = isset($_GET['status']) ? $_GET['status'] : 'all';
    $dateFrom = isset($_GET['date_from']) ? $_GET['date_from'] : '';
    $dateTo = isset($_GET['date_to']) ? $_GET['date_to'] : '';
    
    // Build query
    $query = "SELECT id, full_name, email, phone, qualification, resume_file_name, application_status, created_at, gender 
              FROM nutritionist_applications 
              WHERE 1=1";
    $params = [];
    
    // Add search condition
    if (!empty($search)) {
        $query .= " AND (full_name LIKE ? OR email LIKE ? OR phone LIKE ? OR qualification LIKE ?)";
        $searchParam = "%$search%";
        $params[] = $searchParam;
        $params[] = $searchParam;
        $params[] = $searchParam;
        $params[] = $searchParam;
    }
    
    // Add gender filter
    if (!empty($gender)) {
        $query .= " AND gender = ?";
        $params[] = $gender;
    }
    
    // Add status filter
    if ($status !== 'all' && !empty($status)) {
        $query .= " AND application_status = ?";
        $params[] = strtolower($status);
    }
    
    // Add date range conditions
    if (!empty($dateFrom)) {
        $query .= " AND DATE(created_at) >= ?";
        $params[] = $dateFrom;
    }
    
    if (!empty($dateTo)) {
        $query .= " AND DATE(created_at) <= ?";
        $params[] = $dateTo;
    }
    
    $query .= " ORDER BY created_at DESC LIMIT 500";
    
    // Execute query
    $stmt = $pdo->prepare($query);
    $stmt->execute($params);
    $applications = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Format names
    foreach ($applications as &$app) {
        $app['full_name'] = ucwords(strtolower($app['full_name'] ?? ''));
        $app['formatted_date'] = $app['created_at'] ? date('M j, Y', strtotime($app['created_at'])) : '-';
    }
    
    // Get status counts
    $countQuery = "SELECT 
                    COUNT(*) as total,
                    SUM(CASE WHEN application_status = 'pending' THEN 1 ELSE 0 END) as pending,
                    SUM(CASE WHEN application_status = 'approved' THEN 1 ELSE 0 END) as approved,
                    SUM(CASE WHEN application_status = 'rejected' THEN 1 ELSE 0 END) as rejected
                   FROM nutritionist_applications";
    $counts = $pdo->query($countQuery)->fetch(PDO::FETCH_ASSOC);
    
    echo json_encode([
        'success' => true,
        'data' => $applications,
        'count' => count($applications),
        'counts' => $counts
    ]);
    
} catch (PDOException $e) {
    error_log("Error searching applications: " . $e->getMessage());
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'error' => 'Database error occurred'
    ]);
}
