package mx.boveda.backend.tangem;

import org.springframework.stereotype.Component;

/** Gateway used while Tangem has not been connected. */
public class UnavailableTangemGateway implements TangemGateway {
    @Override public IntegrationStatus status() {
        return new IntegrationStatus(Connection.NOT_CONNECTED, "Tangem pendiente de conexión", "review_request", "SEPOLIA");
    }

    @Override public ReviewResult requestReview(ReviewRequest request) {
        return new ReviewResult.Failed("Tangem pendiente de conexión", IntegrationMode.REAL);
    }
}
