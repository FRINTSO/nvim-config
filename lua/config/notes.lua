-- Code-reading notes: one line per note, `file:line:col: [change] text`, or
-- `file:first-last:col:` for a block, the form quickfix reads with
-- `_ERRORFORMAT`, so the list opens in Trouble and jumps to the code. Kept
-- under stdpath('data'), outside every repository, so a note never lands in a
-- commit. The jj change id dates the note: line numbers drift as code is
-- edited, and `jj file show -r <change> <path>` shows the lines it was about.
local notes_file = vim.fn.stdpath 'data' .. '/code-notes.txt'

-- a block first: `%l-%e` reads its end line, which a plain `%l` would leave
-- behind in the text
local _ERRORFORMAT = '%f:%l-%e:%c: %m,%f:%l:%c: %m'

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

local function list_notes()
  if vim.fn.filereadable(notes_file) == 0 then
    vim.notify('No notes yet', vim.log.levels.INFO)
    return
  end
  vim.fn.setqflist({}, ' ', { title = 'Code notes', lines = vim.fn.readfile(notes_file), efm = _ERRORFORMAT })
  vim.cmd 'Trouble qflist open'
end

vim.keymap.set('n', '<leader>na', add_line_note, { desc = '[N]ote: [a]dd at cursor' })
vim.keymap.set('x', '<leader>na', add_block_note, { desc = '[N]ote: [a]dd on the selected lines' })
vim.keymap.set('n', '<leader>nl', list_notes, { desc = '[N]ote: [l]ist all' })
vim.keymap.set('n', '<leader>ne', function()
  vim.cmd.edit(notes_file)
end, { desc = '[N]ote: [e]dit the file' })
