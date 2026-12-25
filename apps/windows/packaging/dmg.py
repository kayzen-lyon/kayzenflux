# Fenêtre de l'image disque macOS : glisser l'application vers Applications.
import os.path

application = defines["app"]  # noqa: F821 (fourni par dmgbuild)
name = os.path.basename(application)
format = "ULFO"
files = [application]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(application, "Contents", "Resources", "AppIcon.icns")
background = "#f7f3ef"
window_rect = ((200, 200), (560, 340))
icon_size = 112
text_size = 13
show_toolbar = show_status_bar = show_pathbar = show_sidebar = False
icon_locations = {name: (150, 150), "Applications": (410, 150)}
