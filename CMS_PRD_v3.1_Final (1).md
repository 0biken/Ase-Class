# Product Requirements Document
# Undergraduate Classroom Management System (CMS)
## Version 3.1 — Admin, Approval Workflows, Granular RBAC & Lecturer-Optional Mode

---

## Document Control

| Field              | Value                                      |
|--------------------|--------------------------------------------|
| **Document ID**    | CMS-PRD-003                                |
| **Version**        | 3.1                                        |
| **Status**         | Ready for Technical Review                 |
| **Last Updated**   | 2026-06-08                                 |
| **Replaces**       | CMS-PRD-002 (v3.0)                         |
| **Owner**          | Product / Engineering Lead                 |
| **Reviewers**      | Backend Lead, Frontend Lead, QA Lead, DBA  |

### Changelog from v3.0

| # | Type | Section | Description |
|---|------|---------|-------------|
| 1 | **Bug Fix** | §6.8 | `submissions.is_late` generated column used illegal subquery — replaced with trigger |
| 2 | **Bug Fix** | §6.7 | `resources.status` defaulted to `APPROVED`, bypassing moderation — fixed via trigger |
| 3 | **Bug Fix** | §4.5 | Community resource upload permission contradicted between matrix and §4.6 — unified |
| 4 | **Bug Fix** | §9 | `can_manage_enrollments` flag was ignored in RBAC middleware — fix documented |
| 5 | **Gap** | §6.3 | `waitlist_position` column referenced but absent from schema — added, ENUM extended |
| 6 | **Gap** | §5 | `system_settings` table missing — added |
| 7 | **Gap** | §6.3 | Pending course creation cap had no DB enforcement — trigger added |
| 8 | **Gap** | §8.4 | SSE endpoint had no auth or event spec — fully documented |
| 9 | **Gap** | §7.2 | `DROPPED` state had no re-enrollment path — defined |
| 10 | **Gap** | §6.2 | Offerings with no lecturer left core features orphaned — `offering_status` + Lecturer-Optional Mode added |
| 11 | **Feature** | §4.3 | Class Reps elevated: can create assignments, upload official resources |
| 12 | **Feature** | §4.4 | Lecturer-Optional Mode: offering can operate under Class Rep until lecturer assigned |

---

## 1. Executive Summary

### 1.1 Problem Statement

Undergraduate course logistics — attendance, materials, scheduling, and student communication — are managed through fragmented channels: WhatsApp groups, email chains, and paper sign-in sheets. This creates information loss, access inequity, accountability gaps, and zero audit trail.

### 1.2 Solution

The Classroom Management System (CMS) is a web-based platform that centralises academic logistics for undergraduate courses behind a structured, approval-gated environment. Class Representatives operate as course-level administrators under Lecturer and System Admin oversight, with the system designed to remain functional even in the absence of an assigned Lecturer.

### 1.3 Scope

**In scope (v3.1):** Authentication, RBAC, course and offering management, enrollment approval workflow, timetable, announcements and notifications, attendance (QR/PIN), resource vaults, assignment dropboxes, audit logging, offline/PWA support, real-time SSE.

**Out of scope:** Video conferencing, fee payment, external LMS integrations (Canvas, Moodle), AI-assisted grading.

### 1.4 Core Principles

1. **Trust but verify** — Class Reps have creation and approval powers; Admin retains veto authority.
2. **University identity first** — Students authenticate via university email and matriculation number.
3. **Gated access** — No student automatically sees course content; a Class Rep or Lecturer must approve every enrollment.
4. **Course-scoped authority** — A Class Rep's elevated powers exist only within courses where they are explicitly designated.
5. **Resilient by design** — The platform operates in Lecturer-Optional Mode when no Lecturer is assigned, so students are never blocked from core operations.

---

## 2. Glossary

| Term | Definition |
|------|------------|
| **Admin** | University IT or Academic Office staff; system-wide authority |
| **Lecturer** | Teaching staff member (includes TAs with limited permissions) |
| **Student** | Enrolled undergraduate |
| **Class Rep** | A student with `is_class_rep = TRUE` on a specific course offering; a course-scoped role, not a global one |
| **Course** | The academic template (e.g., "CSC 101 — Introduction to Computing") |
| **Course Offering** | A specific instance of a Course in a given term/section (e.g., "CSC 101 — Fall 2026, Section A") |
| **Enrollment** | A student's membership record for a Course Offering, with a lifecycle status |
| **PENDING** | Enrollment awaiting approval |
| **WAITLISTED** | Enrollment queued due to capacity; auto-promoted when a slot opens |
| **APPROVED** | Full access granted |
| **REJECTED** | Access denied; re-application allowed after cooldown |
| **DROPPED** | Student voluntarily left; immediate re-enrollment permitted |
| **SUSPENDED** | Access revoked by Admin/Lecturer; requires manual restoration |
| **Lecturer-Optional Mode** | An offering state (`DRAFT`) where a Class Rep manages all non-grading operations in the absence of an assigned Lecturer |
| **Official Partition** | Resource vault section for authoritative course materials (uploaded by Lecturers, Admins, Class Reps) |
| **Community Partition** | Resource vault section for peer-contributed materials; student uploads require Class Rep approval |
| **SSE** | Server-Sent Events — unidirectional server-to-client real-time stream |

---

## 3. Stakeholders

| Role | Interests | Success Looks Like |
|------|-----------|-------------------|
| Students | Fast enrollment, clear timetables, easy attendance | < 24h approval, no missed venue changes |
| Class Reps | Efficient tools, low overhead | Bulk approvals, mobile-friendly dashboard |
| Lecturers | Grade visibility, resource control, attendance record | Zero manual spreadsheet work |
| Admins | Oversight, audit trail, compliance | Full audit log, no rogue content |
| University IT | Security, uptime, data sovereignty | 99.5% uptime, zero data breach |

---

## 4. User Roles & Permissions (RBAC)

### 4.1 Global Roles (System-Wide)

| Role | Description | System Permissions |
|------|-------------|-------------------|
| **ADMIN** | University IT / Academic Office | Full CRUD on all entities; override any decision; manage users, audit logs, system settings |
| **LECTURER** | Teaching staff or TA | Create/manage offerings and assignments; grade; view analytics; cannot delete other users' content |
| **STUDENT** | Enrolled undergraduate | Request access; consume approved content; submit assignments; mark own attendance |

> **Design decision:** `CLASS_REP` is intentionally **not** a global role. It is a course-scoped Boolean flag (`enrollments.is_class_rep`) that grants elevated permissions only within the courses where it is set. This keeps the role model flat at the global level and avoids permission bleed across courses.

---

### 4.2 Course-Scoped Roles (Per Course Offering)

| Role | How Granted | Effective Permissions |
|------|-------------|----------------------|
| **Class Rep** | `enrollments.is_class_rep = TRUE` set by Lecturer or Admin | Manage enrollments, timetable, announcements, resources (both partitions), assignments, attendance |
| **Approved Student** | `enrollments.status = 'APPROVED'` | Read content; submit assignments; mark own attendance; upload to Community (→ PENDING queue) |
| **Waitlisted Student** | `enrollments.status = 'WAITLISTED'` | See course card only; auto-notified when promoted to PENDING |
| **Pending Student** | `enrollments.status = 'PENDING'` | See course card, title, and description only |
| **Rejected Student** | `enrollments.status = 'REJECTED'` | No access; can re-apply after cooldown |
| **Dropped Student** | `enrollments.status = 'DROPPED'` | No access; can re-enroll immediately |
| **Suspended Student** | `enrollments.status = 'SUSPENDED'` | No access; restored only by Admin or Lecturer |

---

### 4.3 Class Rep Extended Privileges

A student with `is_class_rep = TRUE` on **any** course gains the following elevated capabilities system-wide:

- **Course creation** — May submit new `courses` (enters `PENDING` approval state).
- **Offering creation** — May create `course_offerings` under any already-approved course (auto-approved).

Within **each course where they are Class Rep**:

- Approve/reject/waitlist enrollment requests
- Create, edit, and publish assignments
- Upload to both Official and Community resource partitions (auto-approved)
- Approve or reject Community uploads from students
- Edit timetable events, cancel sessions, trigger auto-announcements
- Initiate attendance sessions (QR and PIN)
- Broadcast announcements at any priority tier
- View limited analytics (attendance rates, submission counts)

