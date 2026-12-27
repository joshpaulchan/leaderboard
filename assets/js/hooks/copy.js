// Copies data-copy. The clipboard API needs HTTPS, which a home network rarely has, so this
// falls back to selecting a temporary field.
export const Copy = {
  mounted() {
    const label = this.el.textContent
    this.el.addEventListener("click", async () => {
      const text = this.el.dataset.copy
      let copied = false
      try {
        await navigator.clipboard.writeText(text)
        copied = true
      } catch {
        const field = Object.assign(document.createElement("textarea"), {value: text})
        document.body.append(field)
        field.select()
        copied = document.execCommand("copy")
        field.remove()
      }
      this.el.textContent = copied ? "Copied" : "Couldn't copy"
      setTimeout(() => (this.el.textContent = label), 1500)
    })
  },
}
