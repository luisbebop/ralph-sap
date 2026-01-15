import { Controller } from "@hotwired/stimulus"

// Brazilian document (CPF/CNPJ) formatter and validator
export default class extends Controller {
  static targets = ["input", "status"]
  static values = { type: String }

  connect() {
    this.format()
  }

  format() {
    const value = this.inputTarget.value.replace(/\D/g, "")

    if (this.typeValue === "cpf") {
      this.formatCPF(value)
    } else if (this.typeValue === "cnpj") {
      this.formatCNPJ(value)
    }
  }

  formatCPF(value) {
    let formatted = value

    if (value.length > 3) {
      formatted = value.slice(0, 3) + "." + value.slice(3)
    }
    if (value.length > 6) {
      formatted = formatted.slice(0, 7) + "." + formatted.slice(7)
    }
    if (value.length > 9) {
      formatted = formatted.slice(0, 11) + "-" + formatted.slice(11)
    }

    this.inputTarget.value = formatted.slice(0, 14)

    if (value.length === 11) {
      const isValid = this.validateCPF(value)
      this.updateStatus(isValid, "CPF")
    } else if (value.length > 0) {
      this.updateStatus(null, "CPF")
    } else {
      this.statusTarget.textContent = "Digite um CPF para validar"
      this.statusTarget.className = "mt-1 text-xs text-gray-500"
    }
  }

  formatCNPJ(value) {
    let formatted = value

    if (value.length > 2) {
      formatted = value.slice(0, 2) + "." + value.slice(2)
    }
    if (value.length > 5) {
      formatted = formatted.slice(0, 6) + "." + formatted.slice(6)
    }
    if (value.length > 8) {
      formatted = formatted.slice(0, 10) + "/" + formatted.slice(10)
    }
    if (value.length > 12) {
      formatted = formatted.slice(0, 15) + "-" + formatted.slice(15)
    }

    this.inputTarget.value = formatted.slice(0, 18)

    if (value.length === 14) {
      const isValid = this.validateCNPJ(value)
      this.updateStatus(isValid, "CNPJ")
    } else if (value.length > 0) {
      this.updateStatus(null, "CNPJ")
    } else {
      this.statusTarget.textContent = "Digite um CNPJ para validar"
      this.statusTarget.className = "mt-1 text-xs text-gray-500"
    }
  }

  validateCPF(cpf) {
    if (cpf.length !== 11) return false

    // Check for known invalid CPFs
    if (/^(\d)\1+$/.test(cpf)) return false

    // Validate first digit
    let sum = 0
    for (let i = 0; i < 9; i++) {
      sum += parseInt(cpf.charAt(i)) * (10 - i)
    }
    let digit = 11 - (sum % 11)
    if (digit > 9) digit = 0
    if (digit !== parseInt(cpf.charAt(9))) return false

    // Validate second digit
    sum = 0
    for (let i = 0; i < 10; i++) {
      sum += parseInt(cpf.charAt(i)) * (11 - i)
    }
    digit = 11 - (sum % 11)
    if (digit > 9) digit = 0
    if (digit !== parseInt(cpf.charAt(10))) return false

    return true
  }

  validateCNPJ(cnpj) {
    if (cnpj.length !== 14) return false

    // Check for known invalid CNPJs
    if (/^(\d)\1+$/.test(cnpj)) return false

    // Validate first digit
    const weights1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    let sum = 0
    for (let i = 0; i < 12; i++) {
      sum += parseInt(cnpj.charAt(i)) * weights1[i]
    }
    let digit = sum % 11 < 2 ? 0 : 11 - (sum % 11)
    if (digit !== parseInt(cnpj.charAt(12))) return false

    // Validate second digit
    const weights2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    sum = 0
    for (let i = 0; i < 13; i++) {
      sum += parseInt(cnpj.charAt(i)) * weights2[i]
    }
    digit = sum % 11 < 2 ? 0 : 11 - (sum % 11)
    if (digit !== parseInt(cnpj.charAt(13))) return false

    return true
  }

  updateStatus(isValid, docType) {
    if (isValid === null) {
      this.statusTarget.textContent = `Digite ${docType === "CPF" ? "11" : "14"} digitos`
      this.statusTarget.className = "mt-1 text-xs text-gray-500"
    } else if (isValid) {
      this.statusTarget.textContent = `${docType} valido`
      this.statusTarget.className = "mt-1 text-xs text-green-600"
    } else {
      this.statusTarget.textContent = `${docType} invalido`
      this.statusTarget.className = "mt-1 text-xs text-red-600"
    }
  }
}
