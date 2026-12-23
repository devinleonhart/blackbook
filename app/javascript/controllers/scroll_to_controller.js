import { Controller } from "@hotwired/stimulus"

// Brings its element into view after a visit: the event just saved, in a long list. Turbo scrolls to the top once
// it has rendered, so this waits for the page to load.
export default class extends Controller {
  connect() {
    this.show = () => this.element.scrollIntoView({ block: "center" })
    requestAnimationFrame(() => requestAnimationFrame(this.show))
  }
}
