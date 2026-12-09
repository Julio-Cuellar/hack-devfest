package mx.boveda.backend.advisor;

public interface AdvisorGateway {
    AdvisorStatus status();
    AdvisorReply advise(AdvisorRequest request);
}
