import { Controller } from "@hotwired/stimulus"

// Brazilian date input formatter (dd/mm/yyyy)
// Stores ISO format (yyyy-mm-dd) in hidden field
export default class extends Controller {
  static targets = ["input", "hidden"]

  connect() {
    this.format()
  }

  format() {
    let value = this.inputTarget.value.replace(/\D/g, "")
    let formatted = value

    if (value.length > 2) {
      formatted = value.slice(0, 2) + "/" + value.slice(2)
    }
    if (value.length > 4) {
      formatted = formatted.slice(0, 5) + "/" + formatted.slice(5)
    }

    this.inputTarget.value = formatted.slice(0, 10)

    // Update hidden field with ISO format if we have a complete date
    if (value.length === 8) {
      const day = value.slice(0, 2)
      const month = value.slice(2, 4)
      const year = value.slice(4, 8)

      // Basic validation
      const dayNum = parseInt(day, 10)
      const monthNum = parseInt(month, 10)
      const yearNum = parseInt(year, 10)

      if (dayNum >= 1 && dayNum <= 31 && monthNum >= 1 && monthNum <= 12 && yearNum >= 1900 && yearNum <= 2100) {
        if (this.hasHiddenTarget) {
          this.hiddenTarget.value = `${year}-${month}-${day}`
        }
      }
    }
  }
}
