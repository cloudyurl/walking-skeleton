package com.example.api.observability;

import java.io.IOException;
import java.util.UUID;
import java.util.regex.Pattern;

import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Ties one user action together across the browser, logs, traces and error responses.
 * Runs just inside Spring's server observation filter so the trace span already exists.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class CorrelationIdFilter extends OncePerRequestFilter {

	public static final String HEADER = "X-Correlation-ID";

	public static final String TRACE_HEADER = "X-Trace-ID";

	public static final String MDC_KEY = "correlationId";

	/** Client input ends up in logs, so anything outside this shape is replaced. */
	private static final Pattern VALID = Pattern.compile("[A-Za-z0-9-]{8,64}");

	private static final Logger log = LoggerFactory.getLogger(CorrelationIdFilter.class);

	private final Tracer tracer;

	public CorrelationIdFilter(Tracer tracer) {
		this.tracer = tracer;
	}

	@Override
	protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
			throws ServletException, IOException {
		String correlationId = resolve(request.getHeader(HEADER));
		response.setHeader(HEADER, correlationId);
		Span span = tracer.currentSpan();
		if (span != null) {
			span.tag("correlation.id", correlationId);
			response.setHeader(TRACE_HEADER, span.context().traceId());
		}
		long start = System.nanoTime();
		try (var ignored = MDC.putCloseable(MDC_KEY, correlationId)) {
			try {
				chain.doFilter(request, response);
			}
			finally {
				log.atInfo()
					.addKeyValue("httpMethod", request.getMethod())
					.addKeyValue("httpPath", request.getRequestURI())
					.addKeyValue("httpStatus", response.getStatus())
					.addKeyValue("durationMs", (System.nanoTime() - start) / 1_000_000)
					.log("Request completed");
			}
		}
	}

	static String resolve(String candidate) {
		return candidate != null && VALID.matcher(candidate).matches() ? candidate : UUID.randomUUID().toString();
	}

}
