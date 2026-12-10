package mx.boveda.backend.security;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.http.HttpMethod;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.security.web.access.AccessDeniedHandler;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import com.fasterxml.jackson.databind.ObjectMapper;
import mx.boveda.backend.common.GlobalExceptionHandler;
import mx.boveda.backend.auth.AuthSessionRepository;
import java.time.Clock;
import java.util.Arrays;
import java.util.List;
import com.fasterxml.jackson.databind.ObjectMapper;

/**
 * Esqueleto. El agente de plataforma lo completa con el filtro de token Bearer, los manejadores JSON de
 * 401/403, CORS y los tokens demo (DEMO_OWNER_TOKEN, DEMO_ACCOUNTANT_TOKEN).
 */
@Configuration
@EnableMethodSecurity
public class SecurityConfig {

    @Bean
    BearerTokenAuthenticationFilter bearerTokenAuthenticationFilter(
            @Value("${boveda.security.owner-token:}") String ownerToken,
            @Value("${boveda.security.accountant-token:}") String accountantToken,
            AuthSessionRepository sessions, Clock authClock, JwtService jwt) {
        return new BearerTokenAuthenticationFilter(ownerToken, accountantToken, sessions, authClock, jwt);
    }

    @Bean
    JwtService jwtService(@Value("${boveda.auth.jwt-secret:}") String secret,
                          @Value("${boveda.auth.session-ttl:12h}") java.time.Duration ttl,
                          Clock authClock, ObjectMapper mapper) {
        return new JwtService(secret, authClock, ttl, mapper);
    }

    @Bean
    AuthenticationEntryPoint jsonAuthenticationEntryPoint(ObjectMapper mapper) {
        return (request, response, exception) -> {
            response.setStatus(HttpStatus.UNAUTHORIZED.value());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            mapper.writeValue(response.getOutputStream(), GlobalExceptionHandler.body("unauthorized",
                    "Falta el token o no es válido.", null, null));
        };
    }

    @Bean
    AccessDeniedHandler jsonAccessDeniedHandler(ObjectMapper mapper) {
        return (request, response, exception) -> {
            response.setStatus(HttpStatus.FORBIDDEN.value());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            mapper.writeValue(response.getOutputStream(), GlobalExceptionHandler.body("forbidden",
                    "Tu rol no puede ejecutar esta acción.", null, null));
        };
    }

    @Bean
    org.springframework.web.cors.CorsConfigurationSource corsConfigurationSource(
            @Value("${boveda.cors.origin:http://localhost:5173}") String origins) {
        var cors = new org.springframework.web.cors.CorsConfiguration();
        cors.setAllowedOrigins(Arrays.stream(origins.split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList());
        cors.setAllowedMethods(List.of("GET", "POST", "PUT", "DELETE", "OPTIONS"));
        cors.setAllowedHeaders(List.of("Authorization", "Content-Type"));
        cors.setAllowCredentials(false);
        var source = new org.springframework.web.cors.UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", cors);
        return source;
    }

    @Bean
    SecurityFilterChain filterChain(HttpSecurity http, BearerTokenAuthenticationFilter bearerFilter,
                                    AuthenticationEntryPoint entryPoint, AccessDeniedHandler deniedHandler) throws Exception {
        http.csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .cors(c -> {})
                .exceptionHandling(e -> e.authenticationEntryPoint(entryPoint).accessDeniedHandler(deniedHandler))
                .authorizeHttpRequests(a -> a.requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers(HttpMethod.POST, "/api/auth/register", "/api/auth/login").permitAll()
                        .requestMatchers("/api/**").authenticated().anyRequest().permitAll())
                .addFilterBefore(bearerFilter, UsernamePasswordAuthenticationFilter.class)
                .httpBasic(AbstractHttpConfigurer::disable)
                .formLogin(AbstractHttpConfigurer::disable);
        return http.build();
    }
}
