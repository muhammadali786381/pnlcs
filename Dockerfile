# ── Stage 1: Frontend build ───────────────────────────────────────────────
FROM node:22-alpine AS frontend
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci
COPY vite.config.js tailwind.config.js* postcss.config.js* ./
COPY resources/ resources/
COPY themes/ themes/
RUN npm run build

# ── Stage 2: Composer dependencies ───────────────────────────────────────
FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist
COPY . .
RUN composer dump-autoload --optimize --no-dev

# ── Stage 3: Production runtime ──────────────────────────────────────────
FROM php:8.4-fpm-alpine

# System deps
RUN apk add --no-cache \
    nginx supervisor curl \
    freetype-dev libjpeg-turbo-dev libpng-dev libzip-dev icu-dev \
    oniguruma-dev libxml2-dev

# PHP extensions
RUN docker-php-ext-configure gd --with-freetype --with-jpeg \
 && docker-php-ext-install -j$(nproc) \
    pdo_mysql mysqli gd zip intl bcmath pcntl opcache exif xml

# PHP production config
RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
COPY docker/php.ini "$PHP_INI_DIR/conf.d/99-pnlcs.ini"

# Nginx config
COPY docker/nginx.conf /etc/nginx/http.d/default.conf

# Supervisor config
COPY docker/supervisord.conf /etc/supervisord.conf

# App
WORKDIR /var/www/html
COPY --from=vendor /app .
COPY --from=frontend /app/public/build public/build

# Permissions
RUN chown -R www-data:www-data storage bootstrap/cache \
 && chmod -R 775 storage bootstrap/cache

# Entrypoint handles migrations + cache on startup
COPY docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 80

ENTRYPOINT ["/entrypoint.sh"]
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisord.conf"]
