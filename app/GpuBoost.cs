using System;
using System.IO;
using System.Runtime.InteropServices;

// NVIDIA surucusunun kendi NVML kutuphanesi: guc siniri ve saat ofseti.
// Kalici degildir; bilgisayar yeniden baslayinca fabrika degerine doner.
public static class GamePrepGpu {
    // Bilincli olarak mutedil degerler.
    const uint PowerPercent = 108;       // kartin o anki sinirinin %108'i
    const int CoreOffset = 90;           // MHz
    const int MemOffset = 500;           // NVML bellek birimi

    [DllImport("nvml.dll")] static extern int nvmlInit_v2();
    [DllImport("nvml.dll")] static extern int nvmlShutdown();
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetHandleByIndex_v2(uint index, out IntPtr device);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetPowerManagementLimit(IntPtr d, out uint mw);
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetPowerManagementLimitConstraints(IntPtr d, out uint min, out uint max);
    [DllImport("nvml.dll")] static extern int nvmlDeviceSetPowerManagementLimit(IntPtr d, uint mw);
    [StructLayout(LayoutKind.Sequential)] struct ClockOffset { public uint version, type, pstate; public int mhz, min, max; }
    [DllImport("nvml.dll")] static extern int nvmlDeviceGetClockOffsets(IntPtr d, ref ClockOffset o);
    [DllImport("nvml.dll")] static extern int nvmlDeviceSetClockOffsets(IntPtr d, ref ClockOffset o);
    const uint Core = 0, Memory = 2;     // NVML saat turleri

    // version alani: yapi boyutu | (surum << 24)
    static ClockOffset New(uint type) { return new ClockOffset { version = 24u | (1u << 24), type = type, pstate = 0 }; }
    static int GetOffset(IntPtr d, uint type, string what) {
        var o=New(type); Check(nvmlDeviceGetClockOffsets(d,ref o),what); return o.mhz;
    }
    static void SetOffset(IntPtr d, uint type, int mhz, string what) {
        var o=New(type); o.mhz=mhz; Check(nvmlDeviceSetClockOffsets(d,ref o),what);
    }

    static void Check(int code, string what) {
        if(code!=0) throw new Exception(what+" (NVML hata "+code+")");
    }
    static IntPtr Open() {
        Check(nvmlInit_v2(),"NVIDIA surucusune baglanilamadi");
        IntPtr d; Check(nvmlDeviceGetHandleByIndex_v2(0,out d),"Ekran karti bulunamadi");
        return d;
    }
    // Guc siniri (mW), cekirdek ofseti, bellek ofseti
    static int[] Read(IntPtr d) {
        uint power;
        Check(nvmlDeviceGetPowerManagementLimit(d,out power),"Guc siniri okunamadi");
        int core=GetOffset(d,Core,"Cekirdek ofseti okunamadi");
        int mem=GetOffset(d,Memory,"Bellek ofseti okunamadi");
        return new[]{(int)power,core,mem};
    }
    public static string Describe() {
        var d=Open();
        try { var v=Read(d); return "power limit "+(v[0]/1000)+" W, core +"+v[1]+", memory offset +"+v[2]; }
        finally { nvmlShutdown(); }
    }
    public static void Apply(string backup) {
        var d=Open();
        try {
            var old=Read(d);
            // Ilk degerleri koru: ikinci hazirlik yedegin ustune yazmaz.
            if(!File.Exists(backup)) File.WriteAllText(backup,old[0]+";"+old[1]+";"+old[2]);
            uint min,max; Check(nvmlDeviceGetPowerManagementLimitConstraints(d,out min,out max),"Guc araligi okunamadi");
            // Ilk deger esas alinir: tekrar tekrar uygulaninca ustuste binmez.
            uint first=uint.Parse(File.ReadAllText(backup).Split(';')[0]);
            uint target=Math.Max((uint)old[0],Math.Min(first/100*PowerPercent,max));
            Check(nvmlDeviceSetPowerManagementLimit(d,target),"Guc siniri yukseltilemedi");
            SetOffset(d,Core,Math.Max(old[1],CoreOffset),"Cekirdek hizi artirilamadi");
            SetOffset(d,Memory,Math.Max(old[2],MemOffset),"Bellek hizi artirilamadi");
        }
        finally { nvmlShutdown(); }
    }
    public static void Restore(string backup) {
        if(!File.Exists(backup)) return;
        var parts=File.ReadAllText(backup).Trim().Split(';');
        var d=Open();
        try {
            uint min,max; Check(nvmlDeviceGetPowerManagementLimitConstraints(d,out min,out max),"Guc araligi okunamadi");
            // Yedek dosyasi bozulsa bile sinir disina cikma.
            uint power=Math.Max(min,Math.Min(uint.Parse(parts[0]),max));
            int core=Math.Max(-200,Math.Min(int.Parse(parts[1]),200));
            int mem=Math.Max(-1000,Math.Min(int.Parse(parts[2]),2000));
            SetOffset(d,Core,core,"Cekirdek hizi geri alinamadi");
            SetOffset(d,Memory,mem,"Bellek hizi geri alinamadi");
            Check(nvmlDeviceSetPowerManagementLimit(d,power),"Guc siniri geri alinamadi");
            File.Delete(backup);
        }
        finally { nvmlShutdown(); }
    }
}

