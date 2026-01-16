# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :trackable

  # Roles
  enum :role, {
    user: 0,
    admin: 1,
    owner: 2
  }

  # Associations
  belongs_to :company, optional: true
  belongs_to :current_company, class_name: "Company", optional: true

  # Validations
  validates :name, presence: true
  validates :cpf, uniqueness: { allow_blank: true }
  validate :cpf_valid, if: -> { cpf.present? }

  # Returns the active company (current_company or company)
  def active_company
    current_company || company
  end

  # Switch to a different company
  def switch_company!(new_company)
    update!(current_company: new_company)
  end

  # Available companies for this user (for company selector)
  def available_companies
    if company.present?
      Company.where(id: company_id).active
    else
      Company.none
    end
  end

  # Check if user has access to a specific company
  def has_access_to?(company)
    self.company_id == company.id
  end

  # Role label in Portuguese
  def role_label
    {
      "user" => "Usuário",
      "admin" => "Administrador",
      "owner" => "Proprietário"
    }[role]
  end

  # Formatted CPF (XXX.XXX.XXX-XX)
  def formatted_cpf
    return nil if cpf.blank?

    clean_cpf = cpf.to_s.gsub(/\D/, "")
    return cpf if clean_cpf.length != 11

    "#{clean_cpf[0..2]}.#{clean_cpf[3..5]}.#{clean_cpf[6..8]}-#{clean_cpf[9..10]}"
  end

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
