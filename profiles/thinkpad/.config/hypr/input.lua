-- ThinkPad T14 trackpad preferences
hl.config({
  input = {
    touchpad = {
      natural_scroll = true,
      scroll_factor = 1.5,
    },
  },
})

hl.device({
  name = "elan0676:00-04f3:3195-touchpad",
  sensitivity = 0.8,
})

hl.device({
  name = "tpps/2-elan-trackpoint",
  accel_profile = "flat",
  sensitivity = 0.0,
})
