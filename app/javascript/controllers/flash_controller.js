import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    timeout: { type: Number, default: 5000 }
  }

  connect() {
    if (this.timeoutValue > 0) {
      this.timeout = setTimeout(() => {
        this.dismiss()
      }, this.timeoutValue)
    }
  }

  disconnect() {
    if (this.timeout) {
      clearTimeout(this.timeout)
    }
  }

  dismiss() {
    // Add fade out animation
    this.element.style.transition = 'opacity 0.3s ease-out'
    this.element.style.opacity = '0'

    // Remove element after animation
    setTimeout(() => {
      this.element.remove()
    }, 300)
  }
}
