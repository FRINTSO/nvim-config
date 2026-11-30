-- Code-reading notes: one line per note, `file:line:col: [change] text`, or
-- `file:first-last:col:` for a block, the form quickfix reads with
-- `_ERRORFORMAT`, so the list opens in Trouble and jumps to the code. Kept
-- under stdpath('data'), outside every repository, so a note never lands in a
-- commit. The jj change id dates the note: line numbers drift as code is
-- edited, and `jj file show -r <change> <path>` shows the lines it was about.
-- `CODE_NOTES_FILE` points elsewhere, so a test never touches the real notes
local notes_file = vim.env.CODE_NOTES_FILE or (vim.fn.stdpath 'data' .. '/code-notes.txt')

-- a block first: `%l-%e` reads its end line, which a plain `%l` would leave
-- behind in the text
local _ERRORFORMAT = '%f:%l-%e:%c: %m,%f:%l:%c: %m'

local namespace = vim.api.nvim_create_namespace 'code-notes'

-- above gitsigns' 6: the one-wide sign column shows a single sign, and on a
-- noted line the note's wins
local _SIGN_PRIORITY = 20

-- the notes shown in full, per buffer, by their line in the notes file
local expanded = {}

local function read_notes()
  if vim.fn.filereadable(notes_file) == 0 then
    return {}
  end
  local notes = {}
  for _, entry in ipairs(vim.fn.readfile(notes_file)) do
    local path, first, last, text = entry:match '^(.-):(%d+)%-(%d+):%d+: (.*)$'
    if not path then
      path, first, text = entry:match '^(.-):(%d+):%d+: (.*)$'
      last = first
    end
    if path then
      table.insert(notes, { entry = entry, path = path, first = tonumber(first), last = tonumber(last), text = text })
    end
  end
  return notes
end

local function notes_in(buffer)
  local path = vim.api.nvim_buf_get_name(buffer)
  return vim.tbl_filter(function(note)
    return note.path == path
  end, read_notes())
end

local function show(buffer)
  if not vim.api.nvim_buf_is_loaded(buffer) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buffer, namespace, 0, -1)
  local count = vim.api.nvim_buf_line_count(buffer)
  local open = expanded[buffer] or {}
  for _, note in ipairs(notes_in(buffer)) do
    if note.first <= count then
      for line = note.first, math.min(note.last, count) do
        vim.api.nvim_buf_set_extmark(buffer, namespace, line - 1, 0, {
          sign_text = line == note.first and 'N' or '│',
          sign_hl_group = 'DiagnosticSignInfo',
          priority = _SIGN_PRIORITY,
        })
      end
      if open[note.entry] then
        local code = vim.api.nvim_buf_get_lines(buffer, note.first - 1, note.first, false)[1]
        local indent = code:match '^%s*'
        vim.api.nvim_buf_set_extmark(buffer, namespace, note.first - 1, 0, {
          virt_lines = { { { indent .. '▸ ' .. note.text, 'DiagnosticVirtualTextInfo' } } },
          virt_lines_above = true,
        })
      end
    end
  end
end

local function show_everywhere()
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    show(buffer)
  end
end

local function current_change(directory)
  local result = vim.system({ 'jj', 'log', '--no-graph', '-r', '@', '-T', 'change_id.short(8)' }, { cwd = directory, text = true }):wait()
  if result.code ~= 0 then
    return '-'
  end
  return vim.trim(result.stdout)
end

local function add_note(first, last)
  local path = vim.fn.expand '%:p'
  if path == '' then
    vim.notify('No file to attach a note to', vim.log.levels.WARN)
    return
  end
  local text = vim.fn.input(first == last and 'Note: ' or string.format('Note on lines %d-%d: ', first, last))
  if text == '' then
    return
  end
  local lines = first == last and tostring(first) or string.format('%d-%d', first, last)
  local entry = string.format('%s:%s:1: [%s] %s', path, lines, current_change(vim.fs.dirname(path)), text)
  vim.fn.writefile({ entry }, notes_file, 'a')
  show(vim.api.nvim_get_current_buf())
  vim.notify 'Note added'
end

local function add_line_note()
  local line = vim.fn.line '.'
  add_note(line, line)
end

local function add_block_note()
  local first, last = vim.fn.line 'v', vim.fn.line '.'
  if first > last then
    first, last = last, first
  end
  vim.cmd('normal! ' .. vim.keycode '<Esc>')
  add_note(first, last)
end

-- the notes whose lines take in `line`
local function notes_at(buffer, line)
  return vim.tbl_filter(function(note)
    return note.first <= line and line <= note.last
  end, notes_in(buffer))
end

