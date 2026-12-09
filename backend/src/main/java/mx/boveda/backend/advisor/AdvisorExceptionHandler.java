package mx.boveda.backend.advisor;

import mx.boveda.backend.common.GlobalExceptionHandler;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice(assignableTypes = AdvisorController.class)
public class AdvisorExceptionHandler {
    @ExceptionHandler(AdvisorNotConnectedException.class)
    public ResponseEntity<?> unavailable(AdvisorNotConnectedException exception) {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                .body(GlobalExceptionHandler.body("advisor_not_connected", UnavailableAdvisorGateway.PENDING, null, null));
    }
}
