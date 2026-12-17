package com.smart_web.backend.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

@Validated
@ConfigurationProperties(prefix = "hunter")
public record HunterProperties(
        @NotNull @Valid Scheduler scheduler,
        @NotNull @Valid Http http,
        @NotNull @Valid Security security,
        @NotNull @Valid Notifications notifications
) {
    public record Scheduler(
            boolean enabled,
            @Min(1000) long pollDelayMs,
            @Min(1) int batchSize,
            @Min(1) int maxConcurrentFetches,
            @DecimalMin("0.0") @DecimalMax("0.5") double jitterRatio,
            @Min(60) int maxBackoffSec
    ) {
    }

    public record Http(
            @Min(500) int connectTimeoutMs,
            @Min(1000) int responseTimeoutMs,
            @Min(0) int maxRedirects,
            @Min(1024) int maxResponseBytes,
            @NotBlank String userAgent
    ) {
    }

    public record Security(
            boolean allowLoopbackForTests
    ) {
    }

    public record Notifications(
            @Min(50) int maxExcerptLength,
            @NotNull @Valid Discord discord,
            @NotNull @Valid Telegram telegram
    ) {
        public record Discord(String webhookUrl) {
            public boolean isConfigured() {
                return webhookUrl != null && !webhookUrl.isBlank();
            }
        }

        public record Telegram(
                @NotBlank String apiBaseUrl,
                String botToken,
                String chatId
        ) {
            public boolean isConfigured() {
                return botToken != null && !botToken.isBlank()
                        && chatId != null && !chatId.isBlank();
            }
        }
    }
}
