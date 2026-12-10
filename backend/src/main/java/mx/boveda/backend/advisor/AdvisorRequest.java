package mx.boveda.backend.advisor;

import java.util.List;
import java.util.Map;

public record AdvisorRequest(List<AdvisorMessage> messages, AdvisorImage image, Map<String, Object> form) {
}
