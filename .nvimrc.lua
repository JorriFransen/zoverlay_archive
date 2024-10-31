function Compile()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncStop ]]
   vim.cmd [[ AsyncRun zig build run ]]
end

function Clean()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncStop ]]
   vim.cmd [[ AsyncRun zig build]]
end
