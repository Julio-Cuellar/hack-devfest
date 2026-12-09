package mx.boveda.backend.advisor;

/** Error de transporte del adaptador local; su manejador mantiene el contrato público estable. */
public class AdvisorNotConnectedException extends RuntimeException {
    public AdvisorNotConnectedException() { super(UnavailableAdvisorGateway.PENDING); }
}
