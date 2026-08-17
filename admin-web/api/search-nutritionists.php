<?php
/**
 * Search Nutritionists API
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
    $query = "SELECT id, full_name, email, phone, qualification, status, created_at, gender 
              FROM nutritionists 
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
    $nutritionists = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Format names
    foreach ($nutritionists as &$n) {
        $n['full_name'] = ucwords(strtolower($n['full_name'] ?? ''));
        $n['formatted_date'] = $n['created_at'] ? date('M j, Y', strtotime($n['created_at'])) : '-';
    }
    
    echo json_encode([
        'success' => true,
        'data' => $nutritionists,
        'count' => count($nutritionists)
    ]);
    
} catch (PDOException $e) {
    error_log("Error searching nutritionists: " . $e->getMessage());
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'error' => 'Database error occurred'
    ]);
}
