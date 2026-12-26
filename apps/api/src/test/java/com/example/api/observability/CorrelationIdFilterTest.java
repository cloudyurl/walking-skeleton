package com.example.api.observability;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;

class CorrelationIdFilterTest {

	@Test
	void keepsAValidIncomingId() {
		assertThat(CorrelationIdFilter.resolve("checkout-12345678")).isEqualTo("checkout-12345678");
	}

	@ParameterizedTest
	@NullSource
	@ValueSource(strings = { "", "short", "forged\nlog line 12345", "<script>alert(1)</script>" })
	void replacesMissingOrUnsafeIds(String candidate) {
		assertThat(CorrelationIdFilter.resolve(candidate)).isNotEqualTo(candidate)
			.matches("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}");
	}

}
