FROM eclipse-temurin:21-jdk AS build

WORKDIR /workspace
COPY backend/ ./
RUN bash ./mvnw --batch-mode -DskipTests package

FROM eclipse-temurin:21-jre

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 10001 --create-home appuser

WORKDIR /app
COPY --from=build --chown=10001:10001 /workspace/target/backend-0.0.1-SNAPSHOT.jar /app/app.jar
COPY --chown=10001:10001 deploy/backend-entrypoint.sh /app/entrypoint.sh
RUN chmod 0555 /app/entrypoint.sh
USER 10001:10001
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD status=$(curl --silent --output /dev/null --write-out '%{http_code}' http://127.0.0.1:8080/api/v1/auth/me) && { [ "$status" = "200" ] || [ "$status" = "401" ]; }
ENTRYPOINT ["/app/entrypoint.sh"]
