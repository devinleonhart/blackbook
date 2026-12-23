import { Controller } from "@hotwired/stimulus"

// Compare page: submits the character form when a character is added, and shows a clicked event in the panel.
// On narrow screens the panel covers the foot of the page, so it appears only while an event is picked.
export default class extends Controller {
  static targets = ["form", "row", "selected", "panel", "detail"]

  submit() {
    this.formTarget.requestSubmit()
  }

  pick({ params: { id } }) {
    const detail = this.detailTargets.find((t) => t.dataset.eventId === String(id))
    if (!detail) return

    this.panelTarget.replaceChildren(detail.content.cloneNode(true))
    this.selectedTarget.classList.remove("is-empty")
    this.mark(String(id))
  }

  clear() {
    this.selectedTarget.classList.add("is-empty")
    this.mark(null)
  }

  mark(id) {
    this.rowTargets.forEach((row) => {
      const picked = row.dataset.eventId === id
      row.classList.toggle("is-picked", picked)
      row.setAttribute("aria-pressed", picked)
    })
  }
}
