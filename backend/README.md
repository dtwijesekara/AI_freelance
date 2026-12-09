# Backend setup

1. Install XAMPP with PHP 8.1+ and MySQL/MariaDB.
2. Copy this project folder into `C:\xampp\htdocs\`.
3. Start Apache and MySQL.
4. Open phpMyAdmin and import the supplied `database/ai_freelance_platform.sql`.
   Warning: the SQL starts with `DROP DATABASE IF EXISTS`. Importing it again replaces the database.
5. Run `database/migrations/001_auth_accounts.sql` after the main SQL file.
6. Copy `config/config.example.php` to `config/config.php` and edit the database credentials.
7. Open `http://localhost/ai_freelance_platform_project/frontend/`.

The API is `http://localhost/ai_freelance_platform_project/backend/api/index.php?route=` and does not need Apache rewrite rules. It uses PHP sessions and JSON. The frontend calls it using the configured API base URL.

Existing sample staff records do not have passwords. Create staff login rows manually after choosing a password hash with PHP `password_hash()`, and link the correct staff_id. No default admin password is included.

## API routes
GET csrf, me, services, skills, projects, project?id=ID, proposals, assignments, payments, reviews, complaints, freelancers, profile, reports, admin-data
POST register, login, logout, projects, proposals, accept-proposal, complete-assignment, payments, reviews, complaints, handle-complaint, skills, services
PUT account-status

Write requests require the CSRF token returned by GET csrf or login in the `X-CSRF-Token` header.
