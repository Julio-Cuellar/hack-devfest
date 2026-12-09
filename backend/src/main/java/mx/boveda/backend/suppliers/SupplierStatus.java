package mx.boveda.backend.suppliers;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Estado de verificación del proveedor. En JSON y en la base se guarda en minúsculas con guion bajo. */
public enum SupplierStatus {
    PENDING_VERIFICATION("pending_verification"),
    VERIFIED("verified"),
    REJECTED("rejected");

    private final String value;

    SupplierStatus(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static SupplierStatus fromValue(String value) {
        for (SupplierStatus s : values()) {
            if (s.value.equals(value)) {
                return s;
            }
        }
        throw new IllegalArgumentException("Estado de proveedor desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<SupplierStatus, String> {
        @Override
        public String convertToDatabaseColumn(SupplierStatus attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public SupplierStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
