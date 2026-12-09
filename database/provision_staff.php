<?php
// Run from the command line only, after importing both SQL scripts.
if (PHP_SAPI !== 'cli') { http_response_code(403); exit; }
require __DIR__ . '/../backend/config/database.php';
$email = $argv[1] ?? '';
if (!filter_var($email, FILTER_VALIDATE_EMAIL)) { fwrite(STDERR, "Usage: php database/provision_staff.php staff-email\n"); exit(1); }
$password = rtrim((string)fgets(STDIN), "\r\n");
if (strlen($password) < 12) { fwrite(STDERR, "Supply a password of at least 12 characters via standard input.\n"); exit(1); }
$s=$pdo->prepare('SELECT staff_id,email,staff_role FROM staff_member WHERE email=?');
$s->execute([$email]); $staff=$s->fetch();
if (!$staff) { fwrite(STDERR,"Staff member not found.\n"); exit(1); }
try {
    $s=$pdo->prepare('INSERT INTO auth_account(email,password_hash,user_role,staff_id) VALUES(?,?,?,?)');
    $s->execute([$staff['email'],password_hash($password,PASSWORD_DEFAULT),$staff['staff_role'],$staff['staff_id']]);
    echo "Staff account created.\n";
} catch (PDOException $e) { fwrite(STDERR,"Could not create staff account; check for an existing login.\n"); exit(1); }
