-- Rex config, migrated from tmux (~/.tmux.conf) and Ghostty.
-- cmd+k stays Rex's session picker (session.switch), by choice.

-- tmux (prefix ctrl+a)
rex.bind("ctrl+a>a", "pane.send_key", { key = "ctrl+a" })            -- .tmux.conf:18 send-prefix
rex.bind("ctrl+a>c", "client.tab.new")                               -- .tmux.conf:20
rex.bind("ctrl+a>n", "client.tab.next")                              -- .tmux.conf:26
rex.bind("ctrl+a>p", "client.tab.previous")                          -- .tmux.conf:28

rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })           -- .tmux.conf:67
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })           -- .tmux.conf:68
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })             -- .tmux.conf:69
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })          -- .tmux.conf:70

rex.bind("ctrl+a>shift+h", "pane.resize", { amount = 5, direction = "left" })   -- .tmux.conf:73
rex.bind("ctrl+a>shift+j", "pane.resize", { amount = 5, direction = "down" })   -- .tmux.conf:74
rex.bind("ctrl+a>shift+k", "pane.resize", { amount = 5, direction = "up" })     -- .tmux.conf:75
rex.bind("ctrl+a>shift+l", "pane.resize", { amount = 5, direction = "right" })  -- .tmux.conf:76

rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })   -- .tmux.conf:103
rex.bind("ctrl+a>\\", "pane.split", { direction = "right" })         -- .tmux.conf:104
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })           -- .tmux.conf:105

-- Repeat mode for tmux `bind -r` keys: ctrl+a r enters, enter or escape leaves.
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

rex.bind("repeat/h", "pane.focus", { direction = "left" })
rex.bind("repeat/j", "pane.focus", { direction = "down" })
rex.bind("repeat/k", "pane.focus", { direction = "up" })
rex.bind("repeat/l", "pane.focus", { direction = "right" })
rex.bind("repeat/shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 5, direction = "right" })

-- Ghostty
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })         -- ghostty/config:47 text:\n

-- Popups: a floating layer over the current tab that closes itself when its
-- program exits, like tmux's `display-popup -E`. Pressing the popup's key
-- again while it is open in this tab closes it. Rex starts commands without
-- your shell profile, so its own bin directory is put on PATH for programs
-- (such as workmux) that call the rex CLI.

-- This tab's window, and its floating layer whose pane has the given label.
local function find_popup(ctx, label)
  local view = rex.session.view{}
  if view == nil then return nil end
  for _, w in ipairs(view.windows or {}) do
    local here = false
    for _, layer in ipairs(w.layers or {}) do
      for _, b in ipairs(layer.blocks or {}) do
        if b.block_id == ctx.block_id then here = true end
      end
    end
    if here or (ctx.block_id == nil and w.window_id == view.active_window_id) then
      for _, layer in ipairs(w.layers or {}) do
        if layer.kind == "floating" then
          for _, b in ipairs(layer.blocks or {}) do
            if b.label == label then return w.window_id, layer.layer_id end
          end
        end
      end
      return w.window_id, nil
    end
  end
end

local function toggle_popup(ctx, script, width, height)
  local label = "popup:" .. script
  local window_id, open = find_popup(ctx, label)
  if open then
    rex.session.close_layer{ layer_id = open }
    return
  end
  width, height = width or 0.8, height or 0.8
  local layer, err = rex.session.new_layer{
    window_id = window_id,
    bounds = { (1 - width) / 2, (1 - height) / 2, width, height },
    focus  = true,
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      label   = label,
      options = { command = { "sh", "-c", 'PATH="$REX_BIN_DIR:$PATH" exec ' .. script } },
    },
  }
  if layer == nil then error("popup: " .. tostring(err), 0) end
end

-- .tmux.conf:115 `bind C-s display-popup -h 80% -w 80% -E "workmux dashboard"`
rex.action{
  name     = "workmux_dashboard",
  title    = "Workmux Dashboard",
  category = "Agents",
  keywords = "workmux agents worktrees dashboard popup",
  run      = function(ctx, args) toggle_popup(ctx, "workmux dashboard", 0.8, 0.8) end,
}
rex.bind("ctrl+a>ctrl+s", "workmux_dashboard")
rex.bind("cmd+e", "workmux_dashboard")            -- ghostty/config:64 `keybind = cmd+e=text:\x01\x13`
