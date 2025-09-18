.PHONY: help setup run test test-http clean db-up db-down db-logs db-shell db-bootstrap db-url

DOCKER_COMPOSE := docker-compose

help:
	@echo "Available commands:"
	@echo "  setup       - Install deps, start database, and run migrations"
	@echo "  run         - Run the Phoenix application"
	@echo "  test        - Run mix tests (uses MIX_ENV=test)"
	@echo "  test-http   - Run the HTTP smoke-test script (--http-only)"
	@echo "  clean       - Stop containers and remove build artefacts"
	@echo "  db-up       - Start the PostgreSQL database"
	@echo "  db-down     - Stop the PostgreSQL database"
	@echo "  db-logs     - Tail database logs"
	@echo "  db-shell    - Open a psql shell inside the container"
	@echo "  db-bootstrap- Ensure databases/users exist inside Postgres"
	@echo "  db-url      - Print DATABASE_URL examples"

setup:
	@echo "Setting up the project..."
	@$(DOCKER_COMPOSE) up -d
	@echo "Waiting for database to be ready..."
	@sleep 5
	@MIX_ENV=dev mix deps.get
	@MIX_ENV=dev mix ecto.migrate
	@echo "Setup complete!"

run:
	@./bin/start.sh

test:
	@$(DOCKER_COMPOSE) up -d
	@./bin/test.sh

test-http:
	@./bin/test.sh --http-only

clean:
	@echo "Stopping containers and cleaning build artefacts..."
	@$(DOCKER_COMPOSE) down -v
	@rm -rf _build deps

db-up:
	@$(DOCKER_COMPOSE) up -d

db-down:
	@$(DOCKER_COMPOSE) down

db-logs:
	@$(DOCKER_COMPOSE) logs -f postgres

db-shell:
	@$(DOCKER_COMPOSE) exec postgres psql -U messaging_user -d messaging_service

db-bootstrap:
	@$(DOCKER_COMPOSE) exec -T postgres psql -U messaging_user -d postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='messaging_user'" | grep -q 1 \
		|| $(DOCKER_COMPOSE) exec -T postgres psql -U postgres -d postgres -c "CREATE ROLE messaging_user WITH LOGIN PASSWORD 'messaging_password' SUPERUSER;"
	@$(DOCKER_COMPOSE) exec -T postgres psql -U messaging_user -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='messaging_service'" | grep -q 1 \
		|| $(DOCKER_COMPOSE) exec -T postgres psql -U messaging_user -d postgres -c "CREATE DATABASE messaging_service OWNER messaging_user;"
	@$(DOCKER_COMPOSE) exec -T postgres psql -U messaging_user -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='messaging_service_test'" | grep -q 1 \
		|| $(DOCKER_COMPOSE) exec -T postgres psql -U messaging_user -d postgres -c "CREATE DATABASE messaging_service_test OWNER messaging_user;"

db-url:
	@echo "Phoenix will use these URLs by default (unless DATABASE_URL is set):"
	@echo "  dev : postgres://messaging_user:messaging_password@127.0.0.1:55432/messaging_service"
	@echo "  test: postgres://messaging_user:messaging_password@127.0.0.1:55432/messaging_service_test"
