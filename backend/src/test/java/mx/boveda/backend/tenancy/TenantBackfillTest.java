package mx.boveda.backend.tenancy;

import static org.assertj.core.api.Assertions.assertThat;

import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import mx.boveda.backend.tenancy.Organization;
import org.junit.jupiter.api.Test;
import org.springframework.boot.ApplicationArguments;
import org.springframework.jdbc.core.JdbcOperations;

class TenantBackfillTest {

    @Test void createsOrganizationAndBackfillsNullRowsOnly() {
        var fixture = new Fixture(false);

        fixture.backfill.run(arguments());

        assertThat(fixture.organizations).containsOnlyKeys(Organization.DEMO_ID);
        assertThat(fixture.updates).containsExactly(
                "update suppliers set organization_id = ? where organization_id is null",
                "update payment_orders set organization_id = ? where organization_id is null",
                "update app_users set organization_id = ? where organization_id is null");
        assertThat(fixture.updateArguments).allSatisfy(arguments -> assertThat(arguments[0]).isEqualTo(Organization.DEMO_ID));
    }

    @Test void repeatedRunDoesNotReplaceOrganizationOrTouchAssignedRows() {
        var fixture = new Fixture(true);

        fixture.backfill.run(arguments());
        fixture.backfill.run(arguments());

        assertThat(fixture.organizations).containsOnlyKeys(Organization.DEMO_ID);
        assertThat(fixture.saveCalls).isZero();
        assertThat(fixture.updates).hasSize(6).allMatch(sql -> sql.endsWith("where organization_id is null"));
    }

    private static ApplicationArguments arguments() {
        return (ApplicationArguments) Proxy.newProxyInstance(ApplicationArguments.class.getClassLoader(),
                new Class<?>[]{ApplicationArguments.class}, (proxy, method, args) -> defaultValue(method.getReturnType()));
    }

    private static Object defaultValue(Class<?> type) {
        if (type == boolean.class) return false;
        if (type == int.class) return 0;
        if (type == long.class) return 0L;
        return null;
    }

    private static final class Fixture {
        private final Map<java.util.UUID, Organization> organizations = new HashMap<>();
        private final List<String> updates = new ArrayList<>();
        private final List<Object[]> updateArguments = new ArrayList<>();
        private int saveCalls;
        private final TenantBackfill backfill;

        private Fixture(boolean demoExists) {
            if (demoExists) organizations.put(Organization.DEMO_ID, Organization.demo());
            OrganizationRepository repository = (OrganizationRepository) Proxy.newProxyInstance(
                    OrganizationRepository.class.getClassLoader(), new Class<?>[]{OrganizationRepository.class},
                    (proxy, method, args) -> switch (method.getName()) {
                        case "findById" -> Optional.ofNullable(organizations.get(args[0]));
                        case "save" -> { saveCalls++; Organization org = (Organization) args[0]; organizations.put(org.getId(), org); yield org; }
                        case "toString" -> "InMemoryOrganizationRepository";
                        default -> defaultValue(method.getReturnType());
                    });
            JdbcOperations jdbc = (JdbcOperations) Proxy.newProxyInstance(JdbcOperations.class.getClassLoader(),
                    new Class<?>[]{JdbcOperations.class}, (proxy, method, args) -> {
                        if (method.getName().equals("update") && args != null && args.length >= 2 && args[0] instanceof String sql) {
                            updates.add(sql);
                            updateArguments.add(args.length == 2 && args[1] instanceof Object[] values
                                    ? values : java.util.Arrays.copyOfRange(args, 1, args.length));
                            return 1;
                        }
                        return defaultValue(method.getReturnType());
                    });
            backfill = new TenantBackfill(repository, jdbc);
        }
    }
}
