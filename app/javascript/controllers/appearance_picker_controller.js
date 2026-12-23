import { Controller } from "@hotwired/stimulus"

// Type-ahead token box for choosing several characters: tagging an image, or the characters in an event.
// Options marked data-selected="true" start chosen. The field value names the hidden inputs.
export default class extends Controller {
  static targets = ["input", "option", "suggestions", "tokens", "submit"]
  static values = { field: { type: String, default: "character_ids[]" } }

  connect() {
    this.selected = new Set()
    this.activeIndex = -1
    this.describeInput()
    this.optionTargets
      .filter((o) => o.dataset.selected === "true")
      .forEach((o) => this.addToken(o.dataset.characterId, o.dataset.name, { focus: false }))
    this.renderSubmit()
  }

  focusInput() {
    this.inputTarget.focus()
  }

  onInput() {
    this.renderSuggestions()
  }

  onKeydown(event) {
    const open = !this.suggestionsTarget.classList.contains("hidden")
    const rows = this.currentRows()

    switch (event.key) {
      case "ArrowDown":
        if (!open || rows.length === 0) return
        event.preventDefault()
        this.moveActive(1, rows)
        break
      case "ArrowUp":
        if (!open || rows.length === 0) return
        event.preventDefault()
        this.moveActive(-1, rows)
        break
      case "Enter":
      case "Tab": {
        // With a suggestion open, accept it; otherwise Enter submits and Tab moves on.
        const row = rows[this.activeIndex] || rows[0]
        if (open && row) {
          event.preventDefault()
          this.addToken(row.dataset.characterId, row.dataset.name)
        } else if (event.key === "Enter" && this.inputTarget.value.trim() !== "") {
          // A name that matches nobody must not be dropped by submitting the form.
          event.preventDefault()
        }
        break
      }
      case "Escape":
        this.closeSuggestions()
        break
      case "Backspace":
        if (this.inputTarget.value === "") this.removeLastToken()
        break
      default:
        break
    }
  }

  chooseSuggestion(event) {
    const el = event.currentTarget
    this.addToken(el.dataset.characterId, el.dataset.name)
  }

  removeToken(event) {
    const pill = event.currentTarget.closest(".bb-token")
    if (!pill) return
    this.selected.delete(pill.dataset.characterId)
    pill.remove()
    this.renderSubmit()
    this.inputTarget.focus()
  }

  // --- internals ---

  // The input is a combobox over the list of suggestions, for screen readers.
  describeInput() {
    if (!this.suggestionsTarget.id) this.suggestionsTarget.id = `suggestions-${crypto.getRandomValues(new Uint32Array(1))[0]}`
    this.inputTarget.setAttribute("role", "combobox")
    this.inputTarget.setAttribute("aria-autocomplete", "list")
    this.inputTarget.setAttribute("aria-controls", this.suggestionsTarget.id)
    this.inputTarget.setAttribute("aria-expanded", "false")
  }

  availableOptions() {
    return this.optionTargets.filter((o) => !this.selected.has(o.dataset.characterId))
  }

  renderSuggestions() {
    const query = this.inputTarget.value.trim().toLowerCase()
    this.suggestionsTarget.innerHTML = ""
    this.activeIndex = -1

    if (query === "") {
      this.closeSuggestions()
      return
    }

    const matches = this.availableOptions()
      .filter((o) => o.dataset.name.toLowerCase().includes(query))
      .slice(0, 8)

    if (matches.length === 0) {
      const none = document.createElement("p")
      none.className = "bb-token-none"
      none.setAttribute("role", "status")
      none.textContent = "No character to add by that name"
      this.suggestionsTarget.appendChild(none)
      this.suggestionsTarget.classList.remove("hidden")
      this.highlight()
      return
    }

    matches.forEach((o, i) => {
      const btn = document.createElement("button")
      btn.type = "button"
      btn.id = `${this.suggestionsTarget.id}-${i}`
      btn.tabIndex = -1
      btn.className = "bb-token-suggestion"
      btn.setAttribute("role", "option")
      btn.textContent = o.dataset.name
      btn.dataset.characterId = o.dataset.characterId
      btn.dataset.name = o.dataset.name
      btn.dataset.action = "appearance-picker#chooseSuggestion"
      this.suggestionsTarget.appendChild(btn)
    })

    this.activeIndex = 0
    this.highlight()
    this.suggestionsTarget.classList.remove("hidden")
  }

  currentRows() {
    return Array.from(this.suggestionsTarget.querySelectorAll(".bb-token-suggestion"))
  }

  moveActive(delta, rows) {
    this.activeIndex = (this.activeIndex + delta + rows.length) % rows.length
    this.highlight()
  }

  highlight() {
    const rows = this.currentRows()
    rows.forEach((row, i) => {
      row.classList.toggle("bb-token-suggestion--active", i === this.activeIndex)
      row.setAttribute("aria-selected", i === this.activeIndex)
    })
    const active = rows[this.activeIndex]
    this.inputTarget.setAttribute("aria-expanded", rows.length > 0)
    if (active) {
      this.inputTarget.setAttribute("aria-activedescendant", active.id)
      active.scrollIntoView({ block: "nearest" })
    } else {
      this.inputTarget.removeAttribute("aria-activedescendant")
    }
  }

  addToken(id, name, { focus = true } = {}) {
    if (!id || this.selected.has(id)) return
    this.selected.add(id)

    const pill = document.createElement("span")
    pill.className = "bb-token"
    pill.dataset.characterId = id

    const label = document.createElement("span")
    label.textContent = name
    pill.appendChild(label)

    const remove = document.createElement("button")
    remove.type = "button"
    remove.className = "bb-token__remove"
    remove.setAttribute("aria-label", `Remove ${name}`)
    remove.textContent = "×"
    remove.dataset.action = "appearance-picker#removeToken"
    pill.appendChild(remove)

    const hidden = document.createElement("input")
    hidden.type = "hidden"
    hidden.name = this.fieldValue
    hidden.value = id
    pill.appendChild(hidden)

    this.tokensTarget.appendChild(pill)

    this.inputTarget.value = ""
    this.closeSuggestions()
    this.renderSubmit()
    if (focus) {
      this.inputTarget.focus()
      this.dispatch("change")
    }
  }

  removeLastToken() {
    const pills = this.tokensTarget.querySelectorAll(".bb-token")
    const last = pills[pills.length - 1]
    if (!last) return
    this.selected.delete(last.dataset.characterId)
    last.remove()
    this.renderSubmit()
  }

  closeSuggestions() {
    this.suggestionsTarget.classList.add("hidden")
    this.suggestionsTarget.innerHTML = ""
    this.activeIndex = -1
    this.highlight()
  }

  renderSubmit() {
    if (!this.hasSubmitTarget) return
    const count = this.selected.size
    this.submitTarget.disabled = count === 0
    this.submitTarget.textContent =
      count === 0 ? "Add characters" : `Add ${count} character${count === 1 ? "" : "s"}`
  }
}
