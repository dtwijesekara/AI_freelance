# Verification report and live test checklist

## Executed during revision
No syntax errors detected in backend/api/index.php
No syntax errors detected in backend/config/config.example.php
No syntax errors detected in backend/config/database.php
No syntax errors detected in backend/config/config.php
No syntax errors detected in database/provision_staff.php
PASS JS syntax: frontend/assets/js/api.js
PASS JS syntax: frontend/assets/js/app.js
PASS JS syntax: frontend/assets/js/dashboard.js

- Chromium smoke test: BLOCKED before loading the page (`net::ERR_BLOCKED_BY_ADMINISTRATOR`) on both localhost and a mocked test origin. No browser pass is claimed. Optional `tests/browser_smoke.py` uses Playwright with mocked responses, not a live database.
- MySQL/MariaDB import and live PHP-PDO integration: NOT RUN (server/client and pdo_mysql missing).
- Concurrency: NOT RUN. SQL changes were reviewed statically only.

## Live tests (group: record actual output, status, and screenshot)
| ID | Action | Expected result | Actual |
|---|---|---|---|
| 1 | Import main SQL and auth migration | No SQL errors; health success | Pending |
| 2 | Register client and freelancer; register organization | Correct role and subtype; login works | Pending |
| 3 | Register existing auth email in another role | Reject; no partial profile | Pending |
| 4 | Wrong password, then refresh valid login | Reject wrong password; valid session restored | Pending |
| 5 | Admin suspends logged-in freelancer; refresh | Protected requests denied; login denied | Pending |
| 6 | Publish project with two skills and requirements | All records saved; visible on public list | Pending |
| 7 | Submit negative budget or invalid date | Rejected | Pending |
| 8 | Add freelancer skill; search by skill; find matches | Appropriate freelancer returned | Pending |
| 9 | Two freelancers submit proposals; duplicate attempt | Two unique proposals; duplicate rejected | Pending |
| 10 | Client accepts one; second acceptance attempted | One assignment; rival rejected; project In progress | Pending |
| 11 | Different client attempts acceptance / private detail | Denied | Pending |
| 12 | Record partial simulated payment; try excessive payment | Balance decreases; overpayment rejected | Pending |
| 13 | Attempt review before completion | Rejected | Pending |
| 14 | Client completes; both parties review; duplicate review | Completed; max one review per direction | Pending |
| 15 | Raise complaint and admin handles it | Status updated; normal user cannot handle | Pending |
| 16 | Manager login and reports | Totals and monthly rows shown | Pending |
| 17 | Mobile screen and desktop screen | Forms readable, tables scroll | Pending |
| 18 | Two sessions accept competing proposals concurrently | One success, one rejection; one assignment | Pending |
| 19 | Two sessions submit payments that together exceed balance | One rejection, nonnegative balance | Pending |
| 20 | Update successful payment above quote using test SQL | SQL trigger rejects | Pending |

For tests 18–20 use a disposable local test database. `tests/integrity_checks.sql` contains read-only checks and a commented negative test to run manually. Do not submit pending checks as passed.
