package mx.boveda.backend.tenancy;

import static org.hamcrest.Matchers.contains;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.EnumSet;
import java.util.UUID;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.auth.AppUserRepository;
import mx.boveda.backend.auth.AuthSession;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.auth.SessionTokens;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {
        "boveda.security.owner-token=tenant-owner-synthetic",
        "boveda.security.accountant-token=tenant-accountant-synthetic"
})
class MeTenantIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired AppUserRepository users;
    @Autowired AuthSessionRepository sessions;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach @AfterEach
    void clean() {
        jdbc.update("delete from auth_sessions");
        jdbc.update("delete from app_users");
    }

    @Test
    void demoTokensBelongToTheDemoOrganizationWithEveryGrant() throws Exception {
        mvc.perform(get("/api/me").header("Authorization", "Bearer tenant-owner-synthetic"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.organizationId").value(Organization.DEMO_ID.toString()))
                .andExpect(jsonPath("$.grants", contains("suppliers.read", "suppliers.create", "orders.read",
                        "orders.create", "changes.request", "advisor.use")));
    }

    @Test
    void aSessionUserReportsItsOwnOrganizationAndOnlyTheGrantsItWasGiven() throws Exception {
        UUID org = UUID.randomUUID();
        AppUser accountant = users.save(new AppUser("c@empresa.mx", "Contador", "hash", Role.ACCOUNTANT, org,
                EnumSet.of(Permission.ORDERS_READ, Permission.SUPPLIERS_READ)));
        String token = SessionTokens.newToken();
        sessions.save(new AuthSession(accountant, SessionTokens.hash(token),
                java.time.Instant.now(), java.time.Instant.now().plusSeconds(3600)));

        mvc.perform(get("/api/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.organizationId").value(org.toString()))
                .andExpect(jsonPath("$.grants", contains("suppliers.read", "orders.read")));
    }

    @Test
    void aDisabledUsersOpenSessionNoLongerAuthenticates() throws Exception {
        AppUser accountant = new AppUser("d@empresa.mx", "Contador", "hash", Role.ACCOUNTANT, UUID.randomUUID(),
                EnumSet.of(Permission.ORDERS_READ));
        accountant.disable(java.time.Instant.now());
        accountant = users.save(accountant);
        String token = SessionTokens.newToken();
        sessions.save(new AuthSession(accountant, SessionTokens.hash(token),
                java.time.Instant.now(), java.time.Instant.now().plusSeconds(3600)));

        mvc.perform(get("/api/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }
}
