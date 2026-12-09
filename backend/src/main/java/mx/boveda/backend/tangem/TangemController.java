package mx.boveda.backend.tangem;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/integration/tangem")
public class TangemController {
    private final TangemGateway gateway;
    private final String operation;
    private final String network;

    public TangemController(TangemGateway gateway,
                            @org.springframework.beans.factory.annotation.Value("${boveda.tangem.operation:review_request}") String operation,
                            @org.springframework.beans.factory.annotation.Value("${boveda.tangem.network:SEPOLIA}") String network) {
        this.gateway = gateway;
        this.operation = operation;
        this.network = network;
    }

    @GetMapping
    public TangemGateway.IntegrationStatus status() {
        var status = gateway.status();
        return new TangemGateway.IntegrationStatus(status.status(), status.label(), operation, network);
    }
}
