CREATE INDEX ASYNC IF NOT EXISTS ix_applications_status_follow_up_on
    ON applications (status, follow_up_on);