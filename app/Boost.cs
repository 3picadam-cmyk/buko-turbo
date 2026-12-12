using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// Background-process throttling (the idea behind EnergyStar), monitor refresh rate and
// vendor-neutral GPU readings (the same Windows interfaces Task Manager uses).
public static class BukoBoost {
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern uint GetPriorityClass(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool SetPriorityClass(IntPtr h, uint priority);
    [StructLayout(LayoutKind.Sequential)] struct PowerThrottling { public uint Version, ControlMask, StateMask; }
    [DllImport("kernel32.dll")] static extern bool SetProcessInformation(IntPtr h, int infoClass, ref PowerThrottling info, int size);

    // on: efficiency mode + below-normal priority. off: back to system-managed + normal.
    public static bool Throttle(int pid, bool on) {
        IntPtr h = OpenProcess(0x0200 | 0x1000, false, pid);
        if (h == IntPtr.Zero) return false;
        try {
            if (on && GetPriorityClass(h) != 0x20) return false;   // only touch normal-priority processes
            var t = new PowerThrottling { Version = 1, ControlMask = on ? 1u : 0u, StateMask = on ? 1u : 0u };
            SetProcessInformation(h, 4, ref t, Marshal.SizeOf(typeof(PowerThrottling)));
            return SetPriorityClass(h, on ? 0x4000u : 0x20u);
        } finally { CloseHandle(h); }
    }

    // ---- Refresh rate ----
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DisplayDevice {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Text;
        public int Flags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Id;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Key;
    }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DevMode {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        public short SpecVersion, DriverVersion, Size, DriverExtra;
        public int Fields, X, Y, Orientation, FixedOutput;
        public short Color, Duplex, YResolution, TTOption, Collate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string FormName;
        public short LogPixels;
        public int BitsPerPel, Width, Height, DisplayFlags, Frequency;
        public int IcmMethod, IcmIntent, MediaType, DitherType, Reserved1, Reserved2, PanningWidth, PanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevices(string device, int index, ref DisplayDevice info, int flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string device, int mode, ref DevMode info);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettingsEx(string device, ref DevMode mode, IntPtr window, int flags, IntPtr param);

    static DevMode NewMode() { var m = new DevMode(); m.Size = (short)Marshal.SizeOf(typeof(DevMode)); return m; }

    // "\\.\DISPLAY1|width|height|currentHz|maxHz" for every active monitor
    public static string[] Refresh() {
        var list = new List<string>();
        for (int i = 0; ; i++) {
            var d = new DisplayDevice(); d.cb = Marshal.SizeOf(typeof(DisplayDevice));
            if (!EnumDisplayDevices(null, i, ref d, 0)) break;
            if ((d.Flags & 1) == 0) continue;
            var now = NewMode();
            if (!EnumDisplaySettings(d.Name, -1, ref now)) continue;
            int best = now.Frequency; var m = NewMode();
            for (int k = 0; EnumDisplaySettings(d.Name, k, ref m); k++)
                if (m.Width == now.Width && m.Height == now.Height && m.BitsPerPel == now.BitsPerPel && m.DisplayFlags == now.DisplayFlags && m.Frequency > best) best = m.Frequency;
            list.Add(d.Name + "|" + now.Width + "|" + now.Height + "|" + now.Frequency + "|" + best);
        }
        return list.ToArray();
    }
    // Not written to the registry: a reboot also returns to the old rate.
    public static bool SetRefresh(string device, int hz) {
        var mode = NewMode();
        if (!EnumDisplaySettings(device, -1, ref mode)) return false;
        mode.Frequency = hz; mode.Fields = 0x400000 | 0x80000 | 0x100000;
        return ChangeDisplaySettingsEx(device, ref mode, IntPtr.Zero, 0, IntPtr.Zero) == 0;
    }

    // ---- GPU temperature for any vendor (WDDM 2.4+) ----
    [StructLayout(LayoutKind.Sequential)] struct Luid { public uint Low; public int High; }
    [StructLayout(LayoutKind.Sequential)] struct AdapterInfo { public uint Handle; public Luid Luid; public uint Sources; public int Present; }
    [StructLayout(LayoutKind.Sequential)] struct EnumAdapters { public uint Count; public IntPtr Adapters; }
    [StructLayout(LayoutKind.Sequential)] struct QueryInfo { public uint Adapter; public int Type; public IntPtr Data; public uint Size; }
    [StructLayout(LayoutKind.Sequential)] struct PerfData {
        public uint PhysicalIndex; public ulong MemoryFrequency, MaxMemoryFrequency, MaxMemoryFrequencyOC, MemoryBandwidth, PcieBandwidth;
        public uint FanRpm, Power, Temperature; public byte PowerStateOverride;
    }
    [DllImport("gdi32.dll")] static extern int D3DKMTEnumAdapters2(ref EnumAdapters e);
    [DllImport("gdi32.dll")] static extern int D3DKMTQueryAdapterInfo(ref QueryInfo q);

    // Highest temperature reported by any adapter, 0 when the driver reports none
    public static double Temperature() {
        try {
            var e = new EnumAdapters();
            if (D3DKMTEnumAdapters2(ref e) != 0) return 0;
            int size = Marshal.SizeOf(typeof(AdapterInfo));
            e.Adapters = Marshal.AllocHGlobal(size * (int)e.Count);
            double best = 0;
            IntPtr data = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(PerfData)));
            try {
                if (D3DKMTEnumAdapters2(ref e) != 0) return 0;
                for (int i = 0; i < e.Count; i++) {
                    var a = (AdapterInfo)Marshal.PtrToStructure(new IntPtr(e.Adapters.ToInt64() + i * size), typeof(AdapterInfo));
                    Marshal.StructureToPtr(new PerfData(), data, false);
                    var q = new QueryInfo { Adapter = a.Handle, Type = 62, Data = data, Size = (uint)Marshal.SizeOf(typeof(PerfData)) };
                    if (D3DKMTQueryAdapterInfo(ref q) != 0) continue;
                    var p = (PerfData)Marshal.PtrToStructure(data, typeof(PerfData));
                    best = Math.Max(best, p.Temperature / 10.0);
                }
            } finally { Marshal.FreeHGlobal(data); Marshal.FreeHGlobal(e.Adapters); }
            return best;
        } catch { return 0; }
    }

