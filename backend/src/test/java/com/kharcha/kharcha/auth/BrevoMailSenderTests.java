package com.kharcha.kharcha.auth;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.net.URI;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.mail.MailSendException;
import org.springframework.mail.SimpleMailMessage;
import tools.jackson.databind.ObjectMapper;
import static org.junit.jupiter.api.Assertions.*;

class BrevoMailSenderTests {
    @Test void requiresProductionSettings() {
        assertThrows(IllegalStateException.class, () -> new BrevoMailSender("", "sender@example.test"));
        assertThrows(IllegalStateException.class, () -> new BrevoMailSender("test-key", " "));
    }

    @Test void postsTransactionalJsonAndDiscardsProviderErrors() throws Exception {
        var server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        var body = new AtomicReference<byte[]>();
        server.createContext("/v3/smtp/email", exchange -> {
            try (exchange) {
                var headers = exchange.getRequestHeaders();
                if ("POST".equals(exchange.getRequestMethod())
                        && "test-key".equals(headers.getFirst("api-key"))
                        && "application/json".equals(headers.getFirst("Content-Type"))
                        && body.compareAndSet(null, exchange.getRequestBody().readAllBytes())) {
                    exchange.sendResponseHeaders(201, -1);
                } else {
                    exchange.sendResponseHeaders(429, 0);
                    exchange.getResponseBody().write("test-key secret-code".getBytes());
                }
            }
        });
        server.start();
        try {
            var sender = new BrevoMailSender("test-key", "sender@example.test",
                URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/v3/smtp/email"));
            var message = new SimpleMailMessage();
            message.setTo("user@example.test");
            message.setSubject("Verify");
            message.setText("Paste\nsecret-code");
            sender.send(message);
            var json = new ObjectMapper().readTree(body.get());
            assertEquals("sender@example.test", json.at("/sender/email").asString());
            assertEquals("user@example.test", json.at("/to/0/email").asString());
            assertEquals("Verify", json.get("subject").asString());
            assertEquals(message.getText(), json.get("textContent").asString());
            var error = assertThrows(MailSendException.class, () -> sender.send(message));
            assertEquals("Brevo delivery failed", error.getMessage());
            assertNull(error.getCause());
        } finally {
            server.stop(0);
        }
    }
}
