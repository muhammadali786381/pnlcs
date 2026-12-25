#!/bin/sh
# pnlcs container entrypoint
set -e

cd /var/www/html

# Coolify creates .env with runtime vars — only create from example if missing
if [ ! -f .env ]; then
    cp .env.example .env
fi

# Ensure storage directories exist (including file cache subdirs)
mkdir -p storage/logs storage/framework/cache/data storage/framework/sessions storage/framework/views storage/framework/testing
chown -R www-data:www-data storage bootstrap/cache
chmod -R 775 storage bootstrap/cache

# Generate key if missing
if [ -z "$APP_KEY" ] || [ "$APP_KEY" = "" ]; then
    php artisan key:generate --force
fi

# Cache config, routes, views for performance
php artisan config:cache
php artisan route:cache
php artisan view:cache

# Debug: verify S3 config after caching
php artisan tinker --execute="echo 'Filesystem: ' . config('filesystems.default') . ' | S3 key: ' . (config('filesystems.disks.s3.key') ? 'SET' : 'NOT SET') . ' | S3 bucket: ' . config('filesystems.disks.s3.bucket');" 2>/dev/null || true

# Run migrations
php artisan migrate --force --no-interaction

# Storage link
php artisan storage:link --force 2>/dev/null || true

exec "$@"
