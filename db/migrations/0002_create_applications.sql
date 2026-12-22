CREATE TABLE IF NOT EXISTS applications (
    id                 uuid PRIMARY KEY,
    company            text NOT NULL,
    role               text NOT NULL,
    posting_url        text,
    source             text,
    status             text NOT NULL,
    applied_at         date,
    follow_up_on       date,
    resume_version_id  uuid REFERENCES resume_versions (id)
);