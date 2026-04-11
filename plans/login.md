# Plano: Autenticação com Devise + Tela de Login

## Prompt - Apenas Informativo
```
vamos criar a tela de login.

pra isso precisamos criar os models, controllers, views necessários.
vamos usar o Devise para autenticação.
teremos dois tipos de acesso a aplicação, user e admin.
a principio, vamos implementar a tela de login e a home de acesso aos users.
o cadastro de usuários deve solicitar os dados básicos como nome, email, telefone e endereço,
mas para cadastro na aplicação, inicial sera obrigario apenas nome e email.
na tela de login vamos usar a imagem app\assets\images\Login.svg, com fundo na cor #FF2D55
```

## Contexto

O projeto `wine-shop-2` é um Rails 8.1.3 recém-gerado (Ruby 3.4.9, PostgreSQL, Propshaft, Tailwind, Hotwire/Importmap) sem nenhum scaffolding de autenticação. Precisamos entregar o fluxo inicial de acesso à loja: um usuário consegue se cadastrar com dados mínimos, fazer login e cair em uma home autenticada. A tela de login precisa seguir o design indicado — fundo `#FF2D55` e a arte `app/assets/images/Login.svg`.

A aplicação terá dois perfis (`user` e `admin`), mas nesta entrega só o fluxo do `user` é construído — a coluna `role` já fica criada para não gerar migração extra depois. Profile completo (telefone e endereço) é opcional no cadastro agora; o banco já guarda esses campos para a tela de edição futura.

## Decisões confirmadas com o usuário

- **Único `User` com enum `role`** (`user` / `admin`). Sem model Admin separado.
- **Idioma pt-BR** (`rails-i18n` + `devise-i18n`).
- **Endereço como colunas estruturadas no `User`** (cep, logradouro, numero, complemento, bairro, cidade, estado).
- **Home inicial simples**: saudação `Olá, <nome>` + botão Sair.

---

## Stack adicionada

| Componente     | Versão / Gem           |
|----------------|------------------------|
| Devise         | `devise`               |
| i18n Rails     | `rails-i18n`           |
| i18n Devise    | `devise-i18n`          |
| bcrypt         | (transitivo via Devise)|

---

## Gems a adicionar (`Gemfile`)

Logo após `gem "jbuilder"`:

```ruby
gem "devise"
gem "rails-i18n"
gem "devise-i18n"
```

Não descomentar `bcrypt` — Devise já o traz como dependência.

---

## Migration — editar a gerada pelo Devise antes de rodar `db:migrate`

Como nada foi migrado ainda, editamos o arquivo `db/migrate/*_devise_create_users.rb` criado por `rails g devise User` e já colocamos todas as colunas de perfil/endereço/role em uma única migration:

```ruby
class DeviseCreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      ## Database authenticatable
      t.string :email,              null: false, default: ""
      t.string :encrypted_password, null: false, default: ""

      ## Recoverable
      t.string   :reset_password_token
      t.datetime :reset_password_sent_at

      ## Rememberable
      t.datetime :remember_created_at

      ## Perfil
      t.string  :nome,     null: false
      t.string  :telefone

      ## Endereço (opcional nesta entrega)
      t.string  :cep
      t.string  :logradouro
      t.string  :numero
      t.string  :complemento
      t.string  :bairro
      t.string  :cidade
      t.string  :estado,   limit: 2

      ## Autorização
      t.integer :role,     null: false, default: 0

      t.timestamps null: false
    end

    add_index :users, :email,                unique: true
    add_index :users, :reset_password_token, unique: true
    add_index :users, :role
  end
end
```

Sem colunas de `:confirmable`/`:trackable`/`:lockable` — módulos não usados nesta entrega.

---

## Model `app/models/user.rb`

```ruby
class User < ApplicationRecord
  devise :database_authenticatable,
         :registerable,
         :recoverable,
         :rememberable,
         :validatable

  enum :role, { user: 0, admin: 1 }, default: :user

  validates :nome, presence: true
end
```

