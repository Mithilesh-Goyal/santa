import { Controller } from "@hotwired/stimulus"

// Copies `text` to the clipboard and briefly changes the button label.
export default class extends Controller {
  static values = { text: String, done: { type: String, default: "Copied!" } }
  static targets = ["label"]

  async copy(event) {
    event.preventDefault()
    try {
      await navigator.clipboard.writeText(this.textValue)
    } catch (_error) {
      this.fallbackCopy()
    }
    this.flash()
  }

  fallbackCopy() {
    const field = document.createElement("textarea")
    field.value = this.textValue
    field.setAttribute("readonly", "")
    field.className = "visually-hidden"
    document.body.appendChild(field)
    field.select()
    document.execCommand("copy")
    field.remove()
  }

  flash() {
    const label = this.hasLabelTarget ? this.labelTarget : this.element
    const original = label.textContent
    label.textContent = this.doneValue
    this.element.classList.add("copied")
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      label.textContent = original
      this.element.classList.remove("copied")
    }, 1800)
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
