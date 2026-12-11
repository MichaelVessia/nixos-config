function transformProse(text: string, transform: (part: string, last: boolean) => string): string {
  // Keep code, URLs, and quoted text unchanged.
  const parts = text.split(/(```[\s\S]*?```|`[^`\n]*`|https?:\/\/[^\s]+|"[^"\n]*"|“[^”\n]*”)/g)
  return parts
    .map((part, index) => index % 2 === 0 ? transform(part, index === parts.length - 1) : part)
    .join("")
}

export function slackStyle(text: string): string {
  return transformProse(text.trimEnd(), (part, last) => {
    const lower = part.toLowerCase()
    return last ? lower.replace(/(?<!\.)\.$/, "") : lower
  })
}
