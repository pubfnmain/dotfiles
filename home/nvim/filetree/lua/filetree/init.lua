-- minimal file tree: sidebar on the left, files open in the window to its right
local M = {}
local uv = vim.uv
local api = vim.api
local ns = api.nvim_create_namespace("filetree")
local width = 30
-- open: set of expanded dir paths; nodes: line number -> entry; target: window files open in
local state = { buf = nil, win = nil, root = nil, open = {}, nodes = {}, target = nil }

local function scan(dir)
  local items = {}
  local fs = uv.fs_scandir(dir)
  if not fs then return items end
  while true do
    local name, type = uv.fs_scandir_next(fs)
    if not name then break end
    local path = dir .. "/" .. name
    -- follow symlinks so linked dirs expand
    if type == "link" then
      local st = uv.fs_stat(path)
      type = st and st.type or "file"
    end
    table.insert(items, { name = name, path = path, dir = type == "directory" })
  end
  table.sort(items, function(a, b)
    if a.dir ~= b.dir then return a.dir end
    return a.name < b.name
  end)
  return items
end

local function render()
  local lines, nodes = {}, {}
  local function walk(dir, depth)
    for _, it in ipairs(scan(dir)) do
      local mark = it.dir and (state.open[it.path] and "▾ " or "▸ ") or "  "
      table.insert(lines, string.rep("  ", depth) .. mark .. it.name .. (it.dir and "/" or ""))
      table.insert(nodes, it)
      if it.dir and state.open[it.path] then walk(it.path, depth + 1) end
    end
  end
  walk(state.root, 0)
  vim.bo[state.buf].modifiable = true
  api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  state.nodes = nodes
  api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
  for i, it in ipairs(nodes) do
    if it.dir then api.nvim_buf_set_extmark(state.buf, ns, i - 1, 0, { end_col = #lines[i], hl_group = "Directory" }) end
  end
end

local function target_win()
  local w = state.target
  if w and api.nvim_win_is_valid(w) and api.nvim_win_get_tabpage(w) == api.nvim_get_current_tabpage() and w ~= state.win then
    return w
  end
  -- no usable window: split one off to the right of the tree
  local placeholder = api.nvim_create_buf(false, true)
  vim.bo[placeholder].bufhidden = "wipe"
  w = api.nvim_open_win(placeholder, false, { split = "right", win = state.win })
  -- split may inherit the tree's winfixbuf, which would block :edit
  api.nvim_set_option_value("winfixbuf", false, { win = w })
  api.nvim_win_set_width(state.win, width)
  return w
end

local function activate()
  local node = state.nodes[api.nvim_win_get_cursor(0)[1]]
  if not node then return end
  if node.dir then
    state.open[node.path] = not state.open[node.path] or nil
    return render()
  end
  local w = target_win()
  api.nvim_set_current_win(w)
  vim.cmd.edit(vim.fn.fnameescape(node.path))
end

local function create_buf()
  state.buf = api.nvim_create_buf(false, true)
  api.nvim_buf_set_name(state.buf, "filetree")
  vim.bo[state.buf].filetype = "filetree"
  local map = function(lhs, fn) vim.keymap.set("n", lhs, fn, { buffer = state.buf, nowait = true }) end
  -- <LeftMouse> already moved the cursor by release time
  map("<LeftRelease>", activate)
  map("<CR>", activate)
  map("R", render)
  map("q", M.close)
  -- buffer cycling targets the file window, tree stays put
  local cycle = function(cmd) return function() api.nvim_win_call(target_win(), function() vim.cmd(cmd) end) end end
  map("gn", cycle("bnext"))
  map("gp", cycle("bprevious"))
end

function M.close()
  if state.win and api.nvim_win_is_valid(state.win) then api.nvim_win_close(state.win, true) end
  state.win = nil
end

function M.toggle()
  if state.win and api.nvim_win_is_valid(state.win) then return M.close() end
  -- grab before opening: WinEnter fires on the new split before it holds the tree buffer
  local prev = api.nvim_get_current_win()
  state.root = vim.fn.getcwd()
  if not (state.buf and api.nvim_buf_is_valid(state.buf)) then create_buf() end
  -- win = -1: full-height split at the far left
  state.win = api.nvim_open_win(state.buf, true, { split = "left", win = -1, width = width })
  state.target = prev
  -- local scope only: windows split off the tree revert to global values once they load a file
  local opts = { number = false, relativenumber = false, signcolumn = "no", cursorline = true, winfixwidth = true, winfixbuf = true, wrap = false }
  for o, v in pairs(opts) do api.nvim_set_option_value(o, v, { win = state.win, scope = "local" }) end
  render()
end

function M.setup()
  api.nvim_create_user_command("FileTree", M.toggle, {})
  local group = api.nvim_create_augroup("filetree", { clear = true })
  api.nvim_create_autocmd("WinEnter", {
    group = group,
    callback = function()
      local w = api.nvim_get_current_win()
      if w ~= state.win and vim.bo.buftype == "" then state.target = w end
    end,
  })
  -- quit when the tree is the last window left in the tab
  api.nvim_create_autocmd("BufEnter", {
    group = group,
    nested = true,
    callback = function()
      if api.nvim_get_current_buf() == state.buf and #api.nvim_tabpage_list_wins(0) == 1 then vim.cmd.quit() end
    end,
  })
end

return M
