-- Code-reading notes: one line per note, `file:line:col: [change] text`, the
-- form quickfix reads, so the list opens in Trouble and jumps to the code. Kept
-- under stdpath('data'), outside every repository, so a note never lands in a
-- commit. The jj change id dates the note: line numbers drift as code is
-- edited, and `jj file show -r <change> <path>` shows the lines it was about.
local notes_file = vim.fn.stdpath 'data' .. '/code-notes.txt'

local function current_change(directory)
  local result = vim.system({ 'jj', 'log', '--no-graph', '-r', '@', '-T', 'change_id.short(8)' }, { cwd = directory, text = true }):wait()
  if result.code ~= 0 then
    return '-'
  end
  return vim.trim(result.stdout)
end

local function add_note()
  local path = vim.fn.expand '%:p'
  if path == '' then
    vim.notify('No file to attach a note to', vim.log.levels.WARN)
    return
  end
  local text = vim.fn.input 'Note: '
  if text == '' then
    return
  end
  local line = vim.fn.line '.'
  local entry = string.format('%s:%d:1: [%s] %s', path, line, current_change(vim.fs.dirname(path)), text)
  vim.fn.writefile({ entry }, notes_file, 'a')
  vim.notify 'Note added'
end

local function list_notes()
  if vim.fn.filereadable(notes_file) == 0 then
    vim.notify('No notes yet', vim.log.levels.INFO)
    return
  end
  vim.cmd.cgetfile(notes_file)
  vim.cmd 'Trouble qflist open'
end

vim.keymap.set('n', '<leader>na', add_note, { desc = '[N]ote: [a]dd at cursor' })
vim.keymap.set('n', '<leader>nl', list_notes, { desc = '[N]ote: [l]ist all' })
vim.keymap.set('n', '<leader>ne', function()
  vim.cmd.edit(notes_file)
end, { desc = '[N]ote: [e]dit the file' })
