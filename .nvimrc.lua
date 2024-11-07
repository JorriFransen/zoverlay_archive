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

local function in_map(key, fn)
   vim.keymap.set('i', key, fn);
   vim.keymap.set('n', key, fn);
end

in_map('<F1>', Build_And_Run);
in_map('<F2>', Build);
in_map('<F3>', Build_And_Test);
in_map('<F4>', function() vim.cmd('AsyncStop') end);

-- vim.keymap.set('n', '<F1>', function() Build_And_Run() end)
-- vim.keymap.set('n', '<F2>', function() Build() end)
-- vim.keymap.set('n', '<F3>', function() Build_And_Test() end)
-- vim.keymap.set('n', '<F4>', function() vim.cmd [[ AsyncStop ]] end)
