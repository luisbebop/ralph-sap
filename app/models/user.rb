# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :trackable

  # Validations
  validates :name, presence: true
  validates :cpf, uniqueness: { allow_blank: true }
  validate :cpf_valid, if: -> { cpf.present? }

  private

  def cpf_valid
    return if valid_cpf?(cpf)

    errors.add(:cpf, "invalido")
  end

  def valid_cpf?(cpf)
    cpf = cpf.to_s.gsub(/\D/, "")
    return false if cpf.length != 11
    return false if cpf.chars.uniq.length == 1

    # Calculate first verification digit
    sum = 0
    9.times { |i| sum += cpf[i].to_i * (10 - i) }
    d1 = (sum * 10 % 11) % 10

    # Calculate second verification digit
    sum = 0
    10.times { |i| sum += cpf[i].to_i * (11 - i) }
    d2 = (sum * 10 % 11) % 10

    cpf[9].to_i == d1 && cpf[10].to_i == d2
  end
end
