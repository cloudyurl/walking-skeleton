package com.example.api.greeting;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class GreetingRepository {

	private final JdbcClient jdbc;

	GreetingRepository(JdbcClient jdbc) {
		this.jdbc = jdbc;
	}

	public List<Greeting> findAll() {
		return jdbc.sql("SELECT id, message, created_at FROM greeting ORDER BY id LIMIT 100")
			.query(GreetingRepository::map)
			.list();
	}

	public Optional<Greeting> findById(long id) {
		return jdbc.sql("SELECT id, message, created_at FROM greeting WHERE id = :id")
			.param("id", id)
			.query(GreetingRepository::map)
			.optional();
	}

	private static Greeting map(ResultSet rs, int row) throws SQLException {
		return new Greeting(rs.getLong("id"), rs.getString("message"), rs.getTimestamp("created_at").toInstant());
	}

}
