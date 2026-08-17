<?php
/**
 * Search Patients API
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
    $dateFrom = isset($_GET['date_from']) ? $_GET['date_from'] : '';
    $dateTo = isset($_GET['date_to']) ? $_GET['date_to'] : '';
    
    // Build query
    $query = "SELECT u.id, u.full_name, u.email, u.phone, u.created_at, po.gender
              FROM users u
              LEFT JOIN patient_onboarding po ON u.id = po.user_id
              WHERE u.role = 'patient'";
    $params = [];
    
    // Add search condition
    if (!empty($search)) {
        $query .= " AND (u.full_name LIKE ? OR u.email LIKE ? OR u.phone LIKE ?)";
        $searchParam = "%$search%";
        $params[] = $searchParam;
        $params[] = $searchParam;
        $params[] = $searchParam;
    }
    
    // Add gender filter
    if (!empty($gender)) {
        $query .= " AND po.gender = ?";
        $params[] = $gender;
    }
    
    // Add date range conditions
    if (!empty($dateFrom)) {
        $query .= " AND DATE(u.created_at) >= ?";
        $params[] = $dateFrom;
    }
    
    if (!empty($dateTo)) {
        $query .= " AND DATE(u.created_at) <= ?";
        $params[] = $dateTo;
    }
    
    $query .= " ORDER BY u.created_at DESC LIMIT 500";
    
    // Execute query
    $stmt = $pdo->prepare($query);
    $stmt->execute($params);
    $patients = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Format names
    foreach ($patients as &$p) {
        $p['full_name'] = ucwords(strtolower($p['full_name'] ?? ''));
        $p['formatted_date'] = $p['created_at'] ? date('M j, Y', strtotime($p['created_at'])) : '-';
    }
    
    echo json_encode([
        'success' => true,
        'data' => $patients,
        'count' => count($patients)
    ]);
    
} catch (PDOException $e) {
    error_log("Error searching patients: " . $e->getMessage());
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'error' => 'Database error occurred'
    ]);
}
