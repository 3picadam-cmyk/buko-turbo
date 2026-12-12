// Internet speed test against public speed endpoints (Cloudflare first, others when it limits us). Runs on its own threads;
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
    public volatile bool Limited;            // every server refused: too many tests from this address

    // Servers in order of preference. A server that answers 429 is left alone until it says so.
    static readonly string[][] Downloads = {
        new string[] { "Cloudflare", "https://" + Host + "/__down?bytes=10000000" },
        new string[] { "OVH", "https://proof.ovh.net/files/1Gb.dat" },
        new string[] { "Hetzner", "https://fsn1-speed.hetzner.com/1GB.bin" },
        new string[] { "LibreSpeed Belgrade", "https://speedtest1.sox.rs/librespeed/garbage.php?ckSize=100" },
        new string[] { "LibreSpeed Prague", "https://librespeed.turris.cz/garbage.php?ckSize=100" }
    };
    static readonly string[][] Uploads = {
        new string[] { "Cloudflare", "https://" + Host + "/__up" },
        new string[] { "LibreSpeed Belgrade", "https://speedtest1.sox.rs/librespeed/empty.php" },
        new string[] { "LibreSpeed Prague", "https://librespeed.turris.cz/empty.php" }
    };
    static readonly Dictionary<string, DateTime> blocked = new Dictionary<string, DateTime>();
    string location = "";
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
            try { Trace(); } catch (WebException) { }   // only the location label
            Latency();
            if (!stop) { Phase = "down"; Down = Measure(Download, 8, 1500000000L, true); }
            if (!stop) { Phase = "up"; Up = Measure(Upload, 4, 600000000L, false); }
            Mbps = 0;
            Phase = stop ? "stopped" : "done";
        }
        catch (Exception e) { Error = e.Message; Phase = stop ? "stopped" : "error"; }
    }

    HttpWebRequest Request(string url) {
        HttpWebRequest r = (HttpWebRequest)WebRequest.Create(url);
        r.UserAgent = "BukoTurbo";
        r.Timeout = 10000; r.ReadWriteTimeout = 10000;
        r.ServicePoint.ConnectionLimit = 16;
        r.ServicePoint.Expect100Continue = false;
        return r;
    }

    // Which Cloudflare location answers. The public IP in the reply is not kept.
    void Trace() {
        using (WebResponse res = Request("https://" + Host + "/cdn-cgi/trace").GetResponse())
        using (StreamReader sr = new StreamReader(res.GetResponseStream())) {
            foreach (string line in sr.ReadToEnd().Split('\n')) {
                if (line.StartsWith("colo=")) location = line.Substring(5).Trim();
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

    // Cloudflare while it answers. Otherwise the threads are spread over the other servers, so one
    // that hangs cannot stall the whole test. Null when every server refused.
    string[] Pick(string[][] list, int thread) {
        List<string[]> free = new List<string[]>();
        lock (blocked) {
            foreach (string[] s in list) {
                DateTime until;
                if (!blocked.TryGetValue(s[1], out until) || until < DateTime.UtcNow) free.Add(s);
            }
        }
        if (free.Count == 0) { Limited = true; return null; }
        return free[0] == list[0] ? free[0] : free[thread % free.Count];
    }
    void Using(string name) { Server = name == "Cloudflare" ? (name + " " + location).Trim() : name; }
    void Refused(string url, Exception e) {
        Error = e.Message;
        WebException w = e as WebException;
        HttpWebResponse res = w == null ? null : w.Response as HttpWebResponse;
        int wait = 60;   // any other failure: try the next server for a minute
        if (res != null && (int)res.StatusCode == 429 && !int.TryParse(res.Headers["Retry-After"], out wait)) wait = 600;
        lock (blocked) blocked[url] = DateTime.UtcNow.AddSeconds(wait);
    }

    double Measure(Action<int> worker, int threads, long cap, bool isDown) {
        Interlocked.Exchange(ref bytes, 0);
        Progress = 0; Mbps = 0; phaseOver = false; Error = ""; Limited = false;
        List<Thread> all = new List<Thread>();
        for (int i = 0; i < threads; i++) { int number = i; Thread t = new Thread(delegate() { worker(number); }); t.IsBackground = true; t.Start(); all.Add(t); }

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

    void Download(int thread) {
        byte[] buffer = new byte[65536];
        while (!phaseOver && !stop) {
            string[] server = Pick(Downloads, thread);
            if (server == null) { Thread.Sleep(300); continue; }
            HttpWebRequest r = null;
            try {
                r = Request(server[1]); r.Timeout = 4000; Track(r);
                using (WebResponse res = r.GetResponse())
                using (Stream s = res.GetResponseStream()) {
                    int n;
                    while (!phaseOver && !stop && (n = s.Read(buffer, 0, buffer.Length)) > 0) { Add(n); Using(server[0]); }
                    if (phaseOver || stop) r.Abort();
                }
            }
            catch (Exception e) { if (!phaseOver && !stop) { Refused(server[1], e); Thread.Sleep(100); } }
            finally { if (r != null) Untrack(r); }
        }
    }

    void Upload(int thread) {
        byte[] buffer = new byte[32768];
        new Random().NextBytes(buffer);
        while (!phaseOver && !stop) {
            string[] server = Pick(Uploads, thread);
            if (server == null) { Thread.Sleep(300); continue; }
            HttpWebRequest r = null;
            try {
                r = Request(server[1]); Track(r);
                Using(server[0]); r.Method = "POST"; r.ContentType = "application/octet-stream";
                r.ContentLength = 64L * buffer.Length;
                r.AllowWriteStreamBuffering = false;
                using (Stream s = r.GetRequestStream()) {
                    for (int i = 0; i < 64 && !phaseOver && !stop; i++) { s.Write(buffer, 0, buffer.Length); Add(buffer.Length); }
                    if (phaseOver || stop) r.Abort();
                }
                if (!phaseOver && !stop) r.GetResponse().Close();
            }
            catch (Exception e) { if (!phaseOver && !stop) { Refused(server[1], e); Thread.Sleep(100); } }
            finally { if (r != null) Untrack(r); }
        }
    }
}
