package mx.boveda.backend.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.auth.AppUserRepository;
import mx.boveda.backend.auth.AuthSession;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.auth.SessionTokens;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.context.annotation.Import;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@IntegrationTest
@Import(SessionSecurityIntegrationTest.FixedClockConfig.class)
@TestPropertySource(properties = {
        "boveda.security.owner-token=synthetic-owner-token",
        "boveda.security.accountant-token=synthetic-accountant-token"
})
class SessionSecurityIntegrationTest {
    private static final Instant NOW = Instant.parse("2026-12-09T12:00:00Z");

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired AppUserRepository users;
    @Autowired AuthSessionRepository sessions;
    @Autowired SupplierRepository suppliers;
    @Autowired Clock authClock;

    @BeforeEach
    void cleanBefore() {
        cleanTables();
    }

    @AfterEach
    void cleanAfter() {
        cleanTables();
    }

    @Test
    void validSessionsAuthorizeByRoleAndExposeOnlyPublicUserFields() throws Exception {
        AppUser owner = user(Role.OWNER, "owner@example.test");
        AppUser accountant = user(Role.ACCOUNTANT, "accountant@example.test");
        String ownerToken = session(owner, NOW.plusSeconds(3600));
        String accountantToken = session(accountant, NOW.plusSeconds(3600));
        Supplier supplier = suppliers.save(new Supplier(UUID.randomUUID(), "Proveedor de prueba", "SEPOLIA", "USDC",
                "0x7A00000000000000000000000000000000000B01", mx.boveda.backend.suppliers.SupplierStatus.PENDING_VERIFICATION));

        mvc.perform(post("/api/suppliers/" + supplier.getId() + "/verify").header("Authorization", bearer(ownerToken)))
                .andExpect(status().isOk());
        mvc.perform(post("/api/suppliers/" + supplier.getId() + "/verify").header("Authorization", bearer(accountantToken)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.code").value("forbidden"));
        mvc.perform(post("/api/suppliers").header("Authorization", bearer(accountantToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Proveedor nuevo\",\"network\":\"SEPOLIA\",\"asset\":\"USDC\",\"registeredDestination\":\"0x7A00000000000000000000000000000000000B01\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/suppliers").header("Authorization", bearer(ownerToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Proveedor no permitido\",\"network\":\"SEPOLIA\",\"asset\":\"USDC\",\"registeredDestination\":\"0x7A00000000000000000000000000000000000B01\"}"))
                .andExpect(status().isForbidden());

        mvc.perform(get("/api/me").header("Authorization", bearer(ownerToken)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("owner"))
                .andExpect(jsonPath("$.user.id").value(owner.getId().toString()))
                .andExpect(jsonPath("$.user.email").value("owner@example.test"))
                .andExpect(jsonPath("$.user.displayName").value("Dueño de prueba"))
                .andExpect(jsonPath("$.user.role").value("owner"))
                .andExpect(jsonPath("$.user.createdAt").exists())
                .andExpect(jsonPath("$.user.passwordHash").doesNotExist())
                .andExpect(jsonPath("$.user.tokenHash").doesNotExist());
    }

    @Test
    void expiredRevokedUnknownAndMalformedCredentialsReturnUsual401() throws Exception {
        AppUser owner = user(Role.OWNER, "owner@example.test");
        String expired = session(owner, NOW);
        String revoked = session(owner, NOW.plusSeconds(3600));
        AuthSession revokedSession = sessions.findByTokenHash(SessionTokens.hash(revoked)).orElseThrow();
        jdbc.update("update auth_sessions set revoked_at = ? where id = ?", java.sql.Timestamp.from(NOW.minusSeconds(1)), revokedSession.getId());

        for (String authorization : List.of(bearer(expired), bearer(revoked), bearer("bvs_missing-session"),
                "Bearer ", "Basic " + SessionTokens.newToken())) {
            mvc.perform(get("/api/me").header("Authorization", authorization))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.error.code").value("unauthorized"))
                    .andExpect(jsonPath("$.error.message").value("Falta el token o no es válido."));
        }
        mvc.perform(get("/api/me").header("Authorization", bearer("ordinary-unknown-token")))
                .andExpect(status().isUnauthorized());
        assertThat(authClock.instant()).isEqualTo(NOW);
    }

    @Test
    void demoTokensKeepTheirRolesAndReturnNullUser() throws Exception {
        mvc.perform(get("/api/me").header("Authorization", bearer("synthetic-owner-token")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("owner"))
                .andExpect(jsonPath("$.user").value(org.hamcrest.Matchers.nullValue()));
        mvc.perform(get("/api/me").header("Authorization", bearer("synthetic-accountant-token")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("accountant"))
                .andExpect(jsonPath("$.user").value(org.hamcrest.Matchers.nullValue()));
    }

    @Test
    void logoutRevokesOnlyThePresentedSessionAndDemoLogoutIsNoOp() throws Exception {
        AppUser owner = user(Role.OWNER, "owner@example.test");
        String first = session(owner, NOW.plusSeconds(3600));
        String second = session(owner, NOW.plusSeconds(3600));

        mvc.perform(post("/api/auth/logout").header("Authorization", bearer(first)))
                .andExpect(status().isNoContent()).andExpect(content -> assertThat(content.getResponse().getContentAsString()).isEmpty());
        mvc.perform(get("/api/me").header("Authorization", bearer(first))).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/me").header("Authorization", bearer(second))).andExpect(status().isOk());
        mvc.perform(post("/api/auth/logout").header("Authorization", bearer("synthetic-owner-token")))
                .andExpect(status().isNoContent());
        mvc.perform(post("/api/auth/logout")).andExpect(status().isUnauthorized());
    }

    @Test
    void concurrentLogoutRequestsDoNotProduceServerErrors() throws Exception {
        AppUser owner = user(Role.OWNER, "owner@example.test");
        String token = session(owner, NOW.plusSeconds(3600));
        ExecutorService executor = Executors.newFixedThreadPool(4);
        try {
            List<CompletableFuture<MvcResult>> results = java.util.stream.IntStream.range(0, 4)
                    .mapToObj(i -> CompletableFuture.supplyAsync(() -> {
                        try {
                            return mvc.perform(post("/api/auth/logout").header("Authorization", bearer(token))).andReturn();
                        } catch (Exception e) {
                            throw new RuntimeException(e);
                        }
                    }, executor)).toList();
            for (CompletableFuture<MvcResult> result : results) {
                assertThat(result.join().getResponse().getStatus()).isIn(204, 401);
            }
        } finally {
            executor.shutdownNow();
        }
    }

    @Test
    void databaseStoresOnlyTokenHashAndAuthenticationErrorsDoNotEchoSecrets() throws Exception {
        AppUser owner = user(Role.OWNER, "owner@example.test");
        String token = session(owner, NOW.plusSeconds(3600));
        assertThat(jdbc.queryForObject("select token_hash from auth_sessions", String.class))
                .isEqualTo(SessionTokens.hash(token)).doesNotContain(token);
        MvcResult result = mvc.perform(get("/api/me").header("Authorization", bearer("bvs_sensitive-synthetic-value")))
                .andExpect(status().isUnauthorized()).andReturn();
        assertThat(result.getResponse().getContentAsString()).doesNotContain("sensitive-synthetic-value", token,
                owner.getEmail(), owner.getPasswordHash());
    }

    private AppUser user(Role role, String email) {
        return users.save(new AppUser(email, role == Role.OWNER ? "Dueño de prueba" : "Contador de prueba",
                "synthetic-password-hash", role));
    }

    private String session(AppUser user, Instant expiresAt) {
        String token = SessionTokens.newToken();
        sessions.save(new AuthSession(user, SessionTokens.hash(token), NOW.minusSeconds(10), expiresAt));
        return token;
    }

    private static String bearer(String token) { return "Bearer " + token; }

    private void cleanTables() {
        jdbc.update("delete from auth_sessions");
        jdbc.update("delete from app_users");
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from supplier_events");
        jdbc.update("delete from supplier_destination_changes");
        jdbc.update("delete from suppliers");
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary Clock fixedAuthClock() { return Clock.fixed(NOW, ZoneOffset.UTC); }
    }
}
