FROM ghcr.io/gmeligio/flutter-web:3.47.7 AS build

WORKDIR /home/flutter/app
COPY --chown=flutter:flutter frontend/ ./
ARG API_BASE_URL
RUN flutter pub get \
    && flutter build web --release --dart-define=API_BASE_URL="${API_BASE_URL}"

FROM nginx:stable-alpine

COPY deploy/nginx-frontend.conf /etc/nginx/conf.d/default.conf
COPY --from=build /workspace/build/web/ /usr/share/nginx/html/
EXPOSE 80
