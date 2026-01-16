import { Controller } from "@hotwired/stimulus"

// Provides loading states for form submissions
// Usage: data-controller="form-submit" on the form
// Add data-form-submit-target="submit" to the submit button
export default class extends Controller {
  static targets = ["submit"]
  static values = {
    loadingText: { type: String, default: "Salvando..." }
  }

  connect() {
    this.element.addEventListener('submit', this.handleSubmit.bind(this))
    this.element.addEventListener('turbo:submit-start', this.handleSubmit.bind(this))
    this.element.addEventListener('turbo:submit-end', this.handleSubmitEnd.bind(this))
  }

  disconnect() {
    this.element.removeEventListener('submit', this.handleSubmit.bind(this))
    this.element.removeEventListener('turbo:submit-start', this.handleSubmit.bind(this))
    this.element.removeEventListener('turbo:submit-end', this.handleSubmitEnd.bind(this))
  }

  handleSubmit(event) {
    if (this.hasSubmitTarget) {
      this.originalText = this.submitTarget.textContent || this.submitTarget.value
      this.submitTarget.disabled = true

      // Add loading spinner
      const spinner = this.createSpinner()
      const text = this.loadingTextValue

      if (this.submitTarget.tagName === 'BUTTON') {
        this.submitTarget.innerHTML = ''
        this.submitTarget.appendChild(spinner)
        this.submitTarget.appendChild(document.createTextNode(' ' + text))
      } else {
        this.submitTarget.value = text
      }

      // Add loading class
      this.submitTarget.classList.add('cursor-wait')
    }
  }

  handleSubmitEnd(event) {
    if (this.hasSubmitTarget && this.originalText) {
      this.submitTarget.disabled = false
      this.submitTarget.classList.remove('cursor-wait')

      if (this.submitTarget.tagName === 'BUTTON') {
        this.submitTarget.textContent = this.originalText
      } else {
        this.submitTarget.value = this.originalText
      }
    }
  }

  createSpinner() {
    const spinner = document.createElement('svg')
    spinner.classList.add('animate-spin', '-ml-1', 'mr-2', 'h-4', 'w-4', 'inline')
    spinner.setAttribute('xmlns', 'http://www.w3.org/2000/svg')
    spinner.setAttribute('fill', 'none')
    spinner.setAttribute('viewBox', '0 0 24 24')
    spinner.innerHTML = `
      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
      <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
    `
    return spinner
  }
}
