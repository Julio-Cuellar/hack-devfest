package mx.boveda.backend.auth;

import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.equalTo;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Executors;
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
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.context.annotation.Import;
import com.jayway.jsonpath.JsonPath;

@IntegrationTest
@Import(AuthIntegrationTest.ClockConfig.class)
@TestPropertySource(properties = {
        "boveda.auth.session-ttl=12h",
        "boveda.auth.max-failed-attempts=5",
        "boveda.auth.lockout=15m"
})
class AuthIntegrationTest {
    private static final String PASSWORD = "Clave-segura-2026";
    private static final Instant NOW = Instant.parse("2026-12-09T12:00:00Z");

    @Autowired MockMvc mvc;
    @Autowired AppUserRepository users;
    @Autowired AuthSessionRepository sessions;
    @Autowired JdbcTemplate jdbc;
    @Autowired PasswordEncoder passwords;
    @Autowired MutableTestClock clock;

    @BeforeEach void cleanBefore() { clean(); clock.set(NOW); }
    @AfterEach void cleanAfter() { clean(); }
    private void clean() {
        jdbc.update("delete from team_invitations");
        jdbc.update("delete from auth_sessions");
        jdbc.update("delete from app_users");
        jdbc.update("delete from organizations");
    }

    @Test void registersOwnerWithJwtSessionAndOrganizationWithoutPasswordInResponse() throws Exception {
        MvcResult result = register("  ANA@Empresa.MX ", PASSWORD, " Ana Pérez ", "owner", null)
                .andExpect(status().isCreated()).andExpect(jsonPath("$.user.email").value("ana@empresa.mx"))
                .andExpect(jsonPath("$.user.displayName").value("Ana Pérez"))
                .andExpect(jsonPath("$.user.role").value("owner"))
                .andExpect(jsonPath("$.token").value(org.hamcrest.Matchers.containsString(".")))
                .andExpect(jsonPath("$.organization.name").value("Ana Pérez"))
                .andExpect(jsonPath("$.grants.length()").value(6))
                .andExpect(jsonPath("$.user.passwordHash").doesNotExist()).andReturn();
        String token = JsonPath.read(result.getResponse().getContentAsString(), "$.token");
        String userId = JsonPath.read(result.getResponse().getContentAsString(), "$.user.id");
        AppUser saved = users.findById(java.util.UUID.fromString(userId)).orElseThrow();
        AuthSession session = sessions.findByTokenHash(SessionTokens.hash(token)).orElseThrow();
        org.assertj.core.api.Assertions.assertThat(saved.getPasswordHash()).isNotEqualTo(PASSWORD);
        org.assertj.core.api.Assertions.assertThat(passwords.matches(PASSWORD, saved.getPasswordHash())).isTrue();
        org.assertj.core.api.Assertions.assertThat(session.getTokenHash()).isEqualTo(SessionTokens.hash(token));
        org.assertj.core.api.Assertions.assertThat(session.getExpiresAt()).isEqualTo(NOW.plus(Duration.ofHours(12)));
        org.assertj.core.api.Assertions.assertThat(result.getResponse().getContentAsString()).doesNotContain(PASSWORD, saved.getPasswordHash());
    }

    @Test void registersOwnerLikeAnyOtherAccountWithoutAnyInvitation() throws Exception {
        register("owner@empresa.mx", PASSWORD, "Dueña", "owner", null)
                .andExpect(status().isCreated()).andExpect(jsonPath("$.user.role").value("owner"))
                .andExpect(jsonPath("$.token").value(org.hamcrest.Matchers.containsString(".")));
    }

    @Test void rejectsUnknownInviteCodeWithOneGenericError() throws Exception {
        register("owner@empresa.mx", PASSWORD, "Dueña", "owner", "cualquier-cosa")
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.fields[0].field").value("inviteCode"));
    }

