package com.example.api.greeting;

import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/greetings")
class GreetingController {

	private static final Logger log = LoggerFactory.getLogger(GreetingController.class);

	private final GreetingRepository greetings;

	GreetingController(GreetingRepository greetings) {
		this.greetings = greetings;
	}

	@GetMapping
	List<Greeting> list() {
		List<Greeting> found = greetings.findAll();
		log.info("Loaded {} greetings from the database", found.size());
		return found;
	}

	@GetMapping("/{id}")
	Greeting get(@PathVariable long id) {
		return greetings.findById(id).orElseThrow(() -> new GreetingNotFoundException(id));
	}

}
