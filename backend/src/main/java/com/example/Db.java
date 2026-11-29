package com.example;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

/**
 * Single place that builds the MySQL connection.
 * All values come from Lambda environment variables (set from config/config.env
 * by scripts/deploy.sh, or manually in Lambda > Configuration > Environment variables).
 *
 * To change the database: change the DB_* values in config.env and redeploy.
 * To change the JDBC options (timeouts, SSL, etc.): edit jdbcUrl() below.
 */
public final class Db {
    private Db() {}

    public static String jdbcUrl() {
        return "jdbc:mysql://" + requiredEnv("DB_HOST") + ":"
                + System.getenv().getOrDefault("DB_PORT", "3306") + "/"
                + requiredEnv("DB_NAME")
                + "?connectTimeout=5000&socketTimeout=10000";
    }

    public static Connection connect() throws SQLException {
        return DriverManager.getConnection(
                jdbcUrl(), requiredEnv("DB_USERNAME"), requiredEnv("DB_PASSWORD"));
    }

    public static String requiredEnv(String name) {
        String value = System.getenv(name);
        if (value == null || value.trim().isEmpty()) {
            throw new IllegalStateException("Missing environment variable: " + name);
        }
        return value;
    }
}
