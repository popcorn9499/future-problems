package com.gobison.backend.security;

import jakarta.servlet.DispatcherType;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.session.ChangeSessionIdAuthenticationStrategy;
import org.springframework.security.web.authentication.session.SessionAuthenticationStrategy;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.security.web.context.SecurityContextRepository;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

/**
 * Configuration class for setting up security rules and filters.
 * All future apis will need to be configured here to be accessible. If you are
 * adding a new API, make sure to add it here.
 */

@Configuration(proxyBeanMethods = false)
@EnableWebSecurity
public class SecurityConfiguration {

        @Bean
        PasswordEncoder passwordEncoder() {
                return new BCryptPasswordEncoder();
        }

        @Bean
        SecurityContextRepository securityContextRepository() {
                return new HttpSessionSecurityContextRepository();
        }

        @Bean
        SessionAuthenticationStrategy sessionAuthenticationStrategy() {
                return new ChangeSessionIdAuthenticationStrategy();
        }

        @Bean
        SecurityFilterChain securityFilterChain(HttpSecurity http, SecurityContextRepository contextRepository,
                        SessionAuthenticationStrategy sessionStrategy) throws Exception {
                return http
                                .cors(Customizer.withDefaults())
                                // CSRF is currently not enabled, would require frontend work to do so
                                .csrf(AbstractHttpConfigurer::disable)
                                .formLogin(AbstractHttpConfigurer::disable)
                                .httpBasic(AbstractHttpConfigurer::disable)
                                .logout(logout -> logout
                                                .logoutUrl("/api/v1/auth/logout")
                                                .invalidateHttpSession(true)
                                                .clearAuthentication(true)
                                                .deleteCookies("JSESSIONID")
                                                .logoutSuccessHandler((request, response, authentication) -> response
                                                                .setStatus(HttpServletResponse.SC_NO_CONTENT)))
                                .requestCache(AbstractHttpConfigurer::disable)
                                .securityContext(context -> context.securityContextRepository(contextRepository)
                                                .requireExplicitSave(true))
                                .sessionManagement(session -> session
                                                .sessionCreationPolicy(SessionCreationPolicy.IF_REQUIRED)
                                                .sessionAuthenticationStrategy(sessionStrategy))

                                .authorizeHttpRequests(authorize -> authorize
                                                .dispatcherTypeMatchers(DispatcherType.ERROR).permitAll()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/auth/register",
                                                                "/api/v1/auth/login")
                                                .permitAll()

                                                .requestMatchers(HttpMethod.GET, "/api/v1/auth/me").authenticated()

                                                .requestMatchers(HttpMethod.POST, "/api/v1/auth/verify-email")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/auth/logout").authenticated()

                                                .requestMatchers(HttpMethod.POST, "/api/v1/conversation").authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/conversations").authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/conversations/*/messages").authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/conversations/*/messages").authenticated()
                                                .requestMatchers(HttpMethod.PATCH, "/api/v1/conversations/*/read").authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/conversations/*/report-rides").authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/conversations/*/reports").authenticated()

                                                .requestMatchers(HttpMethod.GET, "/api/v1/users/me/profile")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.PATCH, "/api/v1/users/me/profile")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/users/*/profile")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/users/*/reviews")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/users/*/reviews")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.DELETE, "/api/v1/users/me")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/dashboard/agreements")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.DELETE, "/api/v1/dashboard/agreements/*/membership")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/dashboard/agreements/*/report-dates").authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/dashboard/agreements/*/reports").authenticated()

                                                .requestMatchers(HttpMethod.POST, "/api/v1/rides/requests",
                                                                "/api/v1/rides/offers")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/rides/requests/*",
                                                                "/api/v1/rides/offers/*")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.PATCH, "/api/v1/rides/requests/*",
                                                                "/api/v1/rides/requests/*/round-trip", "/api/v1/rides/offers/*")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.DELETE, "/api/v1/rides/requests/*",
                                                                "/api/v1/rides/offers/*")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.GET, "/api/v1/rides/requests",
                                                                "/api/v1/rides/offers")
                                                .authenticated()
                                                .requestMatchers(HttpMethod.POST, "/api/v1/rides/offers/*/join-offers",
                                                        "/api/v1/rides/requests/*/join-requests")
                                                .authenticated()

                                                .requestMatchers(HttpMethod.GET, "/api/v1/rides/join-requests/pending")
                                                .authenticated()

                                                .requestMatchers(HttpMethod.POST,
                                                        "/api/v1/rides/join-requests/*/accept",
                                                        "/api/v1/rides/join-requests/*/reject")
                                                .authenticated()

                                                .requestMatchers(HttpMethod.DELETE, "/api/v1/rides/offers/*/join-offers",
                                                        "/api/v1/rides/requests/*/join-requests").authenticated()

                                                .anyRequest().denyAll())

                                .exceptionHandling(exceptions -> exceptions
                                                .authenticationEntryPoint((request, response, exception) -> response
                                                                .setStatus(HttpServletResponse.SC_UNAUTHORIZED))
                                                .accessDeniedHandler((request, response, exception) -> response
                                                                .setStatus(HttpServletResponse.SC_FORBIDDEN)))
                                .build();
        }

        @Bean
        CorsConfigurationSource corsConfigurationSource(
                        @Value("${gobison.auth.allowed-origins}") List<String> allowedOrigins) {
                CorsConfiguration configuration = new CorsConfiguration();
                configuration.setAllowedOrigins(allowedOrigins);
                configuration.setAllowedMethods(List.of("GET", "POST", "PATCH", "DELETE", "OPTIONS"));
                configuration.setAllowedHeaders(List.of("Content-Type", "Accept"));
                configuration.setAllowCredentials(true);
                UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
                source.registerCorsConfiguration("/**", configuration);
                return source;
        }
}
