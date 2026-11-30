return {
  'nemanjamalesija/ts-expand-hover.nvim',
  ft = { 'typescript', 'typescriptreact', 'javascript', 'javascriptreact' },
  opts = {
    float = {
      max_width = 120,
      max_height = 40,
    },
  },
  config = function(_, opts)
    require('ts_expand_hover').setup(opts)

    -- Override Neovim's built-in buffer-local K (vim.lsp.buf.hover) on TS buffers
    -- so that the plugin's global K mapping can take effect.
    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('ts-expand-hover-override', { clear = true }),
      callback = function(event)
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client.name == 'vtsls' then
          vim.keymap.set('n', 'K', function()
            require('ts_expand_hover').hover()
          end, { buffer = event.buf, desc = 'TypeScript expandable hover' })
        end
      end,
    })
  end,
}