`:validatable` já cuida de e-mail/senha — não duplicar. `nome` é a única validação extra. Telefone e endereço ficam sem validação (opcional agora, editável na tela de perfil futura).

---

## `ApplicationController`

[app/controllers/application_controller.rb](../app/controllers/application_controller.rb) passa a exigir autenticação global e configurar os strong params do Devise — sem precisar subclassear `Devise::RegistrationsController`.

```ruby
class ApplicationController < ActionController::Base
  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :authenticate_user!
  before_action :configure_permitted_parameters, if: :devise_controller?

  layout :layout_by_resource

  protected

  def configure_permitted_parameters
    extra = [:nome, :telefone, :cep, :logradouro, :numero,
             :complemento, :bairro, :cidade, :estado]
    devise_parameter_sanitizer.permit(:sign_up,        keys: extra)
    devise_parameter_sanitizer.permit(:account_update, keys: extra)
  end

  def layout_by_resource
    devise_controller? ? "devise" : "application"
  end
end
```

`layout_by_resource` é a forma mais limpa de trocar o layout em todos os controllers do Devise sem subclassear nenhum — assim a tela de login não herda o wrapper `<main class="container mx-auto mt-28 px-5 flex">` do [app/views/layouts/application.html.erb](../app/views/layouts/application.html.erb).

---

## Rotas ([config/routes.rb](../config/routes.rb))

```ruby
Rails.application.routes.draw do
  devise_for :users

  get "up" => "rails/health#show", as: :rails_health_check

  authenticated :user do
    root "home#index", as: :authenticated_root
  end

  unauthenticated do
    root "devise/sessions#new", as: :unauthenticated_root
  end
end
```

Os blocos `authenticated`/`unauthenticated` fazem com que `/` sirva login para visitantes deslogados e a home para logados — sem precisar sobrescrever `after_sign_in_path_for`.

---

## Locale pt-BR

1. Em [config/application.rb](../config/application.rb), dentro de `class Application`:
   ```ruby
   config.i18n.default_locale    = :"pt-BR"
   config.i18n.available_locales = [:"pt-BR"]
   config.i18n.fallbacks         = [:en]
   ```
2. `rails-i18n` entrega tudo o que Rails precisa, `devise-i18n` entrega tudo que Devise precisa — nada a copiar manualmente dessas gems.
3. Criar `config/locales/pt-BR.yml` só para os labels da aplicação:
   ```yaml
   "pt-BR":
     activerecord:
       models:
         user: "Usuário"
       attributes:
         user:
           nome: "Nome"
           email: "E-mail"
           password: "Senha"
           password_confirmation: "Confirmação de senha"
           current_password: "Senha atual"
           telefone: "Telefone"
           cep: "CEP"
           logradouro: "Logradouro"
           numero: "Número"
           complemento: "Complemento"
           bairro: "Bairro"
           cidade: "Cidade"
           estado: "Estado (UF)"
           role: "Perfil"
     home:
       greeting: "Olá, %{nome}"
       sign_out: "Sair"
   ```

---

## Controllers e views

### `HomeController`

Criar via `bin/rails generate controller Home index` e deixar o corpo vazio — a autenticação é herdada do `ApplicationController`.

```ruby
class HomeController < ApplicationController
  def index
  end
end
```

### Layout dedicado — `app/views/layouts/devise.html.erb` (novo)

Responsável pelo fundo `#FF2D55` e por NÃO aplicar o container central usado no layout padrão. Classes como `bg-[#FF2D55]` são valores arbitrários do Tailwind — o JIT do `tailwindcss-rails` varre os `.erb` e inclui na build sem precisar editar `tailwind.config.js`.

