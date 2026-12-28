package com.kharcha.kharcha.auth;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.PosixFilePermissions;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.mail.MailSendException;
import org.springframework.mail.MailSender;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.stereotype.Component;

@Component
@Profile("local-inbox & !prod & !production")
final class LocalInbox implements MailSender {
    LocalInbox(@Value("${server.address:}") String address) {
        if (!"127.0.0.1".equals(address)) {
            throw new IllegalStateException("Local inbox requires loopback");
        }
    }

    @Override
    public void send(SimpleMailMessage... messages) {
        for (var message : messages) {
            var recipients = message.getTo();
            if (recipients == null || recipients.length != 1
                    || !recipients[0].matches("[a-z0-9._+-]+@example\\.test")) continue;
            try {
                var file = Files.createTempFile(Path.of(".env.inbox"), "mail-", ".txt",
                    PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rw-------")));
                Files.writeString(file, recipients[0] + "\n" + message.getSubject() + "\n" + message.getText());
            } catch (IOException error) {
                throw new MailSendException("Local delivery failed", error);
            }
        }
    }
}
