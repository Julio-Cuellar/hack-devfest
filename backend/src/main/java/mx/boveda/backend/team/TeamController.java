package mx.boveda.backend.team;

import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/team")
@PreAuthorize("hasRole('OWNER')")
public class TeamController {
    private final TeamService team;
    public TeamController(TeamService team) { this.team = team; }

    @PostMapping("/invitations")
    @ResponseStatus(HttpStatus.CREATED)
    public TeamService.InvitationCreated invite(@RequestBody(required = false) InvitationRequest request) {
        return team.invite(request == null ? null : request.email(), request == null ? null : request.permissions());
    }
    @GetMapping
    public TeamService.TeamView team() { return team.team(); }
    @PutMapping("/members/{id}/permissions")
    public TeamService.MemberView update(@PathVariable UUID id, @RequestBody(required = false) PermissionsRequest request) {
        return team.updatePermissions(id, request == null ? null : request.permissions());
    }
    @DeleteMapping("/members/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void remove(@PathVariable UUID id) { team.removeMember(id); }
    @DeleteMapping("/invitations/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void revoke(@PathVariable UUID id) { team.revokeInvitation(id); }

    public record InvitationRequest(String email, List<String> permissions) { }
    public record PermissionsRequest(List<String> permissions) { }
}
