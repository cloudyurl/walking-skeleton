CREATE TABLE greeting (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    message    VARCHAR(200) NOT NULL,
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

INSERT INTO greeting (message)
VALUES ('Hello World from PostgreSQL'),
       ('Every request here carries a correlation ID');
