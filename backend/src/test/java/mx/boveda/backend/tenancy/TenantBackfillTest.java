package mx.boveda.backend.tenancy;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import org.junit.jupiter.api.Test;
import org.springframework.boot.ApplicationArguments;
import org.springframework.jdbc.core.JdbcTemplate;

class TenantBackfillTest {
    private final OrganizationRepository organizations = org.mockito.Mockito.mock(OrganizationRepository.class);
    private final JdbcTemplate jdbc = org.mockito.Mockito.mock(JdbcTemplate.class);
    private final TenantBackfill backfill = new TenantBackfill(organizations, jdbc);

    @Test void createsDemoOrganizationAndBackfillsOnlyNullBusinessAndUserRows() {
        when(organizations.findById(Organization.DEMO_ID)).thenReturn(java.util.Optional.empty());

        backfill.run(org.mockito.Mockito.mock(ApplicationArguments.class));

        verify(organizations).save(any(Organization.class));
        verify(jdbc).update(contains("update suppliers set organization_id = ? where organization_id is null"),
                eq(Organization.DEMO_ID));
        verify(jdbc).update(contains("update payment_orders set organization_id = ? where organization_id is null"),
                eq(Organization.DEMO_ID));
        verify(jdbc).update(contains("update app_users set organization_id = ? where organization_id is null"),
                eq(Organization.DEMO_ID));
    }

    @Test void existingDemoOrganizationAndAssignedRowsAreLeftAloneOnRepeatedRun() {
        when(organizations.findById(Organization.DEMO_ID)).thenReturn(java.util.Optional.of(Organization.demo()));

        backfill.run(org.mockito.Mockito.mock(ApplicationArguments.class));
        backfill.run(org.mockito.Mockito.mock(ApplicationArguments.class));

        verify(organizations, never()).save(any(Organization.class));
        verify(jdbc, org.mockito.Mockito.times(2)).update(contains("where organization_id is null"),
                eq(Organization.DEMO_ID));
    }
}
