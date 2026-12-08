# Home Manager module. Nautilus keeps its settings in dconf, not in files.
{
  dconf.settings = {
    "org/gnome/nautilus/preferences".default-folder-viewer = "list-view";
    "org/gtk/gtk4/settings/file-chooser".show-hidden = true;
  };
}
