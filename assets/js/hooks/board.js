import confetti from "../../vendor/confetti"

const calm = () => matchMedia("(prefers-reduced-motion: reduce)").matches

const party = (colors, count = 160) => {
  if (calm()) return
  for (const x of [0.15, 0.85]) {
    confetti({
      particleCount: count,
      spread: 75,
      startVelocity: 55,
      angle: x < 0.5 ? 60 : 120,
      origin: {x, y: 0.75},
      colors,
    })
  }
}

// Shows an element that removes itself once its CSS animation ends.
const flash = (parent, className, text) => {
  const el = document.createElement("div")
  el.className = className
  el.textContent = text
  el.addEventListener("animationend", () => el.remove())
  parent.append(el)
  return el
}

// The big screen. Each person's element carries data-person, on the podium or below it, so
// people can be followed as they move between the two.
export const Board = {
  mounted() {
    // Popups and banners live outside the markup LiveView patches.
    this.layer = document.createElement("div")
    document.body.append(this.layer)
    this.layer.className = "stage"
    this.layer.style.cssText = "position:fixed;inset:0;min-height:0;background:none;pointer-events:none;z-index:30"
    this.layer.dataset.look = this.el.closest("[data-look]").dataset.look

    this.handleEvent("celebrate", ({points, leader, comebacks}) => {
      for (const {id, change} of points) this.popup(id, change)
      if (comebacks.length) flash(this.layer, "banner", `${comebacks.join(" & ")}: comeback!`)
      else if (leader) flash(this.layer, "banner", `${leader.name} takes the lead!`)
      if (leader) party([leader.color, "#ffffff", "#ffd23f"])
    })
    this.handleEvent("finale", ({colors}) => {
      party(colors, 220)
      setTimeout(() => party(colors, 220), 900)
    })
  },

  beforeUpdate() {
    this.before = new Map(this.people().map(el => [el.dataset.person, el.getBoundingClientRect()]))
  },

  updated() {
    this.layer.dataset.look = this.el.closest("[data-look]").dataset.look
    // Where everyone ends up, measured before anything starts sliding.
    this.after = new Map(this.people().map(el => [el.dataset.person, el.getBoundingClientRect()]))
    if (calm() || !this.before) return
    for (const el of this.people()) {
      const from = this.before.get(el.dataset.person)
      if (!from) continue
      const to = this.after.get(el.dataset.person)
      const dx = from.left + from.width / 2 - (to.left + to.width / 2)
      const dy = from.top + from.height / 2 - (to.top + to.height / 2)
      if (Math.abs(dx) < 2 && Math.abs(dy) < 2) continue
      el.animate(
        [{transform: `translate(${dx}px, ${dy}px)`}, {transform: "none"}],
        {duration: 700, easing: "cubic-bezier(0.3, 1.2, 0.4, 1)"},
      )
    }
  },

  destroyed() {
    this.layer.remove()
  },

  people() {
    return [...this.el.querySelectorAll("[data-person]")]
  },

  popup(id, change) {
    const el = this.people().find(el => el.dataset.person === id)
    if (!el) return
    const box = this.after?.get(id) || el.getBoundingClientRect()
    const popup = flash(this.layer, "popup", change > 0 ? `+${change}` : `−${-change}`)
    if (change < 0) popup.dataset.loss = ""
    popup.style.right = "auto"
    popup.style.left = `${box.right - popup.offsetWidth - 8}px`
    popup.style.top = `${Math.max(8, box.top - 8)}px`
  },
}
