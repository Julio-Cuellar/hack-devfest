package mx.boveda.backend.tenancy;

import com.fasterxml.jackson.annotation.JsonValue;
import java.util.Collection;
import java.util.EnumSet;
import java.util.Set;

/**
 * Permisos por función que el dueño concede a cada contador. Las acciones exclusivas del dueño
 * (verificar, rechazar, aprobar, pedir revisión, administrar el equipo) NO son permisos: las rige el rol.
 * El dueño tiene siempre todos los permisos.
 */
public enum Permission {
    SUPPLIERS_READ("suppliers.read"),
    SUPPLIERS_CREATE("suppliers.create"),
    ORDERS_READ("orders.read"),
    ORDERS_CREATE("orders.create"),
    CHANGES_REQUEST("changes.request"),
    ADVISOR_USE("advisor.use");

    private final String value;

    Permission(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static Set<Permission> all() {
        return EnumSet.allOf(Permission.class);
    }

    /** Valor desconocido: IllegalArgumentException (la API lo traduce a 422 con el campo «permissions»). */
    public static Permission fromValue(String value) {
        for (Permission p : values()) {
            if (p.value.equals(value)) {
                return p;
            }
        }
        throw new IllegalArgumentException("Permiso desconocido: " + value);
    }

    public static Set<Permission> parse(Collection<String> values) {
        Set<Permission> result = EnumSet.noneOf(Permission.class);
        for (String v : values) {
            result.add(fromValue(v));
        }
        return result;
    }

    /** Valores públicos en un orden estable (el de declaración), para JSON y JWT. */
    public static java.util.List<String> values(Set<Permission> permissions) {
        return permissions.stream().sorted().map(Permission::value).toList();
    }
}
