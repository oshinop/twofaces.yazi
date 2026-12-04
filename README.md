# twofaces.yazi

Finder's Quick Look panel for [Yazi](https://github.com/sxyazi/yazi) on macOS. The panel opens on the hovered or selected files, follows Yazi's cursor as it moves, and passes navigation keys pressed in the panel back to Yazi, so you can keep browsing with either window in front.

In the panel, `j`/`k`/`h`/`l`, the arrow keys, `gg`/`G`, Home/End, Ctrl-d/Ctrl-u and Page Up/Page Down move Yazi's cursor. Space or Esc closes the panel.

## Install

```sh
ya pkg add <owner>/twofaces
```

Then bind a key in `~/.config/yazi/keymap.toml`; pressing it again closes the panel:

```toml
[[mgr.prepend_keymap]]
on   = [ "e", "<Space>" ]
run  = "plugin twofaces"
desc = "Quick Look"
```

The plugin ships a prebuilt universal helper in `bin/`. To rebuild it from `src/main.swift`, run `./build.sh` (needs the Xcode command line tools).
