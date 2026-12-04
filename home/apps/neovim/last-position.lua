local group = vim.api.nvim_create_augroup("RestoreLastPosition", { clear = true })

vim.api.nvim_create_autocmd("BufReadPost", {
  group = group,
  callback = function(args)
    local filetype = vim.bo[args.buf].filetype
    if filetype == "gitcommit" or filetype == "gitrebase" then
      return
    end

    local position = vim.api.nvim_buf_get_mark(args.buf, '"')
    if position[1] > 0 and position[1] <= vim.api.nvim_buf_line_count(args.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, position)
    end
  end,
})
