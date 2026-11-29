-- Reference copy of the table. The deployed stack creates it for you via scripts/init-db.sh
-- (DbInit.java). Use this file only if you want to run it manually in MySQL Workbench.
CREATE DATABASE IF NOT EXISTS event_pipeline;
USE event_pipeline;

CREATE TABLE IF NOT EXISTS events (
    event_id VARCHAR(50) PRIMARY KEY,
    event_type VARCHAR(50) NOT NULL,
    user_id VARCHAR(50) NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    event_timestamp DATETIME NOT NULL,
    status VARCHAR(20) NOT NULL,
    processing_time_ms BIGINT,
    INDEX idx_events_timestamp (event_timestamp)
);

SHOW TABLES;
SELECT * FROM events;