**What Class Reps cannot do:**

- Grade student submissions (Lecturer/Admin exclusive — academic authority)
- Suspend students (Lecturer/Admin exclusive)
- Promote/revoke another student's Class Rep status
- Approve their own enrollment request
- Approve courses (only Admin/Lecturer can)
- View audit logs (Admin exclusive)

**Safeguards:**

- A student may be Class Rep for a maximum of N courses (configurable via `system_settings.max_class_rep_courses`; Admin can override per user).
- A Class Rep may have at most N courses in `PENDING` approval state at once (`system_settings.max_pending_class_rep_creations`).
- Admin can revoke `is_class_rep` at any time.
- Class Rep-created courses are invisible to students until Admin or Lecturer approves them.

---

### 4.4 Lecturer-Optional Mode

A Course Offering enters **DRAFT** status (`offering_status = 'DRAFT'`) when it has no assigned Lecturer. In this mode:

| Feature | Available? | Handled By |
|---------|-----------|-----------|
| Enrollment approval | ✅ | Class Rep |
| Timetable management | ✅ | Class Rep |
| Announcements | ✅ | Class Rep |
| Official resource uploads | ✅ | Class Rep |
| Community resource moderation | ✅ | Class Rep |
| Assignment creation | ✅ | Class Rep |
| Attendance sessions | ✅ | Class Rep |
| Grading submissions | ⏸ Deferred | Awaiting Lecturer assignment |
| Approving PENDING courses | ❌ | Admin only (no Lecturer) |

An Admin can manually set `offering_status = 'ACTIVE'` on a DRAFT offering to signal that Class Rep-only operation is intentional and permanent (e.g., a study group).

When a Lecturer is assigned to a DRAFT offering, `offering_status` auto-transitions to `ACTIVE`.

---

### 4.5 Lecturer Task Optionality

Not all courses require all Lecturer functions. The following are **optional** — the system does not require them to be completed for an offering to remain functional:

| Optional Task | Notes |
|--------------|-------|
| Assignment creation | Courses without graded work do not need this |
| Grading | Submissions accumulate; no system penalty for ungraded work |
| Office hours scheduling | The `OFFICE_HOURS` event type is optional in the timetable |
| Analytics export | Available but not required |

The following are **mandatory** (the system enforces or gates on them):

| Mandatory Task | Who Can Fulfill |
|--------------|----------------|
| Course approval (for Class Rep-created courses) | Admin or Lecturer |
| Enrollment approval | Class Rep or Lecturer (with `can_manage_enrollments = TRUE`) |
| Student suspension/restoration | Admin or Lecturer |

---

### 4.6 Permission Matrix

| Action | Admin | Lecturer (Owner) | Lecturer (Assigned, `can_manage=TRUE`) | Lecturer (Assigned, `can_manage=FALSE`) | Class Rep | Approved Student | Pending / Waitlisted |
|--------|:-----:|:----------------:|:--------------------------------------:|:---------------------------------------:|:---------:|:----------------:|:--------------------:|
| Create Course | ✅ | ✅ | ❌ | ❌ | ✅ *(pending approval)* | ❌ | ❌ |
| Approve Course | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Create Offering | ✅ | ✅ | ❌ | ❌ | ✅ *(approved course only)* | ❌ | ❌ |
| Edit Offering | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Delete Offering | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Approve Enrollment | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| Reject Enrollment | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| Waitlist Enrollment | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| Promote Class Rep | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Suspend Student | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Restore Student | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ |
| View Timetable | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| Edit Timetable | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View Resources | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| Upload Official Resource | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Upload Community Resource | ✅ | ✅ | ✅ | ✅ | ✅ *(auto-approved)* | ✅ *(→ PENDING queue)* | ❌ |
| Approve Community Resource | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| Create Assignment | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Edit Assignment | ✅ | ✅ | ✅ | ✅ | ✅ *(own only)* | ❌ | ❌ |
| Delete Assignment | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Submit Assignment | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ |
| Grade Submission | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ |
| Initiate Attendance | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Mark Own Attendance | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ |
| Manual Attendance Override | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| Broadcast Standard/Alert | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Broadcast Urgent (SMS) | ✅ | ✅ | ✅ | ❌ | ✅ | ❌ | ❌ |
| View Analytics | ✅ | ✅ | ✅ | ✅ | ✅ *(limited)* | ❌ | ❌ |
| View Audit Logs | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

---

## 5. System Configuration

### 5.1 `system_settings` Table

```sql
CREATE TABLE system_settings (
    key                VARCHAR(100) PRIMARY KEY,
    value              TEXT        NOT NULL,
    description        TEXT,
    updated_by         UUID        REFERENCES users(id),
    updated_at         TIMESTAMPTZ DEFAULT NOW()
);
```

### 5.2 Default Configuration Values

```sql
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
```

> Admin can update any row. The application reads these at runtime; no cache invalidation required beyond a short TTL (60 seconds).

---

## 6. Database Schema (PostgreSQL 15+)

### 6.1 Core Identity & Users

```sql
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
```

> **`max_class_rep_courses` resolution order:** If set on the user row, that value applies. If `NULL`, the system reads `system_settings.max_class_rep_courses`. This allows Admins to grant exceptions to specific students without changing the global default.

---

### 6.2 Academic Structure

```sql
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

-- ----------------------------------------------------------------
-- offering_status drives Lecturer-Optional Mode (§4.4)
-- DRAFT    : no Lecturer assigned; Class Rep operates solo
-- ACTIVE   : at least one Lecturer assigned (or Admin-activated)
-- ARCHIVED : end of term; read-only
-- ----------------------------------------------------------------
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
```

> **Creation flow:**
> - Admin or Lecturer creates a course → `approval_status = 'APPROVED'` immediately.
> - Class Rep creates a course → `approval_status = 'PENDING'`; Admin or Lecturer must approve before offerings can be created under it.
> - Class Rep creates an offering under an already-approved course → auto-approved; `offering_status = 'DRAFT'` until a Lecturer is assigned.

---

### 6.3 Course Staff & Enrollments

```sql
CREATE TABLE course_lecturers (
    course_offering_id     UUID        NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    lecturer_id            UUID        NOT NULL REFERENCES users(id)            ON DELETE CASCADE,
    is_primary_instructor  BOOLEAN     DEFAULT TRUE,
    -- FALSE for TAs who should not approve enrollment or suspend students
    can_manage_enrollments BOOLEAN     DEFAULT TRUE,
    assigned_at            TIMESTAMPTZ DEFAULT NOW(),
    assigned_by            UUID        REFERENCES users(id),
    PRIMARY KEY (course_offering_id, lecturer_id)
);

-- ----------------------------------------------------------------
-- ENUM includes WAITLISTED (added in v3.1)
-- ----------------------------------------------------------------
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
    re_application_eligible_at TIMESTAMPTZ,     -- populated on rejection; NULL = immediately eligible

    -- Waitlist
    waitlist_position         INT,              -- 1-based; NULL when not WAITLISTED

    -- Drop
    dropped_at                TIMESTAMPTZ,
    dropped_reason            TEXT,             -- optional; student-provided

    -- Suspension
    suspended_at              TIMESTAMPTZ,
    suspended_by              UUID              REFERENCES users(id),
    suspension_reason         TEXT,
    restored_at               TIMESTAMPTZ,
    restored_by               UUID              REFERENCES users(id),

    -- Re-enrollment tracking (visible to approvers)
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
```

---

### 6.4 Dynamic Timetable

```sql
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
```

---

### 6.5 Announcements & Notifications

```sql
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
```

---

### 6.6 Attendance System

```sql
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
    override_by          UUID        REFERENCES users(id),   -- set on MANUAL_OVERRIDE
    override_reason      TEXT,
    marked_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (session_id, student_id)
);

CREATE INDEX idx_attendance_session ON attendance_records(session_id);
CREATE INDEX idx_attendance_student ON attendance_records(student_id);
```

---

### 6.7 Resource Vaults

