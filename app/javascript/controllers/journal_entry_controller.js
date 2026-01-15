import { Controller } from "@hotwired/stimulus"

// Journal Entry controller for dynamic line management
// Handles adding/removing lines and calculating totals
export default class extends Controller {
  static targets = ["linesContainer", "lineTemplate", "totalDebit", "totalCredit", "balanceStatus"]
  static values = { lineIndex: Number }

  connect() {
    this.lineIndexValue = this.linesContainerTarget.querySelectorAll("[data-line]").length
    this.calculateTotals()
  }

  addLine(event) {
    event.preventDefault()

    const template = this.lineTemplateTarget.innerHTML
    const newLine = template.replace(/NEW_RECORD/g, this.lineIndexValue)

    this.linesContainerTarget.insertAdjacentHTML("beforeend", newLine)
    this.lineIndexValue++
    this.renumberLines()
    this.calculateTotals()
  }

  removeLine(event) {
    event.preventDefault()

    const line = event.target.closest("[data-line]")
    if (!line) return

    // If this is a persisted record, mark for destruction
    const destroyInput = line.querySelector("input[name*='_destroy']")
    if (destroyInput) {
      destroyInput.value = "1"
      line.style.display = "none"
    } else {
      // New record, just remove from DOM
      line.remove()
    }

    this.renumberLines()
    this.calculateTotals()
  }

  renumberLines() {
    const visibleLines = this.linesContainerTarget.querySelectorAll("[data-line]:not([style*='display: none'])")
    visibleLines.forEach((line, index) => {
      const numberSpan = line.querySelector("[data-line-number]")
      if (numberSpan) {
        numberSpan.textContent = index + 1
      }
    })
  }

  updateAmount(event) {
    // Format the input as Brazilian currency
    const input = event.target
    let value = input.value.replace(/\D/g, "")

    if (value === "") {
      value = "0"
    }

    const cents = parseInt(value, 10)
    const reais = cents / 100
    const formatted = reais.toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })

    input.value = formatted

    // Store actual value in data attribute for calculation
    input.dataset.rawValue = (cents / 100).toFixed(2)

    // Clear the opposite field if this one has a value
    const line = input.closest("[data-line]")
    if (line && cents > 0) {
      if (input.dataset.amountType === "debit") {
        const creditInput = line.querySelector("[data-amount-type='credit']")
        if (creditInput) {
          creditInput.value = "0,00"
          creditInput.dataset.rawValue = "0.00"
        }
      } else {
        const debitInput = line.querySelector("[data-amount-type='debit']")
        if (debitInput) {
          debitInput.value = "0,00"
          debitInput.dataset.rawValue = "0.00"
        }
      }
    }

    this.calculateTotals()
  }

  calculateTotals() {
    let totalDebit = 0
    let totalCredit = 0

    const visibleLines = this.linesContainerTarget.querySelectorAll("[data-line]:not([style*='display: none'])")

    visibleLines.forEach(line => {
      const debitInput = line.querySelector("[data-amount-type='debit']")
      const creditInput = line.querySelector("[data-amount-type='credit']")

      if (debitInput) {
        const rawValue = debitInput.dataset.rawValue || this.parseAmount(debitInput.value)
        totalDebit += parseFloat(rawValue) || 0
      }

      if (creditInput) {
        const rawValue = creditInput.dataset.rawValue || this.parseAmount(creditInput.value)
        totalCredit += parseFloat(rawValue) || 0
      }
    })

    // Update totals display
    if (this.hasTotalDebitTarget) {
      this.totalDebitTarget.textContent = this.formatCurrency(totalDebit)
    }

    if (this.hasTotalCreditTarget) {
      this.totalCreditTarget.textContent = this.formatCurrency(totalCredit)
    }

    // Update balance status
    if (this.hasBalanceStatusTarget) {
      const difference = Math.abs(totalDebit - totalCredit)
      const isBalanced = difference < 0.01

      if (isBalanced && totalDebit > 0) {
        this.balanceStatusTarget.textContent = "Equilibrado"
        this.balanceStatusTarget.className = "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800"
      } else if (totalDebit === 0 && totalCredit === 0) {
        this.balanceStatusTarget.textContent = "Sem valores"
        this.balanceStatusTarget.className = "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800"
      } else {
        this.balanceStatusTarget.textContent = `Diferenca: R$ ${this.formatNumber(difference)}`
        this.balanceStatusTarget.className = "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800"
      }
    }
  }

  parseAmount(value) {
    if (!value) return 0
    // Convert Brazilian format (1.234,56) to number
    return parseFloat(value.replace(/\./g, "").replace(",", ".")) || 0
  }

  formatCurrency(value) {
    return `R$ ${this.formatNumber(value)}`
  }

  formatNumber(value) {
    return value.toLocaleString("pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })
  }
}
