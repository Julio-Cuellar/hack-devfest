package mx.boveda.backend.advisor;

import java.util.List;

public record AdvisorReply(String action, String text, String semaphore, String kind, List<String> warnings) {
}
