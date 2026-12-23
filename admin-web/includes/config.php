<?php

// ============================================
// Environment Detection & BASE_URL Configuration
// ============================================

// Detect environment based on HTTP_HOST
/*$httpHost = $_SERVER['HTTP_HOST'] ?? '';
$isLocalhost = (
    strpos($httpHost, 'localhost') !== false || 
    strpos($httpHost, '127.0.0.1') !== false ||
    strpos($httpHost, '192.168.') !== false ||
    strpos($httpHost, '10.0.') !== false
);*/

// More robust localhost detection
$httpHost = $_SERVER['HTTP_HOST'] ?? '';
$serverAddr = $_SERVER['SERVER_ADDR'] ?? '';
 $isLocalhost = (
      $serverAddr === '127.0.0.1' ||
      $serverAddr === '::1' ||
      strpos($httpHost, 'localhost') !== false ||
      strpos($httpHost, '127.0.0.1') !== false ||
      strpos($httpHost, '192.168.') !== false ||  // Local WiFi network    
      strpos($httpHost, '172.20.') !== false ||   // Phone hotspot
      strpos($httpHost, '10.0.') !== false        // Other local networks  
  );


// Set BASE_URL based on environment
if ($isLocalhost) {
    // Local development (XAMPP) - use actual host being accessed
    $protocol = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
    $BASE_URL = $protocol . '://' . $httpHost . '/glucowise_web/';
} else {
    // Production (Hostinger)
    $BASE_URL = 'https://admin.glucowise.my/';
}

// Define uploads URL (relative to BASE_URL)
$PUBLIC_UPLOADS_URL = $BASE_URL . 'uploads/';

// ============================================
// Helper Functions for URL Building
// ============================================

/**
 * Build a URL safely by combining BASE_URL with a path
 * @param string $path - Relative path (e.g., 'dashboard.php' or 'uploads/resumes/file.pdf')
 * @return string - Full URL
 */
function url($path) {
    global $BASE_URL;
    $path = ltrim($path, '/');
    return rtrim($BASE_URL, '/') . '/' . $path;
}

/**
 * Get the uploads URL for a specific file
 * @param string $filePath - Relative file path (e.g., 'resumes/file.pdf')
 * @return string - Full URL to the file
 */
function uploads_url($filePath) {
    global $PUBLIC_UPLOADS_URL;
    $filePath = ltrim($filePath, '/');
    return rtrim($PUBLIC_UPLOADS_URL, '/') . '/' . $filePath;
}

// ============================================
// Database configuration
// ============================================

$db_host = getenv('GLUCOWISE_DB_HOST');
$db_name = getenv('GLUCOWISE_DB_NAME');
$db_user = getenv('GLUCOWISE_DB_USER');
$db_pass = getenv('GLUCOWISE_DB_PASSWORD');

if (!$db_host || !$db_name || !$db_user || $db_pass === false) {
    throw new RuntimeException('Required GlucoWise database environment variables are not configured.');
}try {
    $pdo = new PDO(
        "mysql:host=$db_host;dbname=$db_name;charset=utf8",
        $db_user,
        $db_pass
    );
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $pdo->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);

    // ✅ Force MySQL timezone to Malaysia time (UTC+8)
    $pdo->exec("SET time_zone = '+08:00'");

    // ✅ Also make PHP use Malaysia time
    date_default_timezone_set('Asia/Kuala_Lumpur');

} catch(PDOException $e) {
    die("Connection failed: " . $e->getMessage());
}

// Helper functions
function getDashboardStats() {
    global $pdo;
    
    try {
        // Get total users (excluding admin and pending/rejected nutritionists)
        $stmt = $pdo->query("SELECT COUNT(*) as total FROM users WHERE role != 'admin' AND (role != 'nutritionist' OR application_status = 'Approved')");
        $totalUsers = $stmt->fetch()['total'];
        
        // Get patients count
        $stmt = $pdo->query("SELECT COUNT(*) as count FROM users WHERE role = 'patient'");
        $patients = $stmt->fetch()['count'];
        
        // Get doctors count
        $stmt = $pdo->query("SELECT COUNT(*) as count FROM users WHERE role = 'doctor'");
        $doctors = $stmt->fetch()['count'];
        
        // Get approved nutritionists count
        $stmt = $pdo->query("SELECT COUNT(*) as count FROM users WHERE role = 'nutritionist' AND application_status = 'Approved'");
        $nutritionistsApproved = $stmt->fetch()['count'];

        // Get rejected nutritionists count
        $stmt = $pdo->query("SELECT COUNT(*) as count FROM users WHERE role = 'nutritionist' AND application_status = 'Rejected'");
        $nutritionistsRejected = $stmt->fetch()['count'];
        
        return [
            'total_users' => $totalUsers,
            'patients' => $patients,
            'doctors' => $doctors,
            // keep original key for backwards compatibility
            'nutritionists' => $nutritionistsApproved,
            'nutritionists_approved' => $nutritionistsApproved,
            'nutritionists_rejected' => $nutritionistsRejected,
        ];
    } catch(PDOException $e) {
        // Return default values if database is not set up
        return [
            'total_users' => 1234,
            'patients' => 890,
            'doctors' => 210,
            'nutritionists' => 134
        ];
    }
}

