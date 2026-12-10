package mx.boveda.backend.tenancy;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcOperations;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Asigna los datos existentes a la organización demo antes de aceptar tráfico. */
@Component
@Profile("!test")
public class TenantBackfill implements ApplicationRunner {
    private final OrganizationRepository organizations;
    private final JdbcOperations jdbc;

    public TenantBackfill(OrganizationRepository organizations, JdbcOperations jdbc) {
        this.organizations = organizations;
        this.jdbc = jdbc;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (organizations.findById(Organization.DEMO_ID).isEmpty()) {
            organizations.save(Organization.demo());
        }
        backfill("suppliers");
        backfill("payment_orders");
        backfill("app_users");
    }

    private void backfill(String table) {
        jdbc.update("update " + table + " set organization_id = ? where organization_id is null",
                Organization.DEMO_ID);
    }
}
