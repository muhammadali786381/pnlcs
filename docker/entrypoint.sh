#!/bin/sh
set -e

cd /var/www/html

# Generate key if missing
if [ -z "$APP_KEY" ] || [ "$APP_KEY" = "" ]; then
    php artisan key:generate --force
fi

# Cache config, routes, views for performance
php artisan config:cache
php artisan route:cache
php artisan view:cache

# Run migrations
php artisan migrate --force --no-interaction

# Storage link
php artisan storage:link --force 2>/dev/null || true

exec "$@"
