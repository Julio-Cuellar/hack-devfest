package mx.boveda.backend.orders;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Estados de la orden según SPEC-001. En JSON y en la base se guardan en minúsculas con guion bajo. */
public enum OrderStatus {
    PENDING("pending"),
    BLOCKED("blocked"),
    REVIEW_IN_PROGRESS("review_in_progress"),
    REVIEW_REQUESTED("review_requested"),
    REVIEW_UNCONFIRMED("review_unconfirmed"),
    REJECTED("rejected");

    private final String value;

    OrderStatus(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static OrderStatus fromValue(String value) {
        for (OrderStatus s : values()) {
            if (s.value.equals(value)) {
                return s;
            }
        }
        throw new IllegalArgumentException("Estado desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<OrderStatus, String> {
        @Override
        public String convertToDatabaseColumn(OrderStatus attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public OrderStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