```sql
CREATE TYPE resource_partition AS ENUM ('OFFICIAL', 'COMMUNITY');
CREATE TYPE resource_status    AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE resources (
    id                 UUID               PRIMARY KEY DEFAULT gen_random_uuid(),
    course_offering_id UUID               NOT NULL REFERENCES course_offerings(id) ON DELETE CASCADE,
    uploaded_by        UUID               NOT NULL REFERENCES users(id),
    partition_type     resource_partition NOT NULL DEFAULT 'COMMUNITY',

    -- BUG FIX v3.1: Default is PENDING; trigger fn_set_resource_status()
    -- sets APPROVED for Admins, Lecturers, and Class Reps automatically.
    -- Student uploads remain PENDING until Class Rep approves or auto-approve fires.
    status             resource_status    NOT NULL DEFAULT 'PENDING',

    title              VARCHAR(255)       NOT NULL,
    description        TEXT,
    file_url           VARCHAR(500)       NOT NULL,
    file_name          VARCHAR(255)       NOT NULL,
    file_size_bytes    BIGINT             NOT NULL,
    mime_type          VARCHAR(100)       NOT NULL,
    download_count     INT                DEFAULT 0,
    auto_approve_at    TIMESTAMPTZ,         -- set to NOW() + interval when PENDING; NULL otherwise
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
```

---

### 6.8 Assignment Dropboxes

```sql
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

    -- BUG FIX v3.1: PostgreSQL GENERATED columns cannot reference other tables.
    -- `is_late` is a plain column, computed by trigger `trg_submission_late`
    -- on BEFORE INSERT / BEFORE UPDATE OF submitted_at.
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
```

---

### 6.9 Audit Logs

```sql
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

-- Append-only: enforced at DB user level (audit_writer role has INSERT only)
CREATE INDEX idx_audit_actor   ON audit_logs(actor_id);
CREATE INDEX idx_audit_action  ON audit_logs(action);
CREATE INDEX idx_audit_course  ON audit_logs(course_offering_id);
CREATE INDEX idx_audit_created ON audit_logs(created_at DESC);
```

---

### 6.10 Database Triggers & Functions

All business rules that must survive application-layer bugs are enforced here.

#### Trigger 1 — `trg_submission_late`: Compute `is_late`

```sql
-- BUG FIX: replaces the illegal GENERATED ALWAYS AS subquery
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
```

---

#### Trigger 2 — `trg_resource_status`: Auto-approve based on uploader role

```sql
-- BUG FIX: replaces the hardcoded DEFAULT 'APPROVED' that bypassed moderation.
-- Also enforces that students cannot upload to the OFFICIAL partition.
CREATE OR REPLACE FUNCTION fn_set_resource_status()
RETURNS TRIGGER AS $$
DECLARE
    v_uploader_role VARCHAR(20);
    v_is_class_rep  BOOLEAN;
BEGIN
    SELECT global_role INTO v_uploader_role
    FROM users WHERE id = NEW.uploaded_by;

    -- Admins and Lecturers: always auto-approved, any partition
    IF v_uploader_role IN ('ADMIN', 'LECTURER') THEN
        NEW.status        := 'APPROVED';
        NEW.auto_approve_at := NULL;
        RETURN NEW;
    END IF;

    -- Students (including Class Reps) — check course-scoped Class Rep flag
    SELECT EXISTS (
        SELECT 1 FROM enrollments
        WHERE  student_id          = NEW.uploaded_by
          AND  course_offering_id  = NEW.course_offering_id
          AND  is_class_rep        = TRUE
          AND  status              = 'APPROVED'
    ) INTO v_is_class_rep;

    -- OFFICIAL partition: only Class Reps allowed (students blocked at API; this is belt-and-suspenders)
    IF NEW.partition_type = 'OFFICIAL' AND NOT v_is_class_rep THEN
        RAISE EXCEPTION 'RBAC_VIOLATION: Students cannot upload to the OFFICIAL partition';
    END IF;

    -- Class Reps uploading to either partition: auto-approved
    IF v_is_class_rep THEN
        NEW.status          := 'APPROVED';
        NEW.auto_approve_at := NULL;
    ELSE
        -- Regular approved student uploading to COMMUNITY: enters PENDING queue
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
```

---

#### Trigger 3 — `trg_promote_waitlist`: Auto-promote next waitlisted student when a slot opens

```sql
CREATE OR REPLACE FUNCTION fn_promote_waitlist()
RETURNS TRIGGER AS $$
DECLARE
    v_capacity        INT;
    v_enrolled_count  INT;
    v_next_id         UUID;
BEGIN
    -- Only act when an APPROVED enrollment exits (drop / suspend / reject)
    IF OLD.status = 'APPROVED' AND NEW.status IN ('DROPPED', 'SUSPENDED', 'REJECTED') THEN

        SELECT max_capacity INTO v_capacity
        FROM course_offerings WHERE id = NEW.course_offering_id;

        SELECT COUNT(*) INTO v_enrolled_count
        FROM enrollments
        WHERE course_offering_id = NEW.course_offering_id AND status = 'APPROVED';

        IF v_enrolled_count < v_capacity THEN
            -- Promote the top waitlisted student to PENDING (Class Rep still approves)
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

                -- Re-number remaining waitlist positions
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
```

---

#### Trigger 4 — `trg_check_pending_course_limit`: Enforce Class Rep creation cap

```sql
CREATE OR REPLACE FUNCTION fn_check_pending_course_limit()
RETURNS TRIGGER AS $$
DECLARE
    v_user_role     VARCHAR(20);
    v_pending_count INT;
    v_max_pending   INT;
BEGIN
    SELECT global_role INTO v_user_role FROM users WHERE id = NEW.created_by;

    -- Only restrict students (i.e. Class Reps)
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
```

---

#### Trigger 5 — `trg_check_class_rep_limit`: Enforce max Class Rep assignments per student

```sql
CREATE OR REPLACE FUNCTION fn_check_class_rep_limit()
RETURNS TRIGGER AS $$
DECLARE
    v_current_count INT;
    v_max_allowed   INT;
BEGIN
    -- Only act when is_class_rep is being set to TRUE
    IF NEW.is_class_rep = TRUE AND (OLD IS NULL OR OLD.is_class_rep = FALSE) THEN

        -- Per-user override wins; fallback to system_settings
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
```

---

#### Trigger 6 — `trg_offering_status_on_lecturer`: Auto-activate offering when first Lecturer is assigned

```sql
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
```

---

#### Scheduled Job — Auto-approve stale Community Resources

This is **not** a trigger; it runs via `pg_cron` (or an equivalent background worker) every 15 minutes:

```sql
-- Approve PENDING community resources whose auto_approve_at has elapsed
UPDATE resources
SET    status       = 'APPROVED',
       moderated_at = NOW(),
       moderated_by = NULL        -- NULL indicates system auto-approval
WHERE  status           = 'PENDING'
  AND  partition_type   = 'COMMUNITY'
  AND  auto_approve_at <= NOW();
```

---

## 7. Core Features — Detailed Specifications

### 7.1 Enrollment & Access Approval Workflow

**The Most Critical UX Flow:**

```
┌─────────────────────────────────────────────────────────────┐
│  STUDENT                                                    │
│  1. Browses "Discover Classes" or searches by course code   │
│  2. Sees course card: title, lecturer, term, capacity       │
│  3. Clicks "Request to Join"                                │
│  4. Modal: "Your request will be reviewed. You'll be        │
│     notified when approved."                                │
│  5. Card changes to "Pending Approval" (amber)              │
│  6. IF offering is at max_capacity → status = WAITLISTED    │
│     Card shows "You are #N on the waitlist"                 │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│  CLASS REP / LECTURER (can_manage_enrollments = TRUE)       │
│  1. Dashboard shows "Pending Approvals" badge with count    │
│  2. Opens "Manage Students" tab                             │
│  3. List columns: name, matric, uni email, request date,    │
│     profile completeness, re_enrollment_count               │
│  4. Per-row actions: [Approve] [Reject ▼] [Waitlist]        │
│     Reject modal requires a reason:                         │
│     "Wrong section" / "Course full" / "Not enrolled" / Other│
│  5. Bulk actions: Approve All, Reject All, Export CSV        │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│  NOTIFICATIONS                                              │
│  Approved → in-app + push: "You were approved for          │
│    CSC 101 – Fall 2026"                                     │
│  Rejected → "Your request was declined.                     │
│    Reason: Course full. You can re-apply after 7 days."     │
│  Waitlisted → "You are #3 on the waitlist for CSC 101."    │
│  Promoted from waitlist → "A spot opened in CSC 101.        │
│    Your request is now under review."                        │
└─────────────────────────────────────────────────────────────┘
```

