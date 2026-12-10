package mx.boveda.backend.suppliers;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Estado de una solicitud de cambio de cuenta del proveedor. */
public enum ChangeStatus {
    PENDING("pending"),
    APPROVED("approved"),
    REJECTED("rejected");

    private final String value;

    ChangeStatus(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static ChangeStatus fromValue(String value) {
        for (ChangeStatus s : values()) {
            if (s.value.equals(value)) {
                return s;
            }
        }
        throw new IllegalArgumentException("Estado de cambio de cuenta desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<ChangeStatus, String> {
        @Override
        public String convertToDatabaseColumn(ChangeStatus attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public ChangeStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
