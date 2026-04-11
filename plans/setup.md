# Plano: wine-shop-2 — Rails 8 + Docker + PostgreSQL + Tailwind + Hotwire

## Prompt - Apenas Informativo
```bash
vamos criar um projeto Ruby on rails do zero.

esse projeto vai se chamar wine-shop-2.
ele deve ser criado em Docker.
vamos usar a versão mais recente (lts) do Ruby e também do rails.
o banco de dados sera em PostgreSQL.
esse projeto sera um monolito, e o para o frontend vamos usar o tailwind.
toda a parte de reatividade do frontend sera feita com os recursos do hotwire.
```

## Contexto

Criar um projeto Ruby on Rails 8 do zero em um diretório vazio, configurado para rodar inteiramente em Docker. O projeto é um monolito com PostgreSQL como banco, Tailwind CSS para o frontend (via gem standalone, sem Node.js) e Hotwire (Turbo + Stimulus) para reatividade — ambos já vêm built-in no Rails 8.

---

## Stack

| Componente     | Versão        |
|----------------|---------------|
| Ruby           | 3.4 (latest LTS) |
| Rails          | ~> 8.0        |
| PostgreSQL     | 17            |
| Tailwind CSS   | tailwindcss-rails (binário standalone) |
| Hotwire        | turbo-rails + stimulus-rails (built-in Rails 8) |
| JS             | Import maps (sem Node/webpack) |

---

## Fluxo em 3 fases

```
FASE 1: Bootstrap manual (6 arquivos)
  └── Gemfile, Gemfile.lock, Dockerfile, docker-compose.yml, .dockerignore, entrypoint.sh

FASE 2: Geração via container
  └── docker compose run web rails new . → Rails cria toda a estrutura

FASE 3: Ajustes pós-geração
  └── config/database.yml usa DATABASE_URL, rebuild, db:create, up
```

---

## Fase 1 — Arquivos de Bootstrap

### `Gemfile`
```ruby
# frozen_string_literal: true

source "https://rubygems.org"

gem "rails", "~> 8.0"
```

### `Gemfile.lock`
Arquivo completamente vazio (zero bytes). Deve existir para o `COPY` no Dockerfile não falhar.

### `entrypoint.sh`
```bash
#!/bin/bash
set -e

# Remove server PID legado
rm -f /app/tmp/pids/server.pid

# Garante gems atualizadas sem rebuild
bundle install

exec "$@"
```

### `Dockerfile`
```dockerfile
ARG RUBY_VERSION=3.4
FROM ruby:${RUBY_VERSION}

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential \
      libpq-dev \
      postgresql-client \
      git \
      curl && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives

WORKDIR /app

COPY Gemfile Gemfile.lock ./
RUN bundle install

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

COPY . .

EXPOSE 3000

ENTRYPOINT ["entrypoint.sh"]
CMD ["rails", "server", "-b", "0.0.0.0"]
```

### `docker-compose.yml`
```yaml
name: wine-shop-2

services:
  web:
    build: .
    command: rails server -b 0.0.0.0
    volumes:
      - .:/app
      - bundle_cache:/usr/local/bundle
    ports:
      - "3000:3000"
    environment:
      - RAILS_ENV=development
      - DATABASE_URL=postgresql://postgres:password@db:5432/wine_shop_2_development
      - RAILS_MASTER_KEY=${RAILS_MASTER_KEY}
    depends_on:
      db:
        condition: service_healthy
    stdin_open: true
    tty: true

  db:
    image: postgres:17
    volumes:
      - postgres_data:/var/lib/postgresql/data
    environment:
      - POSTGRES_USER=postgres
      - POSTGRES_PASSWORD=password
      - POSTGRES_DB=wine_shop_2_development
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 5s
      timeout: 5s
      retries: 5

volumes:
  bundle_cache:
  postgres_data:
```

- `bundle_cache` como volume nomeado: gems persistem entre rebuilds
- `service_healthy` no `depends_on`: web só sobe após PostgreSQL aceitar conexões
- `stdin_open` + `tty`: necessário para `rails console` interativo

### `.dockerignore`
```
.git
.gitignore
log/*
tmp/*
*.md
.env
.env.*
node_modules
vendor/bundle
.bundle
```

---

## Fase 2 — Geração do App Rails

```bash
# Build inicial (instala Rails na imagem)
docker compose build

# Gerar o app Rails completo
docker compose run --no-deps web rails new . \
  --force \
  --database=postgresql \
  --css=tailwind \
  --skip-test
```

O `rails new` vai reescrever o Gemfile com todas as gems, criar `app/`, `config/`, `db/`, etc., e rodar `bundle install`.

---

## Fase 3 — Ajustes Pós-Geração

### Ajustar `config/database.yml`

O `rails new` gera com `host: localhost`. Substituir para usar `DATABASE_URL`:

```yaml
default: &default
  adapter: postgresql
  encoding: unicode
  pool: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 } %>
  url: <%= ENV["DATABASE_URL"] %>

development:
  <<: *default

test:
  <<: *default
  url: postgresql://postgres:password@db:5432/wine_shop_2_test

production:
  <<: *default
  url: <%= ENV["DATABASE_URL"] %>
```

### Configurar `RAILS_MASTER_KEY`

```bash
# Ler a master key gerada pelo rails new
cat config/master.key

# Criar .env (nunca commitar)
echo "RAILS_MASTER_KEY=$(cat config/master.key)" > .env
```

Adicionar `.env` ao `.gitignore`.

### Sequência final

```bash
# Rebuild com Gemfile completo
docker compose build

# Criar bancos de dados
docker compose run --no-deps web rails db:create

# Subir tudo
docker compose up
```

---

## Verificação

```bash
# Containers rodando
docker compose ps
# Esperado: web (Up), db (Up - healthy)

# App respondendo
curl http://localhost:3000
# Esperado: página padrão Rails "You're on Rails!"

# Banco conectado
docker compose exec web rails db:version
# Esperado: "Current version: 0"

# Console interativo
docker compose exec web rails console
```

---

## Arquivos críticos a criar

- `Gemfile`
- `Gemfile.lock` (vazio)
- `Dockerfile`
- `docker-compose.yml`
- `entrypoint.sh`
- `.dockerignore`

## Arquivo a ajustar após `rails new`

- `config/database.yml` — substituir `host: localhost` por `url: <%= ENV["DATABASE_URL"] %>`
