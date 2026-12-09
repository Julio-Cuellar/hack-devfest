package mx.boveda.backend.orders;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Tipos de evento del historial (order_events.type). */
public enum EventType {
    ORDER_CREATED("order_created"),
    ORDER_BLOCKED("order_blocked"),
    ORDER_REJECTED("order_rejected"),
    REVIEW_STARTED("review_started"),
    REVIEW_REQUESTED("review_requested"),
    REVIEW_READ_ONLY("review_read_only"),
    REVIEW_FAILED("review_failed"),
    REVIEW_UNCONFIRMED("review_unconfirmed"),
    REVIEW_UNAVAILABLE("review_unavailable");

    private final String value;

    EventType(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    public static EventType fromValue(String value) {
        for (EventType t : values()) {
            if (t.value.equals(value)) {
                return t;
            }
        }
        throw new IllegalArgumentException("Tipo de evento desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<EventType, String> {
        @Override
        public String convertToDatabaseColumn(EventType attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public EventType convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
