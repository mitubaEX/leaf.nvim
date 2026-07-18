# leaf.nvim

Neovim integration for [leaf](https://github.com/rivolink/leaf) — a terminal
Markdown previewer with a GUI-like experience.

Toggle a live preview of the current file in a vertical split. leaf's own
`--watch` mode reloads the preview every time you save, so the plugin stays a
thin wrapper: no timers, no autocommands on your buffers, no surprises.

## Requirements

- Neovim >= 0.10
- The [leaf](https://github.com/rivolink/leaf) binary on your `$PATH`
  (or point `cmd` at it)

## Installation

```lua
-- lazy.nvim
{
  "yourusername/leaf.nvim",
  cmd = "LeafToggle",
  opts = {},
}

-- packer
use {
  "yourusername/leaf.nvim",
  config = function()
    require("leaf").setup()
  end,
}
```

Calling `setup()` is optional — the defaults work out of the box.

## Usage

```vim
:LeafToggle
```

- Closed → opens a preview of the current file in a right-hand vertical split.
- Open, same file → closes the preview (window and process).
- Open, different file → switches the preview to that file.

The preview follows normal window semantics: `:q` in the preview window (or
pressing `q` inside leaf itself) closes both the window and the process.

No default keymaps are provided. Map it yourself:

```lua
vim.keymap.set("n", "<leader>mp", "<cmd>LeafToggle<cr>", { desc = "Toggle leaf preview" })
```

Lua API: `require("leaf").toggle()` / `.open()` / `.close()`.

## Configuration

```lua
require("leaf").setup({
  cmd = "leaf",          -- path to the leaf executable
  args = { "--watch" },  -- arguments passed to leaf (file path is appended)
  width = 0.4,           -- 0-1: ratio of total columns, >= 2: absolute columns
  focus = false,         -- move the cursor into the preview when it opens
})
```

Any file with a path is passed straight to leaf — which files render is
governed by leaf's own config (see its `extras` option), not by the plugin.

Run `:checkhealth leaf` if something doesn't work.

## Development

```sh
make test    # plenary.busted test suite
make lint    # stylua --check
make format  # stylua
```

## License

MIT
