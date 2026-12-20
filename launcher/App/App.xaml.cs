using System;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;

namespace Rmw
{
    public partial class App : Application
    {
        public static string Source = "", Lobby = "ws://127.0.0.1:28746";
        public static string Home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "RMW");
        // Where the game keeps its saves: user:// of the project.
        public static string Saves = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Cod Mash Up");
        public static bool JustUpdated;
        public static readonly string Exe = Assembly.GetExecutingAssembly().Location;
        public static readonly Version Version = Assembly.GetExecutingAssembly().GetName().Version is Version v ? new Version(v.Major, v.Minor, v.Build) : new Version(1, 0, 0);
        static Mutex one;

        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, string title);
        [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr w, int how);
        [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr w);

        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);
            DispatcherUnhandledException += (s, x) => { Log(x.Exception); x.Handled = MainWindow != null && MainWindow.IsLoaded; };
            // config.txt is built in: the GitHub address and the address of the matchmaking server.
            using (var r = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("config.txt")))
                for (string line; (line = r.ReadLine()) != null;)
                {
                    var p = line.Trim().Split(new[] { '=' }, 2);
                    if (p.Length == 2 && p[0] == "repo" && p[1] != "") Source = "https://github.com/" + p[1];
                    if (p.Length == 2 && p[0] == "lobby" && p[1] != "") Lobby = p[1];
                }
            JustUpdated = Array.IndexOf(e.Args, "--updated") >= 0;
#if SHOTS
            Shots.Start(e.Args);
#else
            one = new Mutex(true, "RMW-Launcher", out bool first);
            if (!first && !(JustUpdated && Wait()))
            {
                var w = FindWindow(null, "RMW Launcher");
                if (w != IntPtr.Zero) { ShowWindow(w, 9); SetForegroundWindow(w); }
                Shutdown();
                return;
            }
            try { if (File.Exists(Exe + ".old")) File.Delete(Exe + ".old"); } catch (Exception x) when (x is IOException || x is UnauthorizedAccessException) { }
            MainWindow = new MainWindow();
            MainWindow.Show();
#endif
        }

        static bool Wait() { try { return one.WaitOne(8000); } catch (AbandonedMutexException) { return true; } }
        public static void Release() { try { one?.ReleaseMutex(); } catch (ApplicationException) { } }

        public static void Log(Exception e)
        {
            try
            {
                string path = Path.Combine(Home, "launcher.log");
                if (File.Exists(path) && new FileInfo(path).Length > 200000) File.Delete(path);
                File.AppendAllText(path, DateTime.Now.ToString("s") + " " + e + "\r\n");
            }
            catch (Exception x) when (x is IOException || x is UnauthorizedAccessException) { }
        }
    }
}
