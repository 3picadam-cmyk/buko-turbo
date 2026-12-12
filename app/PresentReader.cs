using System;
using System.Collections.Generic;
using System.Diagnostics;

// Runs Intel PresentMon (ETW, no injection) and turns its CSV stream into FPS numbers.
public static class BukoFps {
    const string Session = "BukoFps";
    static Process process; static string exe; static int pidColumn = -1, msColumn = -1, shownColumn = -1;
    // presented frame time and time between frames actually shown on screen
    struct Frame { public double Ms, Shown; }
    static string error;
    static readonly object gate = new object();
    static readonly Dictionary<int, Queue<KeyValuePair<long, Frame>>> frames = new Dictionary<int, Queue<KeyValuePair<long, Frame>>>();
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
                if (parts[i].Equals("msBetweenDisplayChange", StringComparison.OrdinalIgnoreCase)) shownColumn = i;
            }
            return;
        }
        int pid; double ms;
        if (parts.Length <= Math.Max(pidColumn, msColumn) || !int.TryParse(parts[pidColumn], out pid) ||
            !double.TryParse(parts[msColumn], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out ms) || ms <= 0) return;
        double shown = 0;
        if (shownColumn >= 0 && shownColumn < parts.Length)
            double.TryParse(parts[shownColumn], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out shown);
        lock (gate) {
            Queue<KeyValuePair<long, Frame>> q;
            if (!frames.TryGetValue(pid, out q)) frames[pid] = q = new Queue<KeyValuePair<long, Frame>>();
            q.Enqueue(new KeyValuePair<long, Frame>(clock.ElapsedMilliseconds, new Frame { Ms = ms, Shown = shown }));
        }
    }
    public static string Error() {
        if (process != null && process.HasExited) return error ?? ("PresentMon exit " + process.ExitCode);
        return null;
    }
    // { fps, 1% low, frame time, fps shown on screen (0 if unknown) } or null
    public static double[] Read(int pid) {
        long now = clock.ElapsedMilliseconds;
        lock (gate) {
            foreach (var q in frames.Values) while (q.Count > 0 && now - q.Peek().Key > 5000) q.Dequeue();
            Queue<KeyValuePair<long, Frame>> list;
            if (!frames.TryGetValue(pid, out list) || list.Count < 2) return null;
            var all = new List<double>(); double sum = 0; int count = 0;
            double shownSum = 0; int shownCount = 0;
            foreach (var f in list) {
                all.Add(f.Value.Ms);
                if (now - f.Key > 1500) continue;
                sum += f.Value.Ms; count++;
                if (f.Value.Shown > 0) { shownSum += f.Value.Shown; shownCount++; }
            }
            if (count == 0) return null;
            all.Sort(); all.Reverse();
            int worst = Math.Max(1, all.Count / 100); double slow = 0;
            for (int i = 0; i < worst; i++) slow += all[i];
            double average = sum / count;
            return new double[] { 1000.0 / average, 1000.0 / (slow / worst), average, shownCount > 0 ? 1000.0 * shownCount / shownSum : 0 };
        }
    }
    public static void Stop() {
        try { if (process != null && !process.HasExited) process.Kill(); } catch { }
        try { var p = Process.Start(Info("--terminate_existing_session --session_name " + Session)); p.WaitForExit(5000); } catch { }
    }
}
