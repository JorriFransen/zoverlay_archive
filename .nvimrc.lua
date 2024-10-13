function Compile()
   vim.cmd.wa()
   vim.cmd.copen()
   vim.cmd [[ AsyncRun zig build run ]]
end
