---@module 'busted'

local helpers = require('tests.helpers')

local function fire(event, chat_bufnr)
  vim.api.nvim_exec_autocmds('User', {
    pattern = event,
    modeline = false,
    data = { bufnr = chat_bufnr },
  })
end

describe('approval keymaps', function()
  before_each(function()
    helpers.reset_editor()
  end)

  after_each(function()
    helpers.reset_editor()
  end)

  it('does not leave approval autocmds behind for deleted input buffers', function()
    local function ours(event)
      local n = 0
      for _, au in ipairs(vim.api.nvim_get_autocmds({ event = 'User', pattern = event })) do
        if au.group_name and au.group_name:find('^codecompanion%-ui_approval_') then
          n = n + 1
        end
      end
      return n
    end

    helpers.toggle()
    local before = ours('CodeCompanionToolApprovalRequested')
    for _ = 1, 3 do
      helpers.toggle()
      helpers.toggle()
    end
    assert.equals(before, ours('CodeCompanionToolApprovalRequested'))
    assert.equals(before, ours('CodeCompanionToolApprovalFinished'))
  end)

  it('does not call keymap.set on a deleted buffer when approval is requested', function()
    helpers.toggle()
    local chat_bufnr = helpers.session().chat_bufnr
    helpers.toggle()
    helpers.toggle()

    local bad = {}
    local orig = vim.keymap.set
    vim.keymap.set = function(mode, lhs, rhs, opts) ---@diagnostic disable-line: duplicate-set-field
      if opts and opts.buffer and opts.buffer ~= 0 and not vim.api.nvim_buf_is_valid(opts.buffer) then
        table.insert(bad, opts.buffer)
      end
      return orig(mode, lhs, rhs, opts)
    end
    pcall(fire, 'CodeCompanionToolApprovalRequested', chat_bufnr)
    vim.keymap.set = orig

    assert.same({}, bad)
  end)

  it('mirrors approval keymaps onto the live input buffer', function()
    helpers.toggle()
    helpers.toggle()
    helpers.toggle()
    local session = helpers.session()

    fire('CodeCompanionToolApprovalRequested', session.chat_bufnr)
    assert.is_not_nil(session.approval_keymaps)
    assert.is_true(#session.approval_keymaps > 0)

    local mapped = {}
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(session.input_bufnr, 'n')) do
      mapped[map.lhs] = true
    end
    for _, key in ipairs(session.approval_keymaps) do
      assert.is_true(mapped[key], 'expected keymap ' .. key .. ' on the input buffer')
    end

    fire('CodeCompanionToolApprovalFinished', session.chat_bufnr)
    assert.is_nil(session.approval_keymaps)
  end)
end)
