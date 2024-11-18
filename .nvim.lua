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

function Build_Release()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncRun zig build --release=safe --verbose]]
end

local function in_map(key, fn)
   vim.keymap.set('i', key, fn);
   vim.keymap.set('n', key, fn);
end

in_map('<F1>', Build_And_Run);
in_map('<F2>', Build_Release);
in_map('<F3>', Build_And_Test);
in_map('<F4>', function() vim.cmd('AsyncStop') end);

