return {

  {
    'lewis6991/gitsigns.nvim',
    opts = {
      diff_opts = {
        ignore_whitespace_change = true,
      },
      on_attach = function(bufnr)
        local gitsigns = require 'gitsigns'

        local function map(mode, l, r, opts)
          opts = opts or {}
          opts.buffer = bufnr
          vim.keymap.set(mode, l, r, opts)
        end

        -- Navigation
        map('n', ']c', function()
          if vim.wo.diff then
            vim.cmd.normal { ']c', bang = true }
          else
            gitsigns.nav_hunk 'next'
          end
        end, { desc = 'Jump to next git [c]hange' })

        map('n', '[c', function()
          if vim.wo.diff then
            vim.cmd.normal { '[c', bang = true }
          else
            gitsigns.nav_hunk 'prev'
          end
        end, { desc = 'Jump to previous git [c]hange' })

        -- Actions
        -- visual mode
        map('v', '<leader>hs', function()
          gitsigns.stage_hunk { vim.fn.line '.', vim.fn.line 'v' }
        end, { desc = 'git [s]tage hunk' })
        map('v', '<leader>hr', function()
          gitsigns.reset_hunk { vim.fn.line '.', vim.fn.line 'v' }
        end, { desc = 'git [r]eset hunk' })
        -- normal mode
        map('n', '<leader>hs', gitsigns.stage_hunk, { desc = 'git [s]tage hunk' })
        map('n', '<leader>hr', gitsigns.reset_hunk, { desc = 'git [r]eset hunk' })
        map('n', '<leader>hS', gitsigns.stage_buffer, { desc = 'git [S]tage buffer' })
        map('n', '<leader>hu', gitsigns.stage_hunk, { desc = 'git [u]ndo stage hunk' })
        map('n', '<leader>hR', gitsigns.reset_buffer, { desc = 'git [R]eset buffer' })
        map('n', '<leader>hp', gitsigns.preview_hunk, { desc = 'git [p]review hunk' })
        map('n', '<leader>hb', gitsigns.blame_line, { desc = 'git [b]lame line' })
        map('n', '<leader>hd', gitsigns.diffthis, { desc = 'git [d]iff against index' })
        map('n', '<leader>hD', function()
          gitsigns.diffthis '@'
        end, { desc = 'git [D]iff against last commit' })
        -- Toggles
        map('n', '<leader>tb', gitsigns.toggle_current_line_blame, { desc = '[T]oggle git show [b]lame line' })
        map('n', '<leader>tD', gitsigns.preview_hunk_inline, { desc = '[T]oggle git show [D]eleted' })
      end,
    },
  },

  {
    'tpope/vim-fugitive',
    keys = {
      { '<leader>hB', '<cmd>Git blame<CR>', desc = 'git [B]lame file (fugitive)' },
    },
  },
  {
    'sindrets/diffview.nvim',
    dependencies = { 'nvim-lua/plenary.nvim' },
    cmd = { 'DiffviewOpen', 'DiffviewFileHistory', 'DiffviewClose' },
    keys = {
      {
        '<leader>gr',
        '<cmd>DiffviewFileHistory --range=origin/main..HEAD --first-parent<CR>',
        desc = '[G]it [R]eview commits since main',
      },
      { '<leader>gf', '<cmd>DiffviewFileHistory %<CR>', desc = '[G]it history of this [F]ile' },
      { '<leader>gd', '<cmd>DiffviewOpen HEAD~1<CR>', desc = '[G]it [D]iff checked-out commit' },
      { '<leader>gq', '<cmd>DiffviewClose<CR>', desc = '[G]it [Q]uit diffview' },
    },
    opts = {
      enhanced_diff_hl = true,
      view = {
        file_history = { layout = 'diff2_horizontal' },
      },
      file_panel = {
        listing_style = 'list',
      },
    },
  },
  {
    -- local plugin: highlight lines by the commit that last touched them
    dir = vim.fn.stdpath 'config' .. '/local-plugins/commit-hl.nvim',
    name = 'commit-hl.nvim',
    cmd = { 'CommitHl', 'CommitHlPick', 'CommitHlList', 'CommitHlClear' },
    keys = {
      { '<leader>gc', '<cmd>CommitHl<CR>', desc = '[G]it toggle highlight of [C]ommit under cursor' },
      { '<leader>gC', '<cmd>CommitHlPick<CR>', desc = '[G]it pick [C]ommit to highlight' },
      { '<leader>gl', '<cmd>CommitHlList<CR>', desc = '[G]it [L]ist highlighted commits' },
      { '<leader>gx', '<cmd>CommitHlClear<CR>', desc = '[G]it clear commit highlights' },
    },
    config = function()
      require('commit_hl').setup()
    end,
  },
  {
    'pwntester/octo.nvim',
    cond = vim.fn.executable 'gh' == 1,
    cmd = 'Octo',
    dependencies = {
      'nvim-lua/plenary.nvim',
      'nvim-telescope/telescope.nvim',
      'nvim-tree/nvim-web-devicons',
    },
    config = true,
  },
}
