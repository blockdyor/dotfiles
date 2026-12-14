-- Personal keybinding overrides
-- List current shortcuts with: omarchy menu keybindings --print

hl.unbind("SUPER + SHIFT + A")
hl.unbind("SUPER + SHIFT + B")
hl.unbind("SUPER + SHIFT + C")
hl.unbind("SUPER + SHIFT + E")
hl.unbind("SUPER + SHIFT + G")
hl.unbind("SUPER + SHIFT + H")
hl.unbind("SUPER + SHIFT + K")
hl.unbind("SUPER + SHIFT + M")
hl.unbind("SUPER + SHIFT + P")
hl.unbind("SUPER + SHIFT + R")

o.bind(
  "SUPER + SHIFT + A",
  "Antigravity",
  "omarchy-launch-or-focus '^org\\.omarchy\\.agy$' -- env --chdir=/home/andrea/syncthing/ai/antigravity omarchy-agent --agent agy --app-id=org.omarchy.agy"
)

o.bind("SUPER + SHIFT + B", "Brave", {
  launch = "brave",
  focus = "^brave-browser$",
})

o.bind("SUPER + SHIFT + C", "ChatGPT", {
  webapp = "https://chatgpt.com/",
  focus = true,
})

o.bind("SUPER + SHIFT + E", "Hylki", {
  launch = "flatpak run co.hyprlab.Hylki",
  focus = "co.hyprlab.Hylki",
})

o.bind("SUPER + SHIFT + G", "Gemini", {
  webapp = "https://gemini.google.com/app",
  focus = true,
})

o.bind("SUPER + SHIFT + H", "Hermes", {
  launch = "hermes-desktop",
  focus = "^Hermes$",
})

o.bind("SUPER + SHIFT + K", "KeePassXC", {
  launch = "keepassxc",
  focus = "keepassxc",
})

o.bind("SUPER + SHIFT + M", "Apple Music", {
  webapp = "https://music.apple.com/tw/home",
  focus = true,
})

o.bind("SUPER + SHIFT + P", "Apple Podcasts", {
  webapp = "https://podcasts.apple.com/tw/home",
  focus = true,
})

o.bind("SUPER + SHIFT + R", "Cliamp", {
  tui = "cliamp",
  focus = true,
})

-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")
