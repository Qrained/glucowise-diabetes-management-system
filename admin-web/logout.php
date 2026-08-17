<?php
session_start();
require_once 'includes/auth.php';

// Call the logout function which will destroy session and redirect to index.php
logout();
?>
