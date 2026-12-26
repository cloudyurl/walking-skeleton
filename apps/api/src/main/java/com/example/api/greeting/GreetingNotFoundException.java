package com.example.api.greeting;

public class GreetingNotFoundException extends RuntimeException {

	GreetingNotFoundException(long id) {
		super("Greeting " + id + " was not found");
	}

}
