import { Controller } from "@hotwired/stimulus"

// Compare page: submits the character form when a character is added, and shows a clicked event in the panel.
export default class extends Controller {
  static targets = ["form", "row", "panel", "detail"]

  submit() {
    this.formTarget.requestSubmit()
  }

  pick({ params: { id } }) {
    const detail = this.detailTargets.find((t) => t.dataset.eventId === String(id))
    if (!detail) return

    this.panelTarget.replaceChildren(detail.content.cloneNode(true))
    this.rowTargets.forEach((row) => row.classList.toggle("is-picked", row.dataset.eventId === String(id)))
  }
}
