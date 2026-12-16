// Match the iOS build setting. Use the standard HTTPS port and a bare DNS origin.
export function publicOrigin(value) {
  if (!/^https:\/\/([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$/.test(value)) return false
  return !value.endsWith('.localhost') && URL.canParse(value) && new URL(value).origin === value
}
