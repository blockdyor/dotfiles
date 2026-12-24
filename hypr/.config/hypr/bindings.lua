-- Personal keybinding overrides
-- List current shortcuts with: omarchy menu keybindings --print

o.rebind(
  "SUPER + SHIFT + A",
  "Antigravity",
  "omarchy-launch-or-focus '^org\\.omarchy\\.agy$' -- dotfiles-antigravity"
)

o.rebind("SUPER + SHIFT + B", "Brave", {
  launch = "brave",
  focus = "^brave-browser$",
})

o.rebind("SUPER + SHIFT + C", "ChatGPT", {
  webapp = "https://chatgpt.com/",
  focus = true,
})

o.rebind("SUPER + SHIFT + E", "Hylki", {
  launch = "flatpak run co.hyprlab.Hylki",
  focus = "co.hyprlab.Hylki",
})

o.rebind("SUPER + SHIFT + G", "Gemini", {
  webapp = "https://gemini.google.com/app",
  focus = true,
})

o.rebind("SUPER + SHIFT + H", "Hermes", {
  launch = "hermes-desktop",
  focus = "^Hermes$",
})

o.rebind("SUPER + SHIFT + K", "KeePassXC", {
  launch = "keepassxc",
  focus = "keepassxc",
})

o.rebind("SUPER + SHIFT + M", "Apple Music", {
  webapp = "https://music.apple.com/tw/home",
  focus = true,
})

o.rebind("SUPER + SHIFT + P", "Apple Podcasts", {
  webapp = "https://podcasts.apple.com/tw/home",
  focus = true,
})

o.rebind("SUPER + SHIFT + R", "Cliamp", {
  tui = "cliamp",
  focus = true,
})
