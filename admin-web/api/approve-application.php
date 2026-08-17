<?php
/**
 * Approve Nutritionist Application - FIXED VERSION
 * 
 * This endpoint approves a nutritionist application and:
 * 1. Generates unique user_code (N1, N2, N3...)
 * 2. Updates nutritionist_applications.status to 'approved'
 * 3. Updates users table with user_code, application_status, role
 * 4. Creates/updates nutritionists table entry
 * 5. Logs activity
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

    // Check if already approved
    if ($application['application_status'] === 'approved') {
        $pdo->rollBack();
        http_response_code(400);
        echo json_encode(['success' => false, 'error' => 'Application already approved']);
        exit;
    }

    // Format name (title case)
    $formattedName = ucwords(strtolower($application['full_name']));

    // 2. Generate next nutritionist user_code (N1, N2, N3...)
    $stmt = $pdo->prepare("
        SELECT user_code 
        FROM users 
        WHERE user_code LIKE 'N%' 
        ORDER BY CAST(SUBSTRING(user_code, 2) AS UNSIGNED) DESC 
        LIMIT 1
    ");
    $stmt->execute();
    $lastCode = $stmt->fetchColumn();
    
    if ($lastCode) {
        // Extract number from last code (e.g., "N5" -> 5)
        $lastNumber = intval(substr($lastCode, 1));
        $newNumber = $lastNumber + 1;
    } else {
        // No nutritionists yet, start with N1
        $newNumber = 1;
    }
    
    $userCode = 'N' . $newNumber;

    // 3. Check if user already exists
    $stmt = $pdo->prepare("SELECT id, password FROM users WHERE email = ?");
    $stmt->execute([$application['email']]);
    $user = $stmt->fetch(PDO::FETCH_ASSOC);

    $nutritionistUserId = $user['id'] ?? null;
    $hashedPassword = $user['password'] ?? null;

    if ($nutritionistUserId) {
        // User exists - UPDATE with user_code
        $stmt = $pdo->prepare("
            UPDATE users 
            SET user_code = ?,
                application_status = 'approved', 
                role = 'nutritionist', 
                full_name = ?, 
                phone = ?,
                updated_at = NOW()
            WHERE id = ?
        ");
        $stmt->execute([$userCode, $formattedName, $application['phone'], $nutritionistUserId]);
    } else {
        // User doesn't exist - CREATE with user_code
        $tempPassword = password_hash((string) getenv('GLUCOWISE_TEMP_ADMIN_PASSWORD'), PASSWORD_DEFAULT);
        $stmt = $pdo->prepare("
            INSERT INTO users (user_code, full_name, email, password, phone, role, application_status, created_at)
            VALUES (?, ?, ?, ?, ?, 'nutritionist', 'approved', NOW())
        ");
        $stmt->execute([$userCode, $formattedName, $application['email'], $tempPassword, $application['phone']]);
        $nutritionistUserId = $pdo->lastInsertId();
        $hashedPassword = $tempPassword;
    }

    // 4. Insert or update nutritionists table
    $stmt = $pdo->prepare("SELECT id FROM nutritionists WHERE email = ? OR user_id = ?");
    $stmt->execute([$application['email'], $nutritionistUserId]);
    $existingNutritionist = $stmt->fetch(PDO::FETCH_ASSOC);

    if ($existingNutritionist) {
        // Update existing nutritionist
        $stmt = $pdo->prepare("
            UPDATE nutritionists 
            SET status = 'approved', 
                user_id = ?, 
                full_name = ?, 
                phone = ?, 
                qualification = ?,
                about = ?,
                specializations = ?,
                password = COALESCE(?, password)
            WHERE id = ?
        ");
        $stmt->execute([
            $nutritionistUserId,
            $formattedName,
            $application['phone'],
            $application['qualification'],
            $application['about'],
            $application['specializations'],
            $hashedPassword,
            $existingNutritionist['id']
        ]);
        $nutritionistId = $existingNutritionist['id'];
    } else {
        // Create new nutritionist
        $stmt = $pdo->prepare("
            INSERT INTO nutritionists (
                user_id, full_name, email, password, phone, 
                qualification, about, specializations, status, created_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', NOW())
        ");
        $stmt->execute([
            $nutritionistUserId,
            $formattedName,
            $application['email'],
            $hashedPassword,
            $application['phone'],
            $application['qualification'],
            $application['about'],
            $application['specializations']
        ]);
        $nutritionistId = $pdo->lastInsertId();
    }

    // 5. Update nutritionist_applications table
    $stmt = $pdo->prepare("
        UPDATE nutritionist_applications 
        SET application_status = 'approved', 
            reviewed_at = NOW(), 
            reviewed_by = ?, 
            nutritionist_id = ?
        WHERE id = ?
    ");
    $stmt->execute([$adminId, $nutritionistUserId, $applicationId]);

    // 6. Log activity
    logActivity($formattedName, 'application_approved', "Nutritionist application approved with user code: $userCode", $adminId);

    $pdo->commit();

    echo json_encode([
        'success' => true,
        'message' => 'Application approved successfully',
        'nutritionistId' => $nutritionistId,
        'userCode' => $userCode,
        'userId' => $nutritionistUserId
    ]);

} catch (PDOException $e) {
    $pdo->rollBack();
    error_log("Error approving application: " . $e->getMessage());
    http_response_code(500);
    echo json_encode([
        'success' => false, 
        'error' => 'Failed to approve application',
        'details' => $e->getMessage()
    ]);
}
