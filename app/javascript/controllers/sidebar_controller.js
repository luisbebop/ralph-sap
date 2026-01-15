import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sidebar"]
  static values = {
    open: { type: Boolean, default: false }
  }

  connect() {
    // Close sidebar when clicking outside on mobile
    document.addEventListener('click', this.handleOutsideClick.bind(this))
    // Close sidebar on escape key
    document.addEventListener('keydown', this.handleEscape.bind(this))
  }

  disconnect() {
    document.removeEventListener('click', this.handleOutsideClick.bind(this))
    document.removeEventListener('keydown', this.handleEscape.bind(this))
  }

  toggle(event) {
    event.stopPropagation()
    this.openValue = !this.openValue
    this.updateSidebar()
  }

  open() {
    this.openValue = true
    this.updateSidebar()
  }

  close() {
    this.openValue = false
    this.updateSidebar()
  }

  updateSidebar() {
    if (this.hasSidebarTarget) {
      if (this.openValue) {
        this.sidebarTarget.classList.remove('-translate-x-full')
        this.sidebarTarget.classList.add('translate-x-0')
        // Add overlay on mobile
        this.showOverlay()
      } else {
        // Only hide on mobile (smaller than lg breakpoint)
        if (window.innerWidth < 1024) {
          this.sidebarTarget.classList.add('-translate-x-full')
          this.sidebarTarget.classList.remove('translate-x-0')
          this.hideOverlay()
        }
      }
    }
  }

  showOverlay() {
    if (window.innerWidth < 1024) {
      let overlay = document.getElementById('sidebar-overlay')
      if (!overlay) {
        overlay = document.createElement('div')
        overlay.id = 'sidebar-overlay'
        overlay.className = 'fixed inset-0 bg-gray-600 bg-opacity-75 z-30 lg:hidden transition-opacity duration-300 ease-in-out'
        overlay.addEventListener('click', () => this.close())
        document.body.appendChild(overlay)
      }
      overlay.classList.remove('hidden')
    }
  }

  hideOverlay() {
    const overlay = document.getElementById('sidebar-overlay')
    if (overlay) {
      overlay.classList.add('hidden')
    }
  }

  handleOutsideClick(event) {
    if (window.innerWidth < 1024 && this.openValue) {
      const sidebar = this.hasSidebarTarget ? this.sidebarTarget : null
      if (sidebar && !sidebar.contains(event.target)) {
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
