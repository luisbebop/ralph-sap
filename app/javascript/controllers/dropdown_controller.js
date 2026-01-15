import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "menu"]
  static values = {
    open: { type: Boolean, default: false }
  }

  connect() {
    // Close dropdown when clicking outside
    document.addEventListener('click', this.handleOutsideClick.bind(this))
    // Close dropdown on escape key
    document.addEventListener('keydown', this.handleEscape.bind(this))
  }

  disconnect() {
    document.removeEventListener('click', this.handleOutsideClick.bind(this))
    document.removeEventListener('keydown', this.handleEscape.bind(this))
  }

  toggle(event) {
    event.stopPropagation()
    this.openValue = !this.openValue
    this.updateMenu()
  }

  open() {
    this.openValue = true
    this.updateMenu()
  }

  close() {
    this.openValue = false
    this.updateMenu()
  }

  updateMenu() {
    if (this.hasMenuTarget) {
      if (this.openValue) {
        this.menuTarget.classList.remove('hidden')
        // Add animation classes
        this.menuTarget.classList.add('transition', 'ease-out', 'duration-100', 'transform', 'opacity-100', 'scale-100')
        this.menuTarget.classList.remove('opacity-0', 'scale-95')
      } else {
        // Remove animation classes
        this.menuTarget.classList.add('opacity-0', 'scale-95')
        this.menuTarget.classList.remove('opacity-100', 'scale-100')
        // Hide after animation
        setTimeout(() => {
          if (!this.openValue) {
            this.menuTarget.classList.add('hidden')
          }
        }, 100)
      }
    }
  }

  handleOutsideClick(event) {
    if (this.openValue && this.hasMenuTarget && this.hasButtonTarget) {
      if (!this.menuTarget.contains(event.target) && !this.buttonTarget.contains(event.target)) {
        this.close()
      }
    }
  }

  handleEscape(event) {
    if (event.key === 'Escape' && this.openValue) {
      this.close()
    }
  }
}