// ✅ Helper function to log activities
function logActivity($userName, $actionType, $description = null, $userId = null) {
    global $pdo;
    
    try {
        $stmt = $pdo->prepare("
            INSERT INTO activities (user_id, user_full_name, action_type, description, created_at)
            VALUES (?, ?, ?, ?, NOW())
        ");
        $stmt->execute([$userId, $userName, $actionType, $description]);
        return true;
    } catch(PDOException $e) {
        error_log("Error logging activity: " . $e->getMessage());
        return false;
    }
}

// ✅ Get recent activity from database - FIXED SQL ERROR
function getRecentActivity($limit = 10) {
    global $pdo;
    
    try {
        // FIX: Cast limit to integer to prevent SQL syntax error
        $limit = (int)$limit;
        
        // Use direct integer in query instead of prepared statement for LIMIT
        $stmt = $pdo->query("
            SELECT 
                id,
                user_full_name,
                action_type,
                description,
                created_at
            FROM activities
            ORDER BY created_at DESC, id DESC
            LIMIT $limit
        ");
        $activities = $stmt->fetchAll();
        
        // Format activities for display
        $formatted = [];
        foreach ($activities as $activity) {
            $formatted[] = formatActivity($activity) + ['activity_day' => substr($activity['created_at'], 0, 10), 'action_type' => $activity['action_type']];
        }
        
        return $formatted;
    } catch(PDOException $e) {
        error_log("Error fetching activities: " . $e->getMessage());
        // Return empty array on error
        return [];
    }
}

// ✅ Format activity for display
function formatActivity($activity) {
    $userName = $activity['user_full_name'];
    $actionType = $activity['action_type'];
    $createdAt = $activity['created_at'];
    
    // Determine icon based on action type
    $iconMap = [
        'patient_registered' => 'fas fa-user-plus',
        'resume_submitted' => 'fas fa-file-alt',
        'application_approved' => 'fas fa-shield-check',
        'application_rejected' => 'fas fa-times-circle',
        'doctor_registered' => 'fas fa-user-md',
        'nutritionist_registered' => 'fas fa-user-md'
    ];
    
    $icon = $iconMap[$actionType] ?? 'fas fa-circle';
    
    // Format activity message based on action type
    $message = '';
    switch ($actionType) {
        case 'patient_registered':
            $message = $userName . ' has registered as a patient.';
            break;
        case 'resume_submitted':
            $message = 'Dr. ' . $userName . ' submitted a resume for verification.';
            break;
        case 'application_approved':
            $message = 'Dr. ' . $userName . ' has been approved as a nutritionist.';
            break;
        case 'application_rejected':
            $message = $userName . '\'s application was rejected.';
            break;
        default:
            $message = $activity['description'] ?? $userName . ' performed an action.';
    }
    
    // Calculate time ago
    $timestamp = strtotime($createdAt);
    $now = time();
    $diff = $now - $timestamp;
    
    $timeAgo = '';
    if ($diff < 60) {
        $timeAgo = 'Just now';
    } elseif ($diff < 3600) {
        $minutes = floor($diff / 60);
        $timeAgo = $minutes . ($minutes == 1 ? ' min ago' : ' mins ago');
    } elseif ($diff < 86400) {
        $hours = floor($diff / 3600);
        $timeAgo = $hours . ($hours == 1 ? ' hour ago' : ' hours ago');
    } elseif ($diff < 604800) {
        $days = floor($diff / 86400);
        $timeAgo = $days . ($days == 1 ? ' day ago' : ' days ago');
    } else {
        $timeAgo = date('M j, Y', $timestamp);
    }
    
    return [
        'icon' => $icon,
        'description' => $message,
        'time' => $timeAgo,
        'created_at' => $createdAt
    ];
}

function getPendingApplications() {
    return [
        [
            'name' => 'Jane Doe',
            'avatar' => 'jane-doe.jpg',
            'date' => '2023-10-26'
        ],
        [
            'name' => 'John Smith',
            'avatar' => 'john-smith.jpg',
            'date' => '2023-10-25'
        ],
        [
            'name' => 'Emily Stone',
            'avatar' => 'emily-stone.jpg',
            'date' => '2023-10-25'
        ]
    ];
}
?>
