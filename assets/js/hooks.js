// LiveView client hooks for the chat screen.

// Keeps the message list scrolled to the newest message.
export const ScrollBottom = {
  mounted() {
    this.scrollToBottom()
  },
  updated() {
    this.scrollToBottom()
  },
  scrollToBottom() {
    this.el.scrollTop = this.el.scrollHeight
  },
}

// Enter sends the message, Shift+Enter inserts a line break. The server asks
// for the field to be emptied once a message has been sent, because LiveView
// never overwrites the value of the focused field.
export const ComposerKeys = {
  mounted() {
    this.el.addEventListener("keydown", (event) => {
      if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
        event.preventDefault()
        this.el.form.requestSubmit()
      }
    })

    this.handleEvent("composer:clear", () => {
      this.el.value = ""
    })
  },
}
