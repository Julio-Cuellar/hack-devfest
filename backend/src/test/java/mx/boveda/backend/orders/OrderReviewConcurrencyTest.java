package mx.boveda.backend.orders;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.tangem.IntegrationMode;
import mx.boveda.backend.tangem.TangemGateway.Connection;
import mx.boveda.backend.tangem.TangemGateway.IntegrationStatus;
import mx.boveda.backend.tangem.TangemGateway.ReviewResult;
import org.junit.jupiter.api.Test;

/** Prueba 11: ocho solicitudes simultáneas sobre la misma orden, una sola llega a Tangem. */
@IntegrationTest
class OrderReviewConcurrencyTest extends OrderTestBase {

    private static final int THREADS = 8;

    @Test
    void eightConcurrentReviewsProduceOneSuccessSevenConflictsAndOneGatewayCall() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        when(gateway.status())
                .thenReturn(new IntegrationStatus(Connection.CONNECTED, "x", "review_request", "SEPOLIA"));
        CountDownLatch neverReleased = new CountDownLatch(1);
        when(gateway.requestReview(any())).thenAnswer(invocation -> {
            neverReleased.await(300, TimeUnit.MILLISECONDS); // el ganador "trabaja" 300 ms con la orden reclamada
            return new ReviewResult.Confirmed("REF-CONCURRENT", IntegrationMode.REAL);
        });

        CyclicBarrier barrier = new CyclicBarrier(THREADS);
        ExecutorService pool = Executors.newFixedThreadPool(THREADS);
        List<Future<Integer>> results = new ArrayList<>();
        try {
            for (int i = 0; i < THREADS; i++) {
                Callable<Integer> click = () -> {
                    barrier.await(10, TimeUnit.SECONDS);
                    return mvc.perform(post("/api/orders/" + order.getId() + "/review").with(owner()))
                            .andReturn().getResponse().getStatus();
                };
                results.add(pool.submit(click));
            }
            List<Integer> statuses = new ArrayList<>();
            for (Future<Integer> f : results) {
                statuses.add(f.get(30, TimeUnit.SECONDS));
            }

            assertThat(statuses).filteredOn(s -> s == 200).hasSize(1);
            assertThat(statuses).filteredOn(s -> s == 409).hasSize(THREADS - 1);
        } finally {
            pool.shutdownNow();
        }

        verify(gateway, times(1)).requestReview(any());
        assertThat(countEvents(order.getId(), "review_started")).isEqualTo(1);
        assertThat(countEvents(order.getId(), "review_requested")).isEqualTo(1);
        assertThat(statusInDb(order.getId())).isEqualTo("review_requested");
    }
}
