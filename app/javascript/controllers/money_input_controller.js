import { Controller } from "@hotwired/stimulus"

// Brazilian money input formatter
// Formats values as R$ 1.234,56 and stores cents in hidden field
export default class extends Controller {
  static targets = ["input", "hidden", "display"]

  connect() {
    this.format()
  }

  format() {
    let value = this.inputTarget.value.replace(/\D/g, "")

    if (value === "") {
      value = "0"
    }

    // Store cents in hidden field
    const cents = parseInt(value, 10)
    if (this.hasHiddenTarget) {
      this.hiddenTarget.value = cents
    }

    // Format for display
    const reais = cents / 100
    const formatted = reais.toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })

    // Update input with formatted value (without R$)
    this.inputTarget.value = formatted

    // Update display with full format
    if (this.hasDisplayTarget) {
      this.displayTarget.textContent = `R$ ${formatted}`
    }
  }
}
