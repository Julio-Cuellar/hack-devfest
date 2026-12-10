package mx.boveda.backend.advisor;

import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.orders.OrderRules;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.tenancy.Permission;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/advisor")
public class AdvisorController {
    private static final String VALIDATION_MESSAGE = "Revisa los datos del asesor.";
    private final AdvisorGateway gateway;
    private final int maxImageBytes;

    public AdvisorController(AdvisorGateway gateway,
                             @Value("${boveda.advisor.max-image-bytes:4194304}") int maxImageBytes) {
        this.gateway = gateway;
        this.maxImageBytes = maxImageBytes;
    }

    @GetMapping("/status") public AdvisorStatus status() { CurrentTenant.require(Permission.ADVISOR_USE); return gateway.status(); }

    @PostMapping("/messages") public AdvisorReply advise(@RequestBody AdvisorRequest request) {
        CurrentTenant.require(Permission.ADVISOR_USE);
        List<FieldError> errors = validate(request);
        if (!errors.isEmpty()) throw ApiException.validation(VALIDATION_MESSAGE, errors);
        return gateway.advise(request);
    }

    private List<FieldError> validate(AdvisorRequest request) {
        List<FieldError> errors = new ArrayList<>();
        List<AdvisorMessage> messages = request.messages();
        boolean usefulMessage = false;
        if (messages != null) {
            if (messages.size() > 10) add(errors, "messages", "No puedes enviar más de 10 mensajes.");
            for (AdvisorMessage message : messages) {
                if (message == null || message.text() == null || message.text().isBlank()) add(errors, "messages", "Cada mensaje debe incluir texto.");
                else {
                    usefulMessage = true;
                    if (message.text().length() > 2000) add(errors, "messages", "Cada mensaje admite hasta 2000 caracteres.");
                }
            }
        }
        if (request.image() != null) validateImage(request.image(), errors);
        if (request.form() != null) validateForm(request.form(), errors);
        if (!usefulMessage && request.image() == null && request.form() == null) add(errors, "messages", "Incluye un mensaje, una imagen o un formulario.");
        return errors;
    }

    private void validateImage(AdvisorImage image, List<FieldError> errors) {
        if (!oneOf(image.mediaType(), "image/jpeg", "image/png", "image/webp")) add(errors, "image.mediaType", "El formato debe ser JPEG, PNG o WebP.");
        String data = image.dataBase64();
        if (data == null || data.isEmpty() || data.length() > ((maxImageBytes + 2L) / 3L) * 4L) {
            add(errors, data != null && data.length() > ((maxImageBytes + 2L) / 3L) * 4L ? "image" : "image.dataBase64", "La imagen no es válida o supera el tamaño permitido.");
            return;
        }
        try {
            byte[] decoded = Base64.getDecoder().decode(data);
            if (decoded.length > maxImageBytes) add(errors, "image", "La imagen supera el tamaño máximo permitido.");
        } catch (IllegalArgumentException e) { add(errors, "image.dataBase64", "La imagen debe estar codificada en base64 válido."); }
    }

    private void validateForm(Map<String, Object> form, List<FieldError> errors) {
        String kind = string(form.get("kind"));
        if (!oneOf(kind, "tienda", "prestamo", "cobranza")) { add(errors, "form.kind", "El tipo de formulario no es válido."); return; }
        if ("cobranza".equals(kind)) return;
        if ("tienda".equals(kind)) {
            optionalText(form, "product", "form.product", errors);
            decimal(form, "cashPrice", "form.cashPrice", true, errors);
            decimal(form, "downPayment", "form.downPayment", false, errors);
            decimal(form, "payment", "form.payment", true, errors);
            if (!oneOf(string(form.get("periodicity")), "semanal", "quincenal", "mensual", "diario")) add(errors, "form.periodicity", "La periodicidad no es válida.");
            positiveInteger(form, "numberOfPayments", "form.numberOfPayments", errors);
            decimal(form, "initialFee", "form.initialFee", false, errors);
            decimal(form, "periodicFee", "form.periodicFee", false, errors);
        } else {
            requiredText(form, "lenderName", "form.lenderName", errors);
            optionalText(form, "legalName", "form.legalName", errors);
            decimal(form, "offeredAmount", "form.offeredAmount", true, errors);
            decimal(form, "depositedAmount", "form.depositedAmount", true, errors);
            decimal(form, "totalToPay", "form.totalToPay", true, errors);
            positiveInteger(form, "termDays", "form.termDays", errors);
            for (String key : List.of("asksAdvance", "asksContacts", "asksPhotos", "pressure")) {
                if (!(form.get(key) instanceof Boolean)) add(errors, "form." + key, "El valor debe ser verdadero o falso.");
            }
        }
    }

    private static void requiredText(Map<String,Object> f, String key, String field, List<FieldError> e) {
        String value = string(f.get(key)); if (value == null || value.isBlank() || value.length() > 255) add(e, field, "Este campo es obligatorio y admite hasta 255 caracteres.");
    }
    private static void optionalText(Map<String,Object> f, String key, String field, List<FieldError> e) {
        if (f.containsKey(key) && (!(f.get(key) instanceof String s) || s.length() > 255)) add(e, field, "El texto admite hasta 255 caracteres.");
    }
    private static void decimal(Map<String,Object> f, String key, String field, boolean required, List<FieldError> e) {
        Object value = f.get(key);
        if (value == null && !required) return;
        if (!(value instanceof String s) || !OrderRules.DECIMAL.matcher(s).matches()) add(e, field, "El importe debe ser un decimal válido.");
    }
    private static void positiveInteger(Map<String,Object> f, String key, String field, List<FieldError> e) {
        Object value = f.get(key);
        if (!(value instanceof Number n) || n.doubleValue() <= 0 || n.doubleValue() % 1 != 0) add(e, field, "El valor debe ser un entero positivo.");
    }
    private static String string(Object value) { return value instanceof String s ? s : null; }
    private static boolean oneOf(String value, String... allowed) {
        if (value == null) return false;
        for (String candidate : allowed) if (candidate.equals(value)) return true;
        return false;
    }
    private static void add(List<FieldError> errors, String field, String message) { errors.add(new FieldError(field, message)); }
}
