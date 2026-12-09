DROP DATABASE IF EXISTS ai_freelance_platform;
CREATE DATABASE ai_freelance_platform
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ai_freelance_platform;

-- ---------------------------------------------------------------------
-- CLIENT (supertype) + ISA subtypes (total, disjoint)
-- ---------------------------------------------------------------------
CREATE TABLE client (
    client_id      INT AUTO_INCREMENT,
    email          VARCHAR(100) NOT NULL,
    phone          VARCHAR(20)  NOT NULL,
    joined_on      DATE         NOT NULL DEFAULT (CURRENT_DATE),
    account_status VARCHAR(15)  NOT NULL DEFAULT 'Active',
    client_type    VARCHAR(15)  NOT NULL,
    CONSTRAINT pk_client PRIMARY KEY (client_id),
    CONSTRAINT uq_client_email UNIQUE (email),
    CONSTRAINT ck_client_status CHECK (account_status IN ('Active','Suspended','Closed')),
    CONSTRAINT ck_client_type   CHECK (client_type IN ('Individual','Organization'))
) ENGINE=InnoDB;

CREATE TABLE individual_client (
    client_id INT,
    full_name VARCHAR(100) NOT NULL,
    CONSTRAINT pk_individual_client PRIMARY KEY (client_id),
    CONSTRAINT fk_individual_client FOREIGN KEY (client_id)
        REFERENCES client(client_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE organization_client (
    client_id       INT,
    registered_name VARCHAR(120) NOT NULL,
    contact_name    VARCHAR(100) NOT NULL,
    CONSTRAINT pk_organization_client PRIMARY KEY (client_id),
    CONSTRAINT uq_org_registered_name UNIQUE (registered_name),
    CONSTRAINT fk_organization_client FOREIGN KEY (client_id)
        REFERENCES client(client_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- FREELANCER  (avg_rating is DERIVED -> fn_freelancer_avg_rating / view)
-- ---------------------------------------------------------------------
CREATE TABLE freelancer (
    freelancer_id  INT AUTO_INCREMENT,
    display_name   VARCHAR(60)  NOT NULL,
    email          VARCHAR(100) NOT NULL,
    phone          VARCHAR(20)  NOT NULL,
    bio            VARCHAR(500) NULL,
    account_status VARCHAR(15)  NOT NULL DEFAULT 'Active',
    CONSTRAINT pk_freelancer PRIMARY KEY (freelancer_id),
    CONSTRAINT uq_freelancer_email UNIQUE (email),
    CONSTRAINT ck_freelancer_status CHECK (account_status IN ('Active','Suspended','Closed'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- AI SERVICE, AI SKILL
-- ---------------------------------------------------------------------
CREATE TABLE ai_service (
    service_id   INT AUTO_INCREMENT,
    service_name VARCHAR(80)  NOT NULL,
    description  VARCHAR(300) NULL,
    CONSTRAINT pk_ai_service PRIMARY KEY (service_id),
    CONSTRAINT uq_service_name UNIQUE (service_name)
) ENGINE=InnoDB;

CREATE TABLE ai_skill (
    skill_id   INT AUTO_INCREMENT,
    skill_name VARCHAR(60) NOT NULL,
    CONSTRAINT pk_ai_skill PRIMARY KEY (skill_id),
    CONSTRAINT uq_skill_name UNIQUE (skill_name)
) ENGINE=InnoDB;

-- Has skill (Freelancer M : N AI skill)
CREATE TABLE freelancer_skill (
    freelancer_id     INT,
    skill_id          INT,
    proficiency_level VARCHAR(15) NOT NULL DEFAULT 'Intermediate',
    CONSTRAINT pk_freelancer_skill PRIMARY KEY (freelancer_id, skill_id),
    CONSTRAINT fk_fs_freelancer FOREIGN KEY (freelancer_id)
        REFERENCES freelancer(freelancer_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_fs_skill FOREIGN KEY (skill_id)
        REFERENCES ai_skill(skill_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_fs_level CHECK (proficiency_level IN ('Beginner','Intermediate','Advanced','Expert'))
) ENGINE=InnoDB;

-- Offers (Freelancer M : N AI service)
CREATE TABLE freelancer_service (
    freelancer_id  INT,
    service_id     INT,
    base_rate      DECIMAL(10,2) NOT NULL,
    experience_yrs TINYINT UNSIGNED NOT NULL DEFAULT 0,
    CONSTRAINT pk_freelancer_service PRIMARY KEY (freelancer_id, service_id),
    CONSTRAINT fk_fsv_freelancer FOREIGN KEY (freelancer_id)
        REFERENCES freelancer(freelancer_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_fsv_service FOREIGN KEY (service_id)
        REFERENCES ai_service(service_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_fsv_rate CHECK (base_rate > 0),
    CONSTRAINT ck_fsv_exp  CHECK (experience_yrs <= 50)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- PROJECT (+ Requires, + weak entity REQUIREMENT)
-- ---------------------------------------------------------------------
CREATE TABLE project (
    project_id   INT AUTO_INCREMENT,
    client_id    INT           NOT NULL,           -- Posts (1:M, total)
    service_id   INT           NOT NULL,           -- Classified as (1:M, total)
    title        VARCHAR(120)  NOT NULL,
    brief        VARCHAR(1000) NOT NULL,
    budget       DECIMAL(12,2) NOT NULL,
    published_on DATE          NOT NULL DEFAULT (CURRENT_DATE),
    deadline     DATE          NOT NULL,
    status       VARCHAR(15)   NOT NULL DEFAULT 'Open',
    CONSTRAINT pk_project PRIMARY KEY (project_id),
    CONSTRAINT fk_project_client FOREIGN KEY (client_id)
        REFERENCES client(client_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_project_service FOREIGN KEY (service_id)
        REFERENCES ai_service(service_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_project_budget   CHECK (budget > 0),
    CONSTRAINT ck_project_deadline CHECK (deadline > published_on),
    CONSTRAINT ck_project_status   CHECK (status IN ('Draft','Open','In progress','Completed','Cancelled'))
) ENGINE=InnoDB;

-- Requires (Project M : N AI skill)
CREATE TABLE project_skill (
    project_id INT,
    skill_id   INT,
    CONSTRAINT pk_project_skill PRIMARY KEY (project_id, skill_id),
    CONSTRAINT fk_ps_project FOREIGN KEY (project_id)
        REFERENCES project(project_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_ps_skill FOREIGN KEY (skill_id)
        REFERENCES ai_skill(skill_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Weak entity, identifying relationship "Specifies"
CREATE TABLE requirement (
    project_id  INT,
    item_no     TINYINT UNSIGNED,
    description VARCHAR(300) NOT NULL,
    CONSTRAINT pk_requirement PRIMARY KEY (project_id, item_no),
    CONSTRAINT fk_req_project FOREIGN KEY (project_id)
        REFERENCES project(project_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- PROPOSAL, ASSIGNMENT
-- ---------------------------------------------------------------------
CREATE TABLE proposal (
    proposal_id   INT AUTO_INCREMENT,
    project_id    INT           NOT NULL,          -- Receives
    freelancer_id INT           NOT NULL,          -- Submits
    quote         DECIMAL(12,2) NOT NULL,
    delivery_days SMALLINT UNSIGNED NOT NULL,
    approach      VARCHAR(600)  NOT NULL,
    submitted_on  DATE          NOT NULL DEFAULT (CURRENT_DATE),
    status        VARCHAR(15)   NOT NULL DEFAULT 'Submitted',
    CONSTRAINT pk_proposal PRIMARY KEY (proposal_id),
    CONSTRAINT uq_one_proposal_per_project UNIQUE (project_id, freelancer_id),   -- Rule 1
    CONSTRAINT fk_proposal_project FOREIGN KEY (project_id)
        REFERENCES project(project_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_proposal_freelancer FOREIGN KEY (freelancer_id)
        REFERENCES freelancer(freelancer_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_proposal_quote CHECK (quote > 0),
    CONSTRAINT ck_proposal_days  CHECK (delivery_days > 0),
    CONSTRAINT ck_proposal_status CHECK (status IN ('Submitted','Accepted','Rejected','Withdrawn'))
) ENGINE=InnoDB;

-- Results in (Proposal 1 : 1 Assignment, Assignment total)
-- Business rule 2 (one winner per project) is enforced by trigger.
CREATE TABLE assignment (
    assignment_id INT AUTO_INCREMENT,
    proposal_id   INT  NOT NULL,
    accepted_on   DATE NOT NULL DEFAULT (CURRENT_DATE),
    completed_on  DATE NULL,
    CONSTRAINT pk_assignment PRIMARY KEY (assignment_id),
    CONSTRAINT uq_assignment_proposal UNIQUE (proposal_id),
    CONSTRAINT fk_assignment_proposal FOREIGN KEY (proposal_id)
        REFERENCES proposal(proposal_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_assignment_dates CHECK (completed_on IS NULL OR completed_on >= accepted_on)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- PAYMENT, REVIEW
-- (assignment balance is DERIVED -> fn_assignment_balance / views)
-- ---------------------------------------------------------------------
CREATE TABLE payment (
    payment_id    INT AUTO_INCREMENT,
    assignment_id INT           NOT NULL,          -- Records (1:M, total)
    amount        DECIMAL(12,2) NOT NULL,
    recorded_on   DATE          NOT NULL DEFAULT (CURRENT_DATE),
    method        VARCHAR(20)   NOT NULL,
    status        VARCHAR(15)   NOT NULL DEFAULT 'Pending',
    fee           DECIMAL(12,2) NOT NULL DEFAULT 0,
    CONSTRAINT pk_payment PRIMARY KEY (payment_id),
    CONSTRAINT fk_payment_assignment FOREIGN KEY (assignment_id)
        REFERENCES assignment(assignment_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_payment_amount CHECK (amount > 0),
    CONSTRAINT ck_payment_fee    CHECK (fee >= 0),
    CONSTRAINT ck_payment_method CHECK (method IN ('Bank Transfer','Credit Card','Debit Card','Online Wallet')),
    CONSTRAINT ck_payment_status CHECK (status IN ('Pending','Successful','Failed','Refunded'))
) ENGINE=InnoDB;

CREATE TABLE review (
    review_id     INT AUTO_INCREMENT,
    assignment_id INT          NOT NULL,           -- Receives review (1:M, max 2)
    direction     VARCHAR(25)  NOT NULL,
    rating        TINYINT      NOT NULL,
    comment       VARCHAR(400) NULL,
    posted_on     DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT pk_review PRIMARY KEY (review_id),
    CONSTRAINT uq_review_once_per_party UNIQUE (assignment_id, direction),        -- Rule 4
    CONSTRAINT fk_review_assignment FOREIGN KEY (assignment_id)
        REFERENCES assignment(assignment_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_review_rating    CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT ck_review_direction CHECK (direction IN ('Client to Freelancer','Freelancer to Client'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- STAFF MEMBER, COMPLAINT
-- ---------------------------------------------------------------------
CREATE TABLE staff_member (
    staff_id   INT AUTO_INCREMENT,
    name       VARCHAR(100) NOT NULL,
    email      VARCHAR(100) NOT NULL,
    staff_role VARCHAR(20)  NOT NULL,
    CONSTRAINT pk_staff_member PRIMARY KEY (staff_id),
    CONSTRAINT uq_staff_email UNIQUE (email),
    CONSTRAINT ck_staff_role CHECK (staff_role IN ('Administrator','Support Agent','Manager'))
) ENGINE=InnoDB;

CREATE TABLE complaint (
    complaint_id   INT AUTO_INCREMENT,
    assignment_id  INT           NOT NULL,         -- Concerns (1:M, total)
    staff_id       INT           NULL,             -- Handles (partial: unassigned until picked up)
    raised_by_role VARCHAR(15)   NOT NULL,
    details        VARCHAR(500)  NOT NULL,
    opened_on      DATE          NOT NULL DEFAULT (CURRENT_DATE),
    status         VARCHAR(15)   NOT NULL DEFAULT 'Open',
    CONSTRAINT pk_complaint PRIMARY KEY (complaint_id),
    CONSTRAINT fk_complaint_assignment FOREIGN KEY (assignment_id)
        REFERENCES assignment(assignment_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_complaint_staff FOREIGN KEY (staff_id)
        REFERENCES staff_member(staff_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT ck_complaint_role   CHECK (raised_by_role IN ('Client','Freelancer')),
    CONSTRAINT ck_complaint_status CHECK (status IN ('Open','Under review','Resolved','Rejected'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Supporting indexes (FK columns used in joins and reports)
-- ---------------------------------------------------------------------
CREATE INDEX idx_project_client   ON project(client_id);
CREATE INDEX idx_project_service  ON project(service_id);
CREATE INDEX idx_project_status   ON project(status);
CREATE INDEX idx_proposal_freelancer ON proposal(freelancer_id);
CREATE INDEX idx_payment_assignment  ON payment(assignment_id);
CREATE INDEX idx_complaint_staff     ON complaint(staff_id);
-- =====================================================================
-- Section 3 (a): USER DEFINED FUNCTIONS
-- =====================================================================
DELIMITER $$

-- UDF 1: platform service fee (tiered): 10% <= 100k, 8% <= 500k, 5% above
CREATE FUNCTION fn_platform_fee(p_amount DECIMAL(12,2))
RETURNS DECIMAL(12,2)
DETERMINISTIC
BEGIN
    DECLARE v_rate DECIMAL(4,3);
    IF p_amount <= 100000 THEN
        SET v_rate = 0.100;
    ELSEIF p_amount <= 500000 THEN
        SET v_rate = 0.080;
    ELSE
        SET v_rate = 0.050;
    END IF;
    RETURN ROUND(p_amount * v_rate, 2);
END$$

-- UDF 2: derived attribute Balance = accepted quote - successful payments (Rule 6)
CREATE FUNCTION fn_assignment_balance(p_assignment_id INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_balance DECIMAL(12,2);
    SELECT pr.quote - COALESCE(
               (SELECT SUM(py.amount) FROM payment py
                 WHERE py.assignment_id = a.assignment_id
                   AND py.status = 'Successful'), 0)
      INTO v_balance
      FROM assignment a
      JOIN proposal pr ON pr.proposal_id = a.proposal_id
     WHERE a.assignment_id = p_assignment_id;
    RETURN v_balance;
END$$

-- UDF 3: derived attribute Avg. rating of a freelancer (Rule 7)
CREATE FUNCTION fn_freelancer_avg_rating(p_freelancer_id INT)
RETURNS DECIMAL(3,2)
READS SQL DATA
BEGIN
    DECLARE v_avg DECIMAL(3,2);
    SELECT ROUND(AVG(r.rating), 2)
      INTO v_avg
      FROM review r
      JOIN assignment a ON a.assignment_id = r.assignment_id
      JOIN proposal  pr ON pr.proposal_id  = a.proposal_id
     WHERE pr.freelancer_id = p_freelancer_id
       AND r.direction = 'Client to Freelancer';
    RETURN v_avg;                       -- NULL when the freelancer has no reviews yet
END$$

-- UDF 4: average rating a client has received from freelancers
CREATE FUNCTION fn_client_avg_rating(p_client_id INT)
RETURNS DECIMAL(3,2)
READS SQL DATA
BEGIN
    DECLARE v_avg DECIMAL(3,2);
    SELECT ROUND(AVG(r.rating), 2)
      INTO v_avg
      FROM review r
      JOIN assignment a ON a.assignment_id = r.assignment_id
      JOIN proposal  pr ON pr.proposal_id  = a.proposal_id
      JOIN project   pj ON pj.project_id   = pr.project_id
     WHERE pj.client_id = p_client_id
       AND r.direction = 'Freelancer to Client';
    RETURN v_avg;
END$$

-- =====================================================================
-- Section 3 (b): TRIGGERS
-- =====================================================================

-- ---- ISA integrity: subtype row must match client_type, and be disjoint ----
CREATE TRIGGER trg_individual_client_bi
BEFORE INSERT ON individual_client FOR EACH ROW
BEGIN
    IF (SELECT client_type FROM client WHERE client_id = NEW.client_id) <> 'Individual' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client type is not Individual';
    END IF;
END$$

CREATE TRIGGER trg_organization_client_bi
BEFORE INSERT ON organization_client FOR EACH ROW
BEGIN
    IF (SELECT client_type FROM client WHERE client_id = NEW.client_id) <> 'Organization' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client type is not Organization';
    END IF;
END$$

-- ---- Only active clients can post projects ----
CREATE TRIGGER trg_client_type_bu BEFORE UPDATE ON client FOR EACH ROW
BEGIN
    IF NEW.client_type <> OLD.client_type THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client type cannot change';
    END IF;
END$$

CREATE TRIGGER trg_individual_client_bu BEFORE UPDATE ON individual_client FOR EACH ROW
BEGIN
    IF NEW.client_id <> OLD.client_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client identity cannot change';
    END IF;
END$$

CREATE TRIGGER trg_organization_client_bu BEFORE UPDATE ON organization_client FOR EACH ROW
BEGIN
    IF NEW.client_id <> OLD.client_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client identity cannot change';
    END IF;
END$$

CREATE TRIGGER trg_project_bi
BEFORE INSERT ON project FOR EACH ROW
BEGIN
    IF (SELECT account_status FROM client WHERE client_id = NEW.client_id) <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only active clients can post projects';
    END IF;
END$$

-- ---- Proposals: project must be Open, freelancer must be Active ----
CREATE TRIGGER trg_proposal_bi
BEFORE INSERT ON proposal FOR EACH ROW
BEGIN
    IF (SELECT status FROM project WHERE project_id = NEW.project_id) <> 'Open' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Proposals can only be submitted to Open projects';
    END IF;
    IF (SELECT account_status FROM freelancer WHERE freelancer_id = NEW.freelancer_id) <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only active freelancers can submit proposals';
    END IF;
END$$

-- ---- Assignment: one winner per project (Rule 2) ----
CREATE TRIGGER trg_assignment_bi
BEFORE INSERT ON assignment FOR EACH ROW
BEGIN
    DECLARE v_project INT;
    DECLARE v_prop_status VARCHAR(15);
    DECLARE v_proj_status VARCHAR(15);

    SELECT pr.project_id, pr.status, pj.status
      INTO v_project, v_prop_status, v_proj_status
      FROM proposal pr JOIN project pj ON pj.project_id = pr.project_id
     WHERE pr.proposal_id = NEW.proposal_id;

    IF v_prop_status <> 'Submitted' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only a Submitted proposal can be accepted';
    END IF;
    IF v_proj_status <> 'Open' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Project is not Open for assignment';
    END IF;
    IF EXISTS (SELECT 1 FROM assignment a JOIN proposal p ON p.proposal_id = a.proposal_id
                WHERE p.project_id = v_project) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Project already has an assigned freelancer';
    END IF;
END$$

-- ---- Acceptance: proposal -> Accepted, rivals -> Rejected, project -> In progress (Rule 3) ----
CREATE TRIGGER trg_assignment_ai
AFTER INSERT ON assignment FOR EACH ROW
BEGIN
    DECLARE v_project INT;
    SELECT project_id INTO v_project FROM proposal WHERE proposal_id = NEW.proposal_id;

    UPDATE proposal SET status = 'Accepted' WHERE proposal_id = NEW.proposal_id;
    UPDATE proposal SET status = 'Rejected'
     WHERE project_id = v_project AND proposal_id <> NEW.proposal_id AND status = 'Submitted';
    UPDATE project SET status = 'In progress' WHERE project_id = v_project;
END$$

-- ---- Completion: project -> Completed when completed_on is set ----
CREATE TRIGGER trg_assignment_au
AFTER UPDATE ON assignment FOR EACH ROW
BEGIN
    IF OLD.completed_on IS NULL AND NEW.completed_on IS NOT NULL THEN
        UPDATE project SET status = 'Completed'
         WHERE project_id = (SELECT project_id FROM proposal WHERE proposal_id = NEW.proposal_id);
    END IF;
END$$

-- ---- Payment: auto-calculate fee, block over-payment (Rule 6) ----
CREATE TRIGGER trg_payment_bi
BEFORE INSERT ON payment FOR EACH ROW
BEGIN
    IF NEW.status = 'Successful' AND NEW.amount > fn_assignment_balance(NEW.assignment_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment exceeds the outstanding balance';
    END IF;
    IF NEW.status = 'Failed' THEN
        SET NEW.fee = 0;
    ELSE
        SET NEW.fee = fn_platform_fee(NEW.amount);
    END IF;
END$$

CREATE TRIGGER trg_payment_bu
BEFORE UPDATE ON payment FOR EACH ROW
BEGIN
    IF NEW.assignment_id <> OLD.assignment_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment assignment cannot change';
    END IF;
    IF NEW.status = 'Successful' AND NEW.amount >
       fn_assignment_balance(NEW.assignment_id) + IF(OLD.status = 'Successful', OLD.amount, 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment exceeds the outstanding balance';
    END IF;
    IF NEW.status = 'Failed' THEN
        SET NEW.fee = 0;
    ELSEIF NEW.amount <> OLD.amount OR NEW.status <> OLD.status THEN
        SET NEW.fee = fn_platform_fee(NEW.amount);
    ELSE
        SET NEW.fee = OLD.fee;
    END IF;
END$$

-- ---- Review: only after completion (Rule 4) ----
CREATE TRIGGER trg_review_bi
BEFORE INSERT ON review FOR EACH ROW
BEGIN
    DECLARE v_completed DATE;
    SELECT completed_on INTO v_completed FROM assignment WHERE assignment_id = NEW.assignment_id;
    IF v_completed IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reviews are allowed only after the assignment is completed';
    END IF;
    IF NEW.posted_on < v_completed THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Review cannot be dated before completion';
    END IF;
END$$

-- ---- Complaint: only administrators may handle (Rule 5) ----
CREATE TRIGGER trg_complaint_bi
BEFORE INSERT ON complaint FOR EACH ROW
BEGIN
    IF NEW.staff_id IS NOT NULL AND
       (SELECT staff_role FROM staff_member WHERE staff_id = NEW.staff_id) <> 'Administrator' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an Administrator may handle a complaint';
    END IF;
END$$

CREATE TRIGGER trg_complaint_bu
BEFORE UPDATE ON complaint FOR EACH ROW
BEGIN
    IF NEW.staff_id IS NOT NULL AND
       (SELECT staff_role FROM staff_member WHERE staff_id = NEW.staff_id) <> 'Administrator' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an Administrator may handle a complaint';
    END IF;
END$$

DELIMITER ;
-- =====================================================================
-- Section 2 (c): SAMPLE DATA (DML)  - every table has >= 10 records
-- =====================================================================

-- Staff -----------------------------------------------------------------
INSERT INTO staff_member (name, email, staff_role) VALUES
('Nadeesha Perera',      'nadeesha.p@aifreelance.lk',  'Administrator'),
('Kasun Fernando',       'kasun.f@aifreelance.lk',     'Administrator'),
('Ishara Jayasuriya',    'ishara.j@aifreelance.lk',    'Administrator'),
('Tharindu Silva',       'tharindu.s@aifreelance.lk',  'Administrator'),
('Sachini Weerasinghe',  'sachini.w@aifreelance.lk',   'Support Agent'),
('Dilshan Rajapaksa',    'dilshan.r@aifreelance.lk',   'Support Agent'),
('Amaya Gunawardena',    'amaya.g@aifreelance.lk',     'Support Agent'),
('Ruwan Bandara',        'ruwan.b@aifreelance.lk',     'Support Agent'),
('Menaka Senanayake',    'menaka.s@aifreelance.lk',    'Manager'),
('Chathura Wickramasinghe','chathura.w@aifreelance.lk','Manager');

-- AI services -----------------------------------------------------------
INSERT INTO ai_service (service_name, description) VALUES
('Machine Learning Model Development', 'Design, training and evaluation of predictive ML models'),
('Deep Learning Solutions',            'Neural network based solutions for complex pattern problems'),
('Natural Language Processing',        'Text classification, sentiment analysis, summarisation and translation'),
('Computer Vision',                    'Image and video analysis, detection and classification'),
('Generative AI Applications',         'LLM-powered content generation, prompt engineering and RAG systems'),
('Data Analytics & Visualization',     'Data cleaning, dashboards, forecasting and business insight reports'),
('AI Chatbot Development',             'Conversational assistants for support, sales and booking'),
('Recommendation Systems',             'Personalised product, content and service recommenders'),
('MLOps & Model Deployment',           'Containerisation, CI/CD, monitoring and cloud deployment of models'),
('AI Consulting & Training',           'AI strategy advice, workshops and staff training');

-- AI skills -------------------------------------------------------------
INSERT INTO ai_skill (skill_name) VALUES
('Python'),('TensorFlow'),('PyTorch'),('Scikit-learn'),('Hugging Face Transformers'),
('OpenCV'),('Prompt Engineering'),('LLM Fine-tuning'),('SQL'),('Power BI'),
('Pandas & NumPy'),('Docker'),('FastAPI'),('Time-Series Forecasting'),('Cloud ML Platforms');

-- Clients (1-10 individual, 11-20 organization) ---------------------------
INSERT INTO client (email, phone, joined_on, account_status, client_type) VALUES
('anjana.ratnayake@gmail.com',  '+94711000101', '2025-11-02', 'Active',    'Individual'),
('roshan.mendis@gmail.com',     '+94711000102', '2025-11-15', 'Active',    'Individual'),
('dulani.samara@gmail.com',     '+94711000103', '2025-12-01', 'Active',    'Individual'),
('nuwan.pathirana@outlook.com', '+94711000104', '2025-12-10', 'Active',    'Individual'),
('shehani.liyanage@gmail.com',  '+94711000105', '2026-01-05', 'Active',    'Individual'),
('gayan.ekanayake@yahoo.com',   '+94711000106', '2026-01-18', 'Active',    'Individual'),
('janaka.kulatunga@gmail.com',  '+94711000107', '2026-02-09', 'Active',    'Individual'),
('madhavi.amara@gmail.com',     '+94711000108', '2026-02-20', 'Active',    'Individual'),
('isuru.dissanayake@gmail.com', '+94711000109', '2026-03-03', 'Suspended', 'Individual'),
('thilini.hetti@outlook.com',   '+94711000110', '2026-03-22', 'Active',    'Individual'),
('ranjan@lankatea-exports.lk',  '+94112000111', '2025-10-12', 'Active',    'Organization'),
('info@colombomedimaging.lk',   '+94112000112', '2025-10-20', 'Active',    'Organization'),
('kumari@ceylonagritech.lk',    '+94112000113', '2025-11-05', 'Active',    'Organization'),
('prasad@serendibretail.lk',    '+94112000114', '2025-11-28', 'Active',    'Organization'),
('nadun@islandpay.lk',          '+94112000115', '2025-12-14', 'Active',    'Organization'),
('hasini@pearllogistics.lk',    '+94112000116', '2026-01-09', 'Active',    'Organization'),
('amal@ruhunaedutrust.lk',      '+94112000117', '2026-01-25', 'Active',    'Organization'),
('sampath@bluewavetelecom.lk',  '+94112000118', '2026-02-14', 'Active',    'Organization'),
('ishani@galleheritage.lk',     '+94112000119', '2026-04-02', 'Active',    'Organization'),
('lahiru@kandysmartcity.lk',    '+94112000120', '2026-05-11', 'Active',    'Organization');

INSERT INTO individual_client (client_id, full_name) VALUES
(1,'Anjana Ratnayake'),(2,'Roshan Mendis'),(3,'Dulani Samarasinghe'),(4,'Nuwan Pathirana'),
(5,'Shehani Liyanage'),(6,'Gayan Ekanayake'),(7,'Janaka Kulatunga'),(8,'Madhavi Amarasekara'),
(9,'Isuru Dissanayake'),(10,'Thilini Hettiarachchi');

INSERT INTO organization_client (client_id, registered_name, contact_name) VALUES
(11,'LankaTea Exports (Pvt) Ltd',      'Ranjan Wickrama'),
(12,'Colombo Medical Imaging Centre',  'Dr. Sanjeewa Perera'),
(13,'Ceylon AgriTech Solutions',       'Kumari Jayasena'),
(14,'Serendib Retail Group',           'Prasad Gunasekara'),
(15,'IslandPay Fintech (Pvt) Ltd',     'Nadun Cooray'),
(16,'Pearl Logistics Lanka',           'Hasini Moragoda'),
(17,'Ruhuna Education Trust',          'Prof. Amal Siriwardena'),
(18,'BlueWave Telecom Lanka',          'Sampath Ranasinghe'),
(19,'Galle Heritage Tours',            'Ishani Dabare'),
(20,'Kandy Smart City Initiative',     'Lahiru Abeywickrama');

-- Freelancers -----------------------------------------------------------
INSERT INTO freelancer (display_name, email, phone, bio, account_status) VALUES
('ayesh_ml',        'ayesh.madushan@gmail.com',   '+94772000201', 'Data scientist with 5 years in credit risk and forecasting models.', 'Active'),
('nimali_nlp',      'nimali.perera@gmail.com',    '+94772000202', 'NLP researcher focused on Sinhala and Tamil language models.',        'Active'),
('sandun_genai',    'sandun.rath@gmail.com',      '+94772000203', 'LLM engineer building RAG systems and fine-tuned assistants.',        'Active'),
('hiruni_recsys',   'hiruni.jaya@outlook.com',    '+94772000204', 'Recommender systems specialist for retail and e-commerce.',           'Active'),
('kavindu_vision',  'kavindu.wije@gmail.com',     '+94772000205', 'Computer vision developer working on agriculture use cases.',         'Active'),
('tharushi_cv',     'tharushi.dias@gmail.com',    '+94772000206', 'Deep learning engineer specialised in medical imaging.',              'Active'),
('lakshan_bots',    'lakshan.gamage@gmail.com',   '+94772000207', 'Conversational AI developer for telecom and banking.',                'Active'),
('dinithi_consult', 'dinithi.fonseka@gmail.com',  '+94772000208', 'AI consultant and trainer with 7 years of industry experience.',      'Active'),
('pasindu_mlops',   'pasindu.herath@gmail.com',   '+94772000209', 'MLOps engineer: Docker, Kubernetes and cloud deployment.',            'Active'),
('oshadi_bi',       'oshadi.karuna@outlook.com',  '+94772000210', 'BI analyst creating Power BI dashboards and forecasts.',              'Active'),
('mihiran_junior',  'mihiran.desilva@gmail.com',  '+94772000211', 'Junior ML developer (profile under review).',                         'Suspended'),
('chamodi_data',    'chamodi.abey@gmail.com',     '+94772000212', 'Data engineer and analyst, strong in Pandas and time series.',        'Active');

-- Has skill (Freelancer x Skill) -------------------------------------------
INSERT INTO freelancer_skill (freelancer_id, skill_id, proficiency_level) VALUES
(1,1,'Expert'),(1,4,'Expert'),(1,11,'Advanced'),(1,9,'Advanced'),(1,14,'Advanced'),
(2,1,'Expert'),(2,5,'Expert'),(2,3,'Advanced'),(2,8,'Advanced'),
(3,1,'Advanced'),(3,7,'Expert'),(3,8,'Expert'),(3,13,'Intermediate'),(3,5,'Advanced'),
(4,1,'Advanced'),(4,4,'Advanced'),(4,11,'Advanced'),(4,9,'Intermediate'),
(5,1,'Intermediate'),(5,6,'Advanced'),(5,2,'Advanced'),
(6,1,'Advanced'),(6,6,'Expert'),(6,3,'Expert'),(6,2,'Advanced'),
(7,1,'Advanced'),(7,13,'Advanced'),(7,5,'Intermediate'),(7,7,'Advanced'),
(8,1,'Intermediate'),(8,15,'Advanced'),(8,7,'Intermediate'),
(9,12,'Expert'),(9,15,'Advanced'),(9,13,'Advanced'),(9,1,'Advanced'),
(10,10,'Expert'),(10,9,'Expert'),(10,11,'Advanced'),(10,1,'Intermediate'),
(11,1,'Beginner'),(11,2,'Intermediate'),
(12,1,'Advanced'),(12,11,'Advanced'),(12,5,'Intermediate'),(12,14,'Intermediate');

-- Offers (Freelancer x Service) base_rate in LKR per hour --------------------
INSERT INTO freelancer_service (freelancer_id, service_id, base_rate, experience_yrs) VALUES
(1,1,6500,5),(1,6,5500,4),
(2,3,7000,4),(2,5,7500,3),(2,2,7200,3),
(3,5,7800,3),(3,7,6000,3),(3,3,6800,2),
(4,8,6200,4),(4,1,5800,3),(4,6,5000,3),
(5,4,6400,3),(5,2,6600,2),
(6,4,8000,5),(6,2,8200,5),
(7,7,6100,3),(7,5,6900,2),
(8,10,9000,7),(8,9,7000,4),
(9,9,7500,4),(9,7,5800,2),
(10,6,5200,5),
(11,1,4000,1),
(12,3,5500,2),(12,1,5000,2),(12,6,4800,2);

-- Projects (all start Open, except Draft/Cancelled; triggers move the rest) ---
INSERT INTO project (client_id, service_id, title, brief, budget, published_on, deadline, status) VALUES
(11,5,'Tea Quality Report Generator using LLMs','Generate grading and quality summary reports from tea-tasting notes.',450000,'2026-01-10','2026-04-10','Open'),
(12,4,'Chest X-ray Abnormality Detection','Detect common abnormalities in chest X-rays to support radiologists.',900000,'2026-02-01','2026-07-30','Open'),
(14,8,'Retail Product Recommendation Engine','Personalised product recommendations for online and in-store customers.',600000,'2026-02-15','2026-06-15','Open'),
(15,1,'Credit Default Prediction Model','Predict loan default risk for small-business borrowers.',750000,'2026-03-01','2026-07-01','Open'),
(1,6,'Sales Dashboard and Forecast','Interactive sales dashboard with a 6-month forecast.',120000,'2026-03-10','2026-05-10','Open'),
(16,9,'Deploy Route Optimisation Model','Containerise and deploy a delivery route optimisation model.',350000,'2026-08-01','2026-12-20','Open'),
(13,4,'Crop Disease Detection from Leaf Images','Mobile-ready model that identifies crop diseases from leaf photos.',500000,'2026-08-20','2027-01-31','Open'),
(18,7,'Telecom Customer Support Chatbot','Chatbot handling billing and package queries with agent escalation.',800000,'2026-09-05','2027-02-28','Open'),
(3,3,'Sinhala Sentiment Analysis','Sentiment classifier for Sinhala social media comments.',180000,'2026-04-05','2026-07-05','Open'),
(17,10,'AI Curriculum Workshop Series','Workshop series introducing AI concepts to university staff.',250000,'2026-05-01','2026-08-01','Open'),
(20,2,'Traffic Flow Prediction Network','Deep learning model predicting urban traffic flow from sensor data.',1100000,'2026-11-10','2027-03-31','Open'),
(5,5,'Marketing Copy Generation Prompt Library','Reusable prompt library for brand-consistent marketing copy.',90000,'2026-11-20','2027-01-20','Open'),
(19,7,'Tour Booking Assistant Chatbot','Assistant to answer tour questions and take booking requests.',300000,'2026-12-01','2027-02-15','Draft'),
(7,1,'House Price Estimator','Regression model estimating residential property prices.',140000,'2026-03-20','2026-06-20','Cancelled');

-- Requires (Project x Skill) ------------------------------------------------
INSERT INTO project_skill (project_id, skill_id) VALUES
(1,1),(1,7),(1,8),
(2,1),(2,3),(2,6),
(3,1),(3,4),(3,11),
(4,4),(4,9),(4,11),
(5,9),(5,10),(5,11),
(6,12),(6,13),(6,15),
(7,1),(7,2),(7,6),
(8,1),(8,5),(8,7),(8,13),
(9,1),(9,3),(9,5),
(10,7),(10,15),
(11,2),(11,3),(11,14),
(12,7),
(13,7),(13,13),
(14,1),(14,4);

-- Specifies (weak entity Requirement) ----------------------------------------
INSERT INTO requirement (project_id, item_no, description) VALUES
(1,1,'Reports must follow the company grading template'),
(1,2,'Provide a REST API for the ERP system'),
(2,1,'Sensitivity of at least 90% on the validation set'),
(2,2,'Provide heat-map explanations for each prediction'),
(2,3,'Comply with the hospital data-privacy policy'),
(3,1,'Recommendations must refresh daily'),
(3,2,'Report offline accuracy metrics (precision@10)'),
(4,1,'Provide explainable risk scores for each applicant'),
(4,2,'Deliver model documentation and validation report'),
(5,1,'Dashboard must refresh from the SQL database nightly'),
(5,2,'Include a 6-month forecast with confidence band'),
(6,1,'Deployment on Kubernetes with automated rollback'),
(6,2,'Expose monitoring metrics through a dashboard'),
(7,1,'Model must run on mid-range Android phones'),
(7,2,'Cover at least five common crop diseases'),
(8,1,'Support Sinhala and English conversations'),
(8,2,'Escalate to a human agent when confidence is low'),
(8,3,'Integrate with the billing REST API'),
(9,1,'Handle code-mixed Sinhala-English text'),
(9,2,'Minimum F1 score of 0.80 on the test set'),
(10,1,'Four sessions of three hours each'),
(10,2,'Provide hands-on labs and a participant handbook'),
(11,1,'Predict traffic flow 30 minutes ahead'),
(11,2,'Ingest live sensor feeds through an API'),
(12,1,'Deliver at least 50 reusable prompts'),
(12,2,'Provide an evaluation rubric for tone consistency'),
(13,1,'Answer tour FAQs in English and Sinhala'),
(14,1,'Use the supplied property dataset');

-- Proposals (Receives / Submits) ------------------------------------------------
INSERT INTO proposal (project_id, freelancer_id, quote, delivery_days, approach, submitted_on) VALUES
(1,3,420000,75,'Fine-tune an open LLM on tea quality reports and expose a report-generation API.','2026-01-12'),
(1,5,470000,90,'Template-based text generation with a rule engine and a light summarisation model.','2026-01-13'),
(2,6,880000,120,'Train a ResNet/DenseNet ensemble on public chest X-ray datasets with Grad-CAM explanations.','2026-02-03'),
(2,2,950000,140,'Transfer learning with vision transformers and a radiologist feedback loop.','2026-02-04'),
(2,9,820000,130,'Containerised CNN pipeline with a DICOM ingestion service.','2026-02-05'),
(3,4,580000,90,'Hybrid collaborative and content-based recommender with offline evaluation.','2026-02-17'),
(3,7,640000,100,'Neural collaborative filtering served through FastAPI.','2026-02-18'),
(4,1,720000,95,'Gradient boosting scorecard with SHAP explanations and fairness checks.','2026-03-02'),
(4,8,690000,110,'Cloud AutoML pipeline with governance documentation.','2026-03-04'),
(5,10,115000,40,'Power BI dashboard on the SQL warehouse with a seasonal sales forecast.','2026-03-11'),
(5,4,130000,45,'Python forecasting notebook plus a Streamlit dashboard.','2026-03-12'),
(6,9,340000,100,'Dockerise the solver and deploy on Kubernetes with CI/CD and monitoring.','2026-08-03'),
(6,12,360000,110,'Flask wrapper with batch scheduling on cloud virtual machines.','2026-08-05'),
(7,5,480000,120,'YOLO-based leaf disease detector exported to a mobile-friendly format.','2026-08-22'),
(7,6,540000,110,'Fine-tuned EfficientNet classifier with field-image augmentation.','2026-08-24'),
(8,7,780000,150,'RAG chatbot over the telecom knowledge base with human-agent escalation.','2026-09-06'),
(8,3,820000,140,'Fine-tuned conversational LLM with guardrails and analytics.','2026-09-07'),
(8,1,760000,160,'Intent-classification bot with a rule-based dialogue manager.','2026-09-09'),
(9,2,170000,60,'Fine-tune a multilingual transformer on a Sinhala sentiment corpus.','2026-04-06'),
(9,12,150000,70,'TF-IDF and SVM baseline extended with a Sinhala lexicon.','2026-04-08'),
(10,8,240000,60,'Four-module workshop series with hands-on labs and assessments.','2026-05-02'),
(10,10,260000,75,'Data-focused AI literacy workshops for staff and students.','2026-05-03'),
(11,1,1150000,150,'Spatio-temporal LSTM on sensor data with a live dashboard.','2026-11-12'),
(11,2,1200000,160,'Graph neural network traffic forecaster.','2026-11-14'),
(11,6,1100000,140,'Temporal convolution network with camera-feed integration.','2026-11-15'),
(11,9,1050000,150,'Edge-deployed forecasting service with an MLOps pipeline.','2026-11-18'),
(12,3,90000,20,'Curated prompt library with an evaluation rubric for brand tone.','2026-11-21'),
(12,5,95000,25,'Prompt templates plus an A/B testing sheet.','2026-11-22'),
(12,8,100000,30,'Prompt library with a handover workshop.','2026-11-25');

-- A freelancer withdraws one proposal on a still-open project
UPDATE proposal SET status = 'Withdrawn' WHERE proposal_id = 24;

-- Assignments (triggers set proposal/project statuses) --------------------------
INSERT INTO assignment (proposal_id, accepted_on) VALUES
(1,'2026-01-20'),(3,'2026-02-12'),(6,'2026-02-25'),(8,'2026-03-10'),(10,'2026-03-15'),
(12,'2026-08-10'),(14,'2026-09-01'),(16,'2026-09-15'),(19,'2026-04-12'),(21,'2026-05-08');

-- Completed work (trigger moves project to Completed)
UPDATE assignment
   SET completed_on = CASE assignment_id
        WHEN 1 THEN '2026-03-28' WHEN 2 THEN '2026-06-20' WHEN 3 THEN '2026-05-30'
        WHEN 4 THEN '2026-06-15' WHEN 5 THEN '2026-05-02' WHEN 9 THEN '2026-06-25'
        WHEN 10 THEN '2026-07-20' END
 WHERE assignment_id IN (1,2,3,4,5,9,10);

-- Payments (fee is calculated by trigger via fn_platform_fee) --------------------
INSERT INTO payment (assignment_id, amount, recorded_on, method, status) VALUES
(1,210000,'2026-01-22','Bank Transfer','Successful'),
(1,210000,'2026-03-30','Bank Transfer','Successful'),
(2,300000,'2026-02-14','Bank Transfer','Successful'),
(2,300000,'2026-04-15','Bank Transfer','Successful'),
(2,280000,'2026-06-22','Bank Transfer','Successful'),
(3,290000,'2026-02-27','Credit Card','Successful'),
(3,290000,'2026-06-01','Credit Card','Successful'),
(4,360000,'2026-03-12','Bank Transfer','Successful'),
(4,360000,'2026-06-17','Bank Transfer','Successful'),
(5,115000,'2026-04-30','Credit Card','Failed'),
(5,115000,'2026-05-03','Online Wallet','Successful'),
(6,100000,'2026-08-12','Bank Transfer','Successful'),
(6,70000,'2026-10-05','Bank Transfer','Successful'),
(6,100000,'2026-11-20','Bank Transfer','Pending'),
(7,150000,'2026-09-03','Debit Card','Successful'),
(8,250000,'2026-09-17','Bank Transfer','Successful'),
(8,200000,'2026-11-10','Bank Transfer','Successful'),
(9,85000,'2026-04-14','Online Wallet','Successful'),
(9,85000,'2026-06-27','Online Wallet','Successful'),
(10,120000,'2026-05-10','Bank Transfer','Successful'),
(10,120000,'2026-07-22','Bank Transfer','Successful');

-- Reviews (Receives review) -------------------------------------------------------
INSERT INTO review (assignment_id, direction, rating, comment, posted_on) VALUES
(1,'Client to Freelancer',5,'Excellent LLM pipeline, reports match our grading template.','2026-03-30'),
(1,'Freelancer to Client',5,'Clear requirements and prompt payments.','2026-03-31'),
(2,'Client to Freelancer',5,'Outstanding detection accuracy and clear documentation.','2026-06-22'),
(2,'Freelancer to Client',4,'Good collaboration, data access took a little time.','2026-06-23'),
(3,'Client to Freelancer',4,'Recommendations improved conversion; minor delay at start.','2026-06-01'),
(3,'Freelancer to Client',5,'Very responsive client with clear feedback.','2026-06-02'),
(4,'Client to Freelancer',5,'Accurate and explainable scoring model.','2026-06-16'),
(4,'Freelancer to Client',4,'Professional, though final sign-off was slow.','2026-06-18'),
(5,'Client to Freelancer',4,'Dashboard is clear; forecast could include more scenarios.','2026-05-03'),
(5,'Freelancer to Client',3,'Initial payment attempt failed and caused a delay.','2026-05-04'),
(9,'Client to Freelancer',5,'Great handling of code-mixed Sinhala text.','2026-06-26'),
(10,'Client to Freelancer',4,'Engaging workshops with useful labs.','2026-07-21'),
(10,'Freelancer to Client',5,'Well organised client and great audience.','2026-07-22');

-- Complaints (Concerns / Handles) ----------------------------------------------------
INSERT INTO complaint (assignment_id, staff_id, raised_by_role, details, opened_on, status) VALUES
(5,1,'Freelancer','First payment attempt failed and was not retried.','2026-05-01','Resolved'),
(6,NULL,'Client','Milestone 2 deliverable is behind schedule.','2026-10-12','Open'),
(2,2,'Client','Reported model accuracy was lower than agreed on site data.','2026-06-25','Resolved'),
(8,3,'Freelancer','Requirements changed after approval without a revised quote.','2026-10-20','Under review'),
(7,4,'Client','Freelancer unresponsive for one week.','2026-10-02','Under review'),
(4,1,'Freelancer','Final payment delayed beyond agreed date.','2026-06-18','Resolved'),
(3,2,'Client','Technical documentation incomplete at hand-over.','2026-06-03','Rejected'),
(10,4,'Freelancer','Client requested additional workshops without extra pay.','2026-07-15','Resolved'),
(9,NULL,'Client','Cannot access the source code repository.','2026-06-26','Open'),
(1,3,'Client','First milestone delivered late.','2026-02-20','Resolved');
-- =====================================================================
-- Section 3 (c): VIEWS
-- =====================================================================

-- View 1: Freelancer project summary
CREATE VIEW vw_freelancer_project_summary AS
SELECT f.freelancer_id,
       f.display_name,
       COUNT(DISTINCT pr.proposal_id)                                         AS proposals_submitted,
       COUNT(DISTINCT CASE WHEN pr.status = 'Accepted' THEN pr.proposal_id END) AS proposals_won,
       COUNT(DISTINCT CASE WHEN a.completed_on IS NOT NULL THEN a.assignment_id END) AS projects_completed,
       COALESCE((
            SELECT SUM(py.amount - py.fee)
              FROM payment py
              JOIN assignment a2 ON a2.assignment_id = py.assignment_id
              JOIN proposal  p2  ON p2.proposal_id   = a2.proposal_id
             WHERE p2.freelancer_id = f.freelancer_id AND py.status = 'Successful'), 0) AS net_earnings_lkr,
       fn_freelancer_avg_rating(f.freelancer_id)                              AS avg_rating
FROM freelancer f
LEFT JOIN proposal   pr ON pr.freelancer_id = f.freelancer_id
LEFT JOIN assignment a  ON a.proposal_id    = pr.proposal_id
GROUP BY f.freelancer_id, f.display_name;

-- View 2: Client project summary (works for both ISA subtypes)
CREATE VIEW vw_client_project_summary AS
SELECT c.client_id,
       c.client_type,
       COALESCE(ic.full_name, oc.registered_name)                  AS client_name,
       COUNT(p.project_id)                                         AS projects_posted,
       COALESCE(SUM(p.status = 'Open'),0)                                    AS open_projects,
       COALESCE(SUM(p.status = 'In progress'),0)                             AS in_progress_projects,
       COALESCE(SUM(p.status = 'Completed'),0)                               AS completed_projects,
       COALESCE(SUM(p.budget), 0)                                  AS total_budget_lkr,
       fn_client_avg_rating(c.client_id)                           AS avg_rating
FROM client c
LEFT JOIN individual_client   ic ON ic.client_id = c.client_id
LEFT JOIN organization_client oc ON oc.client_id = c.client_id
LEFT JOIN project p              ON p.client_id  = c.client_id
GROUP BY c.client_id, c.client_type, ic.full_name, oc.registered_name;

-- View 3: Project payment summary (one row per assignment)
CREATE VIEW vw_project_payment_summary AS
SELECT a.assignment_id,
       pj.project_id,
       pj.title,
       COALESCE(ic.full_name, oc.registered_name)          AS client_name,
       f.display_name                                      AS freelancer,
       pr.quote                                            AS agreed_quote_lkr,
       COALESCE(SUM(CASE WHEN py.status = 'Successful' THEN py.amount END), 0) AS paid_lkr,
       fn_assignment_balance(a.assignment_id)              AS balance_lkr,
       COALESCE(SUM(CASE WHEN py.status = 'Successful' THEN py.fee END), 0)    AS platform_fee_lkr,
       SUM(py.status = 'Pending')                          AS pending_payments,
       pj.status                                           AS project_status
FROM assignment a
JOIN proposal pr   ON pr.proposal_id = a.proposal_id
JOIN project  pj   ON pj.project_id  = pr.project_id
JOIN freelancer f  ON f.freelancer_id = pr.freelancer_id
LEFT JOIN individual_client   ic ON ic.client_id = pj.client_id
LEFT JOIN organization_client oc ON oc.client_id = pj.client_id
LEFT JOIN payment py ON py.assignment_id = a.assignment_id
GROUP BY a.assignment_id, pj.project_id, pj.title, ic.full_name, oc.registered_name,
         f.display_name, pr.quote, pj.status;

-- View 4: AI service / project report (for managers)
CREATE VIEW vw_service_report AS
SELECT s.service_id,
       s.service_name,
       COUNT(DISTINCT p.project_id)                         AS projects_posted,
       COUNT(DISTINCT CASE WHEN p.status = 'Completed' THEN p.project_id END) AS projects_completed,
       ROUND(AVG(p.budget), 2)                              AS avg_budget_lkr,
       COUNT(DISTINCT fs.freelancer_id)                     AS freelancers_offering,
       COALESCE(SUM(py.amount), 0)                          AS revenue_lkr
FROM ai_service s
LEFT JOIN project p              ON p.service_id = s.service_id
LEFT JOIN freelancer_service fs  ON fs.service_id = s.service_id
LEFT JOIN proposal pr            ON pr.project_id = p.project_id AND pr.status = 'Accepted'
LEFT JOIN assignment a           ON a.proposal_id = pr.proposal_id
LEFT JOIN payment py             ON py.assignment_id = a.assignment_id AND py.status = 'Successful'
GROUP BY s.service_id, s.service_name;

-- View 5: Open projects with required skills and proposal count (freelancer browse page)
CREATE VIEW vw_open_projects AS
SELECT p.project_id, p.title, sv.service_name, p.budget, p.deadline,
       (SELECT GROUP_CONCAT(k.skill_name ORDER BY k.skill_name SEPARATOR ', ')
          FROM project_skill ps JOIN ai_skill k ON k.skill_id = ps.skill_id
         WHERE ps.project_id = p.project_id)                AS required_skills,
       (SELECT COUNT(*) FROM proposal x
         WHERE x.project_id = p.project_id AND x.status = 'Submitted') AS active_proposals
FROM project p
JOIN ai_service sv ON sv.service_id = p.service_id
WHERE p.status = 'Open';

-- View 6: Monthly platform revenue (fees on successful payments)
CREATE VIEW vw_monthly_revenue AS
SELECT DATE_FORMAT(recorded_on, '%Y-%m') AS revenue_month,
       COUNT(*)                          AS successful_payments,
       SUM(amount)                       AS gross_payments_lkr,
       SUM(fee)                          AS platform_revenue_lkr
FROM payment
WHERE status = 'Successful'
GROUP BY DATE_FORMAT(recorded_on, '%Y-%m');

-- =====================================================================
-- Section 3 (d): STORED PROCEDURES
-- =====================================================================
DELIMITER $$

-- SP 1: register a client (supertype + the correct subtype, atomically)
CREATE PROCEDURE sp_register_client(
    IN  p_type    VARCHAR(15),
    IN  p_email   VARCHAR(100),
    IN  p_phone   VARCHAR(20),
    IN  p_name    VARCHAR(120),     -- full name OR registered organisation name
    IN  p_contact VARCHAR(100),     -- contact person (organisations only)
    OUT p_client_id INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN ROLLBACK; RESIGNAL; END;

    IF p_type NOT IN ('Individual','Organization') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Client type must be Individual or Organization';
    END IF;

    START TRANSACTION;
    INSERT INTO client (email, phone, client_type) VALUES (p_email, p_phone, p_type);
    SET p_client_id = LAST_INSERT_ID();

    IF p_type = 'Individual' THEN
        INSERT INTO individual_client (client_id, full_name) VALUES (p_client_id, p_name);
    ELSE
        INSERT INTO organization_client (client_id, registered_name, contact_name)
        VALUES (p_client_id, p_name, COALESCE(p_contact, p_name));
    END IF;
    COMMIT;
END$$

-- SP 2: register/publish a project with its skills and requirements (Rule 8)
--   p_skill_ids     comma-separated skill IDs,        e.g. '1,7,8'
--   p_requirements  pipe-separated requirement texts, e.g. 'Provide REST API|Deliver documentation'
--   (plain string parsing, so it works on older MySQL/MariaDB without JSON_TABLE)
CREATE PROCEDURE sp_register_project(
    IN  p_client_id  INT,
    IN  p_service_id INT,
    IN  p_title      VARCHAR(120),
    IN  p_brief      VARCHAR(1000),
    IN  p_budget     DECIMAL(12,2),
    IN  p_deadline   DATE,
    IN  p_skill_ids  VARCHAR(255),
    IN  p_requirements TEXT,
    OUT p_project_id INT)
BEGIN
    DECLARE v_rest  TEXT;
    DECLARE v_item  VARCHAR(300);
    DECLARE v_pos   INT;
    DECLARE v_skills INT DEFAULT 0;
    DECLARE v_reqs   INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN ROLLBACK; RESIGNAL; END;

    IF p_skill_ids IS NULL OR TRIM(p_skill_ids) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A project needs at least one required skill';
    END IF;
    IF p_requirements IS NULL OR TRIM(p_requirements) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A project needs at least one written requirement';
    END IF;

    START TRANSACTION;
    INSERT INTO project (client_id, service_id, title, brief, budget, published_on, deadline, status)
    VALUES (p_client_id, p_service_id, p_title, p_brief, p_budget, CURRENT_DATE, p_deadline, 'Open');
    SET p_project_id = LAST_INSERT_ID();

    -- skills
    SET v_rest = CONCAT(p_skill_ids, ',');
    WHILE LENGTH(v_rest) > 0 DO
        SET v_pos  = LOCATE(',', v_rest);
        SET v_item = TRIM(SUBSTRING(v_rest, 1, v_pos - 1));
        SET v_rest = SUBSTRING(v_rest, v_pos + 1);
        IF v_item <> '' AND NOT EXISTS (SELECT 1 FROM project_skill
                                         WHERE project_id = p_project_id
                                           AND skill_id = CAST(v_item AS UNSIGNED)) THEN
            INSERT INTO project_skill (project_id, skill_id)
            VALUES (p_project_id, CAST(v_item AS UNSIGNED));
            SET v_skills = v_skills + 1;
        END IF;
    END WHILE;

    -- requirements
    SET v_rest = CONCAT(p_requirements, '|');
    WHILE LENGTH(v_rest) > 0 DO
        SET v_pos  = LOCATE('|', v_rest);
        SET v_item = TRIM(SUBSTRING(v_rest, 1, v_pos - 1));
        SET v_rest = SUBSTRING(v_rest, v_pos + 1);
        IF v_item <> '' THEN
            SET v_reqs = v_reqs + 1;
            INSERT INTO requirement (project_id, item_no, description)
            VALUES (p_project_id, v_reqs, v_item);
        END IF;
    END WHILE;

    IF v_skills < 1 OR v_reqs < 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A project needs at least one skill and one requirement';
    END IF;
    COMMIT;
END$$

-- SP 3: freelancer submits a proposal
CREATE PROCEDURE sp_submit_proposal(
    IN  p_project_id    INT,
    IN  p_freelancer_id INT,
    IN  p_quote         DECIMAL(12,2),
    IN  p_delivery_days SMALLINT UNSIGNED,
    IN  p_approach      VARCHAR(600),
    OUT p_proposal_id   INT)
BEGIN
    DECLARE v_status VARCHAR(15);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT status INTO v_status FROM project WHERE project_id = p_project_id FOR UPDATE;
    IF v_status IS NULL OR v_status <> 'Open' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Project is not open';
    END IF;
    INSERT INTO proposal (project_id, freelancer_id, quote, delivery_days, approach, submitted_on)
    VALUES (p_project_id, p_freelancer_id, p_quote, p_delivery_days, p_approach, CURRENT_DATE);
    SET p_proposal_id = LAST_INSERT_ID();
    COMMIT;
END$$

-- SP 4: client accepts a proposal (only the project owner may do so - Rule 2)
CREATE PROCEDURE sp_accept_proposal(IN p_client_id INT, IN p_proposal_id INT)
BEGIN
    DECLARE v_owner INT;
    DECLARE v_project INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SELECT project_id INTO v_project FROM proposal WHERE proposal_id = p_proposal_id;
    START TRANSACTION;
    SELECT client_id INTO v_owner FROM project WHERE project_id = v_project FOR UPDATE;

    IF v_owner IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Proposal not found';
    END IF;
    IF v_owner <> p_client_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only the project owner may accept a proposal';
    END IF;

    INSERT INTO assignment (proposal_id, accepted_on) VALUES (p_proposal_id, CURRENT_DATE);
    COMMIT;
END$$

-- SP 5: mark an assignment as completed
CREATE PROCEDURE sp_complete_assignment(IN p_assignment_id INT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM assignment WHERE assignment_id = p_assignment_id AND completed_on IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Assignment not found or already completed';
    END IF;
    UPDATE assignment SET completed_on = CURRENT_DATE WHERE assignment_id = p_assignment_id;
END$$

-- SP 6: record a payment against an assignment
CREATE PROCEDURE sp_record_payment(
    IN  p_assignment_id INT,
    IN  p_amount        DECIMAL(12,2),
    IN  p_method        VARCHAR(20),
    IN  p_status        VARCHAR(15),
    OUT p_payment_id    INT)
BEGIN
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT assignment_id INTO v_id FROM assignment WHERE assignment_id = p_assignment_id FOR UPDATE;
    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Assignment not found';
    END IF;
    INSERT INTO payment (assignment_id, amount, recorded_on, method, status)
    VALUES (p_assignment_id, p_amount, CURRENT_DATE, p_method, p_status);
    SET p_payment_id = LAST_INSERT_ID();
    COMMIT;
END$$

-- SP 7: retrieve freelancers matching a project's required skills (ranked)
CREATE PROCEDURE sp_find_freelancers_for_project(IN p_project_id INT)
BEGIN
    SELECT f.freelancer_id,
           f.display_name,
           COUNT(DISTINCT ps.skill_id)                                   AS skills_matched,
           (SELECT COUNT(*) FROM project_skill WHERE project_id = p_project_id) AS skills_required,
           fsv.base_rate                                                  AS service_rate_lkr_per_hour,
           fn_freelancer_avg_rating(f.freelancer_id)                      AS avg_rating
    FROM freelancer f
    JOIN freelancer_skill fs ON fs.freelancer_id = f.freelancer_id
    JOIN project_skill    ps ON ps.skill_id = fs.skill_id AND ps.project_id = p_project_id
    JOIN project          pj ON pj.project_id = ps.project_id
    LEFT JOIN freelancer_service fsv
           ON fsv.freelancer_id = f.freelancer_id AND fsv.service_id = pj.service_id
    WHERE f.account_status = 'Active'
    GROUP BY f.freelancer_id, f.display_name, fsv.base_rate
    ORDER BY skills_matched DESC, (fsv.base_rate IS NULL), avg_rating DESC, f.display_name;
END$$

-- SP 8: payment / revenue report for a date range, with a grand total row
CREATE PROCEDURE sp_payment_revenue_report(IN p_from DATE, IN p_to DATE)
BEGIN
    SELECT COALESCE(t.pay_month, 'TOTAL') AS period,
           COUNT(*)          AS successful_payments,
           SUM(t.amount)     AS gross_payments_lkr,
           SUM(t.fee)        AS platform_revenue_lkr,
           SUM(t.amount - t.fee) AS freelancer_payout_lkr
    FROM (SELECT DATE_FORMAT(recorded_on, '%Y-%m') AS pay_month, amount, fee
            FROM payment
           WHERE status = 'Successful' AND recorded_on BETWEEN p_from AND p_to) t
    GROUP BY t.pay_month WITH ROLLUP;
END$$

-- SP 9: freelancer report (profile summary + project history)
CREATE PROCEDURE sp_freelancer_report(IN p_freelancer_id INT)
BEGIN
    SELECT * FROM vw_freelancer_project_summary WHERE freelancer_id = p_freelancer_id;

    SELECT pj.project_id, pj.title, pr.quote, pr.status AS proposal_status,
           pj.status AS project_status, a.accepted_on, a.completed_on,
           CASE WHEN a.assignment_id IS NULL THEN NULL
                ELSE fn_assignment_balance(a.assignment_id) END AS balance_lkr
    FROM proposal pr
    JOIN project pj ON pj.project_id = pr.project_id
    LEFT JOIN assignment a ON a.proposal_id = pr.proposal_id
    WHERE pr.freelancer_id = p_freelancer_id
    ORDER BY pr.submitted_on;
END$$

-- SP 10: administrator takes and updates a complaint
CREATE PROCEDURE sp_handle_complaint(IN p_complaint_id INT, IN p_staff_id INT, IN p_status VARCHAR(15))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM complaint WHERE complaint_id = p_complaint_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Complaint not found';
    END IF;
    UPDATE complaint SET staff_id = p_staff_id, status = p_status WHERE complaint_id = p_complaint_id;
END$$

DELIMITER ;