**Business Rules:**

- A student may have at most **10 simultaneous PENDING or WAITLISTED** requests (configurable; prevents spam).
- Rejected students cannot re-apply to the same offering for **7 days** (`system_settings.enrollment_rejection_cooldown_days`).
- When `max_capacity` is reached, new requests auto-enter `WAITLISTED` status with an auto-incremented `waitlist_position`.
- When an `APPROVED` student drops or is suspended, the next `WAITLISTED` student is promoted to `PENDING` automatically (Trigger 3).
- Lecturers and Admins may bypass Class Rep and directly approve or reject any request.
- Class Reps **cannot** approve their own enrollment requests.
- Lecturers assigned with `can_manage_enrollments = FALSE` (e.g., TAs without approval authority) cannot approve or reject.

---

### 7.2 Re-enrollment After Drop

Students who voluntarily drop a course may re-enroll with no mandatory cooldown period. The existing enrollment row is **updated** (not deleted and re-inserted, to preserve history and respect the `UNIQUE` constraint).

**Re-enrollment Flow:**

```
Student navigates to "My Dropped Courses"
    ↓
Sees course card with [Re-enroll] button
    ↓
Clicks [Re-enroll]
    ↓
System checks: status = 'DROPPED' AND re_enrollment_eligible_at IS NULL
              OR re_enrollment_eligible_at <= NOW()
    ↓ [Eligible]
UPDATE enrollments SET
    status                   = 'PENDING',
    re_enrollment_count      = re_enrollment_count + 1,
    last_dropped_at          = dropped_at,
    dropped_at               = NULL,
    dropped_reason           = NULL,
    requested_at             = NOW(),
    approved_by              = NULL,
    approved_at              = NULL
WHERE student_id = ? AND course_offering_id = ?
    ↓
Normal approval workflow resumes
```

**Approver Visibility:**

The "Manage Students" screen shows `re_enrollment_count` as a badge (e.g., "Re-enrolled ×2") on the student's row, so Class Reps and Lecturers have context when reviewing the request. This is informational only; there is no automatic penalty for re-enrollment.

**Admin Override:**

An Admin or Lecturer may set `re_enrollment_eligible_at` to a future date to impose a temporary ban on re-enrollment for a specific student/offering combination (e.g., disruptive behaviour). This is distinct from suspension.

---

### 7.3 Class Rep Course Creation

```
1. Class Rep navigates to "Create New Class"
   (menu item visible only when is_class_rep = TRUE on any offering)

2. Step 1: Search existing approved courses by code or title.
   → If found: select it and skip to Step 3.

3. Step 2 (new course):
   Fill: course_code, title, department, credits, description.
   Submit.
   → Course enters approval_status = 'PENDING'.
   → Trigger fn_check_pending_course_limit() fires; blocks if cap reached.
   → Admin/Lecturer sees it in "Pending Courses" dashboard.
   → Class Rep notified (in-app) when approved or rejected.

4. Step 3: Create course_offering under the approved course.
   Fill: academic_term, section, max_capacity.
   → Offering created with offering_status = 'DRAFT'.
   → Class Rep is auto-enrolled with is_class_rep = TRUE, status = 'APPROVED'.
   → Trigger fn_check_class_rep_limit() fires.
   → Lecturer can be assigned now or later.
   → If no Lecturer assigned after N hours, Admin receives alert
     (system_settings.offering_draft_lecturer_warning_h).
```

**Guardrails:**

- Max `N` pending course creations per Class Rep at any time (enforced via Trigger 4).
- Duplicate `(course_code, department)` pairs are blocked at DB level.
- Admin can edit or delete any Class Rep-created course or offering.

---

### 7.4 Dynamic Timetable & Scheduling

- **Student View:** Read-only calendar. Events colour-coded by course. Changes in the last 24 hours highlighted with an amber border.
- **Class Rep / Lecturer View:** Inline editing for venue, time, and status. Changes optionally trigger an auto-announcement ("CSC 101 moved to Hall C — today's lecture").
- **Conflict Detection:** Server warns (non-blocking) if the same venue is double-booked for the same time slot.
- **Real-time Propagation:** Timetable changes push a `timetable.updated` or `timetable.cancelled` SSE event to all subscribers of the offering.

---

### 7.5 Smart Announcements & Notifications

| Tier | Priority | Channels | Who Can Send | Use Cases |
|------|----------|----------|-------------|-----------|
| **Standard** | Low | In-app | All staff + Class Rep | New resource, graded assignment, reminder |
| **Alert** | Medium | In-app + Push | All staff + Class Rep | Deadline approaching (24h, 12h, 1h) |
| **Urgent** | High | In-app + Push + SMS | All staff + Class Rep | Venue change, class cancelled, emergency |

> SMS (Twilio) is available to Class Reps for Urgent-tier broadcasts. This was a deliberate change from v3.0, which restricted SMS to Lecturers only — Class Reps may be the only real-time contact in Lecturer-Optional Mode.

Retry policy for `FAILED` deliveries: exponential backoff (1 min → 5 min → 15 min), max 3 attempts over 2 hours. After that, status = `BOUNCED` and Admin is alerted.

---

### 7.6 Time-Sensitive Attendance

- **Session window:** Configurable (default 5 minutes via `system_settings.attendance_window_minutes`).
- **QR Code:** Signed JWT rotating every `qr_rotation_seconds` seconds. Displayed full-screen for projector.
- **PIN:** 6-digit alphanumeric; synced to JWT nonce.
- **Anti-Proxy:** Device fingerprinting (`device_fingerprint`) + Redis Set deduplication. Geolocation is supplementary (100 m default radius, skippable for indoor venues without GPS).
- **Reconciliation:** Redis Set → bulk `INSERT INTO attendance_records` after session close.
- **Manual Override:** Class Rep or Lecturer can mark a student present manually after session closes (`verification_method = 'MANUAL_OVERRIDE'`; requires `override_reason`).

---

### 7.7 Resource Vaults — Upload Policy (v3.1)

#### Who uploads what and what happens:

| Uploader | Partition | Result |
|---------|-----------|--------|
| Admin | OFFICIAL or COMMUNITY | Auto-APPROVED (Trigger 2) |
| Lecturer | OFFICIAL or COMMUNITY | Auto-APPROVED (Trigger 2) |
| Class Rep | OFFICIAL or COMMUNITY | Auto-APPROVED (Trigger 2) |
| Approved Student | COMMUNITY only | Status = PENDING; `auto_approve_at` set; enters Class Rep review queue |
| Approved Student | OFFICIAL | Blocked at API + Trigger 2 |
| Pending / Waitlisted Student | Any | Blocked at API |

#### Community Resource Moderation Flow:

```
Student uploads to Community
    ↓ status = PENDING; auto_approve_at = NOW() + 24h
Class Rep sees "Pending Resources" badge
    ↓
[Approve] → status = APPROVED; moderated_by = class_rep; moderated_at = NOW()
[Reject]  → status = REJECTED; rejection_reason recorded; student notified
[No action within 24h] → pg_cron job sets status = APPROVED (system auto-approval)
```

---

### 7.8 Assignment Dropboxes

