package mx.boveda.backend.tangem;

import java.util.concurrent.atomic.AtomicInteger;

/** Deterministic in-process simulation; it performs no network or background work. */
public class SimulatedTangemGateway implements TangemGateway {
    private final String operation;
    private final String network;
    private final AtomicInteger invocations = new AtomicInteger();

    public SimulatedTangemGateway(String operation, String network) {
        this.operation = operation;
        this.network = network;
    }

    @Override public IntegrationStatus status() {
        return new IntegrationStatus(Connection.SIMULATED, "Simulación", operation, network);
    }

    @Override public ReviewResult requestReview(ReviewRequest request) {
        invocations.incrementAndGet();
        if ("review_request".equals(operation)) {
            return new ReviewResult.Confirmed("sim-" + request.attemptId(), IntegrationMode.SIMULATED);
        }
        if ("read_only".equals(operation)) {
            return new ReviewResult.ReadOnly("Consulta de solo lectura aceptada. No se creó ninguna solicitud.",
                    IntegrationMode.SIMULATED);
        }
        return new ReviewResult.Failed("Operación de Tangem desconocida", IntegrationMode.SIMULATED);
    }

    public int invocations() { return invocations.get(); }
}
