package com.kharcha.kharcha.groups;

import com.google.auth.oauth2.GoogleCredentials;
import java.net.URI;
import java.net.http.*;
import java.time.Duration;
import java.util.Map;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.*;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

@Component
@EnableScheduling
@Profile("!test")
class PushDispatcher {
    private static final URI ENDPOINT = URI.create(
        "https://fcm.googleapis.com/v1/projects/kharcha-519108/messages:send");
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final InboxRepository inbox;
    private final JsonMapper mapper;
    private GoogleCredentials credentials;

    PushDispatcher(InboxRepository inbox, JsonMapper mapper) {
        this.inbox = inbox;
        this.mapper = mapper;
    }

    @Scheduled(fixedDelay=10000)
    void dispatch() {
        for (var target : inbox.claim()) {
            try {
                if (credentials == null) credentials = GoogleCredentials.getApplicationDefault()
                    .createScoped("https://www.googleapis.com/auth/firebase.messaging");
                credentials.refreshIfExpired();
                var payload = Map.of("message",Map.of("token",target.token(),
                    "android",Map.of("priority","HIGH","ttl","3600s"),
                    "data",Map.of("binding",target.binding().toString(),"event",target.event().toString())));
                var request = HttpRequest.newBuilder(ENDPOINT).timeout(Duration.ofSeconds(10))
                    .header("Authorization","Bearer "+credentials.getAccessToken().getTokenValue())
                    .header("Content-Type","application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(payload))).build();
                var response = http.send(request,HttpResponse.BodyHandlers.ofString());
                if (response.statusCode()==404 && response.body().contains("UNREGISTERED")) inbox.revoke(target);
                else if (response.statusCode()!=200) warn();
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return;
            } catch (Exception e) {
                warn();
            }
        }
    }

    private void warn() {
        System.getLogger("FCM").log(System.Logger.Level.WARNING,"Push unavailable. Activity retained.");
    }
}
