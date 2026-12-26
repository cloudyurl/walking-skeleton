.PHONY: up down logs test test-api test-ui smoke load
BASE_URL ?= http://localhost:8088

up: ## Build and start everything locally
	docker compose up -d --build --wait
	@echo "App      http://localhost:8088"
	@echo "Grafana  http://localhost:3000/d/skeleton"
down:
	docker compose down
logs:
	docker compose logs -f api web
test: ## Unit and integration tests
	cd apps/api && ./mvnw -B -ntp verify
	cd apps/web && npm ci && npm run lint && npm test
test-api: ## API automation
	cd automation/api && npm ci && BASE_URL=$(BASE_URL) npm test
test-ui: ## UI automation
	cd automation/ui && npm ci && npx playwright install chromium && BASE_URL=$(BASE_URL) npm test
smoke:
	cd automation/api && npm ci && BASE_URL=$(BASE_URL) npm run test:smoke
load:
	k6 run -e BASE_URL=$(BASE_URL) automation/load/greetings.js
