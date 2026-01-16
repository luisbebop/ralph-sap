import { Controller } from "@hotwired/stimulus"

// Handles nested forms with dynamic add/remove functionality
// Used for fiscal document items
export default class extends Controller {
  static targets = ["container", "template", "item", "destroyField", "totalField", "taxRow"]

  connect() {
    this.updateItemNumbers()
  }

  addItem(event) {
    event.preventDefault()

    const template = this.templateTarget
    const content = template.innerHTML.replace(/NEW_RECORD/g, new Date().getTime())
    this.containerTarget.insertAdjacentHTML("beforeend", content)

    this.updateItemNumbers()
  }

  removeItem(event) {
    event.preventDefault()

    const item = event.target.closest("[data-nested-form-target='item']")
    if (!item) return

    // Find the associated tax row
    const taxRow = item.nextElementSibling
    if (taxRow && taxRow.hasAttribute("data-nested-form-target") &&
        taxRow.getAttribute("data-nested-form-target").includes("taxRow")) {
      taxRow.remove()
    }

    // If item has an ID (existing record), mark for destruction
    const destroyField = item.querySelector("[data-nested-form-target='destroyField']")
    if (destroyField && destroyField.name.includes("[id]")) {
      destroyField.value = "1"
      item.style.display = "none"
    } else {
      // New record, just remove from DOM
      item.remove()
    }

    this.updateItemNumbers()
  }

  updateItemNumbers() {
    const items = this.containerTarget.querySelectorAll("[data-nested-form-target='item']")
    let visibleIndex = 1

    items.forEach((item, index) => {
      if (item.style.display !== "none") {
        const numberField = item.querySelector("input[name*='[item_number]']")
        if (numberField && !numberField.value) {
          numberField.value = visibleIndex
        }
        visibleIndex++
      }
    })
  }

  calculateTotal(event) {
    const row = event.target.closest("tr")
    if (!row) return

    const quantityField = row.querySelector("input[name*='[quantity]']")
    const unitPriceField = row.querySelector("input[name*='[unit_price]']")
    const totalField = row.querySelector("[data-nested-form-target='totalField']")

    if (!quantityField || !unitPriceField || !totalField) return

    const quantity = this.parseNumber(quantityField.value)
    const unitPrice = this.parseNumber(unitPriceField.value)
    const total = quantity * unitPrice

    totalField.value = this.formatNumber(total, 2)
  }

  parseNumber(value) {
    if (!value) return 0
    // Handle Brazilian format: 1.234,56 -> 1234.56
    return parseFloat(value.replace(/\./g, "").replace(",", ".")) || 0
  }

  formatNumber(value, decimals = 2) {
    // Format to Brazilian format: 1234.56 -> 1.234,56
    return value.toFixed(decimals)
      .replace(".", ",")
      .replace(/\B(?=(\d{3})+(?!\d))/g, ".")
  }
}
