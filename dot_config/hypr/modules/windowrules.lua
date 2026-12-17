hl.window_rule({
	match = {
		class = "blueberry.py",
	},
	float = true,
})

hl.window_rule({
	match = {
		class = "org.pulseaudio.pavucontrol",
	},
	float = true,
	size = { 800, 700 },
})

hl.window_rule({
	match = {
		class = "xdg-desktop-portal-gtk",
		initial_title = "^File Upload.*",
	},
	float = true,
	size = { "(monitor_w*0.55)", "(monitor_h*0.7)" },
	center = true,
})

hl.window_rule({
	match = {
		class = "com.gabm.satty",
		initial_title = "satty",
	},
	float = true,
	size = { "(monitor_w*0.55)", "(monitor_h*0.7)" },
	center = true,
})

local fullscreens = { "zen", "Brave-browser", "com.mitchellh.ghostty", "libreoffice-startcenter", "Vivaldi-stable" }

for _, class in ipairs(fullscreens) do
	hl.window_rule({
		match = {
			class = class,
			title = "negative:^Picture-in-Picture$",
		},
		fullscreen = true,
	})
end

hl.window_rule({
	match = {
		initial_title = "Picture-in-Picture",
	},
	float = true,
	move = { "monitor_w - 720", "monitor_h - 395" },
	suppress_event = "fullscreen",
	size = { 713, 393 },
})

hl.window_rule({
	match = {
		class = "org.quickshell",
		initial_title = "qs-bluetooth",
	},
	float = true,
	size = { 800, 600 },
})

hl.layer_rule({ match = { namespace = "waybar" }, blur = true, no_anim = true })

hl.layer_rule({
	match = {
		namespace = "qs-.*",
	},
	animation = "fade",
})

hl.layer_rule({
	match = {
		namespace = "hyprpicker",
	},
	no_anim = true,
})

hl.layer_rule({
	match = {
		namespace = "selection",
	},
	no_anim = true,
})
