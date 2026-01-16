import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "icon"]
  static values = {
    open: { type: Boolean, default: false },
    key: { type: String, default: "" }
  }

  connect() {
    this.restoreState()
    this.updateState()

    // Handle Turbo cache restoration
    this.boundRestoreOnTurbo = this.restoreOnTurbo.bind(this)
    document.addEventListener('turbo:render', this.boundRestoreOnTurbo)
  }

  disconnect() {
    document.removeEventListener('turbo:render', this.boundRestoreOnTurbo)
  }

  restoreOnTurbo() {
    this.restoreState()
    this.updateState()
  }

  restoreState() {
    // Check if this section contains the active page link
    const hasActiveLink = this.hasContentTarget &&
      this.contentTarget.querySelector('a.bg-gray-900') !== null

    if (hasActiveLink) {
      // Always expand if contains active link
      this.openValue = true
      return
    }

    // Restore from localStorage
    if (this.keyValue) {
      const stored = localStorage.getItem(`sidebar_${this.keyValue}`)
      if (stored !== null) {
        this.openValue = stored === 'true'
      }
    }
  }

  toggle() {
    this.openValue = !this.openValue
    this.updateState()
    this.saveState()
  }

  saveState() {
    if (this.keyValue) {
      localStorage.setItem(`sidebar_${this.keyValue}`, String(this.openValue))
    }
  }

  updateState() {
    if (this.hasContentTarget) {
      if (this.openValue) {
        this.contentTarget.classList.remove('hidden')
      } else {
        this.contentTarget.classList.add('hidden')
      }
    }

    if (this.hasIconTarget) {
      if (this.openValue) {
        this.iconTarget.classList.remove('-rotate-90')
        this.iconTarget.classList.add('rotate-0')
      } else {
        this.iconTarget.classList.add('-rotate-90')
        this.iconTarget.classList.remove('rotate-0')
      }
    }
  }

  open() {
    this.openValue = true
    this.updateState()
  }

  close() {
    this.openValue = false
    this.updateState()
  }
}
