import { Controller } from "@hotwired/stimulus"

// Adds and removes name/email rows in the sealed event form (works without JS too: 3 rows are pre-rendered).
export default class extends Controller {
  static targets = ["rows", "template"]

  add(event) {
    event.preventDefault()
    this.rowsTarget.insertAdjacentHTML("beforeend", this.templateTarget.innerHTML)
    const inputs = this.rowsTarget.querySelectorAll("input[type=text]")
    inputs[inputs.length - 1]?.focus()
  }

  remove(event) {
    event.preventDefault()
    const rows = this.rowsTarget.querySelectorAll("[data-row]")
    if (rows.length > 1) event.currentTarget.closest("[data-row]").remove()
  }
}
