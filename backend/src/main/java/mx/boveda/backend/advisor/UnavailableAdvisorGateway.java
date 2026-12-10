package mx.boveda.backend.advisor;

public class UnavailableAdvisorGateway implements AdvisorGateway {
    public static final String PENDING = "Asesor pendiente de conexión";

    @Override public AdvisorStatus status() { return new AdvisorStatus("not_connected", false, PENDING); }
    @Override public AdvisorReply advise(AdvisorRequest request) { throw new AdvisorNotConnectedException(); }
}
