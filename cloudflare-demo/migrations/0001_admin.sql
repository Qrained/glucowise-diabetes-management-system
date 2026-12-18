-- GlucoWise portfolio demo only. Apply to an empty, dedicated D1 database.
-- No authentication credentials, contact delivery, medical records or uploaded files.
CREATE TABLE users (
 id INTEGER PRIMARY KEY,
 full_name TEXT NOT NULL, email TEXT NOT NULL UNIQUE, phone TEXT,
 role TEXT NOT NULL CHECK(role IN ('patient','nutritionist')),
 created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE patient_onboarding (
 user_id INTEGER PRIMARY KEY REFERENCES users(id),
 gender TEXT
);
CREATE TABLE nutritionist_applications (
 id INTEGER PRIMARY KEY,
 user_id INTEGER NOT NULL UNIQUE REFERENCES users(id),
 qualification TEXT NOT NULL, gender TEXT,
 application_status TEXT NOT NULL DEFAULT 'Pending' CHECK(application_status IN ('Pending','Approved','Rejected')),
 remarks TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE VIEW nutritionists AS
 SELECT u.id,u.full_name,u.email,u.phone,a.qualification,a.gender,a.application_status AS status,u.created_at
 FROM users u JOIN nutritionist_applications a ON u.id=a.user_id
 WHERE u.role='nutritionist' AND a.application_status='Approved';
CREATE TABLE activities (
 id INTEGER PRIMARY KEY, user_full_name TEXT NOT NULL, action_type TEXT NOT NULL,
 description TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO users(id,full_name,email,role,created_at) VALUES
(1,'Demo Patient A','patient-a@example.invalid','patient',datetime('now','-65 days')),
(2,'Demo Patient B','patient-b@example.invalid','patient',datetime('now','-32 days')),
(3,'Demo Patient C','patient-c@example.invalid','patient',datetime('now','-4 days')),
(4,'Demo Applicant A','applicant-a@example.invalid','nutritionist',datetime('now','-30 days')),
(5,'Demo Applicant B','applicant-b@example.invalid','nutritionist',datetime('now','-12 days')),
(6,'Demo Applicant C','applicant-c@example.invalid','nutritionist',datetime('now','-1 day'));
INSERT INTO patient_onboarding VALUES (1,'Female'),(2,'Male'),(3,'Female');
INSERT INTO nutritionist_applications(id,user_id,qualification,gender,application_status,remarks,created_at) VALUES
(1,4,'BSc Nutrition','Female','Approved','Demo review complete',datetime('now','-30 days')),
(2,5,'BSc Dietetics','Male','Rejected','Demo document missing',datetime('now','-12 days')),
(3,6,'MSc Nutrition','Female','Pending',NULL,datetime('now','-1 day'));
INSERT INTO activities(user_full_name,action_type,description,created_at) VALUES
('Demo Admin','Approved','Approved application 1',datetime('now','-29 days')),
('Demo Admin','Rejected','Rejected application 2',datetime('now','-11 days')),
('Demo Applicant C','Submitted','Submitted application 3',datetime('now','-1 day'));
