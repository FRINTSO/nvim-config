vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('highlight-yank', { clear = true }),
  callback = function()
    vim.hl.on_yank()
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'gitcommit', 'markdown', 'dosini', 'jjdescription' },
  callback = function()
    vim.bo.textwidth = 72
    vim.wo.colorcolumn = '72'
  end,
})

-- 'spell' is window-local, so a FileType autocmd that only ever sets it to true
-- leaks into whatever file is opened next in the same window. Set it explicitly
-- on every FileType event so it always reflects the current buffer.
local spell_filetypes = {
  gitcommit = true,
  markdown = true,
  text = true,
  tex = true,
  rst = true,
}

vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    local want = spell_filetypes[vim.bo[ev.buf].filetype] or false
    vim.wo.spell = want
    if want then
      vim.bo[ev.buf].spelllang = 'en,sv'
      vim.bo[ev.buf].spelloptions = 'camel'
      -- Must come after 'spelllang': setting it sources spell/<lang>.vim, which
      -- may set 'spellcapcheck'. Empty disables the capital-at-sentence-start
      -- check so deliberately lowercase prose isn't flagged.
      vim.bo[ev.buf].spellcapcheck = ''
    end
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'c', 'cpp' },
  callback = function()
    vim.bo.expandtab = false
    vim.bo.tabstop = 8
    vim.bo.shiftwidth = 8
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  pattern = {
    'html',
    'css',
    'scss',
    'less',
    'javascript',
    'javascriptreact',
    'typescript',
    'typescriptreact',
    'json',
    'jsonc',
    'yaml',
    'vue',
    'svelte',
  },
  callback = function()
    vim.bo.expandtab = true
    vim.bo.tabstop = 2
    vim.bo.shiftwidth = 2
    vim.bo.softtabstop = 2
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'py', 'pyi', 'python' },
  callback = function()
    vim.wo.colorcolumn = '88'
  end,
})
