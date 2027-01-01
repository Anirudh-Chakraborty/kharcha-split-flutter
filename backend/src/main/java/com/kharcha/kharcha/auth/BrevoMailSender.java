package com.kharcha.kharcha.auth;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.mail.MailSendException;
import org.springframework.mail.MailSender;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

@Component
@Profile("prod")
final class BrevoMailSender implements MailSender {
    private final HttpClient client;
    private final URI endpoint;
    private final String key;
    private final String from;
    private final ObjectMapper json = new ObjectMapper();

    @Autowired
    BrevoMailSender(@Value("${BREVO_API_KEY:}") String key, @Value("${MAIL_FROM:}") String from) {
        this(key, from, URI.create("https://api.brevo.com/v3/smtp/email"));
    }

    BrevoMailSender(String key, String from, URI endpoint) {
        if (key.isBlank() || from.isBlank()) {
            throw new IllegalStateException("BREVO_API_KEY and MAIL_FROM are required");
        }
        this.key = key;
        this.from = from;
        this.endpoint = endpoint;
        client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    }

    @Override
    public void send(SimpleMailMessage... messages) {
        for (var message : messages) {
            try {
                var payload = Map.of(
                    "sender", Map.of("email", from),
                    "to", List.of(Map.of("email", message.getTo()[0])),
                    "subject", message.getSubject(),
                    "textContent", message.getText());
                var request = HttpRequest.newBuilder(endpoint)
                    .timeout(Duration.ofSeconds(10))
                    .header("api-key", key)
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofByteArray(json.writeValueAsBytes(payload)))
                    .build();
                var response = client.send(request, HttpResponse.BodyHandlers.discarding());
                if (response.statusCode() == 201) continue;
            } catch (InterruptedException interrupted) {
                Thread.currentThread().interrupt();
            } catch (IOException | RuntimeException ignored) {
                // Transport and serialization errors can contain credentials or message content.
            }
            throw new MailSendException("Brevo delivery failed");
        }
    }
}
