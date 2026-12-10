package mx.boveda.backend.tenancy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.Test;

class PermissionTest {

    private final PermissionSetConverter converter = new PermissionSetConverter();

    @Test
    void publicValuesAreStableDottedNamesInDeclarationOrder() {
        assertThat(Permission.values(Permission.all())).containsExactly(
                "suppliers.read", "suppliers.create", "orders.read", "orders.create", "changes.request", "advisor.use");
        assertThat(Permission.values(EnumSet.of(Permission.ORDERS_CREATE, Permission.SUPPLIERS_READ)))
                .containsExactly("suppliers.read", "orders.create");
    }

    @Test
    void parsesKnownValuesAndRejectsUnknownOnes() {
        assertThat(Permission.parse(List.of("orders.read", "orders.read", "advisor.use")))
                .containsExactlyInAnyOrder(Permission.ORDERS_READ, Permission.ADVISOR_USE);
        assertThatThrownBy(() -> Permission.parse(List.of("orders.read", "admin")))
                .isInstanceOf(IllegalArgumentException.class).hasMessageContaining("admin");
    }

    @Test
    void converterRoundTripsInStableOrder() {
        Set<Permission> set = EnumSet.of(Permission.ORDERS_CREATE, Permission.SUPPLIERS_READ);
        String db = converter.convertToDatabaseColumn(set);
        assertThat(db).isEqualTo("suppliers.read,orders.create");
        assertThat(converter.convertToEntityAttribute(db)).isEqualTo(set);
    }

    @Test
    void emptySetAndNullAreDifferentThings() {
        assertThat(converter.convertToDatabaseColumn(EnumSet.noneOf(Permission.class))).isEqualTo("");
        assertThat(converter.convertToEntityAttribute("")).isEmpty();
        assertThat(converter.convertToDatabaseColumn(null)).isNull();
        assertThat(converter.convertToEntityAttribute(null)).isNull();
    }

    @Test
    void unknownStoredValuesGrantNothing() {
        assertThat(converter.convertToEntityAttribute("orders.read,borrado.total,  "))
                .containsExactly(Permission.ORDERS_READ);
    }
}
