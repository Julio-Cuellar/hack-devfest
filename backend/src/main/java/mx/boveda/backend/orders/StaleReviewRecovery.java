package mx.boveda.backend.orders;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Al arrancar, los intentos review_in_progress más viejos que boveda.tangem.stale-after (60 s) se marcan como
 * review_unconfirmed con su evento: el proceso cayó a mitad de la llamada y no sabemos si Tangem la recibió.
 * La verificación posterior la hace una persona.
 */
@Component
public class StaleReviewRecovery implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(StaleReviewRecovery.class);
    private static final String REASON = "El intento quedó sin resultado tras un reinicio del servicio.";

    private final PaymentOrderRepository orders;
    private final OrderEventRepository events;
    private final TransactionTemplate tx;
    private final Duration staleAfter;

    public StaleReviewRecovery(PaymentOrderRepository orders, OrderEventRepository events, TransactionTemplate tx,
                               @Value("${boveda.tangem.stale-after:60s}") Duration staleAfter) {
        this.orders = orders;
        this.events = events;
        this.tx = tx;
        this.staleAfter = staleAfter;
    }

    @Override
    public void run(ApplicationArguments args) {
        recover(staleAfter);
    }

    /** Devuelve cuántas órdenes se recuperaron. Invocable desde pruebas sin esperar. */
    public int recover(Duration olderThan) {
        Instant cutoff = Instant.now().minus(olderThan);
        List<PaymentOrderRepository.StaleOrderRef> staleOrders = orders.findStaleOrders(OrderStatus.REVIEW_IN_PROGRESS, cutoff);
        int recovered = 0;
        for (PaymentOrderRepository.StaleOrderRef stale : staleOrders) {
            UUID id = stale.getId();
            Boolean changed = tx.execute(s -> {
                int updated = orders.expireAttempt(id, stale.getOrganizationId(), OrderStatus.REVIEW_IN_PROGRESS,
                        OrderStatus.REVIEW_UNCONFIRMED, cutoff, Instant.now());
                if (updated == 0) {
                    return false;
                }
                events.save(new OrderEvent(orders.getReferenceById(id), EventType.REVIEW_UNCONFIRMED, REASON, null,
                        null));
                return true;
            });
            if (Boolean.TRUE.equals(changed)) {
                recovered++;
            }
        }
        if (recovered > 0) {
            log.warn("{} orden(es) en review_in_progress pasaron a review_unconfirmed al arrancar", recovered);
        }
        return recovered;
    }
}
