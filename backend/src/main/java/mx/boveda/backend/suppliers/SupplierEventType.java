package mx.boveda.backend.suppliers;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Tipos de evento del historial del proveedor (supplier_events.type). */
public enum SupplierEventType {
    SUPPLIER_CREATED("supplier_created"),
    SUPPLIER_VERIFIED("supplier_verified"),
    SUPPLIER_REJECTED("supplier_rejected"),
    DESTINATION_CHANGE_REQUESTED("destination_change_requested"),
    DESTINATION_CHANGE_APPROVED("destination_change_approved"),
    DESTINATION_CHANGE_REJECTED("destination_change_rejected");

    private final String value;

    SupplierEventType(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static SupplierEventType fromValue(String value) {
        for (SupplierEventType t : values()) {
            if (t.value.equals(value)) {
                return t;
            }
        }
        throw new IllegalArgumentException("Tipo de evento de proveedor desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<SupplierEventType, String> {
        @Override
        public String convertToDatabaseColumn(SupplierEventType attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public SupplierEventType convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
