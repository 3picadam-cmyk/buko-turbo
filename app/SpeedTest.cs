// Internet speed test against Cloudflare's public speed endpoints. Runs on its own threads;
// the window only reads the public fields.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.NetworkInformation;
using System.Threading;

public class BukoSpeed {
    const string Host = "speed.cloudflare.com";
    const double Seconds = 10, Warmup = 2;

    public volatile string Phase = "ping";   // ping, down, up, done, error, stopped
    public volatile string Server = "";
    public volatile string Error = "";
    public double Mbps, Progress, Down, Up, Jitter, Loss;
    public double Ping = -1, LoadDown = -1, LoadUp = -1;   // -1: not measured (ICMP blocked)
    long bytes, total;
    public long UsedBytes { get { return Interlocked.Read(ref total); } }

    volatile bool stop, phaseOver;
    readonly List<HttpWebRequest> open = new List<HttpWebRequest>();

    public void Start() {
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        Thread t = new Thread(Run); t.IsBackground = true; t.Start();
    }
    public void Stop() { stop = true; AbortAll(); }

    void Run() {
        try {
            Trace();
            Latency();
            if (!stop) { Phase = "down"; Down = Measure(Download, 8, 1500000000L, true); }
            if (!stop) { Phase = "up"; Up = Measure(Upload, 4, 600000000L, false); }
            Mbps = 0;
            Phase = stop ? "stopped" : "done";
        }
        catch (Exception e) { Error = e.Message; Phase = stop ? "stopped" : "error"; }
    }

    HttpWebRequest Request(string path) {
        HttpWebRequest r = (HttpWebRequest)WebRequest.Create("https://" + Host + path);
        r.UserAgent = "BukoTurbo";
        r.Timeout = 10000; r.ReadWriteTimeout = 10000;
        r.ServicePoint.ConnectionLimit = 16;
        r.ServicePoint.Expect100Continue = false;
        return r;
    }

    // Which Cloudflare location answers. The public IP in the reply is not kept.
    void Trace() {
        using (WebResponse res = Request("/cdn-cgi/trace").GetResponse())
        using (StreamReader sr = new StreamReader(res.GetResponseStream())) {
            foreach (string line in sr.ReadToEnd().Split('\n')) {
                if (line.StartsWith("colo=")) Server = "Cloudflare " + line.Substring(5).Trim();
            }
        }
    }

    static double PingOnce(Ping p) {
        try {
            PingReply r = p.Send(Host, 1500);
            return r.Status == IPStatus.Success ? r.RoundtripTime : -1;
        }
        catch { return -1; }
    }

    void Latency() {
        List<double> ok = new List<double>();
        const int count = 20;
        using (Ping p = new Ping()) {
            for (int i = 0; i < count && !stop; i++) {
                double ms = PingOnce(p);
                if (ms >= 0) ok.Add(ms);
                Progress = (i + 1) / (double)count;
                Thread.Sleep(80);
            }
        }
        if (ok.Count == 0) return;
        double diff = 0;
        for (int i = 1; i < ok.Count; i++) diff += Math.Abs(ok[i] - ok[i - 1]);
        Jitter = ok.Count > 1 ? diff / (ok.Count - 1) : 0;
        Loss = 100.0 * (count - ok.Count) / count;
        Ping = Median(ok);
    }

    static double Median(List<double> v) {
        if (v.Count == 0) return -1;
        List<double> s = new List<double>(v); s.Sort();
        return s[s.Count / 2];
    }

