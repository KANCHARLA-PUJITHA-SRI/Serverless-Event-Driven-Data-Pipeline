package com.example;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;

import java.sql.Connection;
import java.sql.Statement;

/**
 * Lambda handler: com.example.DbInit::handleRequest
 * Creates the events table inside the private RDS database (safe to run repeatedly).
 * Invoked once by scripts/init-db.sh. Change the table here AND in database/schema.sql.
 */
public class DbInit implements RequestHandler<Object, String> {
    @Override
    public String handleRequest(Object input, Context context) {
        String ddl = "CREATE TABLE IF NOT EXISTS events ("
                + "event_id VARCHAR(50) PRIMARY KEY, "
                + "event_type VARCHAR(50) NOT NULL, "
                + "user_id VARCHAR(50) NOT NULL, "
                + "amount DECIMAL(10,2) NOT NULL, "
                + "event_timestamp DATETIME NOT NULL, "
                + "status VARCHAR(20) NOT NULL, "
                + "processing_time_ms BIGINT, "
                + "INDEX idx_events_timestamp (event_timestamp))";
        try (Connection c = Db.connect(); Statement s = c.createStatement()) {
            s.execute(ddl);
            context.getLogger().log("DB_INIT_OK events table is ready\n");
            return "events table is ready";
        } catch (Exception e) {
            context.getLogger().log("DB_INIT_FAILED error=" + e + "\n");
            throw new RuntimeException("DB init failed: " + e.getMessage(), e);
        }
    }
}
