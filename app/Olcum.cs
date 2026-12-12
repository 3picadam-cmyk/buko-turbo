using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

// Once/sonra karsilastirmasi icin kisa olcumler.
public static class BukoBench {
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);

    // Belirtilen surede sistemin ortalama islemci kullanimi (%)
    public static double CpuLoad(int ms) {
        long i1,k1,u1,i2,k2,u2;
        GetSystemTimes(out i1,out k1,out u1); Thread.Sleep(ms); GetSystemTimes(out i2,out k2,out u2);
        double total=(k2-k1)+(u2-u1); // kernel suresi bos zamani da icerir
        return total<=0 ? 0 : Math.Max(0,(total-(i2-i1))*100.0/total);
    }
    static long Run(int ms) {
        long sum=0; var threads=new Thread[Environment.ProcessorCount];
        for(int t=0;t<threads.Length;t++) {
            threads[t]=new Thread(delegate() {
                var w=Stopwatch.StartNew(); uint x=2463534242; long n=0;
                while(w.ElapsedMilliseconds<ms) {
                    for(int i=0;i<100000;i++) { x^=x<<13; x^=x>>17; x^=x<<5; }
                    n++;
                }
                if(x==0) n++; // dongunun silinmesini engeller
                Interlocked.Add(ref sum,n);
            });
            threads[t].Start();
        }
        foreach(var t in threads) t.Join();
        return sum*1000/ms;
    }
    // Uc kisa turun ortancasi: tek seferlik dalgalanmayi eler.
    public static long CpuScore() {
        var r=new long[]{Run(700),Run(700),Run(700)}; Array.Sort(r); return r[1];
    }
}
