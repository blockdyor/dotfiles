local omarchy_gdk_scale = 1
local omarchy_monitor_scale = 1

hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })

-- Keep VRR off to prevent fullscreen flicker on the MSI MAG272CQR.
hl.config({ misc = { vrr = 0 } })
