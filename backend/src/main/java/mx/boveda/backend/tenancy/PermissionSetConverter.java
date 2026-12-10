package mx.boveda.backend.tenancy;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Guarda los permisos como texto separado por comas, en orden estable. NULL en la base significa «sin dato»
 * (usuarios anteriores a la multiempresa). Un valor desconocido se ignora: ante la duda, se concede menos.
 */
@Converter
public class PermissionSetConverter implements AttributeConverter<Set<Permission>, String> {

    @Override
    public String convertToDatabaseColumn(Set<Permission> attribute) {
        if (attribute == null) {
            return null;
        }
        return attribute.stream().sorted().map(Permission::value).collect(Collectors.joining(","));
    }

    @Override
    public Set<Permission> convertToEntityAttribute(String dbData) {
        if (dbData == null) {
            return null;
        }
        Set<Permission> result = EnumSet.noneOf(Permission.class);
        Arrays.stream(dbData.split(",")).map(String::trim).filter(s -> !s.isEmpty()).forEach(s -> {
            try {
                result.add(Permission.fromValue(s));
            } catch (IllegalArgumentException ignored) {
                // fail-closed: un permiso que ya no existe no concede nada
            }
        });
        return result;
    }
}
