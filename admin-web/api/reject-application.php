<?php
/**
 * Reject Nutritionist Application - FIXED VERSION
 * 
 * This endpoint rejects a nutritionist application and:
 * 1. Updates nutritionist_applications.status to 'rejected'
 * 2. Updates users.application_status to 'rejected' (if user exists)
 * 3. Stores rejection reason
 * 4. Logs activity
 */

session_start();
header('Content-Type: application/json');
require_once __DIR__ . '/../includes/config.php';
require_once __DIR__ . '/../includes/auth.php';

// Check authentication
if (!isLoggedIn()) {
    http_response_code(401);
    echo json_encode(['success' => false, 'error' => 'Authentication required']);
    exit;
}

// Check admin role
if ($_SESSION['role'] !== 'admin') {
    http_response_code(403);
    echo json_encode(['success' => false, 'error' => 'Admin access required']);
    exit;
}

// Only accept POST requests
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['success' => false, 'error' => 'Method not allowed']);
    exit;
}

// Get JSON input
$input = json_decode(file_get_contents('php://input'), true);
$applicationId = intval($input['applicationId'] ?? 0);
$adminId = intval($_SESSION['user_id'] ?? 0);
$rejectionReason = trim($input['rejectionReason'] ?? '');

if ($applicationId <= 0) {
    http_response_code(400);
    echo json_encode(['success' => false, 'error' => 'Invalid application ID']);
    exit;
}

if ($adminId <= 0) {
    http_response_code(401);
    echo json_encode(['success' => false, 'error' => 'Admin ID required']);
    exit;
}

try {
    $pdo->beginTransaction();

    // 1. Get application details
    $stmt = $pdo->prepare("SELECT * FROM nutritionist_applications WHERE id = ?");
    $stmt->execute([$applicationId]);
    $application = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$application) {
        $pdo->rollBack();
        http_response_code(404);
        echo json_encode(['success' => false, 'error' => 'Application not found']);
        exit;
    }

    // Check if already rejected
    if ($application['application_status'] === 'rejected') {
        $pdo->rollBack();
        http_response_code(400);
        echo json_encode(['success' => false, 'error' => 'Application already rejected']);
        exit;
    }

    // Format name (title case)
    $formattedName = ucwords(strtolower($application['full_name']));

    // 2. Update nutritionist_applications table
    $stmt = $pdo->prepare("
        UPDATE nutritionist_applications 
        SET application_status = 'rejected', 
            reviewed_at = NOW(), 
            reviewed_by = ?,
            rejection_reason = ?
        WHERE id = ?
    ");
    $stmt->execute([$adminId, $rejectionReason, $applicationId]);

    // 3. Update users table if user exists (set status to rejected)
    $stmt = $pdo->prepare("SELECT id FROM users WHERE email = ?");
    $stmt->execute([$application['email']]);
    $user = $stmt->fetch(PDO::FETCH_ASSOC);

    if ($user) {
        $stmt = $pdo->prepare("
            UPDATE users 
            SET application_status = 'rejected',
                updated_at = NOW()
            WHERE id = ?
        ");
        $stmt->execute([$user['id']]);
    }

    // 4. Update nutritionists table if exists (set status to rejected)
    $stmt = $pdo->prepare("SELECT id FROM nutritionists WHERE email = ?");
    $stmt->execute([$application['email']]);
    $nutritionist = $stmt->fetch(PDO::FETCH_ASSOC);

    if ($nutritionist) {
        $stmt = $pdo->prepare("
            UPDATE nutritionists 
            SET status = 'rejected'
            WHERE id = ?
        ");
        $stmt->execute([$nutritionist['id']]);
    }

    // 5. Log activity
    $activityDesc = "Nutritionist application rejected";
    if ($rejectionReason) {
        $activityDesc .= " - Reason: " . $rejectionReason;
    }
    logActivity($formattedName, 'application_rejected', $activityDesc, $adminId);

    $pdo->commit();

    echo json_encode([
        'success' => true,
        'message' => 'Application rejected successfully'
    ]);

} catch (PDOException $e) {
    $pdo->rollBack();
    error_log("Error rejecting application: " . $e->getMessage());
    http_response_code(500);
    echo json_encode([
        'success' => false, 
        'error' => 'Failed to reject application',
        'details' => $e->getMessage()
    ]);
}