```erb
<!DOCTYPE html>
<html lang="pt-BR">
  <head>
    <title><%= content_for(:title) || "Wine Shop" %></title>
    <meta name="viewport" content="width=device-width,initial-scale=1">
    <%= csrf_meta_tags %>
    <%= csp_meta_tag %>
    <%= yield :head %>
    <%= stylesheet_link_tag :app, "data-turbo-track": "reload" %>
    <%= javascript_importmap_tags %>
  </head>
  <body class="bg-[#FF2D55] min-h-screen">
    <% if flash.any? %>
      <div class="fixed top-4 right-4 z-50 space-y-2">
        <% flash.each do |type, msg| %>
          <div class="rounded-lg bg-white/95 px-4 py-3 shadow-lg text-sm text-gray-800"><%= msg %></div>
        <% end %>
      </div>
    <% end %>
    <%= yield %>
  </body>
</html>
```

### Views do Devise

Rodar `bin/rails generate devise:i18n:views` (não rodar `devise:views` separado — o comando i18n já gera tudo em pt-BR) e sobrescrever:

- **`app/views/devise/sessions/new.html.erb`** — split layout com `image_tag "Login.svg"` à esquerda e o formulário (email + senha + lembrar-me) dentro de um card branco à direita. `image_tag` funciona out-of-the-box via Propshaft.
- **`app/views/devise/registrations/new.html.erb`** — mesmo frame, mas com apenas `nome`, `email`, `password`, `password_confirmation` (os campos de telefone/endereço ficam NULL e serão preenchidos na tela de perfil futura).

Esqueleto do `sessions/new.html.erb`:

```erb
<section class="min-h-screen flex flex-col lg:flex-row">
  <div class="lg:w-1/2 flex items-center justify-center p-8">
    <%= image_tag "Login.svg", alt: "Wine Shop", class: "max-w-md w-full h-auto drop-shadow-xl" %>
  </div>
  <div class="lg:w-1/2 flex items-center justify-center p-8">
    <div class="w-full max-w-md bg-white rounded-2xl shadow-2xl p-8">
      <h1 class="text-3xl font-bold text-gray-900 mb-6">Entrar</h1>
      <%= form_for(resource, as: resource_name, url: session_path(resource_name), html: { class: "space-y-4" }) do |f| %>
        <div>
          <%= f.label :email, class: "block text-sm font-medium text-gray-700" %>
          <%= f.email_field :email, autofocus: true, autocomplete: "email",
                class: "mt-1 w-full rounded-lg border-gray-300 focus:border-[#FF2D55] focus:ring-[#FF2D55]" %>
        </div>
        <div>
          <%= f.label :password, class: "block text-sm font-medium text-gray-700" %>
          <%= f.password_field :password, autocomplete: "current-password",
                class: "mt-1 w-full rounded-lg border-gray-300 focus:border-[#FF2D55] focus:ring-[#FF2D55]" %>
        </div>
        <% if devise_mapping.rememberable? %>
          <div class="flex items-center">
            <%= f.check_box :remember_me, class: "rounded border-gray-300 text-[#FF2D55] focus:ring-[#FF2D55]" %>
            <%= f.label :remember_me, class: "ml-2 text-sm text-gray-700" %>
          </div>
        <% end %>
        <%= f.submit "Entrar",
              class: "w-full bg-[#FF2D55] text-white font-semibold py-3 rounded-lg hover:brightness-110 transition" %>
      <% end %>
      <div class="mt-6 text-sm text-center space-y-2">
        <%= render "devise/shared/links" %>
      </div>
    </div>
  </div>
</section>
```

O `registrations/new.html.erb` segue o mesmo shape, trocando os inputs para `nome` / `email` / `password` / `password_confirmation` + `render "devise/shared/error_messages", resource: resource`.

### `app/views/home/index.html.erb`

Usa o layout padrão (`application.html.erb`), então só o conteúdo:

```erb
<div class="w-full">
  <h1 class="text-3xl font-bold mb-4"><%= t("home.greeting", nome: current_user.nome) %></h1>
  <%= button_to t("home.sign_out"), destroy_user_session_path, method: :delete,
        class: "bg-[#FF2D55] text-white font-semibold px-4 py-2 rounded-lg hover:brightness-110 transition" %>
</div>
```

---

## Observação sobre o `Login.svg`

