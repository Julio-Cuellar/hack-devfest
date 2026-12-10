package mx.boveda.backend.tangem;

import com.fasterxml.jackson.annotation.JsonValue;
import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/** Modo con el que se produjo un resultado de integración. Se guarda en order_events.integration_mode. */
public enum IntegrationMode {
    REAL("real", "Tangem conectado"),
    SIMULATED("simulated", "Simulación");

    private final String value;
    private final String label;

    IntegrationMode(String value, String label) {
        this.value = value;
        this.label = label;
    }

    @JsonValue
    public String value() {
        return value;
    }

    /** Texto que el front muestra tal cual. */
    public String label() {
        return label;
    }

    public static IntegrationMode fromValue(String value) {
        for (IntegrationMode m : values()) {
            if (m.value.equals(value)) {
                return m;
            }
        }
        throw new IllegalArgumentException("Modo desconocido: " + value);
    }

    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<IntegrationMode, String> {
        @Override
        public String convertToDatabaseColumn(IntegrationMode attribute) {
            return attribute == null ? null : attribute.value;
        }

        @Override
        public IntegrationMode convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromValue(dbData);
        }
    }
}
