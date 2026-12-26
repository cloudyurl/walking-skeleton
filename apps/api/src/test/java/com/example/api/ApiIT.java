package com.example.api;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;

import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Import;

import static org.assertj.core.api.Assertions.assertThat;

/** Drives the running app over HTTP against a real PostgreSQL. */
@Import(TestcontainersConfiguration.class)
@ExtendWith(OutputCaptureExtension.class)
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, 
		properties = { "management.server.port=0", "spring.test.metrics.export=true" })
class ApiIT {

	private static final String CORRELATION_ID = "it-correlation-0001";

	private final HttpClient http = HttpClient.newHttpClient();

	@Value("${local.server.port}")
	private int port;

	@Value("${local.management.port}")
	private int managementPort;

	@Test
	void returnsGreetingsStoredInTheDatabase() throws Exception {
		var response = get(port, "/api/greetings");
		assertThat(response.statusCode()).isEqualTo(200);
		assertThat(response.body()).contains("Hello World from PostgreSQL");
	}

	@Test
	void carriesTheCorrelationIdIntoHeadersAndLogs(CapturedOutput output) throws Exception {
		var response = get(port, "/api/greetings/1");
		assertThat(response.headers().firstValue("X-Correlation-ID")).hasValue(CORRELATION_ID);
		String traceId = response.headers().firstValue("X-Trace-ID").orElseThrow();
		assertThat(output.getOut().lines()).anySatisfy(line -> assertThat(line).contains("Request completed")
			.contains(CORRELATION_ID)
			.contains(traceId));
	}

	@Test
	void errorsAreProblemDetailsWithTheCorrelationId() throws Exception {
		var missing = get(port, "/api/greetings/999999");
		assertThat(missing.statusCode()).isEqualTo(404);
		assertThat(missing.body()).contains(CORRELATION_ID);
		var invalid = get(port, "/api/greetings/not-a-number");
		assertThat(invalid.statusCode()).isEqualTo(400);
		assertThat(invalid.body()).contains(CORRELATION_ID);
	}

	@Test
	void actuatorIsOnlyOnTheManagementPort() throws Exception {
		assertThat(get(port, "/actuator/prometheus").statusCode()).isEqualTo(404);
		assertThat(get(managementPort, "/actuator/health/readiness").body()).contains("UP");
		assertThat(get(managementPort, "/actuator/prometheus").statusCode()).isEqualTo(200);
	}

	@Test
	void reportsTheRunningVersion() throws Exception {
		assertThat(get(port, "/api/version").body()).contains("\"commit\"");
	}

	private HttpResponse<String> get(int targetPort, String path) throws Exception {
		var request = HttpRequest.newBuilder(URI.create("http://localhost:" + targetPort + path))
			.header("X-Correlation-ID", CORRELATION_ID)
			.build();
		return http.send(request, HttpResponse.BodyHandlers.ofString());
	}

}
