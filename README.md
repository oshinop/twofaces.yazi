# twofaces.yazi

Finder's file actions for [Yazi](https://github.com/sxyazi/yazi) on macOS. Drag, Show in Finder and Services act on the selected files, including a visual-mode range, or the hovered file when nothing is selected. Quick Look always starts on the hovered file.

- **Quick Look** opens Finder's Quick Look panel. It follows Yazi's cursor, and keys pressed in the panel run your Yazi bindings for moving around (`arrow`, `leave`, `enter`, `back`, `forward`), including ones you added in `keymap.toml`. Space or Esc closes it; running the action again does too.
- **Drag** puts the files' icon under the mouse pointer; drag it into any app.
- **Show in Finder** opens a Finder window with the files selected.
- **Services** lists the macOS Services that Finder offers for the files, such as "New Terminal at Folder" or an archiver's "Compress to (Name).zip". Move with `j`/`k` or the arrows (`gg`/`G` for the ends), run one with Enter, close with Esc.

## Install

Requires Apple's Command Line Tools for `swiftc` (`xcode-select --install`; Homebrew installs them too).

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

The first action after installing or upgrading compiles the plugin's helper from the Swift sources in `assets/`, which takes a few seconds. The result is kept in `~/Library/Caches/twofaces.yazi`.

## License

MIT. Drag is adapted from [dragterm](https://github.com/Wevah/dragterm) by Nate Weaver, also MIT; both notices are in `LICENSE`.