- Countdown timers (localised to student's timezone via `assignments.timezone`).
- Hard deadline lock enforced at API layer and verified via `fn_compute_submission_late` trigger.
- Draft save supported via separate `submission_drafts` table (out of scope here; Phase 2 backlog item).
- Lecturer export: ZIP with files renamed `{matric_number}_{last_name}_{assignment_title}.{ext}`.
- Ungraded submissions visible to Lecturers on the Ungraded index (`idx_submissions_ungraded`).
- In Lecturer-Optional Mode (DRAFT offering), submissions accumulate and the assignment is marked "Pending Grader Assignment" in the UI.

---

## 8. API Specification

### 8.1 Design Principles

- RESTful resource naming: `/api/v1/{resource}`.
- Cursor-based pagination on all list endpoints (`?cursor=<opaque_cursor>&limit=<n>`).
- Standardised error envelope:

```json
{
  "error": "ENROLLMENT_COOLDOWN_ACTIVE",
  "message": "You cannot re-apply to this offering until 2026-06-15.",
  "details": {
    "re_application_eligible_at": "2026-06-15T00:00:00Z"
  }
}
```

- All timestamps in ISO 8601 UTC.
- `Content-Type: application/json` for all request/response bodies.

---

### 8.2 Authentication

- **Access token:** JWT, 15-minute expiry, signed with RS256.
- **Refresh token:** 7-day expiry, rotated on use, delivered via `HttpOnly; Secure; SameSite=Strict` cookie.
- **SSE token:** Short-lived (5-minute) JWT issued specifically for SSE connections (see §8.4).
- Password hashing: Argon2id.
- University SSO: SAML 2.0 / OAuth2 (optional, additive).

---

### 8.3 Rate Limiting

| Scope | Limit | Window |
|-------|-------|--------|
| General (per IP) | 100 requests | 1 minute |
| Enrollment requests (per student) | 5 requests | 1 minute |
| Attendance marking (per student) | 10 requests | 1 minute |
| Announcement broadcast (per user) | 10 requests | 1 hour |
| Course creation — Class Rep | 3 requests | 1 hour |
| SMS (Urgent announcements) | 5 per course | 24 hours |

Standard rate limit headers returned on all responses:

```
X-RateLimit-Limit:     100
X-RateLimit-Remaining: 87
X-RateLimit-Reset:     1717827000
```

---

### 8.4 Server-Sent Events (SSE) Specification

#### Authentication

The browser `EventSource` API does not support custom `Authorization` headers. To authenticate SSE connections, a dedicated short-lived SSE token is issued first:

```
POST /api/v1/auth/sse-token
Authorization: Bearer <access_token>

Request body:
{
  "course_offering_ids": ["uuid-1", "uuid-2"]
}

Response:
{
  "sse_token": "<signed_jwt>",
  "expires_in": 300
}
```

The SSE token encodes the user ID and the list of offering IDs it grants access to. It cannot be used for any other API call.

#### Subscription Endpoint

```
GET /api/v1/sse/subscribe?token=<sse_token>[&last_event_id=<uuid>]

Response headers:
  Content-Type:   text/event-stream
  Cache-Control:  no-cache
  X-Accel-Buffering: no
```

- `last_event_id`: If provided, the server replays all events from the last 5 minutes that the client missed (stored in Redis Sorted Set keyed by offering ID). This enables seamless reconnection.
- Heartbeat: The server sends an empty `: heartbeat` comment every 30 seconds to keep the connection alive through proxies.

#### Event Envelope

```json
{
  "event_id": "uuid",
  "type": "<event_type>",
  "course_offering_id": "uuid",
  "payload": { },
  "timestamp": "2026-06-08T10:00:00Z"
}
```

#### Event Catalog

| Event Type | Recipients | Payload Fields |
|-----------|-----------|---------------|
| `timetable.updated` | All enrolled | `event_id`, `field`, `old_value`, `new_value`, `updated_by` |
| `timetable.cancelled` | All enrolled | `event_id`, `reason` |
| `announcement.published` | Approved students | `announcement_id`, `priority`, `title`, `channels` |
| `enrollment.status_changed` | Target student only | `enrollment_id`, `new_status`, `reason` (opt.) |
| `enrollment.pending_count` | Class Reps + Lecturers | `count` |
| `attendance.session_started` | Approved students | `session_id`, `session_code`, `expires_at`, `venue` |
| `attendance.session_closed` | All enrolled | `session_id`, `total_marked` |
| `resource.published` | Approved students | `resource_id`, `partition_type`, `title` |
| `resource.pending` | Class Reps + Lecturers | `resource_id`, `uploaded_by_name`, `title` |
| `course.approval_status` | Creating Class Rep | `course_id`, `new_status`, `reason` (opt.) |
| `waitlist.promoted` | Target student | `enrollment_id`, `new_status`, `position_was` |

#### Client Reconnection

```javascript
const source = new EventSource(
    `/api/v1/sse/subscribe?token=${sseToken}`,
    { withCredentials: false }
);

source.addEventListener('message', (e) => {
    const event = JSON.parse(e.data);
    dispatch(event);
});

source.onerror = () => {
    // Browser auto-reconnects with Last-Event-ID header
    // Server replays missed events from Redis
};
```

---

### 8.5 Endpoint Index

#### Auth
```
POST   /api/v1/auth/register
POST   /api/v1/auth/login
POST   /api/v1/auth/logout
POST   /api/v1/auth/refresh
POST   /api/v1/auth/sse-token
POST   /api/v1/auth/verify-email
POST   /api/v1/auth/forgot-password
POST   /api/v1/auth/reset-password
```

#### Courses
```
GET    /api/v1/courses                          list (paginated, filterable)
POST   /api/v1/courses                          create (Admin / Lecturer / Class Rep)
GET    /api/v1/courses/:id
PATCH  /api/v1/courses/:id
DELETE /api/v1/courses/:id                      Admin only
POST   /api/v1/courses/:id/approve             Admin / Lecturer only
POST   /api/v1/courses/:id/reject              Admin / Lecturer only
```

#### Course Offerings
```
GET    /api/v1/offerings                        list
POST   /api/v1/offerings                        create
GET    /api/v1/offerings/:id
PATCH  /api/v1/offerings/:id
DELETE /api/v1/offerings/:id                    Admin / Owner Lecturer only
POST   /api/v1/offerings/:id/lecturers         assign Lecturer
DELETE /api/v1/offerings/:id/lecturers/:uid    remove Lecturer
```

#### Enrollments
```
GET    /api/v1/offerings/:id/enrollments        list (Class Rep / Lecturer / Admin)
POST   /api/v1/offerings/:id/enrollments        student requests to join
PATCH  /api/v1/enrollments/:id/approve
PATCH  /api/v1/enrollments/:id/reject
PATCH  /api/v1/enrollments/:id/waitlist
PATCH  /api/v1/enrollments/:id/drop            student drops
PATCH  /api/v1/enrollments/:id/reenroll        student re-enrolls after drop
PATCH  /api/v1/enrollments/:id/suspend         Lecturer / Admin
PATCH  /api/v1/enrollments/:id/restore         Lecturer / Admin
PATCH  /api/v1/enrollments/:id/promote-class-rep  Lecturer / Admin
PATCH  /api/v1/enrollments/:id/revoke-class-rep   Lecturer / Admin
POST   /api/v1/enrollments/bulk-approve        batch action
POST   /api/v1/enrollments/bulk-reject         batch action
```

#### Timetable
```
GET    /api/v1/offerings/:id/timetable
POST   /api/v1/offerings/:id/timetable
PATCH  /api/v1/timetable/:event_id
DELETE /api/v1/timetable/:event_id
POST   /api/v1/timetable/:event_id/cancel
```

#### Announcements
```
GET    /api/v1/offerings/:id/announcements
POST   /api/v1/offerings/:id/announcements
GET    /api/v1/announcements/:id
```

#### Attendance
```
POST   /api/v1/offerings/:id/attendance/start
POST   /api/v1/attendance/:session_id/mark
POST   /api/v1/attendance/:session_id/close
GET    /api/v1/attendance/:session_id/records
POST   /api/v1/attendance/:session_id/override   manual override
GET    /api/v1/offerings/:id/attendance/summary
```

#### Resources
```
GET    /api/v1/offerings/:id/resources
POST   /api/v1/offerings/:id/resources           upload (multipart/form-data)
GET    /api/v1/resources/:id
DELETE /api/v1/resources/:id
PATCH  /api/v1/resources/:id/approve            Class Rep / Lecturer / Admin
PATCH  /api/v1/resources/:id/reject             Class Rep / Lecturer / Admin
GET    /api/v1/offerings/:id/resources/pending  Class Rep / Lecturer / Admin
```

#### Assignments & Submissions
```
GET    /api/v1/offerings/:id/assignments
POST   /api/v1/offerings/:id/assignments         Class Rep / Lecturer / Admin
GET    /api/v1/assignments/:id
PATCH  /api/v1/assignments/:id
DELETE /api/v1/assignments/:id                   Lecturer / Admin only
POST   /api/v1/assignments/:id/submissions       student submits
GET    /api/v1/assignments/:id/submissions        Lecturer / Admin / Class Rep view
GET    /api/v1/assignments/:id/submissions/me    student view own
PATCH  /api/v1/submissions/:id/grade            Lecturer / Admin only
GET    /api/v1/assignments/:id/submissions/export  ZIP download (Lecturer / Admin)
```

#### Admin & Audit
```
GET    /api/v1/admin/audit-logs
GET    /api/v1/admin/users
PATCH  /api/v1/admin/users/:id
GET    /api/v1/admin/settings
PATCH  /api/v1/admin/settings/:key
GET    /api/v1/sse/subscribe                     SSE subscription
```

---

### 8.6 Error Reference

| Code | HTTP | When |
|------|------|------|
| `UNAUTHENTICATED` | 401 | Missing or invalid token |
| `FORBIDDEN` | 403 | Valid token but insufficient permission |
| `NOT_FOUND` | 404 | Resource does not exist or is not visible to this user |
| `VALIDATION_ERROR` | 422 | Request body fails validation |
| `ENROLLMENT_COOLDOWN_ACTIVE` | 409 | Student re-applying before cooldown expires |
| `OFFERING_AT_CAPACITY` | 409 | Course full; student auto-waitlisted |
| `CLASS_REP_LIMIT` | 409 | Student has reached max Class Rep assignments |
| `PENDING_COURSE_LIMIT` | 409 | Class Rep has reached max pending course creations |
| `DUPLICATE_ENROLLMENT` | 409 | Student already enrolled / pending |
| `STUDENT_SUSPENDED` | 403 | Suspended student attempting to access course content |
| `OFFICIAL_PARTITION_DENIED` | 403 | Non-Class Rep student attempting official upload |
| `ASSIGNMENT_DEADLINE_PASSED` | 422 | Submission after hard deadline |
| `OFFERING_ARCHIVED` | 403 | Attempt to modify an archived offering |
| `RATE_LIMIT_EXCEEDED` | 429 | Too many requests |
| `RBAC_VIOLATION` | 403 | DB-level trigger caught a policy violation |

---

## 9. RBAC Enforcement Layer

Every API request passes through the `PermissionEvaluator` middleware. The following pseudocode reflects the **corrected v3.1 logic**, including the `can_manage_enrollments` fix.

```python
class PermissionEvaluator:

    def check(self, user: User, action: str, ctx: dict) -> bool:
        """
        ctx contains: course_offering_id, resource_id, target_user_id, etc.
        Returns True to allow; raises ForbiddenError to deny.
        """
        # Admins pass all checks
        if user.global_role == 'ADMIN':
            return True

        # ── Enrollment management ──────────────────────────────────────
        if action in ('APPROVE_ENROLLMENT', 'REJECT_ENROLLMENT', 'WAITLIST_ENROLLMENT'):
            offering_id = ctx['course_offering_id']

            # FIXED: must check can_manage_enrollments flag explicitly
            lecturer_authorized = db.exists("""
                SELECT 1 FROM course_lecturers
                WHERE lecturer_id          = %(uid)s
                  AND course_offering_id   = %(oid)s
                  AND can_manage_enrollments = TRUE
            """, uid=user.id, oid=offering_id)
            if lecturer_authorized:
                return True

            class_rep = db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id          = %(uid)s
                  AND course_offering_id  = %(oid)s
                  AND is_class_rep        = TRUE
                  AND status              = 'APPROVED'
            """, uid=user.id, oid=offering_id)
            if class_rep:
                # Class Reps cannot approve their own pending enrollment
                if ctx.get('target_student_id') == user.id:
                    raise ForbiddenError("CLASS_REP_SELF_APPROVE")
                return True

            raise ForbiddenError("FORBIDDEN")

        # ── Suspend / Restore ──────────────────────────────────────────
        if action in ('SUSPEND_STUDENT', 'RESTORE_STUDENT'):
            offering_id = ctx['course_offering_id']
            if user.global_role == 'LECTURER':
                return db.exists("""
                    SELECT 1 FROM course_lecturers
                    WHERE lecturer_id = %(uid)s AND course_offering_id = %(oid)s
                """, uid=user.id, oid=offering_id)
            raise ForbiddenError("FORBIDDEN")

        # ── Course creation ────────────────────────────────────────────
        if action == 'CREATE_COURSE':
            if user.global_role == 'LECTURER':
                return True
            # Student must be Class Rep on at least one approved offering
            return db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id   = %(uid)s
                  AND is_class_rep = TRUE
                  AND status       = 'APPROVED'
                LIMIT 1
            """, uid=user.id)

        # ── Resource upload ────────────────────────────────────────────
        if action == 'UPLOAD_RESOURCE':
            offering_id    = ctx['course_offering_id']
            partition_type = ctx['partition_type']

            if user.global_role == 'LECTURER':
                return db.exists("""
                    SELECT 1 FROM course_lecturers
                    WHERE lecturer_id = %(uid)s AND course_offering_id = %(oid)s
                """, uid=user.id, oid=offering_id)

            is_class_rep = db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id = %(uid)s AND course_offering_id = %(oid)s
                  AND is_class_rep = TRUE AND status = 'APPROVED'
            """, uid=user.id, oid=offering_id)

            if partition_type == 'OFFICIAL' and not is_class_rep:
                raise ForbiddenError("OFFICIAL_PARTITION_DENIED")

            # Community: any approved student may upload (trigger handles status)
            return db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id = %(uid)s AND course_offering_id = %(oid)s
                  AND status = 'APPROVED'
            """, uid=user.id, oid=offering_id)

        # ── Assignment creation ────────────────────────────────────────
        if action == 'CREATE_ASSIGNMENT':
            offering_id = ctx['course_offering_id']
            if user.global_role == 'LECTURER':
                return db.exists("""
                    SELECT 1 FROM course_lecturers
                    WHERE lecturer_id = %(uid)s AND course_offering_id = %(oid)s
                """, uid=user.id, oid=offering_id)
            # Class Rep may also create assignments (Lecturer-Optional Mode)
            return db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id = %(uid)s AND course_offering_id = %(oid)s
                  AND is_class_rep = TRUE AND status = 'APPROVED'
            """, uid=user.id, oid=offering_id)

        # ── Grading (Lecturer/Admin exclusive) ────────────────────────
        if action == 'GRADE_SUBMISSION':
            if user.global_role != 'LECTURER':
                raise ForbiddenError("FORBIDDEN")
            return db.exists("""
                SELECT 1 FROM course_lecturers
                WHERE lecturer_id = %(uid)s AND course_offering_id = %(oid)s
            """, uid=user.id, oid=ctx['course_offering_id'])

        # ── Broadcast URGENT (SMS) ─────────────────────────────────────
        if action == 'BROADCAST_URGENT':
            offering_id = ctx['course_offering_id']
            if user.global_role == 'LECTURER':
                return db.exists("""
                    SELECT 1 FROM course_lecturers
                    WHERE lecturer_id = %(uid)s AND course_offering_id = %(oid)s
                """, uid=user.id, oid=offering_id)
            return db.exists("""
                SELECT 1 FROM enrollments
                WHERE student_id = %(uid)s AND course_offering_id = %(oid)s
                  AND is_class_rep = TRUE AND status = 'APPROVED'
            """, uid=user.id, oid=offering_id)

        raise ForbiddenError("UNKNOWN_ACTION")
```

> All permission checks are performed in the **application layer** as shown. PostgreSQL Row-Level Security (RLS) provides a secondary enforcement layer on `enrollments`, `submissions`, and `attendance_records` to prevent data leakage at the query level — not as a replacement for application-layer RBAC.

---

## 10. UI/UX Guidelines

### 10.1 Dashboard Philosophy: "Next Action Required"

Priority-ordered cards shown on login:

1. **Pending Approvals** — Class Rep/Lecturer; red badge with count
2. **Pending Community Resources** — Class Rep/Lecturer; amber badge
3. **Active Attendance Session** — pulsing green card with countdown
4. **Urgent Announcements** — last 24 hours, unread
5. **Assignments Due < 48h**
6. **Today's Timetable**
7. **Pending Enrollment Request** — Student view; "Waiting for approval…"
8. **Waitlist Position** — Student view; "#N in queue for CSC 101"
9. **Recent Resources**

### 10.2 Design System

| Token | Value |
|-------|-------|
| Background | `#0F172A` |
| Card | `#1E293B` |
| Accent | `#38BDF8` |
| Success | `#22C55E` |
| Warning | `#F59E0B` |
| Danger | `#EF4444` |
| Text primary | `#F8FAFC` |
| Text secondary | `#94A3B8` |
| Border radius | `0.75rem` |
| Transition | `200ms ease-out` |
| Font | Inter, system-ui |

- Dark mode native.
- Glassmorphism for modals only (not card backgrounds).
- WCAG 2.1 AA minimum contrast for all text.
- Skeleton loaders (not spinners) for async data.

### 10.3 Enrollment State Indicator (Student)

| Status | Card Badge | Colour | CTA |
|--------|-----------|--------|-----|
| PENDING | "Under Review" | Amber | — |
| WAITLISTED | "#N on Waitlist" | Blue | — |
| APPROVED | "Enrolled" | Green | "Go to Course" |
| REJECTED | "Not Approved" | Red | "Re-apply" (after cooldown) |
| DROPPED | "Dropped" | Grey | "Re-enroll" |
| SUSPENDED | "Suspended" | Dark Red | "Contact Lecturer" |

---

## 11. Technical Architecture

### 11.1 Stack

| Layer | Technology |
|-------|-----------|
| Frontend | Next.js 14 (App Router) |
| Backend | FastAPI (Python) or NestJS (Node.js) |
| Database | PostgreSQL 15+ |
| Cache / Queue | Redis 7+ (Streams, Sorted Sets, Sessions) |
| File Storage | AWS S3 / Cloudflare R2 |
| Push Notifications | Firebase Cloud Messaging (FCM) |
| SMS | Twilio |
| Full-Text Search | PostgreSQL `tsvector` |
| Scheduled Jobs | pg_cron (resource auto-approve) + Celery/BullMQ (notifications) |
| Auth | JWT RS256 (access) + HttpOnly cookie (refresh) |
| Real-time | Server-Sent Events (SSE) — see §8.4 |

### 11.2 Deployment

- Docker + Docker Compose (local) / Kubernetes (production)
- Managed PostgreSQL: RDS, Supabase, or Neon
- Managed Redis: Upstash or Redis Cloud
- File delivery: CloudFront or Cloudflare CDN
- CI/CD: GitHub Actions
- Monitoring: Prometheus + Grafana, Sentry, UptimeRobot

### 11.3 Scalability Targets

| Scenario | Target |
|----------|--------|
| Concurrent users | 1,000 |
| Attendance spike (500 students in 2 min) | Handled via Redis Set buffering |
| Bulk notification dispatch | 1,000 SMS/push in 30 seconds |
| Concurrent file uploads | 100 × 50 MB |
| SSE connections | 2,000 concurrent (one per open browser tab) |

---

## 12. Security & Compliance

### 12.1 Authentication

- Argon2id password hashing (time=2, memory=64MB, parallelism=1)
- Minimum password: 8 chars, 1 upper, 1 lower, 1 number
- JWT: RS256 signed, 15-minute access / 7-day rotating refresh
- SSE tokens: short-lived (5 min), scoped to specific offering IDs
- University SSO: SAML 2.0 / OAuth2 (additive, not blocking)

### 12.2 Authorization

- Application-layer `PermissionEvaluator` (§9) for all mutation endpoints
- PostgreSQL RLS on `enrollments`, `submissions`, `attendance_records` — students see only their own rows
- Audit trigger on all state-changing operations (via `audit_logs`)
- `audit_writer` DB role: INSERT only on `audit_logs` — immutable history

### 12.3 Data Protection

- AES-256 at rest (DB + S3/R2)
- TLS 1.3 in transit
- PII masked in public-facing list endpoints (matric shown only to staff)
- Optional ClamAV antivirus scan on file uploads before S3 PUT
- GDPR/CCPA: data export (JSON), soft-delete with 30-day grace period before hard delete

### 12.4 Attendance Anti-Fraud

- Rotating QR JWT (new signature every `qr_rotation_seconds`)
- Redis Set deduplication: one mark per `(session_id, device_fingerprint)` pair
- Geolocation check (optional): student must be within `allowed_radius_meters` of session coordinates
- Manual override logged with `override_reason` and `override_by`

---

## 13. Offline & Resilience

### 13.1 PWA + Service Worker

| Feature | Offline Behaviour |
|---------|------------------|
| Timetable | Cached for 24 hours |
| Announcements | Last 10 cached |
| Attendance mark | Queued in IndexedDB; retried on reconnect |
| Assignment draft | Saved to IndexedDB; synced on reconnect |
| Resource download | Previously downloaded files available offline |
| SSE | Reconnects automatically using `last_event_id` |

Sync status indicator shown persistently in header: "Online" / "Offline — changes will sync" / "Syncing…"

### 13.2 Degraded Mode

| Service Down | Behaviour |
|-------------|-----------|
| Redis | Attendance → direct PostgreSQL. Notifications queue in DB. SSE heartbeats paused. |
| S3 / R2 | Uploads blocked with user-visible message. Downloads from CDN cache still work. |
| FCM | Mark delivery as `FAILED`; retry queue activates (§7.5) |
| Twilio | Mark SMS as `FAILED`; push + in-app fallback sent immediately |
| pg_cron | Auto-approve job missed — next run catches up; no data loss |

---

## 14. Implementation Phases

### Phase 1 — Foundation + RBAC (Weeks 1–4)

- Database schema + all migrations (§6)
- All DB triggers (§6.10)
- `system_settings` seeded with defaults
- Auth (JWT + university email validation)
- User management (Admin dashboard)
- Course + offering creation (all flows)
- Enrollment request + approval workflow (including waitlist)
- Re-enrollment after drop
- Basic course discovery and listing
- Audit logging

### Phase 2 — Core Operations (Weeks 5–8)

- Timetable CRUD
- SSE subscription endpoint + event emission (§8.4)
- Announcements (all tiers, in-app only)
- Resource vault (upload, moderation queue, auto-approve job)
- Assignment dropboxes (create, submit, `is_late` trigger)
- Class Rep elevated permissions (assignment creation, official upload)
- Lecturer-Optional Mode UI indicators

### Phase 3 — Attendance & Notifications (Weeks 9–12)

- QR / PIN attendance with Redis
- Attendance reconciliation (Redis → PostgreSQL)
- FCM push notifications
- Twilio SMS for Urgent tier (Class Rep + Lecturer)
- Email notifications (optional)
- PWA offline support + IndexedDB queue
- Waitlist auto-promotion SSE events

### Phase 4 — Polish & Scale (Weeks 13–16)

- Analytics dashboards (Lecturer / Class Rep views)
- Batch export (ZIP submissions, CSV enrollment, attendance PDF)
- Performance tuning (query analysis, connection pooling)
- Security hardening + penetration testing
- WCAG 2.1 AA audit
- Documentation + Class Rep training materials
- Load testing (k6 for 500-student attendance spike, 1000 concurrent users)

---

## 15. Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| Class Rep approves fake accounts | Medium | High | University email + matric required; Admin can audit and revoke |
| Class Rep creates spam courses | Medium | Medium | PENDING approval gate; max N pending; trigger enforcement; Admin veto |
| Enrollment backlog (100+ pending) | Medium | Medium | Bulk approve UI; auto-approve for verified uni email (configurable) |
| Students sharing attendance PINs | High | Medium | Rotating JWT + device fingerprinting |
| 500-student attendance spike | Medium | High | Redis Set buffering + connection pooling; reconcile after close |
| SMS cost overruns | Medium | Medium | Twilio spend caps; Urgent tier reserved; rate limit 5/course/day |
| University SSO delays | Medium | Medium | Standalone auth works independently; SSO additive |
| Community resource abuse | Low | Medium | 24h auto-approve window; Class Rep can reject; Admin can delete |
| Ungraded submissions (no Lecturer) | Medium | Medium | DRAFT mode UI warning; deferred grading; Admin alert after N hours |
| SSE connection overload | Low | Medium | Nginx/load balancer limits per-user connections; Redis Sorted Set replays |
| Re-enrollment gaming (drop + re-enroll to bump queue) | Low | Low | `re_enrollment_count` visible to approvers; Admin can set `re_enrollment_eligible_at` |

---

## 16. Success Metrics (KPIs)

| Metric | Target |
|--------|--------|
| Enrollment approval time (Class Rep median) | < 24 hours |
| Attendance marking time (per student) | < 30 seconds |
| Assignment on-time submission rate | > 85% |
| Announcement read rate (within 4 hours) | > 90% |
| Community resource moderation time | < 12 hours (before auto-approve fires at 24h) |
| Waitlist-to-PENDING promotion time | < 5 seconds (trigger-driven) |
| App uptime | > 99.5% |
| Student NPS | > 50 |
| Support tickets (as % of active users) | < 5% |
| SSE event delivery latency (p95) | < 1 second |

---

## 17. Decision Log

| # | Decision | Rationale | Alternative Rejected |
|---|----------|-----------|---------------------|
| D-01 | `CLASS_REP` is a course-scoped flag, not a global role | Prevents permission bleed; keeps global role table flat | Fourth global role `CLASS_REP` |
| D-02 | Enrollment re-uses the same row (UPDATE, not INSERT+DELETE) | Preserves history; respects `UNIQUE(student_id, course_offering_id)` constraint | Soft-delete old row + new row |
| D-03 | `is_late` computed via trigger, not `GENERATED ALWAYS AS` | PostgreSQL generated columns cannot subquery other tables | Application-layer only (not DB-enforced) |
| D-04 | `resources.status` defaults to `PENDING`, set via trigger | Bug fix: previous `DEFAULT 'APPROVED'` bypassed moderation entirely | Partition-based defaults (complex, error-prone) |
| D-05 | SSE token is separate from access token | `EventSource` API does not support `Authorization` headers | WebSocket (heavier infrastructure) |
| D-06 | Waitlist auto-promotes to `PENDING`, not directly to `APPROVED` | Class Rep still gets to review; avoids auto-granting access | Auto-approve from waitlist |
| D-07 | Class Rep can create assignments + upload official resources | Supports Lecturer-Optional Mode; no grading authority needed | Strict Lecturer-only for all academic content |
| D-08 | Grading is Lecturer/Admin exclusive | Academic integrity; Class Reps are students who should not mark peers | Class Rep grading with Lecturer oversight |
| D-09 | `system_settings` table for all configurable limits | Admin can adjust without deployment; no code change needed | Hardcoded constants / environment variables |
| D-10 | WAITLISTED is a separate `enrollment_status` enum value | Distinct UX state; avoids PENDING ambiguity; enables waitlist-specific queries | PENDING + `waitlist_position` only |

---

## Appendices

### A. Enrollment Status State Machine

```
                    ┌─────────────────────────────┐
                    │           START             │
                    └──────────────┬──────────────┘
                                   │ Student clicks "Join"
                                   ▼
                            ┌─────────────┐
                 ┌──────────│   PENDING   │──────────────────────────┐
                 │          └──────┬──────┘                          │
                 │ Offering at     │ Class Rep / Lecturer approves   │
                 │ max_capacity    │ or rejects                      │
                 ▼                 │                                 │
          ┌────────────┐   ┌───────┴───────┐                        │
          │ WAITLISTED │   │               │                        │
          └─────┬──────┘   ▼               ▼                        │
                │      ┌────────┐     ┌──────────┐                 │
          Slot  │      │APPROVED│     │ REJECTED │                 │
          opens,│      └───┬────┘     └────┬─────┘                 │
          promoted        │                │                        │
          to PENDING      │           7-day cooldown                │
                          │                │                        │
                    ┌─────┼────────┐       └────────────────────────┘
                    │     │        │             (re-application)
                    ▼     ▼        ▼
               [Access] [Drop]  [Suspended]
                          │         │
                          │         │ Admin/Lecturer restores
                          ▼         ▼
                       DROPPED   APPROVED  ← (restored)
                          │         or
                    Immediate    REJECTED  ← (permanently removed)
                    re-enroll
                    (no cooldown)
                          │
                          └──► PENDING (re_enrollment_count++)
```

---

### B. Course Approval State Machine

```
Class Rep creates course
         │
         ▼
      PENDING ──── Admin / Lecturer reviews ───► REJECTED
         │                                           │
         │                                    Class Rep notified;
         ▼                                    cannot create offering
      APPROVED
         │
         ▼
   Class Rep can now
   create OFFERING
   (offering_status = DRAFT)
         │
         ├── Lecturer assigned ──► offering_status = ACTIVE
         │
         └── No Lecturer ──► Lecturer-Optional Mode (Class Rep operates solo)
                               Admin alerted after N hours
```

---

### C. Resource Moderation State Machine

```
Upload event
     │
     ├── Uploader = Admin or Lecturer
     │         └──► APPROVED immediately
     │
     ├── Uploader = Class Rep (for this offering)
     │         └──► APPROVED immediately
     │
     └── Uploader = Approved Student (Community partition only)
               │
               ▼
            PENDING
           auto_approve_at = NOW() + 24h
               │
      ┌────────┼───────────────┐
      ▼        ▼               ▼
  [Approve]  [Reject]     [No action
  by Class    by Class      within 24h]
  Rep/Lect    Rep/Lect          │
      │          │              ▼
  APPROVED    REJECTED    APPROVED (system)
                          moderated_by = NULL
```

---

### D. Notification Priority — Channel Matrix

| Priority | In-App | Push (FCM) | SMS (Twilio) | Email |
|----------|:------:|:----------:|:------------:|:-----:|
| STANDARD | ✅ | ❌ | ❌ | Optional |
| ALERT | ✅ | ✅ | ❌ | Optional |
| URGENT | ✅ | ✅ | ✅ | Optional |

#### Standard Payload
```json
{
  "type": "announcement",
  "priority": "STANDARD",
  "title": "Week 5 slides uploaded",
  "body": "The lecture slides for Week 5 are now available.",
  "course_offering_id": "uuid",
  "announcement_id": "uuid",
  "timestamp": "2026-06-08T10:00:00Z"
}
```

#### Urgent Payload
```json
{
  "type": "announcement",
  "priority": "URGENT",
  "title": "VENUE CHANGE — CSC 101",
  "body": "Today's 2pm lecture has moved from Hall A to Hall C.",
  "course_offering_id": "uuid",
  "announcement_id": "uuid",
  "channels": ["IN_APP", "PUSH", "SMS"],
  "action_url": "/courses/uuid/timetable",
  "timestamp": "2026-06-08T10:00:00Z"
}
```

---

### E. SSE Event Catalog (Full Reference)

See §8.4 for subscription, auth, and reconnection details.

| Event | Trigger | Key Payload Fields |
|-------|---------|-------------------|
| `timetable.updated` | Class Rep / Lecturer edits event | `event_id`, `field`, `old_value`, `new_value` |
| `timetable.cancelled` | Class Rep / Lecturer cancels event | `event_id`, `reason` |
| `announcement.published` | Announcement sent | `announcement_id`, `priority`, `title` |
| `enrollment.status_changed` | Enrollment status update | `enrollment_id`, `new_status`, `reason` |
| `enrollment.pending_count` | New enrollment request arrives | `count` |
| `waitlist.promoted` | Slot opened; student moved to PENDING | `enrollment_id`, `position_was` |
| `attendance.session_started` | Class Rep / Lecturer opens session | `session_id`, `session_code`, `expires_at` |
| `attendance.session_closed` | Session closed or expired | `session_id`, `total_marked` |
| `resource.published` | Resource approved and visible | `resource_id`, `partition_type`, `title` |
| `resource.pending` | Student uploads to Community | `resource_id`, `title` (Class Rep sees) |
| `course.approval_status` | Admin / Lecturer approves/rejects course | `course_id`, `new_status`, `reason` |

---

*Document Version: 3.1*
*Last Updated: 2026-06-08*
*Status: Ready for Technical Review*
