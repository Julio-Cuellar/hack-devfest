package mx.boveda.backend.advisor;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.security.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;

class AdvisorValidationTest {
    private final AtomicInteger calls = new AtomicInteger();
    private final AdvisorController controller = new AdvisorController(new AdvisorGateway() {
        @Override public AdvisorStatus status() { return new AdvisorStatus("connected", true, "Asesor conectado"); }
        @Override public AdvisorReply advise(AdvisorRequest request) {
            calls.incrementAndGet();
            return new AdvisorReply("answer", "ok", null, "unknown", List.of());
        }
    }, 8);

    @BeforeEach void setTenant() {
        var authentication = new UsernamePasswordAuthenticationToken("test", "test");
        authentication.setDetails(TenantContext.demo(Role.ACCOUNTANT));
        SecurityContextHolder.getContext().setAuthentication(authentication);
    }

    @AfterEach void clearTenant() { SecurityContextHolder.clearContext(); }

    @Test void rejectsAllInvalidFieldsInOneValidationError() {
        AdvisorRequest request = new AdvisorRequest(List.of(new AdvisorMessage(" "), new AdvisorMessage("x".repeat(2001))),
                new AdvisorImage("image/gif", "%%%"), Map.of("kind", "tienda", "cashPrice", "abc",
                "payment", "0", "periodicity", "anual", "numberOfPayments", 0));
        assertThatThrownBy(() -> controller.advise(request)).isInstanceOfSatisfying(ApiException.class, error -> {
            assertThat(error.status().value()).isEqualTo(422);
            assertThat(error.fields()).extracting("field").contains("messages", "image.mediaType",
                    "image.dataBase64", "form.cashPrice", "form.periodicity", "form.numberOfPayments");
        });
        assertThat(calls).hasValue(0);
    }

    @Test void acceptsEachFormAndWellSizedImageWithoutPersistingOrChangingReply() {
        List<Map<String, Object>> forms = List.of(
                Map.of("kind", "tienda", "cashPrice", "7999.00", "payment", "149.00", "periodicity", "semanal", "numberOfPayments", 104),
                Map.of("kind", "prestamo", "lenderName", "Prestamista", "offeredAmount", "3000.00", "depositedAmount", "2100.00", "totalToPay", "3600.00", "termDays", 7, "asksAdvance", false, "asksContacts", false, "asksPhotos", false, "pressure", false),
                Map.of("kind", "cobranza"));
        for (Map<String, Object> form : forms) {
            assertThat(controller.advise(new AdvisorRequest(null, null, form)).text()).isEqualTo("ok");
        }
        var image = new AdvisorImage("image/png", Base64.getEncoder().encodeToString(new byte[6]));
        assertThat(controller.advise(new AdvisorRequest(null, image, null)).action()).isEqualTo("answer");
        assertThat(calls).hasValue(4);
    }

    @Test void statusPassesThroughGateway() {
        assertThat(controller.status()).isEqualTo(new AdvisorStatus("connected", true, "Asesor conectado"));
    }

    @Test void missingNullableFieldsAreReportedWithoutThrowingAndLoanBooleansAreRequired() {
        var malformed = new AdvisorRequest(List.of(new AdvisorMessage("consulta")),
                new AdvisorImage(null, Base64.getEncoder().encodeToString(new byte[]{1})), Map.of());
        assertThatThrownBy(() -> controller.advise(malformed)).isInstanceOfSatisfying(ApiException.class, error ->
                assertThat(error.fields()).extracting("field").contains("image.mediaType", "form.kind"));

        Map<String, Object> loan = Map.of("kind", "prestamo", "lenderName", "Prestamista",
                "offeredAmount", "1", "depositedAmount", "1", "totalToPay", "1", "termDays", 1);
        assertThatThrownBy(() -> controller.advise(new AdvisorRequest(null, null, loan)))
                .isInstanceOfSatisfying(ApiException.class, error ->
                        assertThat(error.fields()).extracting("field").contains("form.asksAdvance", "form.asksContacts",
                                "form.asksPhotos", "form.pressure"));
    }
}
