using System;
using System.Runtime.InteropServices;

// Gosterge icin hafif okumalar (saniyede bir, surec baslatmadan).
public static class BukoGauge {
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [StructLayout(LayoutKind.Sequential)] struct MemoryStatus {
        public uint length, load; public ulong totalPhys, availPhys, totalPage, availPage, totalVirtual, availVirtual, extended;
    }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MemoryStatus status);

    [StructLayout(LayoutKind.Sequential)] struct Util { public uint gpu, memory; }
    [StructLayout(LayoutKind.Sequential)] struct Memory { public ulong total, free, used; }
    [DllImport("nvml.dll")] static extern int nvmlInit_v2();
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetHandleByIndex_v2(uint index, out IntPtr device);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetUtilizationRates(IntPtr d, out Util u);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetTemperature(IntPtr d, int sensor, out uint c);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetMemoryInfo(IntPtr d, out Memory m);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetClockInfo(IntPtr d, int type, out uint mhz);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetPowerUsage(IntPtr d, out uint mw);

    static long lastIdle, lastKernel, lastUser;
    static IntPtr gpu; static bool tried, hasGpu;

    public static double Cpu() {
        long i,k,u; GetSystemTimes(out i,out k,out u);
        double total=(k-lastKernel)+(u-lastUser), idle=i-lastIdle;
        lastIdle=i; lastKernel=k; lastUser=u;
        return total<=0 ? 0 : Math.Max(0,Math.Min(100,(total-idle)*100.0/total));
    }
    // {kullanilan GB, toplam GB}
    public static double[] Ram() {
        var s=new MemoryStatus(); s.length=(uint)Marshal.SizeOf(typeof(MemoryStatus));
        GlobalMemoryStatusEx(ref s);
        return new double[]{(s.totalPhys-s.availPhys)/1073741824.0, s.totalPhys/1073741824.0};
    }
    // {yuk %, sicaklik C, VRAM GB, cekirdek MHz, bellek MHz, guc W}; NVIDIA yoksa null
    public static double[] Gpu() {
        if(!tried) {
            tried=true;
            try { hasGpu = nvmlInit_v2()==0 && nvmlDeviceGetHandleByIndex_v2(0,out gpu)==0; } catch(DllNotFoundException) { hasGpu=false; }
        }
        if(!hasGpu) return null;
        Util u; uint t,c,m,p; Memory mem;
        nvmlDeviceGetUtilizationRates(gpu,out u); nvmlDeviceGetTemperature(gpu,0,out t);
        nvmlDeviceGetMemoryInfo(gpu,out mem); nvmlDeviceGetClockInfo(gpu,0,out c);
        nvmlDeviceGetClockInfo(gpu,2,out m); nvmlDeviceGetPowerUsage(gpu,out p);
        return new double[]{u.gpu,t,mem.used/1073741824.0,c,m,p/1000.0};
    }
}
