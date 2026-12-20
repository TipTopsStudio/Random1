#if SHOTS
using System;
using System.IO;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace Rmw
{
    /// <summary>Not in the released launcher. Goes through the whole window against test servers and takes pictures.
    /// RMWLauncher.exe folder source lobby</summary>
    static class Shots
    {
        static string folder;
        static MainWindow w;

        public static async void Start(string[] a)
        {
            folder = a[0]; App.Source = a[1]; App.Lobby = a[2];
            App.Home = Path.Combine(folder, "home"); App.Saves = Path.Combine(folder, "saves");
            int code = 1;
            try { if (a.Length > 3) await Self(); else await Go(); File.WriteAllText(Path.Combine(folder, "result.txt"), "PASS LAUNCHER"); code = 0; }
            catch (Exception e) { try { Shot("failed"); } catch (Exception) { } File.WriteAllText(Path.Combine(folder, "result.txt"), "FAIL " + e); }
            Current_(code);
        }

        static void Current_(int code) => Application.Current.Shutdown(code);

        static T F<T>(string name) => (T)w.FindName(name);
        static void Click(string name) => F<Button>(name).RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
        static void Is(bool ok, string what) { if (!ok) throw new Exception("wrong: " + what + " | " + F<TextBlock>("StatusText").Text + " | " + F<TextBlock>("DetailText").Text + " | " + F<TextBlock>("FormError").Text + " | " + F<TextBlock>("ToastText").Text); }
        static async Task Until(Func<bool> ok, string what, int ms = 20000) { for (int i = 0; i < ms / 50 && !ok(); i++) await Task.Delay(50); Is(ok(), what); }

        static void Shot(string name)
        {
            var stage = (FrameworkElement)w.Content;
            var b = new RenderTargetBitmap((int)(stage.ActualWidth * 1.25), (int)(stage.ActualHeight * 1.25), 120, 120, PixelFormats.Pbgra32);
            b.Render(stage);
            var p = new PngBitmapEncoder(); p.Frames.Add(BitmapFrame.Create(b));
            using (var s = File.Create(Path.Combine(folder, name + ".png"))) p.Save(s);
        }

        static void Open()
        {
            w = new MainWindow { WindowStartupLocation = WindowStartupLocation.Manual, Left = -4000, Top = 100, ShowActivated = false, ShowInTaskbar = false };
            Application.Current.MainWindow = w;
            w.Show();
        }

        /// <summary>A newer launcher replaces this one, starts, and has the hash of the list.</summary>
        static async Task Self()
        {
            Application.Current.ShutdownMode = ShutdownMode.OnExplicitShutdown;
            Open();
            string ran = Path.Combine(Path.GetDirectoryName(App.Exe), "ran.txt");
            for (int i = 0; i < 300 && !File.Exists(ran); i++) await Task.Delay(50);
            if (!File.Exists(ran) || File.ReadAllText(ran) != "--updated" || !File.Exists(App.Exe + ".old") || File.Exists(App.Exe + ".new")) throw new Exception("the new launcher did not start");
        }

        static async Task Go()
        {
            Application.Current.ShutdownMode = ShutdownMode.OnExplicitShutdown;
            Save.Put(Path.Combine(App.Saves, "weapon_progress.cfg"), "[player]\n\nxp=96000\nprestige=1\n");
            Save.Put(Path.Combine(App.Saves, "find_game_stats.cfg"), "[career]\n\nkills=1342\ndeaths=987\nms=5\nmatches=80\nwins=46\n");
            Open();
            await Until(() => F<TextBlock>("ServerText").Text.Contains("ONLINE"), "server"); await Task.Delay(900);
            Shot("1_signin");
            F<TextBox>("NameBox").Text = "Mason"; F<PasswordBox>("PassBox").Password = "not this one";
            Click("Submit"); await Until(() => F<TextBlock>("FormError").Text.Contains("Wrong"), "wrong password"); await Task.Delay(500); Shot("2_wrong");
            Click("TabUp"); await Task.Delay(400); Is(F<TextBlock>("FormError").Text == "", "error is gone");
            F<PasswordBox>("PassBox").Password = "long enough 1"; F<PasswordBox>("AgainBox").Password = "long enough 2";
            Click("Submit"); Is(F<TextBlock>("FormError").Text.Contains("different"), "different passwords");
            F<PasswordBox>("AgainBox").Password = "long enough 1"; await Task.Delay(400); Shot("3_create");
            Click("Submit"); await Until(() => F<TextBlock>("NewCode").Text.Length == 19, "code"); await Task.Delay(400); Shot("4_code");
            string code = F<TextBlock>("NewCode").Text;
            Click("Submit"); await Until(() => F<Button>("Go").Content as string == "INSTALL", "install"); await Until(() => F<TextBlock>("SyncText").Text.Contains("saved"), "synced"); await Task.Delay(900);
            Is(F<TextBlock>("LevelText").Text == "21" && F<TextBlock>("KillsText").Text == "1,342", "numbers " + F<TextBlock>("LevelText").Text); Shot("5_install");
            Click("Go"); await Until(() => F<TextBlock>("DetailText").Text.Contains("left"), "downloading"); await Task.Delay(900); Shot("6_download");
            Is(!F<Button>("Go").IsEnabled, "no second click");
            await Until(() => F<Button>("Go").Content as string == "PLAY", "installed", 40000); await Task.Delay(500); Shot("7_play");
            Click("Gear"); await Task.Delay(500); Shot("8_settings"); Click("RepairButton");
            await Until(() => F<TextBlock>("ToastText").Text.Contains("in order") && F<Button>("Go").Content as string == "PLAY", "repair");
            // The game runs, ends, and what it wrote is saved.
            Save.Put(Path.Combine(App.Saves, "find_game_stats.cfg"), "[career]\n\nkills=1350\ndeaths=987\nms=5\nmatches=81\nwins=47\n");
            Click("Go"); await Until(() => F<Button>("Go").Content as string == "PLAYING", "playing"); Is(!F<Button>("Go").IsEnabled, "one game at a time"); Shot("9_playing");
            await Until(() => F<Button>("Go").Content as string == "PLAY" && F<TextBlock>("KillsText").Text == "1,350", "back from the game", 30000);
            // A new release.
            File.WriteAllText(Path.Combine(folder, "release-now"), "v1.0.1");
            w.Close(); Open(); await Until(() => F<Button>("Go").Content as string == "UPDATE", "update offered, still signed in"); await Task.Delay(900); Shot("10_update");
            Click("Go"); await Until(() => F<Button>("Go").Content as string == "PLAY", "updated"); await Until(() => F<TextBlock>("DetailText").Text.Contains("1.0.1"), "new version");
            // Another computer of the same player went on meanwhile.
            string other = Path.Combine(folder, "other");
            var elsewhere = new Session(Path.Combine(other, "home"), new AccountServer(App.Lobby), new Save(Path.Combine(other, "saves")));
            await elsewhere.Login("mason", "long enough 1"); await elsewhere.Sync();
            Save.Put(Path.Combine(other, "saves", "weapon_progress.cfg"), "[player]\n\nxp=200000\nprestige=1\n"); await elsewhere.Sync();
            Save.Put(Path.Combine(App.Saves, "find_game_stats.cfg"), "[career]\n\nkills=1400\ndeaths=987\nms=5\nmatches=82\nwins=48\n");
            w.Run(w.SyncSave()); await Until(() => F<Border>("ChoiceBox").IsVisible, "question"); await Task.Delay(500); Shot("11_choice");
            Click("KeepAccount"); await Until(() => F<TextBlock>("LevelText").Text != "21", "the account's progress"); 
            Click("Gear"); await Task.Delay(300); Click("SignOutButton"); await Until(() => F<Grid>("Auth").IsVisible, "signed out");
            Click("Other"); await Task.Delay(700); Shot("12_forgot");
            F<TextBox>("NameBox").Text = "Mason"; F<TextBox>("CodeBox").Text = code; F<PasswordBox>("PassBox").Password = F<PasswordBox>("AgainBox").Password = "another one";
            Click("Submit"); await Until(() => F<StackPanel>("CodeView").IsVisible && F<TextBlock>("NewCode").Text != code, "new password"); Click("Submit");
            await Until(() => F<TextBlock>("SyncText").Text.Contains("saved"), "signed in again");
            // Everything is offline: the game can still be played.
            App.Lobby = "ws://127.0.0.1:1"; App.Source = "http://127.0.0.1:1/o/r"; w.Close(); Open();
            await Until(() => F<TextBlock>("SyncText").Text.Contains("offline") && F<Button>("Go").Content as string == "PLAY", "offline"); await Task.Delay(700); Shot("13_offline");
            w.Close();
        }
    }
}
#endif
