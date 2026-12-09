# API Contract (revised local version)

Base URL: `http://localhost/ai_freelance_platform_project/backend/api/index.php?route=`
All responses use `{ "success": true|false, "message": "...", "data": ..., "errors": ... }`.
Sessions use PHP cookies. Send `credentials: "include"` with Fetch. Call `GET csrf` first and include `X-CSRF-Token` on every POST/PUT.

| Method | Path | Access | Purpose |
|---|---|---|---|
| GET | `csrf` | Public | Start session and return CSRF token |
| POST | `register` | Public + CSRF | Register Freelancer or Client |
| POST | `login` | Public + CSRF | Login |
| POST | `logout` | Logged in + CSRF | Logout |
| GET | `me` | Logged in | Current user |
| GET | `services` | Public | List services |
| GET | `skills` | Public | List skills |
| GET | `projects?status=Open&q=` | Public | Search projects |
| GET | `project?id=1` | Public for open projects; owner, participating freelancer or staff otherwise | Project details, skills and requirements |
| POST | `projects` | Client | Publish project |
| GET/POST | `proposals` | Logged in / Freelancer | List or submit proposals |
| POST | `accept-proposal` | Client | Accept proposal belonging to own project |
| GET | `assignments` | Logged in | List accessible assignments |
| POST | `complete-assignment` | Client owner | Complete own assignment |
| GET/POST | `payments` | Logged in / Client | List or record simulated own project payment |
| GET/POST | `reviews` | Logged in / completed assignment party | List or add review |
| GET/POST | `complaints` | Logged in / assignment party | List or raise complaint |
| POST | `handle-complaint` | Administrator | Assign and update complaint |
| GET | `freelancers?q=` | Public | Search active freelancers |
| GET | `profile` | Logged in | Current profile |
| GET | `reports` | Manager or Administrator | Summary reports |
| GET | `admin-data` | Administrator | Account and complaint lists |
| PUT | `account-status` | Administrator | Suspend/activate/close account |
| POST | `skills` | Administrator | Add skill |
| POST | `services` | Administrator | Add service |

## Registration request examples

Freelancer:
```json
{"role":"Freelancer","name":"Your name","email":"you@example.com","phone":"0771234567","password":"minimum8chars","bio":"Python and machine learning"}
```

Individual client:
```json
{"role":"Client","type":"Individual","name":"Client name","email":"client@example.com","phone":"0771234567","password":"minimum8chars"}
```

Organization:
```json
{"role":"Client","type":"Organization","name":"Company name","contact_name":"Contact person","email":"org@example.com","phone":"0771234567","password":"minimum8chars"}
```

Project:
```json
{"service_id":1,"title":"Document assistant","brief":"Build a question answering assistant.","budget":85000,"deadline":"2027-02-01","skill_ids":[1,2],"requirements":["Use supplied documents","Provide source code"]}
```

Proposal:
```json
{"project_id":1,"quote":70000,"delivery_days":21,"approach":"I will prepare the data, build the assistant and test its answers."}
```

Payment:
```json
{"assignment_id":1,"amount":25000,"method":"Bank Transfer"}
```

Review:
```json
{"assignment_id":1,"rating":5,"comment":"Clear communication and good delivery."}
```

The actual status values are taken from the SQL: project `Draft`, `Open`, `In progress`, `Completed`, `Cancelled`; proposal `Submitted`, `Accepted`, `Rejected`, `Withdrawn`; payment `Pending`, `Successful`, `Failed`, `Refunded`; complaint `Open`, `Under review`, `Resolved`, `Rejected`.

New routes: `GET my-projects` (Client); `GET matches?id=1` (Client owner); `GET my-skills` and `POST my-skills` (Freelancer; body `skill_id`, `proficiency_level`). Login and me return `user.role`.
