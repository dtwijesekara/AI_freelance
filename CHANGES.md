# Revision notes and group responsibilities

## Implemented changes
- backend/api/index.php: fixed user_role/role mismatch; verify active account or staff role at login and on protected requests; atomic client/freelancer registration plus auth row; positive amount and deadline validation; reject invalid skill IDs and requirement delimiters; public listing only Open projects; protect non-open project detail; remove public freelancer email; skill-based search; return 422 for common data/rule failures; client-only completion; new own-project, matching and skill endpoints.
- database/ai_freelance_platform.sql: project-row locking for proposal submission and acceptance; assignment-row locking for payment recording; payment-update balance and fee check; subtype discriminator/identity update guards. Existing normalized assignment structure preserved.
- database/migrations/001_auth_accounts.sql: identity and staff role validation triggers on insert/update.
- frontend/index.html, assets/js/app.js, dashboard.js, assets/css/style.css: client/freelancer/admin/manager workspaces, project details, proposal forms, assignment completion, simulated payment recording, reviews, complaints, reports, skill matching and basic freelancer skill editing. Fixed hidden required login fields, registration message, refresh session and nine-result truncation.
- database/provision_staff.php: CLI-only setup of existing staff login, no fixed password.
- config: debug false; optional environment credentials; local XAMPP fallback retained.

## Group must complete before hand-in
1. Import both SQL files on XAMPP. Verify health endpoint and execute full live acceptance tests. Resolve actual errors rather than hiding them. Use the same DBMS version for demo and report.
2. Create test client, freelancer, administrator and manager accounts. Do not submit real passwords. Prepare a new project with a future deadline and two freelancers for demonstration.
3. Update EER/relational mapping and data dictionary to include auth_account, its optional unique FKs and role rules. Explain that API registration uses a PDO transaction while sp_register_client remains available for independent SQL demonstration. Update trigger and procedure descriptions, client-only completion policy, and simulated payments. Do not claim all integrity rules hold for arbitrary direct writes.
4. Correct the existing normalization explanation: FreelancerEmail -> FreelancerName is not a partial dependency of the proposed (ProjectID, ProposalID) key; explain it as a transitive dependency under the stated keys, or explicitly define a different candidate key before discussing 2NF.
5. Add actual screenshots and test results, team contribution records, ERD and references. Confirm course AI policy and disclose assistance accurately. Each member should review and understand the code they submit.
6. Optional only if time remains: restricted DB user, mobile UI polish, pagination, query EXPLAIN evidence. Avoid new frameworks, real payment gateways or vector DBs.

## Residual risks
Live SQL compatibility and transaction concurrency have not been verified. There is no unique project constraint directly on assignment; serialization relies on the intended stored procedure path. Direct SQL changes to proposal/assignment/payment states remain possible for privileged users. No comprehensive rate limiting, production deployment security, or full profile/service editing. UI smoke test requires a browser that permits the test origin; no external runtime dependencies were added to the application.
