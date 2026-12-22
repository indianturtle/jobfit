CREATE UNIQUE INDEX ASYNC IF NOT EXISTS ux_fit_analyses_input_hash
    ON fit_analyses (input_hash);