-- the notes over the cursor's line open if any is closed, else all close
local function toggle_at_cursor()
  local buffer = vim.api.nvim_get_current_buf()
  local here = notes_at(buffer, vim.fn.line '.')
  if #here == 0 then
    vim.notify('No note on this line', vim.log.levels.INFO)
    return
  end
  local open = expanded[buffer] or {}
  local any_closed = vim.iter(here):any(function(note)
    return not open[note.entry]
  end)
  for _, note in ipairs(here) do
    open[note.entry] = any_closed or nil
  end
  expanded[buffer] = open
  show(buffer)
end

-- every note in the buffer opens if any is closed, else all close
local function toggle_all()
  local buffer = vim.api.nvim_get_current_buf()
  local notes = notes_in(buffer)
  local open = expanded[buffer] or {}
  local any_closed = vim.iter(notes):any(function(note)
    return not open[note.entry]
  end)
  open = {}
  if any_closed then
    for _, note in ipairs(notes) do
      open[note.entry] = true
    end
  end
  expanded[buffer] = open
  show(buffer)
end

-- `entry`'s line in the notes file replaced by `replacement`, or dropped
-- when it is nil; matched by its whole text, which a note never shares
local function rewrite_entry(entry, replacement)
  local kept = {}
  for _, line in ipairs(vim.fn.readfile(notes_file)) do
    if line ~= entry then
      table.insert(kept, line)
    elseif replacement then
      table.insert(kept, replacement)
    end
  end
  vim.fn.writefile(kept, notes_file)
end

-- the one note at the cursor `act` is for: asked for when several cover it
local function pick_at_cursor(prompt, act)
  local here = notes_at(vim.api.nvim_get_current_buf(), vim.fn.line '.')
  if #here == 0 then
    vim.notify('No note on this line', vim.log.levels.INFO)
    return
  end
  if #here == 1 then
    act(here[1])
    return
  end
  vim.ui.select(here, {
    prompt = prompt,
    format_item = function(note)
      return note.text
    end,
  }, function(note)
    if note then
      act(note)
    end
  end)
end

local function change_note(note)
  local stamp, message = note.text:match '^(%[[^%]]*%] )(.*)$'
  if not stamp then
    stamp, message = '', note.text
  end
  local text = vim.fn.input { prompt = 'Note: ', default = message }
  if text == '' or text == message then
    return
  end
  local replacement = note.entry:sub(1, #note.entry - #note.text) .. stamp .. text
  rewrite_entry(note.entry, replacement)
  local buffer = vim.api.nvim_get_current_buf()
  local open = expanded[buffer] or {}
  open[replacement], open[note.entry] = open[note.entry], nil
  show_everywhere()
  vim.notify 'Note changed'
end

local function delete_note(note)
  if vim.fn.confirm('Delete note "' .. note.text .. '"?', '&Yes\n&No', 2) ~= 1 then
    return
  end
  rewrite_entry(note.entry, nil)
  show_everywhere()
  vim.notify 'Note deleted'
end

local function list_notes()
  if vim.fn.filereadable(notes_file) == 0 then
    vim.notify('No notes yet', vim.log.levels.INFO)
    return
  end
  vim.fn.setqflist({}, ' ', { title = 'Code notes', lines = vim.fn.readfile(notes_file), efm = _ERRORFORMAT })
  vim.cmd 'Trouble qflist open'
end

local group = vim.api.nvim_create_augroup('code-notes', { clear = true })
vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufWinEnter' }, {
  group = group,
  callback = function(event)
    show(event.buf)
  end,
})
vim.api.nvim_create_autocmd('BufWritePost', {
  group = group,
  pattern = notes_file,
  callback = show_everywhere,
})
vim.api.nvim_create_autocmd('BufWipeout', {
  group = group,
  callback = function(event)
    expanded[event.buf] = nil
  end,
})

vim.keymap.set('n', '<leader>na', add_line_note, { desc = '[N]ote: [a]dd at cursor' })
vim.keymap.set('x', '<leader>na', add_block_note, { desc = '[N]ote: [a]dd on the selected lines' })
vim.keymap.set('n', '<leader>nn', toggle_at_cursor, { desc = '[N]ote: expand or collapse the [n]ote here' })
vim.keymap.set('n', '<leader>nN', toggle_all, { desc = '[N]ote: expand or collapse every [N]ote in the file' })
vim.keymap.set('n', '<leader>nc', function()
  pick_at_cursor('Change which note?', change_note)
end, { desc = '[N]ote: [c]hange the note here' })
vim.keymap.set('n', '<leader>nd', function()
  pick_at_cursor('Delete which note?', delete_note)
end, { desc = '[N]ote: [d]elete the note here' })
vim.keymap.set('n', '<leader>nl', list_notes, { desc = '[N]ote: [l]ist all' })
vim.keymap.set('n', '<leader>ne', function()
  vim.cmd.edit(notes_file)
end, { desc = '[N]ote: [e]dit the file' })
