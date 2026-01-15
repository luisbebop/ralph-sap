import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["fileName", "fileType", "csvOptions"]

  fileSelected(event) {
    const file = event.target.files[0]
    if (file) {
      this.fileNameTarget.textContent = `Arquivo selecionado: ${file.name}`
      this.fileNameTarget.classList.remove("hidden")

      // Auto-detect file type from extension
      const extension = file.name.split('.').pop().toLowerCase()
      if (extension === 'csv') {
        this.fileTypeTarget.value = 'csv'
        this.showCsvOptions()
      } else if (['ofx', 'qfx'].includes(extension)) {
        this.fileTypeTarget.value = 'ofx'
        this.hideCsvOptions()
      }
    }
  }

  fileTypeChanged(event) {
    if (event.target.value === 'csv') {
      this.showCsvOptions()
    } else {
      this.hideCsvOptions()
    }
  }

  showCsvOptions() {
    if (this.hasCsvOptionsTarget) {
      this.csvOptionsTarget.classList.remove("hidden")
    }
  }

  hideCsvOptions() {
    if (this.hasCsvOptionsTarget) {
      this.csvOptionsTarget.classList.add("hidden")
    }
  }
}
