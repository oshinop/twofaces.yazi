# twofaces.yazi

Finder's file actions for [Yazi](https://github.com/sxyazi/yazi) on macOS.

- **Quick Look** previews files in Finder's Quick Look panel, which follows Yazi's cursor.
- **Drag** lets you drag files from Yazi into any app.
- **Show in Finder** reveals files in a Finder window.
- **Services** runs the macOS Services Finder offers for files.

## Install

Requires Apple's Command Line Tools (`xcode-select --install`).

```sh
ya pkg add oshinop/twofaces
```

Then bind keys in `~/.config/yazi/keymap.toml`:

```toml
[[mgr.prepend_keymap]]
on   = [ "e", "<Space>" ]
run  = "plugin twofaces -- look"
desc = "Quick Look"

[[mgr.prepend_keymap]]
on   = [ "e", "d" ]
run  = "plugin twofaces -- drag"
desc = "Drag out to another app"

[[mgr.prepend_keymap]]
on   = [ "e", "f" ]
run  = "plugin twofaces -- reveal"
desc = "Show in Finder"

[[mgr.prepend_keymap]]
on   = [ "e", "s" ]
run  = "plugin twofaces -- services"
desc = "Services"
```

## License

MIT. Drag is adapted from [dragterm](https://github.com/Wevah/dragterm) by Nate Weaver.
