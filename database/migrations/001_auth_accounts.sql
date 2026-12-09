USE ai_freelance_platform;

CREATE TABLE auth_account (
    auth_id INT AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    user_role VARCHAR(20) NOT NULL,
    freelancer_id INT NULL UNIQUE,
    client_id INT NULL UNIQUE,
    staff_id INT NULL UNIQUE,
    created_on TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_auth_role CHECK (user_role IN ('Freelancer','Client','Administrator','Manager','Support Agent')),
    CONSTRAINT fk_auth_freelancer FOREIGN KEY (freelancer_id) REFERENCES freelancer(freelancer_id) ON DELETE CASCADE,
    CONSTRAINT fk_auth_client FOREIGN KEY (client_id) REFERENCES client(client_id) ON DELETE CASCADE,
    CONSTRAINT fk_auth_staff FOREIGN KEY (staff_id) REFERENCES staff_member(staff_id) ON DELETE CASCADE
) ENGINE=InnoDB;

DELIMITER $$
CREATE TRIGGER trg_auth_identity_bi BEFORE INSERT ON auth_account FOR EACH ROW
BEGIN
    IF NOT (
        (NEW.user_role = 'Freelancer' AND NEW.freelancer_id IS NOT NULL AND NEW.client_id IS NULL AND NEW.staff_id IS NULL)
        OR (NEW.user_role = 'Client' AND NEW.client_id IS NOT NULL AND NEW.freelancer_id IS NULL AND NEW.staff_id IS NULL)
        OR (NEW.user_role IN ('Administrator','Manager','Support Agent') AND NEW.staff_id IS NOT NULL AND NEW.client_id IS NULL AND NEW.freelancer_id IS NULL)
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Authentication identity does not match role';
    END IF;
    IF NEW.staff_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM staff_member WHERE staff_id=NEW.staff_id AND staff_role=NEW.user_role
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff role does not match';
    END IF;
END$$
CREATE TRIGGER trg_auth_identity_bu BEFORE UPDATE ON auth_account FOR EACH ROW
BEGIN
    IF NOT (
        (NEW.user_role = 'Freelancer' AND NEW.freelancer_id IS NOT NULL AND NEW.client_id IS NULL AND NEW.staff_id IS NULL)
        OR (NEW.user_role = 'Client' AND NEW.client_id IS NOT NULL AND NEW.freelancer_id IS NULL AND NEW.staff_id IS NULL)
        OR (NEW.user_role IN ('Administrator','Manager','Support Agent') AND NEW.staff_id IS NOT NULL AND NEW.client_id IS NULL AND NEW.freelancer_id IS NULL)
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Authentication identity does not match role';
    END IF;
    IF NEW.staff_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM staff_member WHERE staff_id=NEW.staff_id AND staff_role=NEW.user_role
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Staff role does not match';
    END IF;
END$$
DELIMITER ;
