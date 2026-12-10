package mx.boveda.backend.auth;

import java.util.Map;
import mx.boveda.backend.common.GlobalExceptionHandler;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
@Order(Ordered.HIGHEST_PRECEDENCE)
public class TooManyAttemptsExceptionHandler {
    @ExceptionHandler(TooManyAttemptsException.class)
    public ResponseEntity<Map<String, Object>> handle(TooManyAttemptsException exception) {
        HttpHeaders headers = new HttpHeaders();
        headers.set(HttpHeaders.RETRY_AFTER, Long.toString(exception.retryAfterSeconds()));
        return new ResponseEntity<>(GlobalExceptionHandler.body("too_many_attempts", exception.getMessage(), null, null),
                headers, HttpStatus.TOO_MANY_REQUESTS);
    }
}
