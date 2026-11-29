package com.example;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.APIGatewayV2HTTPEvent;
import com.amazonaws.services.lambda.runtime.events.APIGatewayV2HTTPResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import software.amazon.awssdk.http.urlconnection.UrlConnectionHttpClient;
import software.amazon.awssdk.services.sqs.SqsClient;
import software.amazon.awssdk.services.sqs.model.GetQueueAttributesRequest;
import software.amazon.awssdk.services.sqs.model.QueueAttributeName;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.Map;

/**
 * Lambda handler: com.example.MetricsHandler::handleRequest  (GET /metrics)
 * Read-only. Returns queue depth / DLQ count from SQS and totals from MySQL.
 */
public class MetricsHandler
        implements RequestHandler<APIGatewayV2HTTPEvent, APIGatewayV2HTTPResponse> {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final SqsClient SQS = SqsClient.builder()
            .httpClient(UrlConnectionHttpClient.create()).build();

    @Override
    public APIGatewayV2HTTPResponse handleRequest(APIGatewayV2HTTPEvent req, Context ctx) {
        try {
            ObjectNode out = MAPPER.createObjectNode();

            // ---- SQS ----
            int[] main = depth(Db.requiredEnv("MAIN_QUEUE_URL"));
            int[] dlq = depth(Db.requiredEnv("DLQ_URL"));
            out.put("queueDepth", main[0]);
            out.put("inFlight", main[1]);
            out.put("dlqCount", dlq[0]);

            // ---- MySQL ----
            long processed;
            try (Connection c = Db.connect()) {

                try (Statement s = c.createStatement();
                     ResultSet r = s.executeQuery(
                         "SELECT COUNT(*), COALESCE(AVG(processing_time_ms),0) FROM events")) {
                    r.next();
                    processed = r.getLong(1);
                    out.put("processed", processed);
                    out.put("avgProcessingMs", Math.round(r.getDouble(2)));
                }

                ArrayNode byType = out.putArray("byType");
                try (Statement s = c.createStatement();
                     ResultSet r = s.executeQuery(
                         "SELECT event_type, COUNT(*) FROM events GROUP BY event_type")) {
                    while (r.next()) {
                        byType.addObject().put("type", r.getString(1)).put("count", r.getLong(2));
                    }
                }

                ArrayNode recent = out.putArray("recent");
                try (Statement s = c.createStatement();
                     ResultSet r = s.executeQuery(
                         "SELECT event_id, event_type, user_id, amount, event_timestamp, status, "
                       + "processing_time_ms FROM events ORDER BY event_timestamp DESC LIMIT 10")) {
                    while (r.next()) {
                        recent.addObject()
                              .put("eventId", r.getString(1))
                              .put("eventType", r.getString(2))
                              .put("userId", r.getString(3))
                              .put("amount", r.getBigDecimal(4))
                              .put("timestamp", r.getTimestamp(5).toString())
                              .put("status", r.getString(6))
                              .put("processingMs", r.getLong(7));
                    }
                }
            }

            out.put("received", processed + dlq[0] + main[0] + main[1]);
            out.put("generatedAt", System.currentTimeMillis());

            return response(200, MAPPER.writeValueAsString(out));
        } catch (Exception e) {
            ctx.getLogger().log("METRICS_FAILED error=" + e + "\n");
            return response(500, "{\"error\":\"metrics unavailable\"}");
        }
    }

    private static int[] depth(String queueUrl) {
        Map<QueueAttributeName, String> a = SQS.getQueueAttributes(
                GetQueueAttributesRequest.builder()
                        .queueUrl(queueUrl)
                        .attributeNames(
                            QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES,
                            QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES_NOT_VISIBLE)
                        .build()).attributes();
        return new int[] {
            Integer.parseInt(a.get(QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES)),
            Integer.parseInt(a.get(QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES_NOT_VISIBLE))
        };
    }

    private static APIGatewayV2HTTPResponse response(int status, String body) {
        return APIGatewayV2HTTPResponse.builder()
                .withStatusCode(status)
                .withHeaders(Map.of("Content-Type", "application/json"))
                .withBody(body)
                .build();
    }
}