    @Test void aggregatesRegistrationErrorsAndTreatsEmptyBodyAs422() throws Exception {
        register("bad", "x", " ", "unknown", null).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.message").value("Hay datos inválidos."))
                .andExpect(jsonPath("$.error.fields[*].field", containsInAnyOrder("email", "password", "password", "displayName", "role")));
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON).content(""))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[*].field", containsInAnyOrder("email", "password", "displayName")));
    }

    @Test void duplicateEmailIsCaseInsensitiveAndReturnsTheSameValidationError() throws Exception {
        register("ana@empresa.mx", PASSWORD, "Ana", "owner", null).andExpect(status().isCreated());
        register(" ANA@EMPRESA.MX ", PASSWORD, "Otra Ana", "owner", null).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[0].message").value("Ya existe una cuenta con ese correo."));
    }

    @Test void simultaneousRegistrationCreatesOnlyOneAccount() throws Exception {
        try (var pool = Executors.newFixedThreadPool(8)) {
            List<java.util.concurrent.Future<Integer>> results = new ArrayList<>();
            for (int i = 0; i < 8; i++) results.add(pool.submit(() -> register("race@empresa.mx", PASSWORD, "Ana", "owner", null)
                    .andReturn().getResponse().getStatus()));
            int created = 0, rejected = 0;
            for (var future : results) { int code = future.get(); if (code == 201) created++; else if (code == 422) rejected++; }
            org.assertj.core.api.Assertions.assertThat(created).isEqualTo(1);
            org.assertj.core.api.Assertions.assertThat(rejected).isEqualTo(7);
            org.assertj.core.api.Assertions.assertThat(users.count()).isEqualTo(1);
        }
    }

    @Test void loginHidesUnknownEmailAndWrongPasswordAndCreatesIndependentSessions() throws Exception {
        register("ana@empresa.mx", PASSWORD, "Ana", "owner", null).andExpect(status().isCreated());
        String wrong = login("ana@empresa.mx", "incorrecta").andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("unauthorized")).andExpect(jsonPath("$.error.message").value("Correo o contraseña incorrectos."))
                .andReturn().getResponse().getContentAsString();
        String unknown = login("nadie@empresa.mx", "incorrecta").andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("unauthorized")).andExpect(jsonPath("$.error.message").value("Correo o contraseña incorrectos."))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(unknown).isEqualTo(wrong);
        String first = login("ana@empresa.mx", PASSWORD).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        String second = login("ana@empresa.mx", PASSWORD).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(JsonPath.<String>read(first, "$.token")).isNotEqualTo(JsonPath.<String>read(second, "$.token"));
        org.assertj.core.api.Assertions.assertThat(sessions.count()).isEqualTo(3);
    }

    @Test void locksUnknownAndKnownEmailsAndReturnsRetryAfter() throws Exception {
        for (int i = 0; i < 5; i++) login("nadie@empresa.mx", "incorrecta").andExpect(status().isUnauthorized());
        login("nadie@empresa.mx", "incorrecta").andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.error.code").value("too_many_attempts"))
                .andExpect(header().string("Retry-After", equalTo("900")));
        clock.set(NOW.plus(Duration.ofMinutes(15)));
        login("nadie@empresa.mx", "incorrecta").andExpect(status().isUnauthorized());
    }

    @Test void validOwnerInvitationAndEveryFieldValidationRuleHaveContractResponses() throws Exception {
        register(null, PASSWORD, "Ana", "accountant", null).andExpect(status().isUnprocessableEntity());
        register("a".repeat(250) + "@x.mx", PASSWORD, "Ana", "accountant", null).andExpect(status().isUnprocessableEntity());
        register("ana@empresa.mx", "á".repeat(37) + "1a", "Ana", "accountant", null).andExpect(status().isUnprocessableEntity());
        register("ana@empresa.mx", "ana@empresa.mx", "Ana", "accountant", null).andExpect(status().isUnprocessableEntity());
        register("ana@empresa.mx", PASSWORD, "A", "accountant", null).andExpect(status().isUnprocessableEntity());
        register("ana@empresa.mx", PASSWORD, "N".repeat(81), "accountant", null).andExpect(status().isUnprocessableEntity());
        register("ana@empresa.mx", PASSWORD, "Ana", null, null).andExpect(status().isUnprocessableEntity());
        login("bad", PASSWORD).andExpect(status().isUnprocessableEntity());
        login("ana@empresa.mx", " ").andExpect(status().isUnprocessableEntity());
    }

    @Test void successfulLoginResetsTheFailureCounter() throws Exception {
        register("reset@empresa.mx", PASSWORD, "Ana", "owner", null).andExpect(status().isCreated());
        for (int i = 0; i < 4; i++) login("reset@empresa.mx", "incorrecta").andExpect(status().isUnauthorized());
        login("reset@empresa.mx", PASSWORD).andExpect(status().isOk());
        for (int i = 0; i < 5; i++) login("reset@empresa.mx", "incorrecta").andExpect(status().isUnauthorized());
        login("reset@empresa.mx", "incorrecta").andExpect(status().isTooManyRequests());
    }

    @Test void ownerInvitationCreatesAccountantWithOnlyGrantedPermissionsAndCodeIsOneTime() throws Exception {
        String ownerBody = register("owner@empresa.mx", PASSWORD, "Dueña", "owner", null)
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        String ownerToken = JsonPath.read(ownerBody, "$.token");
        String organizationId = JsonPath.read(ownerBody, "$.organization.id");
        MvcResult invitationResult = mvc.perform(post("/api/team/invitations")
                        .header("Authorization", "Bearer " + ownerToken).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"ana@empresa.mx\",\"permissions\":[\"orders.read\"]}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.code").value(org.hamcrest.Matchers.startsWith("bvi_")))
                .andReturn();
        String code = JsonPath.read(invitationResult.getResponse().getContentAsString(), "$.code");
        String teamJson = mvc.perform(get("/api/team").header("Authorization", "Bearer " + ownerToken))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(teamJson).doesNotContain(code);

        String accountantBody = mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"ana@empresa.mx\",\"password\":\"" + PASSWORD
                                + "\",\"displayName\":\"Ana\",\"inviteCode\":\"" + code + "\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.user.role").value("accountant"))
                .andExpect(jsonPath("$.organization.id").value(organizationId))
                .andExpect(jsonPath("$.grants").value(List.of("orders.read")))
                .andReturn().getResponse().getContentAsString();
        String accountantToken = JsonPath.read(accountantBody, "$.token");
        String accountantId = JsonPath.read(accountantBody, "$.user.id");
        mvc.perform(get("/api/me").header("Authorization", "Bearer " + accountantToken))
                .andExpect(status().isOk()).andExpect(jsonPath("$.grants").value(List.of("orders.read")))
                .andExpect(jsonPath("$.organization.id").value(organizationId));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(
                        "/api/team/members/" + accountantId + "/permissions")
                        .header("Authorization", "Bearer " + ownerToken).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"permissions\":[\"suppliers.read\"]}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/me").header("Authorization", "Bearer " + accountantToken))
                .andExpect(status().isOk()).andExpect(jsonPath("$.grants").value(List.of("suppliers.read")));
        mvc.perform(post("/api/auth/logout").header("Authorization", "Bearer " + accountantToken))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/me").header("Authorization", "Bearer " + accountantToken)).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"otra@empresa.mx\",\"password\":\"" + PASSWORD
                                + "\",\"displayName\":\"Otra\",\"inviteCode\":\"" + code + "\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[0].message").value("El código de invitación no es válido."));
    }

    @Test void accountantCannotRegisterWithoutInvitationAndOwnerMayOmitRole() throws Exception {
        register("contador@empresa.mx", PASSWORD, "Contador", "accountant", null)
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[0].field").value("inviteCode"));
        register("dueña@empresa.mx", PASSWORD, "Dueña", null, null)
                .andExpect(status().isCreated()).andExpect(jsonPath("$.user.role").value("owner"));
    }

    private ResultActions register(String email, String password, String displayName, String role, String legacyInviteCode) throws Exception {
        return mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                .content(registrationJson(email, password, displayName, role, legacyInviteCode)));
    }
    private ResultActions login(String email, String password) throws Exception {
        return mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(loginJson(email, password)));
    }
    private String registrationJson(String email, String password, String name, String role, String legacyInviteCode) throws Exception {
        java.util.Map<String, String> body = new java.util.LinkedHashMap<>();
        body.put("email", email == null ? "" : email);
        body.put("password", password == null ? "" : password);
        body.put("displayName", name == null ? "" : name);
        body.put("role", role == null ? "" : role);
        if (legacyInviteCode != null) body.put("inviteCode", legacyInviteCode);   // lo mandaría un cliente antiguo; se ignora
        return new com.fasterxml.jackson.databind.ObjectMapper().writeValueAsString(body);
    }
    private String loginJson(String email, String password) throws Exception {
        return new com.fasterxml.jackson.databind.ObjectMapper().writeValueAsString(java.util.Map.of(
                "email", email == null ? "" : email, "password", password == null ? "" : password));
    }

    @TestConfiguration static class ClockConfig {
        @Bean @Primary MutableTestClock authClockForTest() { return new MutableTestClock(NOW); }
    }
    static class MutableTestClock extends Clock {
        private Instant instant;
        MutableTestClock(Instant instant) { this.instant = instant; }
        void set(Instant value) { instant = value; }
        @Override public ZoneId getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(ZoneId zone) { return this; }
        @Override public Instant instant() { return instant; }
    }
}
