# Workroom — AI Projects and Services Freelancing Platform
PUSL2019 coursework | PHP/PDO, MySQL or MariaDB, HTML/CSS/JavaScript.

## Install on XAMPP
1. Back up your existing database and project. The main SQL script DROPS and recreates `ai_freelance_platform`. Use a fresh coursework database, not a database containing work you need.
2. Extract this ZIP to `C:\xampp\htdocs\workroom_revised` (keep the backend, database and frontend folders together).
3. Start Apache and MySQL. Import `database/ai_freelance_platform.sql` in phpMyAdmin, then import `database/migrations/001_auth_accounts.sql` separately. Both are required. Stop if either reports an error.
4. Check `backend/config/config.php`. Defaults match a local XAMPP installation; debug is disabled. For a dedicated application user, set its credentials here or use the environment variables WORKROOM_DB_USER and WORKROOM_DB_PASSWORD. Do not share actual credentials in your submission.
5. Open `http://localhost/workroom_revised/backend/api/index.php?route=health` and confirm success is true. Open `http://localhost/workroom_revised/frontend/` in a browser. Never use file://.
6. Register a new client and freelancer from the website. Existing SQL sample users do not have login passwords. The freelancer can add skills from their dashboard.
7. To create an administrator login for an existing seeded staff member, open Command Prompt in the extracted project folder and run:
   `C:\xampp\php\php.exe database\provision_staff.php nadeesha.p@aifreelance.lk`
   Type a NEW local demo password (12 or more characters) and press Enter. Input may be visible in your terminal. Use a separate password for the manager: `menaka.s@aifreelance.lk`. Do not use a personal password. The script only works from CLI, and hashes passwords before storage.
8. Follow TESTING.md on a clean test installation. Do not report a pass until actually observed.

## Scope
The original landing page, schema, seed data, PHP API, views, triggers and stored procedures remain. New role dashboards expose existing operations; matching uses SQL skill overlap, not machine learning. Payment recording is a simulation only, not a gateway. Client owner confirms work completion. Full profile editing, file delivery, messaging, semantic search, real payments and production deployment are outside scope.

## Important limitations
This revision has passed PHP/JS syntax checks but has not been imported into a live MySQL/MariaDB server in the review environment. Browser testing was blocked by environment navigation policy. Database locking protects normal stored-procedure paths; unrestricted direct SQL writes can bypass workflow-level assumptions. Total client subtype participation is enforced in registration, not arbitrary direct SQL. The local root fallback is for XAMPP development only; use a dedicated user if possible. See TESTING.md and CHANGES.md.
