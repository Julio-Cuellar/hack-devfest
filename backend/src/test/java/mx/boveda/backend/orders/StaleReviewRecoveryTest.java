package mx.boveda.backend.orders;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.time.Instant;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** Prueba 14: recuperación de intentos review_in_progress abandonados. */
@IntegrationTest
class StaleReviewRecoveryTest extends OrderTestBase {

    @Autowired StaleReviewRecovery recovery;

    private void age(PaymentOrder order, Duration by) {
        jdbc.update("update payment_orders set updated_at = ? where id = ?",
                java.sql.Timestamp.from(Instant.now().minus(by)), order.getId());
    }

    @Test
    void staleInProgressOrderBecomesUnconfirmedWithEventAndRecentOneIsUntouched() {
        PaymentOrder stale = seed(OrderStatus.REVIEW_IN_PROGRESS, REGISTERED);
        PaymentOrder recent = seed(OrderStatus.REVIEW_IN_PROGRESS, REGISTERED);
        age(stale, Duration.ofSeconds(120));
        age(recent, Duration.ofSeconds(5));

        int recovered = recovery.recover(Duration.ofSeconds(60));

        assertThat(recovered).isEqualTo(1);
        assertThat(statusInDb(stale.getId())).isEqualTo("review_unconfirmed");
        assertThat(countEvents(stale.getId(), "review_unconfirmed")).isEqualTo(1);
        assertThat(statusInDb(recent.getId())).isEqualTo("review_in_progress");
        assertThat(countEvents(recent.getId(), "review_unconfirmed")).isZero();
    }

    @Test
    void ordersInOtherStatesAreNeverTouchedEvenIfOld() {
        PaymentOrder pending = seed(OrderStatus.PENDING, REGISTERED);
        PaymentOrder requested = seed(OrderStatus.REVIEW_REQUESTED, REGISTERED);
        age(pending, Duration.ofDays(2));
        age(requested, Duration.ofDays(2));

        assertThat(recovery.recover(Duration.ofSeconds(60))).isZero();

        assertThat(statusInDb(pending.getId())).isEqualTo("pending");
        assertThat(statusInDb(requested.getId())).isEqualTo("review_requested");
    }

    @Test
    void recoveryIsIdempotent() {
        PaymentOrder stale = seed(OrderStatus.REVIEW_IN_PROGRESS, REGISTERED);
        age(stale, Duration.ofSeconds(120));

        recovery.recover(Duration.ofSeconds(60));
        assertThat(recovery.recover(Duration.ofSeconds(60))).isZero();

        assertThat(countEvents(stale.getId(), "review_unconfirmed")).isEqualTo(1);
    }

    @Test
    void recoveredEventIsVisibleInTheOrderHistory() throws Exception {
        PaymentOrder stale = seed(OrderStatus.REVIEW_IN_PROGRESS, REGISTERED);
        age(stale, Duration.ofSeconds(120));

        recovery.recover(Duration.ofSeconds(60));

        var detail = getOrder(stale.getId());
        assertThat(detail.get("status").asText()).isEqualTo("review_unconfirmed");
        assertThat(detail.get("events").get(detail.get("events").size() - 1).get("type").asText())
                .isEqualTo("review_unconfirmed");
    }
}