O arquivo pesa 2,4 MB — é bem grande para um SVG e quase com certeza contém raster embutido. **Não bloqueia esta entrega** (Propshaft serve, cache do browser ajuda), mas fica como débito técnico: re-exportar otimizado (ou converter para WebP/PNG) em um ticket futuro. Usar `image_tag` (não base64) para o browser poder cachear.

---

## Checklist de execução (na ordem)

1. Editar `Gemfile` → adicionar `devise`, `rails-i18n`, `devise-i18n`.
2. `bundle install`.
3. `bin/rails generate devise:install`.
4. `bin/rails generate devise User`.
5. Editar a migration gerada com o shape da seção "Migration".
6. `bin/rails db:create db:migrate`.
7. Reescrever [app/models/user.rb](../app/models/user.rb).
8. Ajustar i18n em [config/application.rb](../config/application.rb).
9. Criar `config/locales/pt-BR.yml`.
10. `bin/rails generate devise:i18n:views`.
11. Reescrever [config/routes.rb](../config/routes.rb).
12. Reescrever [app/controllers/application_controller.rb](../app/controllers/application_controller.rb).
13. `bin/rails generate controller Home index` e deixar a action vazia.
14. Criar `app/views/layouts/devise.html.erb`.
15. Sobrescrever `app/views/devise/sessions/new.html.erb`.
16. Sobrescrever `app/views/devise/registrations/new.html.erb`.
17. Substituir `app/views/home/index.html.erb` pelo conteúdo acima.
18. Rodar a verificação (seção abaixo).

---

## Arquivos críticos a modificar

- [Gemfile](../Gemfile)
- [config/application.rb](../config/application.rb)
- [config/routes.rb](../config/routes.rb)
- `config/locales/pt-BR.yml` (novo)
- [app/controllers/application_controller.rb](../app/controllers/application_controller.rb)
- `app/controllers/home_controller.rb` (novo)
- `app/models/user.rb` (novo)
- `db/migrate/*_devise_create_users.rb` (novo, gerado pelo Devise e editado)
- `app/views/layouts/devise.html.erb` (novo)
- `app/views/devise/sessions/new.html.erb` (novo)
- `app/views/devise/registrations/new.html.erb` (novo)
- `app/views/home/index.html.erb` (novo)

---

## Verificação end-to-end

1. `bundle install` resolve Devise/devise-i18n/rails-i18n/bcrypt.
2. `bin/rails db:create db:migrate` cria `users` com 17 colunas + `id`/`created_at`/`updated_at`.
3. `bin/rails runner 'p User.columns.map(&:name)'` confirma as colunas em português.
4. `bin/dev` sobe Puma + Tailwind watcher (o Procfile.dev já existe via `tailwindcss-rails`).
5. Visitar `http://localhost:3000/` deslogado → tela vermelha `#FF2D55` com `Login.svg` à esquerda e formulário à direita.
6. Clicar em "Cadastrar" → preencher só `nome`, `email`, `password`, `password_confirmation` → enviar.
7. Espera-se redirect para `/` mostrando "Olá, <nome>" e botão "Sair".
8. Clicar em "Sair" → volta para a tela vermelha de login.
9. Login novamente → volta para home.
10. Console: `User.first.telefone.nil?` → `true`; `User.first.role` → `"user"`; `User.first.user?` → `true`.
11. DevTools no login: `<body>` com `background-color: rgb(255, 45, 85)` e a SVG carrega HTTP 200.
12. Console: `User.first.admin!` → coluna vira `admin` (prova do enum; UI de admin fica para entrega futura).

---

## Explicitamente fora de escopo (nesta entrega)

- UI/guard para o perfil `admin` (`authenticate_admin!`, namespace admin, etc.) — só a coluna `role` fica criada.
- Tela de edição de perfil para preencher telefone/endereço depois (os strong params já permitem esses campos para não precisar mexer aqui de novo).
- Módulos Devise `:confirmable`, `:trackable`, `:lockable`, `:timeoutable`, `:omniauthable`.
- Força de senha, 2FA, OAuth.
- Testes automatizados (model + request specs para o fluxo de auth) — próximo ticket.
