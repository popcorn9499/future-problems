FROM ghcr.io/gmeligio/flutter-web:3.47.7 AS build

USER root
WORKDIR /home/flutter/app
RUN chown flutter:flutter /home/flutter/app
COPY --chown=flutter:flutter frontend/ ./
USER flutter
ARG API_BASE_URL=http://localhost:8080
RUN flutter pub get \
    && flutter build web --release --dart-define=API_BASE_URL="${API_BASE_URL}"

FROM nginx:stable-alpine

COPY deploy/nginx-frontend.conf /etc/nginx/conf.d/default.conf
COPY --from=build /home/flutter/app/build/web/ /usr/share/nginx/html/
EXPOSE 80
