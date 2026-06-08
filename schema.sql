-- Database Schema & Triggers: Undergraduate Classroom Management System (CMS) v3.1
-- Optimized for PostgreSQL 15+

-- ----------------------------------------------------------------
-- 1. System Settings
-- ----------------------------------------------------------------
CREATE TABLE system_settings (
    key                VARCHAR(100) PRIMARY KEY,
    value              TEXT        NOT NULL,
    description        TEXT,
    updated_at         TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO system_settings (key, value, description) VALUES
  ('max_class_rep_courses',              '3',                    'Max courses a student can be Class Rep for simultaneously'),
  ('max_pending_class_rep_creations',    '3',                    'Max PENDING course creations per Class Rep at one time'),
  ('enrollment_rejection_cooldown_days', '7',                    'Days before a rejected student may re-apply to the same offering'),
  ('community_resource_auto_approve_h',  '24',                   'Hours before a PENDING community resource is auto-approved if no Class Rep action'),
  ('max_pending_enrollment_requests',    '10',                   'Max simultaneous PENDING enrollment requests per student'),
  ('attendance_window_minutes',          '5',                    'Default duration of an open attendance session'),
  ('qr_rotation_seconds',               '60',                   'QR code JWT rotation interval'),
  ('allowed_university_domains',         'unilag.edu.ng,ui.edu.ng', 'Comma-separated allowlist of university email domains'),
  ('offering_draft_lecturer_warning_h',  '72',                   'Hours before Admin is notified that a DRAFT offering has no Lecturer assigned');

-- ----------------------------------------------------------------
-- 2. Core Identity & Users
-- ----------------------------------------------------------------
CREATE TABLE users (
    id                    UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    email                 VARCHAR(255) UNIQUE NOT NULL,
    university_email      VARCHAR(255),
    email_domain          VARCHAR(100) GENERATED ALWAYS AS (
                              SPLIT_PART(COALESCE(university_email, email), '@', 2)
                          ) STORED,
    password_hash         VARCHAR(255) NOT NULL,
    first_name            VARCHAR(100) NOT NULL,
    last_name             VARCHAR(100) NOT NULL,
    matriculation_number  VARCHAR(50)  UNIQUE,
    phone_number          VARCHAR(20),
    global_role           VARCHAR(20)  NOT NULL
                              CHECK (global_role IN ('STUDENT', 'LECTURER', 'ADMIN')),
    is_active             BOOLEAN      DEFAULT TRUE,
    -- Per-user Class Rep limit; NULL means defer to system_settings
    max_class_rep_courses INT          DEFAULT NULL,
    created_at            TIMESTAMPTZ  DEFAULT NOW(),
    updated_at            TIMESTAMPTZ  DEFAULT NOW(),

    CONSTRAINT matric_required_for_students
        CHECK (global_role != 'STUDENT' OR matriculation_number IS NOT NULL),
    CONSTRAINT uni_email_required_for_students
        CHECK (global_role != 'STUDENT' OR university_email IS NOT NULL)
);

CREATE INDEX idx_users_matric     ON users(matriculation_number);
CREATE INDEX idx_users_uni_email  ON users(university_email);
CREATE INDEX idx_users_global_role ON users(global_role);

-- ----------------------------------------------------------------
-- 3. Academic Structure
-- ----------------------------------------------------------------
CREATE TABLE courses (
    id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    course_code     VARCHAR(20) NOT NULL,
    title           VARCHAR(255) NOT NULL,
    credits         INT         NOT NULL DEFAULT 3,
    department      VARCHAR(100) NOT NULL,
    description     TEXT,
    created_by      UUID        NOT NULL REFERENCES users(id),
    approval_status VARCHAR(20) NOT NULL DEFAULT 'APPROVED'
                        CHECK (approval_status IN ('PENDING', 'APPROVED', 'REJECTED')),
    approved_by     UUID        REFERENCES users(id),
    approved_at     TIMESTAMPTZ,
    rejection_reason TEXT,
    is_active       BOOLEAN     DEFAULT TRUE,
    created_at      TIMESTAMPTZ DEFAULT NOW(),

    UNIQUE (course_code, department)
);

CREATE TYPE offering_status AS ENUM ('DRAFT', 'ACTIVE', 'ARCHIVED');

CREATE TABLE course_offerings (
    id               UUID           PRIMARY KEY DEFAULT gen_random_uuid(),
    course_id        UUID           NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
    academic_term    VARCHAR(20)    NOT NULL,
    section          VARCHAR(10)    DEFAULT 'A',
    max_capacity     INT            DEFAULT 300,
    offering_status  offering_status NOT NULL DEFAULT 'DRAFT',
    created_by       UUID           NOT NULL REFERENCES users(id),
    is_active        BOOLEAN        DEFAULT TRUE,
    created_at       TIMESTAMPTZ    DEFAULT NOW(),

    UNIQUE (course_id, academic_term, section)
);

CREATE INDEX idx_courses_approval     ON courses(approval_status);
CREATE INDEX idx_courses_dept         ON courses(department);
CREATE INDEX idx_offerings_term       ON course_offerings(academic_term);
CREATE INDEX idx_offerings_course     ON course_offerings(course_id);
CREATE INDEX idx_offerings_status     ON course_offerings(offering_status);

-- ----------------------------------------------------------------
-- 4. Course Staff & Enrollments
-- ----------------------------------------------------------------
CREATE TABLE course_lecturers (
    course_offering_id     UUID        NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    lecturer_id            UUID        NOT NULL REFERENCES users(id)            ON DELETE CASCADE,
    is_primary_instructor  BOOLEAN     DEFAULT TRUE,
    can_manage_enrollments BOOLEAN     DEFAULT TRUE,
    assigned_at            TIMESTAMPTZ DEFAULT NOW(),
    assigned_by            UUID        REFERENCES users(id),
    PRIMARY KEY (course_offering_id, lecturer_id)
);

CREATE TYPE enrollment_status AS ENUM (
    'PENDING',
    'WAITLISTED',
    'APPROVED',
    'REJECTED',
    'DROPPED',
    'SUSPENDED'
);

CREATE TABLE enrollments (
    id                        UUID              PRIMARY KEY DEFAULT gen_random_uuid(),
    student_id                UUID              NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    course_offering_id        UUID              NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    status                    enrollment_status NOT NULL DEFAULT 'PENDING',
    is_class_rep              BOOLEAN           DEFAULT FALSE,

    -- Approval audit
    requested_at              TIMESTAMPTZ       DEFAULT NOW(),
    approved_by               UUID              REFERENCES users(id),
    approved_at               TIMESTAMPTZ,

    -- Rejection
    rejection_reason          TEXT,
    rejected_at               TIMESTAMPTZ,
    re_application_eligible_at TIMESTAMPTZ,

    -- Waitlist
    waitlist_position         INT,

    -- Drop
    dropped_at                TIMESTAMPTZ,
    dropped_reason            TEXT,

    -- Suspension
    suspended_at              TIMESTAMPTZ,
    suspended_by              UUID              REFERENCES users(id),
    suspension_reason         TEXT,
    restored_at               TIMESTAMPTZ,
    restored_by               UUID              REFERENCES users(id),

    -- Re-enrollment tracking
    re_enrollment_count       INT               NOT NULL DEFAULT 0,
    last_dropped_at           TIMESTAMPTZ,

    UNIQUE (student_id, course_offering_id)
);

CREATE INDEX idx_enrollments_student      ON enrollments(student_id);
CREATE INDEX idx_enrollments_course       ON enrollments(course_offering_id);
CREATE INDEX idx_enrollments_status       ON enrollments(course_offering_id, status);
CREATE INDEX idx_enrollments_waitlist     ON enrollments(course_offering_id, waitlist_position)
    WHERE status = 'WAITLISTED';
CREATE INDEX idx_enrollments_class_rep    ON enrollments(course_offering_id, is_class_rep)
    WHERE is_class_rep = TRUE;

-- ----------------------------------------------------------------
-- 5. Dynamic Timetable
-- ----------------------------------------------------------------
CREATE TABLE timetable_events (
    id                  UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id  UUID        NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    event_type          VARCHAR(20) NOT NULL
                            CHECK (event_type IN ('LECTURE','PRACTICAL','EXAM','QUIZ','OFFICE_HOURS')),
    title               VARCHAR(255) NOT NULL,
    scheduled_date      DATE        NOT NULL,
    start_time          TIME        NOT NULL,
    end_time            TIME        NOT NULL,
    venue               VARCHAR(100) NOT NULL,
    building            VARCHAR(100),
    room_number         VARCHAR(20),
    description         TEXT,
    is_cancelled        BOOLEAN     DEFAULT FALSE,
    cancellation_reason TEXT,
    updated_by          UUID        REFERENCES users(id),
    updated_at          TIMESTAMPTZ DEFAULT NOW(),
    created_at          TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_timetable_offering_date ON timetable_events(course_offering_id, scheduled_date);
CREATE INDEX idx_timetable_date          ON timetable_events(scheduled_date);

-- ----------------------------------------------------------------
-- 6. Announcements & Notifications
-- ----------------------------------------------------------------
CREATE TYPE notification_priority AS ENUM ('STANDARD', 'ALERT', 'URGENT');
CREATE TYPE notification_channel  AS ENUM ('IN_APP', 'PUSH', 'SMS', 'EMAIL');

CREATE TABLE announcements (
    id                  UUID                  PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id  UUID                  NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    created_by          UUID                  NOT NULL REFERENCES users(id),
    title               VARCHAR(255)          NOT NULL,
    body                TEXT                  NOT NULL,
    priority            notification_priority NOT NULL DEFAULT 'STANDARD',
    channels            notification_channel[] NOT NULL DEFAULT '{IN_APP}',
    sent_at             TIMESTAMPTZ,
    created_at          TIMESTAMPTZ           DEFAULT NOW()
);

CREATE TABLE notification_deliveries (
    id              UUID                 PRIMARY KEY DEFAULT gen_random_uuid(),
    announcement_id UUID                 NOT NULL REFERENCES announcements(id) ON DELETE CASCADE,
    recipient_id    UUID                 NOT NULL REFERENCES users(id)         ON DELETE CASCADE,
    channel         notification_channel NOT NULL,
    status          VARCHAR(20)          NOT NULL DEFAULT 'PENDING'
                        CHECK (status IN ('PENDING','SENT','DELIVERED','FAILED','BOUNCED')),
    external_id     VARCHAR(255),
    error_message   TEXT,
    attempt_count   INT                  NOT NULL DEFAULT 0,
    next_retry_at   TIMESTAMPTZ,
    sent_at         TIMESTAMPTZ,
    delivered_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ          DEFAULT NOW()
);

CREATE INDEX idx_notif_deliveries_announcement ON notification_deliveries(announcement_id);
CREATE INDEX idx_notif_deliveries_recipient    ON notification_deliveries(recipient_id);
CREATE INDEX idx_notif_deliveries_retry        ON notification_deliveries(next_retry_at)
    WHERE status = 'FAILED';

-- ----------------------------------------------------------------
-- 7. Attendance System
-- ----------------------------------------------------------------
CREATE TABLE attendance_sessions (
    id                   UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id   UUID          NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    timetable_event_id   UUID          REFERENCES timetable_events(id),
    created_by           UUID          NOT NULL REFERENCES users(id),
    session_code         VARCHAR(10)   NOT NULL,
    venue                VARCHAR(100)  NOT NULL,
    latitude             DECIMAL(10,8),
    longitude            DECIMAL(11,8),
    allowed_radius_meters INT          DEFAULT 100,
    started_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    expires_at           TIMESTAMPTZ   NOT NULL,
    is_closed            BOOLEAN       DEFAULT FALSE,
    closed_at            TIMESTAMPTZ,
    closed_by            UUID          REFERENCES users(id),
    created_at           TIMESTAMPTZ   DEFAULT NOW()
);

CREATE TABLE attendance_records (
    id                   UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id           UUID        NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
    student_id           UUID        NOT NULL REFERENCES users(id)               ON DELETE CASCADE,
    verification_method  VARCHAR(20) NOT NULL
                             CHECK (verification_method IN ('QR_SCAN','PIN_ENTRY','MANUAL_OVERRIDE')),
    student_latitude     DECIMAL(10,8),
    student_longitude    DECIMAL(11,8),
    distance_meters      DECIMAL(10,2),
    device_fingerprint   VARCHAR(255),
    override_by          UUID        REFERENCES users(id),
    override_reason      TEXT,
    marked_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (session_id, student_id)
);

CREATE INDEX idx_attendance_session ON attendance_records(session_id);
CREATE INDEX idx_attendance_student ON attendance_records(student_id);

-- ----------------------------------------------------------------
-- 8. Resource Vaults
-- ----------------------------------------------------------------
CREATE TYPE resource_partition AS ENUM ('OFFICIAL', 'COMMUNITY');
CREATE TYPE resource_status    AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE resources (
    id                 UUID               PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id UUID               NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    uploaded_by        UUID               NOT NULL REFERENCES users(id),
    partition_type     resource_partition NOT NULL DEFAULT 'COMMUNITY',
    status             resource_status    NOT NULL DEFAULT 'PENDING',
    title              VARCHAR(255)       NOT NULL,
    description        TEXT,
    file_url           VARCHAR(500)       NOT NULL,
    file_name          VARCHAR(255)       NOT NULL,
    file_size_bytes    BIGINT             NOT NULL,
    mime_type          VARCHAR(100)       NOT NULL,
    download_count     INT                DEFAULT 0,
    auto_approve_at    TIMESTAMPTZ,
    moderated_by       UUID               REFERENCES users(id),
    moderated_at       TIMESTAMPTZ,
    rejection_reason   TEXT,
    created_at         TIMESTAMPTZ        DEFAULT NOW()
);

CREATE INDEX idx_resources_course        ON resources(course_offering_id);
CREATE INDEX idx_resources_partition     ON resources(course_offering_id, partition_type);
CREATE INDEX idx_resources_status        ON resources(status);
CREATE INDEX idx_resources_auto_approve  ON resources(auto_approve_at)
    WHERE status = 'PENDING';

-- ----------------------------------------------------------------
-- 9. Assignment Dropboxes
-- ----------------------------------------------------------------
CREATE TABLE assignments (
    id                   UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id   UUID         NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    created_by           UUID         NOT NULL REFERENCES users(id),
    title                VARCHAR(255) NOT NULL,
    description          TEXT         NOT NULL,
    instructions         TEXT,
    max_file_size_mb     INT          DEFAULT 50,
    allowed_extensions   VARCHAR(10)[] DEFAULT '{pdf,docx,zip}',
    deadline_at          TIMESTAMPTZ  NOT NULL,
    timezone             VARCHAR(50)  DEFAULT 'UTC',
    is_active            BOOLEAN      DEFAULT TRUE,
    created_at           TIMESTAMPTZ  DEFAULT NOW()
);

CREATE TABLE submissions (
    id               UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    assignment_id    UUID        NOT NULL REFERENCES assignments(id) ON DELETE CASCADE,
    student_id       UUID        NOT NULL REFERENCES users(id)       ON DELETE CASCADE,
    file_url         VARCHAR(500) NOT NULL,
    file_name        VARCHAR(255) NOT NULL,
    file_size_bytes  BIGINT      NOT NULL,
    submitted_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_late          BOOLEAN     NOT NULL DEFAULT FALSE,
    grade            DECIMAL(5,2),
    feedback         TEXT,
    graded_by        UUID        REFERENCES users(id),
    graded_at        TIMESTAMPTZ,

    UNIQUE (assignment_id, student_id)
);

CREATE INDEX idx_submissions_assignment ON submissions(assignment_id);
CREATE INDEX idx_submissions_student    ON submissions(student_id);
CREATE INDEX idx_submissions_ungraded   ON submissions(assignment_id)
    WHERE grade IS NULL;

-- ----------------------------------------------------------------
-- 10. Audit Logs
-- ----------------------------------------------------------------
CREATE TABLE audit_logs (
    id                 UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id           UUID        REFERENCES users(id),
    actor_role         VARCHAR(20),
    action             VARCHAR(50) NOT NULL,
    target_table       VARCHAR(50) NOT NULL,
    target_id          UUID,
    course_offering_id UUID        REFERENCES course_offerings(id),
    old_values         JSONB,
    new_values         JSONB,
    ip_address         INET,
    user_agent         TEXT,
    created_at         TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_actor   ON audit_logs(actor_id);
CREATE INDEX idx_audit_action  ON audit_logs(action);
CREATE INDEX idx_audit_course  ON audit_logs(course_offering_id);
CREATE INDEX idx_audit_created ON audit_logs(created_at DESC);

-- ----------------------------------------------------------------
-- 11. Database Triggers & Functions
-- ----------------------------------------------------------------

-- Trigger 1: Compute is_late on submission insertion or update
CREATE OR REPLACE FUNCTION fn_compute_submission_late()
RETURNS TRIGGER AS $$
BEGIN
    NEW.is_late := NEW.submitted_at > (
        SELECT deadline_at FROM assignments WHERE id = NEW.assignment_id
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_submission_late
BEFORE INSERT OR UPDATE OF submitted_at
ON submissions
FOR EACH ROW EXECUTE FUNCTION fn_compute_submission_late();


-- Trigger 2: Auto-approve resources depending on the uploader's role
CREATE OR REPLACE FUNCTION fn_set_resource_status()
RETURNS TRIGGER AS $$
DECLARE
    v_uploader_role VARCHAR(20);
    v_is_class_rep  BOOLEAN;
BEGIN
    SELECT global_role INTO v_uploader_role
    FROM users WHERE id = NEW.uploaded_by;

    -- Admins and Lecturers: auto-approved, any partition
    IF v_uploader_role IN ('ADMIN', 'LECTURER') THEN
        NEW.status        := 'APPROVED';
        NEW.auto_approve_at := NULL;
        RETURN NEW;
    END IF;

    -- Students (including Class Reps): check course-scoped Class Rep flag
    SELECT EXISTS (
        SELECT 1 FROM enrollments
        WHERE  student_id          = NEW.uploaded_by
          AND  course_offering_id  = NEW.course_offering_id
          AND  is_class_rep        = TRUE
          AND  status              = 'APPROVED'
    ) INTO v_is_class_rep;

    -- OFFICIAL partition check: only Class Reps or Staff allowed
    IF NEW.partition_type = 'OFFICIAL' AND NOT v_is_class_rep THEN
        RAISE EXCEPTION 'RBAC_VIOLATION: Students cannot upload to the OFFICIAL partition';
    END IF;

    -- Class Reps uploading to either partition: auto-approved
    IF v_is_class_rep THEN
        NEW.status          := 'APPROVED';
        NEW.auto_approve_at := NULL;
    ELSE
        -- Regular student uploading to COMMUNITY partition enters PENDING queue
        NEW.status          := 'PENDING';
        NEW.auto_approve_at := NOW() + (
            SELECT (value || ' hours')::INTERVAL
            FROM system_settings WHERE key = 'community_resource_auto_approve_h'
        );
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_resource_status
BEFORE INSERT ON resources
FOR EACH ROW EXECUTE FUNCTION fn_set_resource_status();


-- Trigger 3: Auto-promote waitlisted student when slot opens
CREATE OR REPLACE FUNCTION fn_promote_waitlist()
RETURNS TRIGGER AS $$
DECLARE
    v_capacity        INT;
    v_enrolled_count  INT;
    v_next_id         UUID;
END;
$$ LANGUAGE plpgsql;

-- Placeholder logic completion for Trigger 3: Promote top waitlist student to PENDING
CREATE OR REPLACE FUNCTION fn_promote_waitlist()
RETURNS TRIGGER AS $$
DECLARE
    v_capacity        INT;
    v_enrolled_count  INT;
    v_next_id         UUID;
BEGIN
    -- Only act when an APPROVED enrollment exits (status change from APPROVED to DROPPED/SUSPENDED/REJECTED)
    IF OLD.status = 'APPROVED' AND NEW.status IN ('DROPPED', 'SUSPENDED', 'REJECTED') THEN
        SELECT max_capacity INTO v_capacity
        FROM course_offerings WHERE id = NEW.course_offering_id;

        SELECT COUNT(*) INTO v_enrolled_count
        FROM enrollments
        WHERE course_offering_id = NEW.course_offering_id AND status = 'APPROVED';

        IF v_enrolled_count < v_capacity THEN
            -- Find top waitlisted student
            SELECT id INTO v_next_id
            FROM enrollments
            WHERE course_offering_id = NEW.course_offering_id
              AND status = 'WAITLISTED'
            ORDER BY waitlist_position ASC
            LIMIT 1;

            IF v_next_id IS NOT NULL THEN
                UPDATE enrollments
                SET    status = 'PENDING', waitlist_position = NULL
                WHERE  id = v_next_id;

                -- Re-number remaining waitlisted students
                UPDATE enrollments
                SET    waitlist_position = waitlist_position - 1
                WHERE  course_offering_id = NEW.course_offering_id
                  AND  status = 'WAITLISTED'
                  AND  waitlist_position > 1;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_promote_waitlist
AFTER UPDATE ON enrollments
FOR EACH ROW EXECUTE FUNCTION fn_promote_waitlist();


-- Trigger 4: Enforce Class Rep pending creations cap
CREATE OR REPLACE FUNCTION fn_check_pending_course_limit()
RETURNS TRIGGER AS $$
DECLARE
    v_user_role     VARCHAR(20);
    v_pending_count INT;
    v_max_pending   INT;
BEGIN
    SELECT global_role INTO v_user_role FROM users WHERE id = NEW.created_by;

    -- Only restrict students (Class Reps)
    IF v_user_role != 'STUDENT' THEN
        RETURN NEW;
    END IF;

    SELECT CAST(value AS INT) INTO v_max_pending
    FROM system_settings WHERE key = 'max_pending_class_rep_creations';
    v_max_pending := COALESCE(v_max_pending, 3);

    SELECT COUNT(*) INTO v_pending_count
    FROM courses
    WHERE created_by = NEW.created_by AND approval_status = 'PENDING';

    IF v_pending_count >= v_max_pending THEN
        RAISE EXCEPTION 'CLASS_REP_LIMIT: Maximum of % pending course creations reached', v_max_pending;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_pending_course_limit
BEFORE INSERT ON courses
FOR EACH ROW EXECUTE FUNCTION fn_check_pending_course_limit();


-- Trigger 5: Enforce max Class Rep assignments per student
CREATE OR REPLACE FUNCTION fn_check_class_rep_limit()
RETURNS TRIGGER AS $$
DECLARE
    v_current_count INT;
    v_max_allowed   INT;
BEGIN
    IF NEW.is_class_rep = TRUE AND (OLD IS NULL OR OLD.is_class_rep = FALSE) THEN
        -- Per-user override wins, fallback to system settings
        SELECT max_class_rep_courses INTO v_max_allowed
        FROM users WHERE id = NEW.student_id;

        IF v_max_allowed IS NULL THEN
            SELECT CAST(value AS INT) INTO v_max_allowed
            FROM system_settings WHERE key = 'max_class_rep_courses';
        END IF;
        v_max_allowed := COALESCE(v_max_allowed, 3);

        SELECT COUNT(*) INTO v_current_count
        FROM enrollments
        WHERE student_id  = NEW.student_id
          AND is_class_rep = TRUE
          AND status       = 'APPROVED';

        IF v_current_count >= v_max_allowed THEN
            RAISE EXCEPTION 'CLASS_REP_LIMIT: Student may not hold more than % Class Rep roles', v_max_allowed;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_class_rep_limit
BEFORE INSERT OR UPDATE OF is_class_rep ON enrollments
FOR EACH ROW EXECUTE FUNCTION fn_check_class_rep_limit();


-- Trigger 6: Auto-activate offering status when a lecturer is assigned
CREATE OR REPLACE FUNCTION fn_offering_status_on_lecturer()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE course_offerings
    SET    offering_status = 'ACTIVE'
    WHERE  id = NEW.course_offering_id
      AND  offering_status = 'DRAFT';
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_offering_status_on_lecturer
AFTER INSERT ON course_lecturers
FOR EACH ROW EXECUTE FUNCTION fn_offering_status_on_lecturer();
