const std = @import("std");
const win = std.os.windows;

const dprint = std.debug.print;

const c = @cImport({
    @cInclude("windows.h");
});

const memMapFileName = "Local\\IRSDKMemMapFileName";

const IRSDKError = error{
    CantOpenMemMapFile,
};

pub fn main() !void {
    const memMapFileHandle = c.OpenFileMapping(c.FILE_MAP_READ, win.TRUE, memMapFileName);

    if (memMapFileHandle == null) {
        // return IRSDKError.CantOpenMemMapFile;
        dprint("Failed to open IR memory mapped file.\n", .{});
    } else {
        dprint("Found IR memory mapped file!\n", .{});
    }
}
