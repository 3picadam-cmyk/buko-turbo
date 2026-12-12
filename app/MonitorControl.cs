using System;
using System.IO;
using System.Runtime.InteropServices;

public static class GamePrepDisplays {
    [StructLayout(LayoutKind.Sequential)] public struct Luid { public uint Low; public int High; }
    [StructLayout(LayoutKind.Sequential)] public struct Rational { public uint Numerator, Denominator; }
    [StructLayout(LayoutKind.Sequential)] public struct Source { public Luid Adapter; public uint Id, ModeIndex, Status; }
    [StructLayout(LayoutKind.Sequential)] public struct Target {
        public Luid Adapter; public uint Id, ModeIndex, Technology, Rotation, Scaling;
        public Rational Refresh; public uint Scanline; public int Available; public uint Status;
    }
    [StructLayout(LayoutKind.Sequential)] public struct DisplayPath { public Source Source; public Target Target; public uint Flags; }
    [StructLayout(LayoutKind.Sequential)] public struct SourceMode { public uint Width, Height, PixelFormat; public int X, Y; }
    [StructLayout(LayoutKind.Explicit, Size=48)] public struct ModeUnion { [FieldOffset(0)] public SourceMode Source; }
    [StructLayout(LayoutKind.Sequential)] public struct Mode { public uint Type, Id; public Luid Adapter; public ModeUnion Data; }
    [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
    [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint flags, ref uint paths, [Out] DisplayPath[] p, ref uint modes, [Out] Mode[] m, IntPtr topology);
    [DllImport("user32.dll")] static extern int SetDisplayConfig(uint paths, DisplayPath[] p, uint modes, Mode[] m, uint flags);
    static void Check(int code) { if(code!=0) throw new System.ComponentModel.Win32Exception(code); }
    static void Read(out DisplayPath[] paths, out Mode[] modes) {
        for(int attempt=0;attempt<4;attempt++) {
            uint pc,mc; Check(GetDisplayConfigBufferSizes(2,out pc,out mc));
            paths=new DisplayPath[pc]; modes=new Mode[mc];
            int result=QueryDisplayConfig(2,ref pc,paths,ref mc,modes,IntPtr.Zero);
            if(result==122) continue;
            Check(result); Array.Resize(ref paths,(int)pc); Array.Resize(ref modes,(int)mc); return;
        }
        throw new Exception("Ekran duzeni degisiyor; yeniden deneyin.");
    }
    public static string Describe() {
        DisplayPath[] p; Mode[] m; Read(out p,out m);
        if(Marshal.SizeOf(typeof(DisplayPath))!=72 || Marshal.SizeOf(typeof(Mode))!=64) throw new Exception("DisplayConfig struct size mismatch");
        string result="Etkin ekran baglantisi: "+p.Length;
        foreach(var path in p) if(path.Source.ModeIndex<m.Length) {
            var s=m[path.Source.ModeIndex].Data.Source;
            result+="\n  "+s.Width+"x"+s.Height+" @ ("+s.X+","+s.Y+")"+(s.X==0&&s.Y==0?" [ANA]":"");
        }
        return result;
    }
    public static void ValidatePrimary() {
        DisplayPath[] p; Mode[] m; Read(out p,out m);
        foreach(var path in p) if(path.Source.ModeIndex<m.Length) {
            var s=m[path.Source.ModeIndex].Data.Source;
            if(s.X==0&&s.Y==0) {
                // SDC_VALIDATE checks the proposed topology without changing displays.
                Check(SetDisplayConfig(1,new[]{path},(uint)m.Length,m,0x20|0x40|0x400));
                return;
            }
        }
        throw new Exception("Ana ekran bulunamadi.");
    }
    static void WriteStruct<T>(BinaryWriter w,T item) {
        int n=Marshal.SizeOf(typeof(T)); IntPtr ptr=Marshal.AllocHGlobal(n);
        try { Marshal.StructureToPtr(item,ptr,false); byte[] b=new byte[n]; Marshal.Copy(ptr,b,0,n); w.Write(b); }
        finally { Marshal.FreeHGlobal(ptr); }
    }
    static T ReadStruct<T>(BinaryReader r) {
        int n=Marshal.SizeOf(typeof(T)); byte[] b=r.ReadBytes(n); if(b.Length!=n)throw new Exception("Eksik ekran yedegi");
        IntPtr ptr=Marshal.AllocHGlobal(n);
        try { Marshal.Copy(b,0,ptr,n); return (T)Marshal.PtrToStructure(ptr,typeof(T)); }
        finally { Marshal.FreeHGlobal(ptr); }
    }
    public static void OnlyPrimary(string backup) {
        DisplayPath[] p; Mode[] m; Read(out p,out m);
        if(p.Length<=1) return;
        int selected=-1;
        for(int i=0;i<p.Length;i++) if(p[i].Source.ModeIndex<m.Length) {
            var s=m[p[i].Source.ModeIndex].Data.Source;
            if(s.X==0&&s.Y==0) { selected=i; break; }
        }
        if(selected<0) throw new Exception("Ana ekran bulunamadi; hicbir ekran degistirilmedi.");
        Check(SetDisplayConfig(1,new[]{p[selected]},(uint)m.Length,m,0x20|0x40|0x400));
        // Cok ekranli duzen her zaman en guncel gercektir; eski yedegin ustune yaz.
        using(var w=new BinaryWriter(File.Create(backup))) {
            w.Write(0x47504431); w.Write(p.Length); w.Write(m.Length);
            foreach(var v in p)WriteStruct(w,v); foreach(var v in m)WriteStruct(w,v);
        }
        // Apply for this session; do not replace the saved Windows display topology.
        Check(SetDisplayConfig(1,new[]{p[selected]},(uint)m.Length,m,0x20|0x80|0x400));
    }
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct TargetName {
        public uint type, size; public Luid adapter; public uint id;
        public uint flags, technology; public ushort maker, product; public uint connector;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=64)] public string friendly;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string path;
    }
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref TargetName info);

    // Her satir: hedef no | genislik | yukseklik | x | y | ana mi | ad
    public static string[] List() {
        DisplayPath[] p; Mode[] m; Read(out p,out m);
        var rows=new System.Collections.Generic.List<string>();
        foreach(var path in p) if(path.Source.ModeIndex<m.Length) {
            var s=m[path.Source.ModeIndex].Data.Source;
            var n=new TargetName(); n.type=2; n.size=(uint)Marshal.SizeOf(typeof(TargetName));
            n.adapter=path.Target.Adapter; n.id=path.Target.Id;
            string name=DisplayConfigGetDeviceInfo(ref n)==0 && !string.IsNullOrEmpty(n.friendly) ? n.friendly : "Ekran";
            rows.Add(path.Target.Id+"|"+s.Width+"|"+s.Height+"|"+s.X+"|"+s.Y+"|"+((s.X==0&&s.Y==0)?1:0)+"|"+name);
        }
        return rows.ToArray();
    }
    // Secilen ekranlari kapatir; ana ekran her zaman acik kalir. Kapatilan sayisini dondurur.
    public static int Disable(string backup, uint[] ids) {
        DisplayPath[] p; Mode[] m; Read(out p,out m);
        var keep=new System.Collections.Generic.List<DisplayPath>();
        foreach(var path in p) {
            bool primary=false;
            if(path.Source.ModeIndex<m.Length) { var s=m[path.Source.ModeIndex].Data.Source; primary=s.X==0&&s.Y==0; }
            if(primary || Array.IndexOf(ids,path.Target.Id)<0) keep.Add(path);
        }
        if(keep.Count==p.Length || keep.Count==0) return 0;
        var k=keep.ToArray();
        Check(SetDisplayConfig((uint)k.Length,k,(uint)m.Length,m,0x20|0x40|0x400));
        // Daha cok ekranli eski yedek varsa onu koru: geri donus hep ilk duzene olur.
        int saved=0;
        if(File.Exists(backup)) using(var r=new BinaryReader(File.OpenRead(backup))) { r.ReadInt32(); saved=r.ReadInt32(); }
        if(p.Length>=saved) using(var w=new BinaryWriter(File.Create(backup))) {
            w.Write(0x47504431); w.Write(p.Length); w.Write(m.Length);
            foreach(var v in p)WriteStruct(w,v); foreach(var v in m)WriteStruct(w,v);
        }
        Check(SetDisplayConfig((uint)k.Length,k,(uint)m.Length,m,0x20|0x80|0x400));
        return p.Length-k.Length;
    }
    public static void Restore(string backup) {
        if(!File.Exists(backup)) throw new Exception("Kayitli ekran duzeni yok. Once 1 veya 3 secenegini kullanin.");
        DisplayPath[] p; Mode[] m;
        using(var r=new BinaryReader(File.OpenRead(backup))) {
            if(r.ReadInt32()!=0x47504431)throw new Exception("Gecersiz yedek");
            int pc=r.ReadInt32(),mc=r.ReadInt32();
            if(pc<1||pc>64||mc<1||mc>256||r.BaseStream.Length!=12L+72L*pc+64L*mc)throw new Exception("Gecersiz ekran sayisi");
            p=new DisplayPath[pc];m=new Mode[mc];
            for(int i=0;i<pc;i++)p[i]=ReadStruct<DisplayPath>(r);
            for(int i=0;i<mc;i++)m[i]=ReadStruct<Mode>(r);
        }
        // Ekran karti kimligi (LUID) her yeniden baslatmada degisir; hedef numarasindan yenisini bul.
        Remap(p,m);
        int code=SetDisplayConfig((uint)p.Length,p,(uint)m.Length,m,0x20|0x80|0x400);
        // Yedek uygulanamazsa Windows'un kayitli duzenine, o da olmazsa genisletmeye don.
        if(code!=0 || ActiveCount()<p.Length) SetDisplayConfig(0,null,0,null,0x80|0x0F);
        if(ActiveCount()<p.Length) SetDisplayConfig(0,null,0,null,0x80|0x04);
        if(ActiveCount()<p.Length) {
            Check(code);
            throw new Exception("Tum ekranlar acilamadi ("+ActiveCount()+"/"+p.Length+"). Kablolari kontrol edin.");
        }
        File.Delete(backup);
    }
    public static int ActiveCount() { DisplayPath[] p; Mode[] m; Read(out p,out m); return p.Length; }
    static void Remap(DisplayPath[] p,Mode[] m) {
        uint pc,mc; Check(GetDisplayConfigBufferSizes(1,out pc,out mc));
        var all=new DisplayPath[pc]; var modes=new Mode[mc];
        Check(QueryDisplayConfig(1,ref pc,all,ref mc,modes,IntPtr.Zero));
        var map=new System.Collections.Generic.Dictionary<long,Luid>();
        foreach(var saved in p)
            for(int i=0;i<(int)pc;i++)
                if(all[i].Target.Id==saved.Target.Id && all[i].Target.Available!=0) {
                    map[Key(saved.Target.Adapter)]=all[i].Target.Adapter; break;
                }
        Luid n;
        for(int i=0;i<p.Length;i++) {
            if(map.TryGetValue(Key(p[i].Source.Adapter),out n)) p[i].Source.Adapter=n;
            if(map.TryGetValue(Key(p[i].Target.Adapter),out n)) p[i].Target.Adapter=n;
        }
        for(int i=0;i<m.Length;i++) if(map.TryGetValue(Key(m[i].Adapter),out n)) m[i].Adapter=n;
    }
    static long Key(Luid l) { return ((long)l.High<<32)|l.Low; }
}
