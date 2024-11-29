local function async_cmd(cmd)
   vim.cmd.let('g:asyncrun_open=14')
   vim.cmd.wa()
   vim.cmd.AsyncRun(cmd)
   vim.cmd.redraw()
end

local function in_map(key, fn)
   vim.keymap.set('i', key, fn);
   vim.keymap.set('n', key, fn);
end

in_map('<F1>', function() async_cmd("zig build run --verbose --summary all") end)
in_map('<F2>', function() async_cmd("zig build --release=safe --summary all") end);
in_map('<F3>', function() async_cmd("zig build test --summary all") end);
in_map('<F4>', function() vim.cmd('AsyncStop') end);
in_map('<F5>', function() async_cmd("zig build installer --release=safe --verbose --summary all") end);

