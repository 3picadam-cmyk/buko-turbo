using System;
using System.Collections.Generic;
using System.Diagnostics;

// Runs Intel PresentMon (ETW, no injection) and turns its CSV stream into FPS numbers.
public static class BukoFps {
    const string Session = "BukoFps";
    static Process process; static string exe; static int pidColumn = -1, msColumn = -1;
    static string error;
    static readonly object gate = new object();
    static readonly Dictionary<int, Queue<KeyValuePair<long, double>>> frames = new Dictionary<int, Queue<KeyValuePair<long, double>>>();
    static readonly Stopwatch clock = Stopwatch.StartNew();

    static ProcessStartInfo Info(string args) {
        var i = new ProcessStartInfo(exe, args);
        i.UseShellExecute = false; i.CreateNoWindow = true;
        return i;
    }
    public static void Start(string presentMonPath) {
        exe = presentMonPath;
        var info = Info("--output_stdout --no_console_stats --v1_metrics --stop_existing_session --session_name " + Session);
        info.RedirectStandardOutput = true; info.RedirectStandardError = true;
        process = new Process(); process.StartInfo = info;
        process.OutputDataReceived += delegate(object s, DataReceivedEventArgs e) { Line(e.Data); };
        process.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e) {
            if (!string.IsNullOrEmpty(e.Data) && e.Data.StartsWith("error", StringComparison.OrdinalIgnoreCase)) error = e.Data;
        };
        process.Start(); process.BeginOutputReadLine(); process.BeginErrorReadLine();
    }
    static void Line(string line) {
        if (string.IsNullOrEmpty(line)) return;
        var parts = line.Split(',');
        if (msColumn < 0) {
            for (int i = 0; i < parts.Length; i++) {
                if (parts[i].Equals("ProcessID", StringComparison.OrdinalIgnoreCase)) pidColumn = i;
                if (parts[i].Equals("msBetweenPresents", StringComparison.OrdinalIgnoreCase)) msColumn = i;
            }
            return;
        }
        int pid; double ms;
        if (parts.Length <= Math.Max(pidColumn, msColumn) || !int.TryParse(parts[pidColumn], out pid) ||
            !double.TryParse(parts[msColumn], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out ms) || ms <= 0) return;
        lock (gate) {
            Queue<KeyValuePair<long, double>> q;
            if (!frames.TryGetValue(pid, out q)) frames[pid] = q = new Queue<KeyValuePair<long, double>>();
            q.Enqueue(new KeyValuePair<long, double>(clock.ElapsedMilliseconds, ms));
        }
    }
    public static string Error() {
        if (process != null && process.HasExited) return error ?? ("PresentMon exit " + process.ExitCode);
        return null;
    }
    // { fps over the last second, 1% low and frame time over the last five } or null
    public static double[] Read(int pid) {
        long now = clock.ElapsedMilliseconds;
        lock (gate) {
            foreach (var q in frames.Values) while (q.Count > 0 && now - q.Peek().Key > 5000) q.Dequeue();
            Queue<KeyValuePair<long, double>> list;
            if (!frames.TryGetValue(pid, out list) || list.Count < 2) return null;
            var all = new List<double>(); double sum = 0; int count = 0;
            foreach (var f in list) { all.Add(f.Value); if (now - f.Key <= 1500) { sum += f.Value; count++; } }
            if (count == 0) return null;
            all.Sort(); all.Reverse();
            int worst = Math.Max(1, all.Count / 100); double slow = 0;
            for (int i = 0; i < worst; i++) slow += all[i];
            double average = sum / count;
            return new double[] { 1000.0 / average, 1000.0 / (slow / worst), average };
        }
    }
    public static void Stop() {
        try { if (process != null && !process.HasExited) process.Kill(); } catch { }
        try { var p = Process.Start(Info("--terminate_existing_session --session_name " + Session)); p.WaitForExit(5000); } catch { }
    }
}
