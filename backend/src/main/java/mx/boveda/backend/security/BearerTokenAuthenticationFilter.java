package mx.boveda.backend.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.List;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

/** Authenticates requests using the configured synthetic bearer tokens. */
public class BearerTokenAuthenticationFilter extends OncePerRequestFilter {
    private final String ownerToken;
    private final String accountantToken;

    public BearerTokenAuthenticationFilter(String ownerToken, String accountantToken) {
        this.ownerToken = ownerToken;
        this.accountantToken = accountantToken;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        if (SecurityContextHolder.getContext().getAuthentication() == null) {
            String header = request.getHeader("Authorization");
            if (header != null && header.startsWith("Bearer ")) {
                String candidate = header.substring(7);
                Role role = matches(candidate, ownerToken) ? Role.OWNER
                        : matches(candidate, accountantToken) ? Role.ACCOUNTANT : null;
                if (role != null) {
                    var auth = new UsernamePasswordAuthenticationToken(role.value(), null,
                            List.of(new SimpleGrantedAuthority(role.authority())));
                    SecurityContextHolder.getContext().setAuthentication(auth);
                }
            }
        }
        chain.doFilter(request, response);
    }

    static boolean matches(String candidate, String configured) {
        if (candidate == null || candidate.isBlank() || configured == null || configured.isBlank()) return false;
        return MessageDigest.isEqual(candidate.getBytes(StandardCharsets.UTF_8), configured.getBytes(StandardCharsets.UTF_8));
    }
}
