package mx.boveda.backend.tenancy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Instant;
import java.util.EnumSet;
import java.util.UUID;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.security.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;

class TenantContextTest {

    @AfterEach
    void clear() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void ownerAlwaysHasEveryPermissionEvenIfNoneAreStored() {
        UUID org = UUID.randomUUID();
        AppUser owner = new AppUser("o@e.mx", "Dueña", "hash", Role.OWNER, org, EnumSet.noneOf(Permission.class));
        TenantContext ctx = TenantContext.of(owner);
        assertThat(ctx.organizationId()).isEqualTo(org);
        assertThat(ctx.isOwner()).isTrue();
        assertThat(ctx.permissions()).containsExactlyInAnyOrderElementsOf(Permission.all());
    }

    @Test
    void accountantHasOnlyWhatTheOwnerGranted() {
        UUID org = UUID.randomUUID();
        AppUser accountant = new AppUser("c@e.mx", "Contador", "hash", Role.ACCOUNTANT, org,
                EnumSet.of(Permission.ORDERS_READ));
        TenantContext ctx = TenantContext.of(accountant);
        assertThat(ctx.organizationId()).isEqualTo(org);
        assertThat(ctx.has(Permission.ORDERS_READ)).isTrue();
        assertThat(ctx.has(Permission.ORDERS_CREATE)).isFalse();
    }

    @Test
    void anAccountantWithAnEmptyGrantHasNothing() {
        AppUser accountant = new AppUser("c@e.mx", "Contador", "hash", Role.ACCOUNTANT, UUID.randomUUID(),
                EnumSet.noneOf(Permission.class));
        assertThat(TenantContext.of(accountant).permissions()).isEmpty();
    }

    @Test
    void legacyUsersWithoutOrganizationBelongToTheDemoOrganizationWithAllPermissions() {
        AppUser legacy = new AppUser("l@e.mx", "Legado", "hash", Role.ACCOUNTANT);
        TenantContext ctx = TenantContext.of(legacy);
        assertThat(ctx.organizationId()).isEqualTo(Organization.DEMO_ID);
        assertThat(ctx.permissions()).containsExactlyInAnyOrderElementsOf(Permission.all());
    }

    @Test
    void effectivePermissionsAreACopyNotTheEntitysOwnSet() {
        AppUser accountant = new AppUser("c@e.mx", "Contador", "hash", Role.ACCOUNTANT, UUID.randomUUID(),
                EnumSet.noneOf(Permission.class));
        accountant.effectivePermissions().add(Permission.ORDERS_CREATE);
        assertThat(accountant.effectivePermissions()).isEmpty();
    }

    @Test
    void aDisabledUserIsNotActive() {
        AppUser user = new AppUser("c@e.mx", "Contador", "hash", Role.ACCOUNTANT);
        assertThat(user.isActive()).isTrue();
        user.disable(Instant.parse("2026-12-09T12:00:00Z"));
        assertThat(user.isActive()).isFalse();
    }

    @Test
    void currentTenantFailsClosedWithoutAnAuthenticatedContext() {
        assertThatThrownBy(CurrentTenant::get).isInstanceOf(ApiException.class);
        var anonymousLike = new UsernamePasswordAuthenticationToken("x", null);
        SecurityContextHolder.getContext().setAuthentication(anonymousLike);
        assertThatThrownBy(CurrentTenant::get).isInstanceOf(ApiException.class);
    }

    @Test
    void currentTenantReadsTheContextAttachedToTheAuthentication() {
        var auth = new UsernamePasswordAuthenticationToken("owner", null);
        auth.setDetails(TenantContext.demo(Role.OWNER));
        SecurityContextHolder.getContext().setAuthentication(auth);
        assertThat(CurrentTenant.get().organizationId()).isEqualTo(Organization.DEMO_ID);
    }

    @Test
    void requireAllowsAGrantedPermissionAndRefusesAMissingOneWith403() {
        var auth = new UsernamePasswordAuthenticationToken("accountant", null);
        auth.setDetails(new TenantContext(UUID.randomUUID(), UUID.randomUUID(), Role.ACCOUNTANT,
                EnumSet.of(Permission.ORDERS_READ)));
        SecurityContextHolder.getContext().setAuthentication(auth);

        assertThat(CurrentTenant.require(Permission.ORDERS_READ).has(Permission.ORDERS_READ)).isTrue();
        assertThatThrownBy(() -> CurrentTenant.require(Permission.ORDERS_CREATE))
                .isInstanceOfSatisfying(ApiException.class, e -> {
                    assertThat(e.status().value()).isEqualTo(403);
                    assertThat(e.getMessage()).isEqualTo("No tienes permiso para esta acción.");
                });
    }
}
