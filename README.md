# relatives.nvim

A Neovim plugin for filtering related files using pattern-based mappings.

## Configuration

### Project-Level Configuration

Create a `.git/relatives.lua` file in your project root:

```lua
return {
  mapping = {
    -- Pattern: placeholder =1 captures the component, so in the example below
    -- if current file is src/mycode.py, =1 matches "mycode" and allows to find
    -- related files like tests/mycode_test.py
    -- But if current file is tests/mycode_test.py, =1 matches "mycode" and allows
    -- to find src/mycode.py
    -- This way bidirectional (or multidimensional) mapping is possible allowing to
    -- find for example source/tests/utils/mocks in the single shot regardless
    -- of the current file
    ["**/=1.py"] = "Source",
    ["**/tests/=1_test.py"] = "Test",
  }
}
```

Or use global configuration at `~/.config/relatives/<project-name>.lua`:

## Usage with Snacks Picker

### Basic Integration

Use `generate_filter()` to create a filter for Snacks files picker:

```lua
local relatives = require("relatives")
vim.keymap.set("n", "<leader>fr", function()
  -- if no parameters are passed `generate_filter` will use the current
  -- buffer's file path and project-specific configuration. Otherwise,
  -- you can specify them explicitly using the `opts` parameter:
  -- `file` (string): file path to find relatives for
  -- `mapping` (table): override the mapping configuration
  local filter = relatives.generate_filter()
  if filter then
    Snacks.picker.files({
      -- returned filter function deals only with file paths, so we
      -- need to wrap it for Snacks to work with its items
      formatter = function(item)
          if filter(item.file) then
            return item
          end
          return false
      end,
      title = "Related Files",
    })
  end
end, { desc = "Find related files" })
```

## Debugging

Enable debug logging to see what's happening:

```lua
require("relatives").setup({ log_level = "debug", })
```
