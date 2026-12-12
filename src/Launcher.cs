using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("BUKO Turbo")]
[assembly: AssemblyProduct("BUKO Turbo")]
[assembly: AssemblyVersion("2.0.4.0")]
[assembly: AssemblyDescription("Reversible game preparation tool for Windows")]
[assembly: AssemblyCopyright("MIT License")]

// Only starts app\BukoTurbo.ps1 next to it, without a console window.
static class Launcher {
    [STAThread]
    static void Main(string[] args) {
        string folder=AppDomain.CurrentDomain.BaseDirectory;
        string script=Path.Combine(folder,@"app\BukoTurbo.ps1");
        if(!File.Exists(script)) {
            MessageBox.Show("app\\BukoTurbo.ps1 not found.\nExtract the whole zip to a folder first.","BUKO Turbo");
            return;
        }
        var line=new StringBuilder("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \""+script+"\"");
        foreach(var a in args) line.Append(" \""+a+"\"");
        var info=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"),line.ToString());
        info.UseShellExecute=false; info.CreateNoWindow=true;
        try { Process.Start(info); }
        catch(Exception e) { MessageBox.Show("Could not start: "+e.Message,"BUKO Turbo"); }
    }
}
