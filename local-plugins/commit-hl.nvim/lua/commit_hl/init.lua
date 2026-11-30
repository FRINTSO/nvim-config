-- commit_hl: highlight the lines last touched by commits you toggle on.
local M = {}

local ns = vim.api.nvim_create_namespace 'commit_hl'

local palettes = {
  dark = { '#3b2f4a', '#2f4a3b', '#4a3b2f', '#2f3b4a', '#4a2f3b', '#3b4a2f', '#4a4a2f', '#2f4a4a' },
  light = { '#e8d8f5', '#d4f0dc', '#f5e3cf', '#d4e2f5', '#f5d4e2', '#e2f5d4', '#f5f0cf', '#cff0f0' },
}

-- full sha -> { group = 'CommitHlN', idx = N, label = 'abc1234 subject' }
local active = {}
local counter = 0

local function color(idx)
  local p = palettes[vim.o.background] or palettes.dark
  return p[(idx - 1) % #p + 1]
end

local function define_hl(entry)
  vim.api.nvim_set_hl(0, entry.group, { bg = color(entry.idx) })
end

local function git(args, cwd, stdin)
  local cmd = vim.list_extend({ 'git' }, args)
  local ok, res = pcall(function()
    return vim.system(cmd, { cwd = cwd, stdin = stdin, text = true }):wait()
  end)
  if not ok or res.code ~= 0 then
    return nil
  end
  return res.stdout
end

local function buf_dir(buf)
  local file = vim.api.nvim_buf_get_name(buf)
  if file == '' or vim.bo[buf].buftype ~= '' then
    return nil, nil
  end
  return file, vim.fs.dirname(file)
end

--- Blame the buffer (including unsaved edits). Returns { [lnum] = sha } or nil.
local function blame(buf)
  local file, dir = buf_dir(buf)
  if not file or vim.fn.isdirectory(dir) == 0 then
    return nil
  end
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n'
  local out = git({ 'blame', '--porcelain', '--contents', '-', '--', file }, dir, text)
  if not out then
    return nil
  end
  local map = {}
  for line in out:gmatch '[^\n]+' do
    local sha, final = line:match '^(%x+) %d+ (%d+)'
    if sha and #sha == 40 then
      map[tonumber(final)] = sha
    end
  end
  return map
end

function M.refresh(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_loaded(buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  if next(active) == nil then
    return
  end
  local map = blame(buf)
  if not map then
    return
  end
  for lnum, sha in pairs(map) do
    local entry = active[sha]
    if entry then
      pcall(vim.api.nvim_buf_set_extmark, buf, ns, lnum - 1, 0, {
        line_hl_group = entry.group,
        sign_text = '▎',
        sign_hl_group = entry.group .. 'Sign',
        priority = 50,
      })
    end
  end
end

local function refresh_all()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) and vim.fn.bufwinid(b) ~= -1 then
      M.refresh(b)
    end
  end
end

local function define_sign_hl(entry)
  -- foreground-only variant for the sign column marker
  vim.api.nvim_set_hl(0, entry.group .. 'Sign', { fg = color(entry.idx), bold = true })
end

local function resolve(rev, dir)
  local out = git({ 'rev-parse', '--verify', '--quiet', rev .. '^{commit}' }, dir)
  return out and vim.trim(out) or nil
end

--- Toggle highlighting for `rev` (any git revision), or the commit of the line under the cursor.
function M.toggle(rev)
  local buf = vim.api.nvim_get_current_buf()
  local _, dir = buf_dir(buf)
  if not dir then
    return vim.notify('commit_hl: not a file buffer', vim.log.levels.WARN)
  end

  local sha
  if rev and rev ~= '' then
    sha = resolve(rev, dir)
  else
    local map = blame(buf) or {}
    sha = map[vim.api.nvim_win_get_cursor(0)[1]]
  end

  if not sha or #sha ~= 40 then
    return vim.notify('commit_hl: unknown commit ' .. (rev or ''), vim.log.levels.WARN)
  end
  if sha:match '^0+$' then
    return vim.notify('commit_hl: line is not committed yet', vim.log.levels.INFO)
  end

  if active[sha] then
    vim.notify('commit_hl: off ' .. active[sha].label)
    active[sha] = nil
  else
    counter = counter + 1
    local label = vim.trim(git({ 'log', '-1', '--format=%h %s', sha }, dir) or sha:sub(1, 7))
    local entry = { group = 'CommitHl' .. counter, idx = counter, label = label }
    define_hl(entry)
    define_sign_hl(entry)
    active[sha] = entry
    vim.notify('commit_hl: on  ' .. label)
  end
  refresh_all()
end

--- Pick a commit from the current file's history.
function M.pick()
  local file, dir = buf_dir(vim.api.nvim_get_current_buf())
  if not file then
    return vim.notify('commit_hl: not a file buffer', vim.log.levels.WARN)
  end
  local out = git({ 'log', '-n', '200', '--format=%H%x09%h %s (%an, %ar)', '--follow', '--', file }, dir)
  if not out or out == '' then
    return vim.notify('commit_hl: no history for this file', vim.log.levels.WARN)
  end
  local items = {}
  for line in out:gmatch '[^\n]+' do
    local sha, desc = line:match '^(%x+)\t(.*)$'
    if sha then
      table.insert(items, { sha = sha, desc = desc })
    end
  end
  vim.ui.select(items, {
    prompt = 'Toggle commit highlight',
    format_item = function(item)
      return (active[item.sha] and '● ' or '  ') .. item.desc
    end,
  }, function(choice)
    if choice then
      M.toggle(choice.sha)
    end
  end)
end

--- Show the active commits, each in its color.
function M.list()
  local entries = vim.tbl_values(active)
  if #entries == 0 then
    return vim.notify 'commit_hl: no commits highlighted'
  end
  table.sort(entries, function(a, b)
    return a.idx < b.idx
  end)
  local chunks = {}
  for i, e in ipairs(entries) do
    table.insert(chunks, { ' ' .. e.label .. ' ', e.group })
    if i < #entries then
      table.insert(chunks, { '\n' })
    end
  end
  vim.api.nvim_echo(chunks, true, {})
end

function M.clear()
  active = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then
      vim.api.nvim_buf_clear_namespace(b, ns, 0, -1)
    end
  end
end

function M.setup()
  vim.api.nvim_create_user_command('CommitHl', function(o)
    M.toggle(o.args)
  end, { nargs = '?', desc = 'Toggle highlight for a commit (default: commit of line under cursor)' })
  vim.api.nvim_create_user_command('CommitHlPick', M.pick, { desc = 'Pick a commit to highlight' })
  vim.api.nvim_create_user_command('CommitHlList', M.list, { desc = 'List highlighted commits' })
  vim.api.nvim_create_user_command('CommitHlClear', M.clear, { desc = 'Clear all commit highlights' })

  local group = vim.api.nvim_create_augroup('commit_hl', { clear = true })
  vim.api.nvim_create_autocmd({ 'BufWinEnter', 'BufWritePost', 'FileChangedShellPost' }, {
    group = group,
    callback = function(a)
      if next(active) ~= nil then
        M.refresh(a.buf)
      end
    end,
  })
  -- colorscheme changes wipe custom highlight groups; re-create them
  local function redefine()
    for _, e in pairs(active) do
      define_hl(e)
      define_sign_hl(e)
    end
  end
  vim.api.nvim_create_autocmd('ColorScheme', { group = group, callback = redefine })
  vim.api.nvim_create_autocmd('OptionSet', { group = group, pattern = 'background', callback = redefine })
end

return M
