package com.kharcha.kharcha.auth;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.Repository;

@Entity
class AppUser {
    @Id UUID id;
    String email;
    String fullName;
    String passwordHash;
    String googleSubject;
    boolean emailVerified;
    String verificationHash;
    Instant verificationUntil;
    UUID sessionId;
    String refreshHash;
    Instant refreshUntil;
    String resetHash;
    Instant resetUntil;

    void revoke() {
        sessionId = null;
        refreshHash = null;
        refreshUntil = null;
    }
}

interface Users extends Repository<AppUser, UUID> {
    @Modifying
    @Query(value = """
        insert into app_user(id,email,full_name,password_hash)
        values (:id,:email,:name,:hash) on conflict(email) do nothing
        """, nativeQuery = true)
    int insert(UUID id, String email, String name, String hash);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AppUser> findByEmail(String email);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AppUser> findByRefreshHash(String hash);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AppUser> findByResetHash(String hash);
    @Modifying
    @Query(value = """
        insert into app_user(id,email,full_name,google_subject,email_verified)
        values (:id,:email,:name,:subject,true) on conflict do nothing
        """, nativeQuery = true)
    int insertGoogle(UUID id, String email, String name, String subject);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AppUser> findByGoogleSubject(String subject);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AppUser> findByVerificationHash(String hash);
    Optional<AppUser> findByIdAndSessionId(UUID id, UUID sessionId);
}
