package com.example;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.SQSBatchResponse;
import com.amazonaws.services.lambda.runtime.events.SQSEvent;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;

/** Lambda handler: com.example.EventProcessor::handleRequest (SQS trigger). */
public class EventProcessor implements RequestHandler<SQSEvent, SQSBatchResponse> {
    private static final ObjectMapper MAPPER = new ObjectMapper();

    @Override
    public SQSBatchResponse handleRequest(SQSEvent event, Context context) {
        List<SQSBatchResponse.BatchItemFailure> failures = new ArrayList<>();

        for (SQSEvent.SQSMessage message : event.getRecords()) {
            try {
                processMessage(message.getBody(), context);
            } catch (Exception e) {
                context.getLogger().log("EVENT_PROCESSING_FAILED messageId="
                        + message.getMessageId() + " error=" + e.getMessage() + "\n");
                failures.add(new SQSBatchResponse.BatchItemFailure(message.getMessageId()));
            }
        }
        return new SQSBatchResponse(failures);
    }

    private void processMessage(String body, Context context) throws Exception {
        long start = System.currentTimeMillis();
        JsonNode data = MAPPER.readTree(body);

        String eventId = requiredText(data, "eventId");
        String eventType = requiredText(data, "eventType");
        String userId = requiredText(data, "userId");

        JsonNode amountNode = data.get("amount");
        if (amountNode == null || amountNode.isNull() || !amountNode.isNumber()) {
            throw new IllegalArgumentException("amount is required and must be numeric");
        }
        BigDecimal amount = amountNode.decimalValue();

        String timestampText = requiredText(data, "timestamp");
        LocalDateTime eventTime;
        try {
            // Expected format: 2026-09-20T10:00:00
            eventTime = LocalDateTime.parse(timestampText);
        } catch (DateTimeParseException ex) {
            throw new IllegalArgumentException("timestamp must use yyyy-MM-dd'T'HH:mm:ss", ex);
        }

        String sql = "INSERT INTO events "
                + "(event_id, event_type, user_id, amount, event_timestamp, status, processing_time_ms) "
                + "VALUES (?, ?, ?, ?, ?, ?, ?)";

        try (Connection connection = Db.connect();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, eventId);
            statement.setString(2, eventType);
            statement.setString(3, userId);
            statement.setBigDecimal(4, amount);
            statement.setTimestamp(5, Timestamp.valueOf(eventTime));
            statement.setString(6, "PROCESSED");
            statement.setLong(7, System.currentTimeMillis() - start);
            statement.executeUpdate();
        }

        context.getLogger().log("DATABASE_INSERT_SUCCESS eventId=" + eventId + "\n");
    }

    private static String requiredText(JsonNode data, String field) {
        JsonNode value = data.get(field);
        if (value == null || value.isNull() || !value.isTextual()
                || value.asText().trim().isEmpty()) {
            throw new IllegalArgumentException("Missing or invalid field: " + field);
        }
        return value.asText().trim();
    }
}
