# frozen_string_literal: true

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