    double Measure(ThreadStart worker, int threads, long cap, bool isDown) {
        Interlocked.Exchange(ref bytes, 0);
        Progress = 0; Mbps = 0; phaseOver = false; Error = "";
        List<Thread> all = new List<Thread>();
        for (int i = 0; i < threads; i++) { Thread t = new Thread(worker); t.IsBackground = true; t.Start(); all.Add(t); }

        List<double> loaded = new List<double>();
        Thread pinger = new Thread(delegate() {
            using (Ping p = new Ping()) {
                while (!phaseOver && !stop) {
                    Thread.Sleep(250);
                    double ms = PingOnce(p);
                    if (ms >= 0 && !phaseOver) lock (loaded) loaded.Add(ms);
                }
            }
        });
        pinger.IsBackground = true; pinger.Start();

        Stopwatch sw = Stopwatch.StartNew();
        Queue<double[]> recent = new Queue<double[]>();
        double warmAt = -1; long warmBytes = 0;
        double now = 0; long b = 0;
        while (!stop) {
            Thread.Sleep(100);
            now = sw.Elapsed.TotalSeconds; b = Interlocked.Read(ref bytes);
            recent.Enqueue(new double[] { now, b });
            while (recent.Count > 10) recent.Dequeue();
            double[] first = recent.Peek();
            if (now > first[0]) Mbps = (b - first[1]) * 8 / (now - first[0]) / 1e6;
            if (warmAt < 0 && now >= Warmup) { warmAt = now; warmBytes = b; }
            Progress = Math.Min(1, now / Seconds);
            if (now >= Seconds || b >= cap) break;
        }
        phaseOver = true; AbortAll();
        foreach (Thread t in all) t.Join(2000);
        pinger.Join(2000);
        lock (loaded) { if (isDown) LoadDown = Median(loaded); else LoadUp = Median(loaded); }
        if (stop) return 0;
        if (b == 0) throw new IOException(Error.Length > 0 ? Error : "no data");
        // a very fast line can reach the data cap before the warm-up ends
        if (warmAt < 0 || now - warmAt < 0.5) return b * 8 / now / 1e6;
        return (b - warmBytes) * 8 / (now - warmAt) / 1e6;
    }

    void Track(HttpWebRequest r) { lock (open) open.Add(r); }
    void Untrack(HttpWebRequest r) { lock (open) open.Remove(r); }
    void AbortAll() {
        HttpWebRequest[] now;
        lock (open) now = open.ToArray();
        foreach (HttpWebRequest r in now) { try { r.Abort(); } catch { } }
    }
    void Add(int n) { Interlocked.Add(ref bytes, n); Interlocked.Add(ref total, n); }

    void Download() {
        byte[] buffer = new byte[65536];
        while (!phaseOver && !stop) {
            HttpWebRequest r = null;
            try {
                r = Request("/__down?bytes=25000000"); Track(r);
                using (WebResponse res = r.GetResponse())
                using (Stream s = res.GetResponseStream()) {
                    int n;
                    while (!phaseOver && !stop && (n = s.Read(buffer, 0, buffer.Length)) > 0) Add(n);
                    if (phaseOver || stop) r.Abort();
                }
            }
            catch (Exception e) { if (!phaseOver && !stop) { Error = e.Message; Thread.Sleep(300); } }
            finally { if (r != null) Untrack(r); }
        }
    }

    void Upload() {
        byte[] buffer = new byte[32768];
        new Random().NextBytes(buffer);
        while (!phaseOver && !stop) {
            HttpWebRequest r = null;
            try {
                r = Request("/__up"); Track(r);
                r.Method = "POST"; r.ContentType = "application/octet-stream";
                r.ContentLength = 128L * buffer.Length;
                r.AllowWriteStreamBuffering = false;
                using (Stream s = r.GetRequestStream()) {
                    for (int i = 0; i < 128 && !phaseOver && !stop; i++) { s.Write(buffer, 0, buffer.Length); Add(buffer.Length); }
                    if (phaseOver || stop) r.Abort();
                }
                if (!phaseOver && !stop) r.GetResponse().Close();
            }
            catch (Exception e) { if (!phaseOver && !stop) { Error = e.Message; Thread.Sleep(300); } }
            finally { if (r != null) Untrack(r); }
        }
    }
}
