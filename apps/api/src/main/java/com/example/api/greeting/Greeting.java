package com.example.api.greeting;

import java.time.Instant;

public record Greeting(long id, String message, Instant createdAt) {
}
