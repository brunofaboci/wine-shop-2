#!/bin/bash
set -e

# Remove server PID legado para evitar "A server is already running"
rm -f /rails/tmp/pids/server.pid

# Garante gems atualizadas no volume bundle_cache sem necessitar rebuild
bundle install

# Delega para o entrypoint do Rails (roda db:prepare ao iniciar o servidor)
exec /rails/bin/docker-entrypoint "$@"