    // ---- GPU load and video memory for any vendor (performance counters) ----
    [DllImport("pdh.dll")] static extern int PdhOpenQuery(IntPtr source, IntPtr user, out IntPtr query);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern int PdhAddEnglishCounter(IntPtr query, string path, IntPtr user, out IntPtr counter);
    [DllImport("pdh.dll")] static extern int PdhCollectQueryData(IntPtr query);
    [StructLayout(LayoutKind.Sequential)] struct CounterItem { public IntPtr Name; public uint Status; public double Value; }
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern int PdhGetFormattedCounterArray(IntPtr counter, uint format, ref int size, ref int count, IntPtr items);
    static IntPtr query, engines, memory;

    static double Sum(IntPtr counter, string contains) {
        int size = 0, count = 0;
        PdhGetFormattedCounterArray(counter, 0x200, ref size, ref count, IntPtr.Zero);
        if (size <= 0) return 0;
        IntPtr buffer = Marshal.AllocHGlobal(size);
        try {
            if (PdhGetFormattedCounterArray(counter, 0x200, ref size, ref count, buffer) != 0) return 0;
            double total = 0; int step = Marshal.SizeOf(typeof(CounterItem));
            for (int i = 0; i < count; i++) {
                var item = (CounterItem)Marshal.PtrToStructure(new IntPtr(buffer.ToInt64() + i * step), typeof(CounterItem));
                if (item.Status > 1) continue;
                if (contains == null || Marshal.PtrToStringUni(item.Name).Contains(contains)) total += item.Value;
            }
            return total;
        } finally { Marshal.FreeHGlobal(buffer); }
    }
    // { 3D load percent, dedicated video memory GB }. First call returns 0 load.
    public static double[] Gpu() {
        try {
            if (query == IntPtr.Zero) {
                if (PdhOpenQuery(IntPtr.Zero, IntPtr.Zero, out query) != 0) return null;
                PdhAddEnglishCounter(query, @"\GPU Engine(*)\Utilization Percentage", IntPtr.Zero, out engines);
                PdhAddEnglishCounter(query, @"\GPU Adapter Memory(*)\Dedicated Usage", IntPtr.Zero, out memory);
            }
            if (PdhCollectQueryData(query) != 0) return null;
            return new double[] { Math.Min(100, Sum(engines, "engtype_3D")), Sum(memory, null) / 1073741824.0 };
        } catch { return null; }
    }
}
