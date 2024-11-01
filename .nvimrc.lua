function Build_And_Run()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncRun zig build run ]]
end

function Build_And_Test()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncRun zig build test ]]
end

function Build()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncRun zig build]]
end

vim.keymap.set('n', '<F1>', function() Build_And_Run() end)
vim.keymap.set('n', '<F2>', function() Build() end)
vim.keymap.set('n', '<F3>', function() Build_And_Test() end)
vim.keymap.set('n', '<F4>', function() vim.cmd [[ AsyncStop ]] end)
