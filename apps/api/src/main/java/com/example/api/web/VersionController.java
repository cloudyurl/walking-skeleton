package com.example.api.web;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Lets anyone map a running environment back to the exact commit it was built from. */
@RestController
class VersionController {

	record Version(String version, String commit, String environment) {
	}

	private final Version version;

	VersionController(@Value("${app.version}") String version, @Value("${app.commit}") String commit,
			@Value("${app.environment}") String environment) {
		this.version = new Version(version, commit, environment);
	}

	@GetMapping("/api/version")
	Version version() {
		return version;
	}

}
