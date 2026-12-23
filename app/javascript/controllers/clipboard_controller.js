import { Controller } from "@hotwired/stimulus"

// Copies the source target's text, and says so on the button for a moment.
export default class extends Controller {
  static targets = ["source", "button"]

  connect() {
    this.label = this.buttonTarget.textContent
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.sourceTarget.textContent)
      this.say("Copied")
    } catch {
      // Refused by the browser, or not a secure page, where there is no clipboard.
      this.say("Copy failed")
    }
  }

  say(message) {
    this.buttonTarget.textContent = message
    clearTimeout(this.timer)
    this.timer = setTimeout(() => { this.buttonTarget.textContent = this.label }, 1500)
  }
}
