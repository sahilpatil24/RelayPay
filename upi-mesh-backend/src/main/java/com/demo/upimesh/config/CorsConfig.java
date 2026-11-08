package com.demo.upimesh.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.CorsRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Permissive CORS for local development — lets you also hit these endpoints
 * from a browser (e.g. testing with a REST client extension, or the H2
 * console's fetch calls) without fighting the browser's CORS policy. The
 * Flutter app itself doesn't need this (CORS is a browser-only concept —
 * Dio/native HTTP clients aren't subject to it), but it's cheap and harmless
 * to leave on for a project at this stage.
 */
@Configuration
public class CorsConfig implements WebMvcConfigurer {
    @Override
    public void addCorsMappings(CorsRegistry registry) {
        registry.addMapping("/api/**")
                .allowedOriginPatterns("*")
                .allowedMethods("GET", "POST", "PUT", "DELETE", "OPTIONS")
                .allowedHeaders("*");
    }
}
