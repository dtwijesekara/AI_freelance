<?php
$configFile = __DIR__ . '/config.php';
header('Content-Type: application/json; charset=utf-8');
if (!file_exists($configFile)) {
    http_response_code(500);
    echo json_encode(['success'=>false,'message'=>'Database configuration is missing. Copy config.example.php to config.php.']);
    exit;
}
$config = require $configFile;
$port = isset($config['port']) && $config['port'] !== '' ? ';port=' . (int)$config['port'] : '';
$dsn = "mysql:host={$config['host']}{$port};dbname={$config['database']};charset=utf8mb4";
try {
    $pdo = new PDO($dsn, $config['username'], $config['password'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false
    ]);
} catch (PDOException $e) {
    http_response_code(500);
    $debug = !empty($config['debug']);
    echo json_encode([
        'success'=>false,
        'message'=>'Could not connect to MySQL. Check that MySQL is running, the database has been imported, and backend/config/config.php has the correct credentials.',
        'errors'=>$debug ? ['database'=>$e->getMessage()] : null
    ]);
    exit;
}
