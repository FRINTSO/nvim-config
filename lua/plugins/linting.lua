return {

  { -- Linting
    'mfussenegger/nvim-lint',
    event = { 'BufReadPre', 'BufNewFile' },
    config = function()
      local lint = require 'lint'

      -- Resolve the project root from the current buffer, not from nvim's cwd.
      -- In a monorepo the buffer decides which pyproject.toml applies.
      local function project_root()
        return vim.fs.root(0, { 'pyproject.toml', 'setup.cfg', 'mypy.ini' })
      end

      local function venv_bin(name, fallback)
        local root = project_root()
        if root then
          local candidate = root .. '/.venv/bin/' .. name
          if vim.fn.executable(candidate) == 1 then
            return candidate
          end
        end
        return fallback
      end

      local mypy_args = {
        -- Evaluated at run time, so it follows the buffer's project.
        '--python-executable',
        function()
          return venv_bin('python', vim.fn.exepath 'python3')
        end,
        '--show-column-numbers',
        '--show-error-end',
        '--hide-error-context',
        '--no-color-output',
        '--no-error-summary',
        '--output=json',
      }

      lint.linters.mypy = {
        cmd = function()
          return venv_bin('mypy', 'mypy')
        end,
        args = mypy_args,
        stdin = false,
        append_fname = true,
        stream = 'stdout',
        ignore_exitcode = true,
        parser = function(output, bufnr)
          if output == '' then
            return {}
          end
          local bufname = vim.api.nvim_buf_get_name(bufnr)
          local diagnostics = {}
          for _, line in ipairs(vim.split(output, '\n')) do
            if line ~= '' then
              local ok, item = pcall(vim.json.decode, line)
              if ok and item and item.message then
                local item_path = item.file and vim.fn.fnamemodify(item.file, ':p') or ''
                if item_path == bufname then
                  local severity = vim.diagnostic.severity.ERROR
                  if item.severity == 'note' then
                    severity = vim.diagnostic.severity.HINT
                  elseif item.severity == 'warning' then
                    severity = vim.diagnostic.severity.WARN
                  end
                  table.insert(diagnostics, {
                    lnum = (item.line or 1) - 1,
                    end_lnum = (item.end_line or item.line or 1) - 1,
                    col = (item.column or 1) - 1,
                    end_col = (item.end_column or item.column or 1) - 1,
                    severity = severity,
                    source = 'mypy',
                    message = item.message,
                  })
                end
              end
            end
          end
          return diagnostics
        end,
      }

      lint.linters_by_ft = {
        markdown = { 'markdownlint' },
        python = { 'mypy' },
      }

      local lint_augroup = vim.api.nvim_create_augroup('lint', { clear = true })

      -- Fast linters: run on BufEnter, BufWritePost, InsertLeave
      vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost', 'InsertLeave' }, {
        group = lint_augroup,
        callback = function()
          if vim.bo.modifiable then
            local ft = vim.bo.filetype
            if ft ~= 'python' then
              lint.try_lint()
            end
          end
        end,
      })

      -- Slower linters (mypy): run on open and save.
      -- cwd is passed per invocation because nvim-lint reads linter.cwd
      -- without evaluating it, so a function there is passed to :cd raw.
      vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufWritePost' }, {
        group = lint_augroup,
        pattern = '*.py',
        callback = function()
          lint.try_lint(nil, { cwd = project_root() })
        end,
      })
    end,
  },
}
