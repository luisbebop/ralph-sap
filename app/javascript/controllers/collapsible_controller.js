import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "icon"]
  static values = {
    open: { type: Boolean, default: false }
  }

  connect() {
    this.updateState()
  }

  toggle() {
    this.openValue = !this.openValue
    this.updateState()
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
