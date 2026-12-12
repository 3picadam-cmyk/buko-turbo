using System;
using System.Runtime.InteropServices;
using System.Text;

// Process path through PROCESS_QUERY_LIMITED_INFORMATION only.
// Get-Process .Path asks for memory-read access, which anti-cheat systems treat as hostile.
public static class BukoProc {
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    static extern bool QueryFullProcessImageName(IntPtr process, uint flags, StringBuilder name, ref uint size);
    public static string Path(int pid) {
        IntPtr h = OpenProcess(0x1000, false, pid);
        if (h == IntPtr.Zero) return null;
        try {
            var b = new StringBuilder(1024); uint n = 1024;
            return QueryFullProcessImageName(h, 0, b, ref n) ? b.ToString() : null;
        } finally { CloseHandle(h); }
    }
}
