using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace Rmw
{
    public partial class MainWindow : Window
    {
        enum Go_ { Wait, Install, Update, Play, Playing, Retry }
        enum Page { SignIn, SignUp, Forgot, Code }

        internal Updater Files;
        internal Session Who;
        internal UpdateInfo News_;
        internal Func<DateTime> Now = () => DateTime.UtcNow;
        Go_ next = Go_.Wait;
        Page page = Page.SignIn;
        bool working, guest, checkFailed, syncing;
        DateTime lastCheck;
        CancellationTokenSource stop = new CancellationTokenSource();
        Process game;
        DispatcherTimer pulse;
        TaskCompletionSource<bool> answered;
        Task syncTask = Task.CompletedTask;

        public MainWindow()
        {
            InitializeComponent();
            Directory.CreateDirectory(App.Home);
            Who = new Session(App.Home, new AccountServer(App.Lobby), new Save(App.Saves));
            UseFolder(GameFolder());
            Loaded += (s, e) => Begin();
            SourceInitialized += (s, e) => { int round = 2; DwmSetWindowAttribute(new WindowInteropHelper(this).Handle, 33, ref round, 4); };
            StateChanged += (s, e) => Moving(WindowState != WindowState.Minimized);
            Activated += (s, e) => { if (!working && Now() - lastCheck > TimeSpan.FromMinutes(3)) Run(CheckUpdates()); };
            Closed += (s, e) => { stop.Cancel(); Sparks.Run(false); };
        }

        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr window, int what, ref int value, int size);

        // ---- Start

        void Begin()
        {
            Moving(true);
            Fade(Mark, 0, 1, 500, -18);
            if (Who.SignedIn) ShowHome(); else ShowAuth(Page.SignIn);
            Fill.SizeChanged += (s, e) => { };
            pulse = new DispatcherTimer { Interval = TimeSpan.FromSeconds(30) };
            pulse.Tick += (s, e) => { Run(AskServer()); if (!working && Now() - lastCheck > TimeSpan.FromMinutes(10)) Run(CheckUpdates()); };
            pulse.Start();
            Attach();
            Run(CheckUpdates());
            Run(AskServer());
            if (Who.SignedIn) Run(SyncSave());
        }

        /// <summary>Nothing may end the launcher: what goes wrong is told.</summary>
        internal async void Run(Task task)
        {
            try { await task; }
            catch (OperationCanceledException) { }
            catch (Exception e) { App.Log(e); Say(Plain(e)); }
        }

        static string Plain(Exception e)
        {
            if (e is AccountException || e is InvalidDataException) return e.Message;
            if (e is HttpRequestException || e is TaskCanceledException) return "Could not reach the update server. Check your internet and try again.";
            if (e is UnauthorizedAccessException) return "Windows does not let the launcher write to the game folder. Pick another one in the settings.";
            return e.Message;
        }

        void Moving(bool on)
        {
            Sparks.Run(on);
            foreach (var (target, what, from, to, seconds) in new (Animatable, DependencyProperty, double, double, double)[] {
                (BackScale, ScaleTransform.ScaleXProperty, 1.06, 1.15, 38), (BackScale, ScaleTransform.ScaleYProperty, 1.06, 1.15, 38),
                (BackMove, TranslateTransform.XProperty, -14, 22, 53), (BackMove, TranslateTransform.YProperty, 8, -12, 47) })
                target.BeginAnimation(what, on ? new DoubleAnimation(from, to, TimeSpan.FromSeconds(seconds)) { AutoReverse = true, RepeatBehavior = RepeatBehavior.Forever, EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } } : null);
        }

        static void Fade(FrameworkElement what, double from, double to, int ms, double slide = 0, int wait = 0)
        {
            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            what.BeginAnimation(OpacityProperty, new DoubleAnimation(from, to, TimeSpan.FromMilliseconds(ms)) { BeginTime = TimeSpan.FromMilliseconds(wait), EasingFunction = ease, FillBehavior = FillBehavior.HoldEnd });
            if (wait > 0) what.Opacity = from;
            if (slide == 0) return;
            var move = new TranslateTransform();
            what.RenderTransform = move;
            move.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(slide, 0, TimeSpan.FromMilliseconds(ms)) { BeginTime = TimeSpan.FromMilliseconds(wait), EasingFunction = ease });
        }

        int toasts;
        async void Say(string text)
        {
            int mine = ++toasts;
            ToastText.Text = text;
            Toast.BeginAnimation(OpacityProperty, new DoubleAnimation(1, TimeSpan.FromMilliseconds(180)));
            ToastMove.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(0, TimeSpan.FromMilliseconds(260)) { EasingFunction = new CubicEase() });
            await Task.Delay(2500 + text.Length * 45);
            if (mine != toasts) return;
            Toast.BeginAnimation(OpacityProperty, new DoubleAnimation(0, TimeSpan.FromMilliseconds(350)));
            ToastMove.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(-16, TimeSpan.FromMilliseconds(350)));
        }

        // ---- The game's files

        static string FolderFile => Path.Combine(App.Home, "folder.txt");

        static string GameFolder()
        {
            try { if (File.Exists(FolderFile) && Path.IsPathRooted(File.ReadAllText(FolderFile).Trim())) return File.ReadAllText(FolderFile).Trim(); } catch (Exception e) when (e is IOException || e is ArgumentException) { }
            return Path.Combine(App.Home, "game");
        }

        void UseFolder(string folder)
        {
            Files = new Updater(App.Source, folder);
            // Somebody who had the game from the zip and puts the launcher beside it downloads next to nothing.
            string beside = Path.GetDirectoryName(App.Exe);
            if (!string.Equals(beside, folder, StringComparison.OrdinalIgnoreCase)) Files.Extra.AddRange(new[] { "CodMashUp.exe", "RMW.exe" }.Select(n => Path.Combine(beside, n)));
        }

        async Task CheckUpdates()
        {
            if (working) return;
            lastCheck = Now();
            string version = await Task.Run(() => Files.InstalledVersion());
            if (News_ == null && next == Go_.Wait) { StatusText.Text = "CHECKING FOR UPDATES"; DetailText.Text = " "; }
            checkFailed = false;
            if (App.Source == "") checkFailed = true;
            else
                try { News_ = await Files.Check(stop.Token); }
                catch (Exception e) when (!(e is OperationCanceledException && stop.IsCancellationRequested)) { App.Log(e); checkFailed = true; }
            if (working) return;
            if (!checkFailed && await NewLauncher()) return;
            ShowNews();
            Decide(version);
        }

        void ShowNews()
        {
            bool any = News_ != null && News_.Notes.Count > 0;
            if (any && Notes.ItemsSource == null) Fade(News, 0, 1, 450, 14);
            News.Visibility = any ? Visibility.Visible : Visibility.Collapsed;
            if (!any) return;
            Notes.ItemsSource = News_.Notes;
            NewsDate.Text = "VERSION " + News_.Version;
        }

        void Decide(string version)
        {
            if (game != null) { Set(Go_.Playing, "GAME RUNNING", "Your progress is saved to your account when you quit."); return; }
            PercentText.Text = "";
            bool old = News_ != null && News_.Version != version;
            if (!Files.HasGame)
                if (checkFailed || News_ == null) Set(Go_.Retry, "CAN'T REACH THE UPDATE SERVER", App.Source == "" ? "This launcher was built without a GitHub address." : "Check your internet connection and try again.");
                else Set(Go_.Install, "READY TO INSTALL", "Version " + News_.Version + "  ·  goes to " + Files.Folder);
            else if (checkFailed) Set(Go_.Play, "READY TO PLAY", "Could not check for updates.");
            else if (old) Set(Go_.Update, "UPDATE AVAILABLE", version == "" ? "Version " + News_.Version : "Version " + version + "  →  " + News_.Version);
            else Set(Go_.Play, "READY TO PLAY", "Version " + version + "  ·  up to date");
            Bar_(next == Go_.Play ? 1 : 0);
        }

        void Set(Go_ what, string status, string detail)
        {
            next = what;
            StatusText.Text = status; DetailText.Text = detail;
            Go.Content = what == Go_.Wait ? "PLEASE WAIT" : what == Go_.Retry ? "TRY AGAIN" : what.ToString().ToUpperInvariant();
            Go.IsEnabled = what != Go_.Wait && what != Go_.Playing;
        }

        void Bar_(double part)
        {
            double w = Track.ActualWidth * Math.Max(0, Math.Min(1, part));
            Fill.BeginAnimation(WidthProperty, new DoubleAnimation(w, TimeSpan.FromMilliseconds(w < Fill.ActualWidth ? 0 : 220)));
        }

        void Shine(bool on)
        {
            SheenMove.BeginAnimation(TranslateTransform.XProperty, on ? new DoubleAnimation(-140, 760, TimeSpan.FromSeconds(1.7)) { RepeatBehavior = RepeatBehavior.Forever } : null);
        }

        void Act(object sender, RoutedEventArgs e)
        {
            if (working) return;
            if (next == Go_.Install || next == Go_.Update) Run(UpdateGame(false));
            else if (next == Go_.Play) Run(Play());
            else if (next == Go_.Retry) { Set(Go_.Wait, "CHECKING FOR UPDATES", " "); Run(CheckUpdates()); }
        }

        internal async Task UpdateGame(bool repair)
        {
            working = true;
            Set(Go_.Wait, "PREPARING", "Looking at what is already here");
            Go.Content = repair ? "REPAIRING" : Files.HasGame ? "UPDATING" : "INSTALLING";
            Shine(true);
            try
            {
                var latest = new Progress();
                bool drawn = true;
                await Task.Run(() => Files.Update(News_, p =>
                {
                    latest = p;
                    if (!drawn) return;
                    drawn = false;
                    Dispatcher.BeginInvoke(new Action(() => { drawn = true; Show(latest); }), DispatcherPriority.Background);
                }, stop.Token, repair));
                Say(repair ? "The game's files are in order." : "RMW " + News_.Version + " is ready.");
                System.Media.SystemSounds.Asterisk.Play();
            }
            finally
            {
                working = false;
                Shine(false);
                if (!stop.IsCancellationRequested) Decide(await Task.Run(() => Files.InstalledVersion()));
            }
        }

        internal void Show(Progress p)
        {
            if (!working) return;
            StatusText.Text = p.Stage == "DOWNLOADING" ? "DOWNLOADING" : p.Stage == "FINISHING" ? "FINISHING" : "CHECKING FILES";
            PercentText.Text = p.Stage == "FINISHING" ? "" : Math.Floor(p.Part * 100).ToString(CultureInfo.InvariantCulture) + "%";
            Bar_(p.Part);
            DetailText.Text = p.Stage != "DOWNLOADING" ? "Only what changed is downloaded" :
                Size_(p.Got) + " of " + Size_(p.Total) + (p.Speed > 1000 ? "  ·  " + Size_((long)p.Speed) + "/s  ·  " + TimeLeft((p.Total - p.Got) / p.Speed) : "");
        }

        static string Size_(long b) => b >= 1000000000 ? (b / 1e9).ToString("0.00", CultureInfo.InvariantCulture) + " GB" : b >= 1000000 ? (b / 1e6).ToString(b >= 100000000 ? "0" : "0.0", CultureInfo.InvariantCulture) + " MB" : (b / 1000).ToString(CultureInfo.InvariantCulture) + " KB";
        static string TimeLeft(double s) => s < 60 ? Math.Max(1, (int)s) + " sec left" : s < 3600 ? (int)(s / 60) + " min left" : (s / 3600).ToString("0.0", CultureInfo.InvariantCulture) + " hours left";

        /// <summary>The launcher replaces itself first. Windows allows renaming a program that runs.</summary>
        async Task<bool> NewLauncher()
        {
            if (News_.LauncherHash.Length != 64 || !Version.TryParse(News_.LauncherVersion, out var fresh) || fresh <= App.Version || App.JustUpdated || game != null) return false;
            working = true;
            Set(Go_.Wait, "UPDATING THE LAUNCHER", "It restarts by itself");
            Shine(true);
            try
            {
                string exe = App.Exe;
                await Files.FetchLauncher(News_, exe + ".new", stop.Token);
                if (File.Exists(exe + ".old")) File.Delete(exe + ".old");
                File.Move(exe, exe + ".old");
                try { File.Move(exe + ".new", exe); } catch { File.Move(exe + ".old", exe); throw; }
                App.Release();
                Process.Start(new ProcessStartInfo(exe, "--updated") { UseShellExecute = false });
                Close();
                return true;
            }
            catch (Exception e) when (!stop.IsCancellationRequested) { App.Log(e); Say("The launcher could not update itself: " + Plain(e)); return false; }
            finally { working = false; Shine(false); }
        }

        // ---- Playing

        async Task Play()
        {
            working = true;
            Set(Go_.Wait, "STARTING", "Getting your progress");
            try
            {
                if (Who.SignedIn) await SyncSave();
                if (!guest && !Who.SignedIn) return; // signed out in between
                game = Process.Start(new ProcessStartInfo(Files.Exe) { WorkingDirectory = Files.Folder, UseShellExecute = false });
                Decide("");
                Watch();
                await Task.Delay(1500);
                if (game != null) WindowState = WindowState.Minimized;
            }
            finally { working = false; if (Home.Visibility == Visibility.Visible) Decide(await Task.Run(() => Files.InstalledVersion())); }
        }

        void Watch()
        {
            var mine = game;
            mine.EnableRaisingEvents = true;
            mine.Exited += (s, e) => Dispatcher.BeginInvoke(new Action(() => { if (game == mine) { game = null; Run(Returned()); } }));
            if (mine.HasExited && game == mine) { game = null; Run(Returned()); }
        }

        async Task Returned()
        {
            if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
            Activate();
            if (!working) Decide(await Task.Run(() => Files.InstalledVersion()));
            if (Who.SignedIn) await SyncSave();
            await CheckUpdates();
        }

        /// <summary>The game was started before the launcher.</summary>
        void Attach()
        {
            foreach (var p in Process.GetProcessesByName("RMW"))
                try { if (game == null && string.Equals(p.MainModule.FileName, Files.Exe, StringComparison.OrdinalIgnoreCase)) { game = p; Watch(); } } catch (Exception e) when (e is InvalidOperationException || e is System.ComponentModel.Win32Exception) { }
        }

        // ---- The account

        async Task AskServer()
        {
            try { await Who.Server.Ask(new Dictionary<string, object> { ["op"] = "hello" }); } catch (AccountException) { }
            ShowServer();
        }

        internal void ShowServer()
        {
            int n = Who.Server.Online;
            Dot.Fill = new SolidColorBrush(n >= 0 ? Color.FromRgb(0x78, 0xD6, 0x7B) : Color.FromRgb(0xE8, 0x6A, 0x55));
            ServerText.Text = n < 0 ? "SERVER OFFLINE" : n == 1 ? "1 PLAYER ONLINE" : n + " PLAYERS ONLINE";
            Guest.Visibility = n < 0 && page != Page.Code ? Visibility.Visible : Visibility.Collapsed;
        }

        /// <summary>One at a time, whoever asks.</summary>
        internal Task SyncSave()
        {
            if (syncing) return syncTask;
            return syncTask = SyncNow();
        }

        async Task SyncNow()
        {
            if (game != null) return; // the game is writing its files
            syncing = true;
            SyncText.Text = "Syncing your progress…";
            try
            {
                var r = await Who.Sync();
                if (r == SyncResult.Conflict)
                {
                    answered = new TaskCompletionSource<bool>();
                    KeepHere.Content = Summary("THIS PC", Save.Read(Who.Save.Read()));
                    KeepAccount.Content = Summary("YOUR ACCOUNT", Save.Read(Who.Theirs));
                    Open(ChoiceBox);
                    bool here = await answered.Task;
                    await Who.Resolve(here);
                }
                SyncText.Text = "Your progress is saved to your account.";
            }
            catch (AccountException e) when (e.Code == "session") { Who.Forget(); ShowAuth(Page.SignIn); Error(e.Message); }
            catch (AccountException) { SyncText.Text = "The account server is offline. You can play, and your progress syncs later."; }
            finally { syncing = false; ShowCareer(); ShowServer(); }
        }

        static UIElement Summary(string title, Career c)
        {
            var all = new StackPanel();
            TextBlock Line(string text, double size, string color, string font, double top) { var t = new TextBlock { Text = text, FontSize = size, Foreground = (Brush)new BrushConverter().ConvertFromString(color), FontFamily = (FontFamily)Application.Current.Resources[font], Margin = new Thickness(0, top, 0, 0) }; all.Children.Add(t); return t; }
            Line(title, 14, "#FFC361", "Semi", 0);
            Line("LEVEL " + c.Level, 36, "#FFFFFF", "Head", 4);
            Line((c.Prestige > 0 ? "Prestige " + c.Prestige + "  ·  " : "") + c.Kills.ToString("N0", CultureInfo.InvariantCulture) + " kills  ·  " + c.Wins + " wins", 14, "#C9C8C1", "Body", 2);
            Line("KEEP THIS ONE", 14, "#F1F0EA", "Semi", 18);
            return all;
        }

        void KeepThisPc(object s, RoutedEventArgs e) { CloseNow(); answered?.TrySetResult(true); }
        void KeepTheAccount(object s, RoutedEventArgs e) { CloseNow(); answered?.TrySetResult(false); }

        internal void ShowCareer()
        {
            var c = Save.Read(Who.Save.Read());
            Hello.Text = Who.SignedIn ? "Welcome back, " + Who.Name : "Playing without an account";
            if (!Who.SignedIn) SyncText.Text = "Your progress stays on this PC until you sign in.";
            LevelText.Text = c.Level.ToString(CultureInfo.InvariantCulture);
            LevelLabel.Text = c.Prestige > 0 ? "LEVEL  ·  P" + c.Prestige : "LEVEL";
            KillsText.Text = c.Kills.ToString("N0", CultureInfo.InvariantCulture); RatioText.Text = c.Ratio; WinsText.Text = c.Wins.ToString(CultureInfo.InvariantCulture);
        }

        internal void ShowHome()
        {
            Auth.Visibility = Visibility.Collapsed; Home.Visibility = Visibility.Visible;
            ShowCareer();
            Fade(HomeLeft, 0, 1, 420, 16, 60); Fade(Bar, 0, 1, 420, 20, 140); Fade(News, 0, 1, 420, 14, 100);
            Dispatcher.BeginInvoke(new Action(() => { if (!working && next != Go_.Wait) Bar_(next == Go_.Play ? 1 : 0); Go.Focus(); }), DispatcherPriority.Loaded);
        }

        void ShowAuth(Page which)
        {
            bool first = Auth.Visibility != Visibility.Visible;
            Home.Visibility = Visibility.Collapsed; Auth.Visibility = Visibility.Visible;
            if (first) Fade(Card, 0, 1, 450, 22, 80);
            PassBox.Clear(); AgainBox.Clear(); CodeBox.Clear();
            Turn(which);
        }

        internal void Turn(Page_ which) => Turn((Page)which);
        internal enum Page_ { SignIn, SignUp, Forgot, Code }

        void Turn(Page which)
        {
            page = which;
            Visibility On(bool x) => x ? Visibility.Visible : Visibility.Collapsed;
            Tabs.Visibility = On(which == Page.SignIn || which == Page.SignUp);
            TabIn.Tag = which == Page.SignIn ? "on" : null; TabUp.Tag = which == Page.SignUp ? "on" : null;
            TabMove.BeginAnimation(TranslateTransform.XProperty, new DoubleAnimation(which == Page.SignUp ? 168 : 0, TimeSpan.FromMilliseconds(220)) { EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut } });
            CardTitle.Visibility = CardText.Visibility = On(which == Page.Forgot || which == Page.Code);
            CardTitle.Text = which == Page.Code ? "YOUR RECOVERY CODE" : "SET A NEW PASSWORD";
            CardText.Text = which == Page.Code ? "Write this down or copy it somewhere safe. If you forget your password, it is the only way back into your account." : "Use the recovery code you got when you created your account.";
            Form.Visibility = On(which != Page.Code); CodeView.Visibility = On(which == Page.Code);
            CodeRow.Visibility = On(which == Page.Forgot); AgainRow.Visibility = On(which == Page.SignUp || which == Page.Forgot);
            PassLabel.Text = which == Page.Forgot ? "NEW PASSWORD" : "PASSWORD";
            Submit.Content = which == Page.SignIn ? "SIGN IN" : which == Page.SignUp ? "CREATE ACCOUNT" : which == Page.Forgot ? "SET PASSWORD" : "I SAVED IT";
            Other.Visibility = On(which == Page.SignIn || which == Page.Forgot);
            Other.Content = which == Page.SignIn ? "Forgot your password?" : "Back to sign in";
            FormError.Text = "";
            ShowServer();
            Dispatcher.BeginInvoke(new Action(() => { if (which == Page.Code) Submit.Focus(); else if (NameBox.Text == "") NameBox.Focus(); else if (which == Page.Forgot) CodeBox.Focus(); else PassBox.Focus(); }), DispatcherPriority.Input);
        }

        void ShowSignIn(object s, RoutedEventArgs e) { if (!busy) Turn(Page.SignIn); }
        void ShowSignUp(object s, RoutedEventArgs e) { if (!busy) Turn(Page.SignUp); }
        void OtherClick(object s, RoutedEventArgs e) { if (!busy) Turn(page == Page.SignIn ? Page.Forgot : Page.SignIn); }
        void FormKey(object s, KeyEventArgs e) { if (e.Key == Key.Enter) Send(s, e); }
        void PlayAsGuest(object s, RoutedEventArgs e) { guest = true; ShowHome(); Run(CheckUpdates()); }

        void Error(string text)
        {
            FormError.Text = text;
            var shake = new DoubleAnimationUsingKeyFrames { Duration = TimeSpan.FromMilliseconds(320) };
            foreach (var x in new double[] { 0, -7, 6, -4, 2, 0 }) shake.KeyFrames.Add(new EasingDoubleKeyFrame(x));
            ErrorMove.BeginAnimation(TranslateTransform.XProperty, shake);
        }

        bool busy;
        void Send(object s, RoutedEventArgs e) { if (!busy) Run(SendForm()); }

        internal async Task SendForm()
        {
            if (page == Page.Code) { PassBox.Clear(); AgainBox.Clear(); NewCode.Text = ""; ShowHome(); await SyncSave(); return; }
            string name = NameBox.Text.Trim(), pass = PassBox.Password;
            string wrong = AccountServer.NameProblem(name) ?? (page == Page.Forgot && CodeBox.Text.Trim() == "" ? "Enter your recovery code." : null)
                ?? (page == Page.SignIn ? pass == "" ? "Enter your password." : null : AccountServer.PasswordProblem(pass) ?? (pass != AgainBox.Password ? "The two passwords are different." : null));
            if (wrong != null) { Error(wrong); return; }
            busy = true;
            var label = Submit.Content;
            Submit.Content = "ONE MOMENT…"; Submit.IsEnabled = Form.IsEnabled = false; FormError.Text = "";
            try
            {
                string code = null;
                if (page == Page.SignIn) await Who.Login(name, pass);
                else if (page == Page.SignUp) code = await Who.Register(name, pass);
                else code = await Who.Reset(name, CodeBox.Text, pass);
                guest = false;
                PassBox.Clear(); AgainBox.Clear(); CodeBox.Clear();
                if (code != null) { NewCode.Text = code; Turn(Page.Code); }
                else { ShowHome(); busy = false; await SyncSave(); }
            }
            catch (AccountException e) { Submit.Content = label; Error(e.Message); ShowServer(); }
            finally { busy = false; Submit.IsEnabled = Form.IsEnabled = true; if ((string)Submit.Content == "ONE MOMENT…") Submit.Content = label; }
        }

        async void CopyTheCode(object s, RoutedEventArgs e)
        {
            try { Clipboard.SetText(NewCode.Text); CopyCode.Content = "COPIED"; } catch (COMException) { CopyCode.Content = "COULD NOT COPY"; }
            await Task.Delay(1600);
            CopyCode.Content = "COPY CODE";
        }

        void SignOut(object s, RoutedEventArgs e) => Run(SignOutNow());

        async Task SignOutNow()
        {
            if (working || syncing || game != null) { Say("Wait until the game is closed and everything is saved."); return; }
            CloseNow();
            if (Who.SignedIn) { await SyncSave(); if (Who.SignedIn) await Who.Logout(); }
            guest = false;
            NameBox.Clear();
            ShowAuth(Page.SignIn);
        }

        // ---- Settings

        void Open(Border box)
        {
            SettingsBox.Visibility = box == SettingsBox ? Visibility.Visible : Visibility.Collapsed;
            ChoiceBox.Visibility = box == ChoiceBox ? Visibility.Visible : Visibility.Collapsed;
            Cover.Visibility = Visibility.Visible;
            Fade(Cover, 0, 1, 180); Fade(box, 0, 1, 240, 14);
        }

        internal void OpenSettings(object s, RoutedEventArgs e)
        {
            if (Cover.Visibility == Visibility.Visible) { CloseCover(s, e); return; }
            bool idle = !working && game == null;
            FolderText.Text = Files.Folder;
            Versions.Text = "LAUNCHER " + App.Version;
            OpenFolder.IsEnabled = Directory.Exists(Files.Folder);
            ChangeFolder.IsEnabled = idle && !Files.HasGame; ChangeFolder.Visibility = Files.HasGame ? Visibility.Collapsed : Visibility.Visible;
            RepairButton.IsEnabled = idle && Files.HasGame && News_ != null && !checkFailed;
            AccountRow.Visibility = Who.SignedIn || guest ? Visibility.Visible : Visibility.Collapsed;
            AccountText.Text = Who.SignedIn ? Who.Name : "Not signed in";
            SignOutButton.Content = Who.SignedIn ? "SIGN OUT" : "SIGN IN"; SignOutButton.IsEnabled = idle;
            Open(SettingsBox);
        }

        void CloseCover(object s, RoutedEventArgs e) { if (ChoiceBox.Visibility != Visibility.Visible) CloseNow(); } // that question needs an answer
        void CloseNow() { ChoiceBox.Visibility = Visibility.Collapsed; Cover.Visibility = Visibility.Collapsed; }

        protected override void OnPreviewKeyDown(KeyEventArgs e)
        {
            if (e.Key == Key.Escape && Cover.Visibility == Visibility.Visible) { CloseCover(this, e); e.Handled = true; }
            base.OnPreviewKeyDown(e);
        }

        void ShowFolder(object s, RoutedEventArgs e) { try { Process.Start("explorer.exe", "\"" + Files.Folder + "\""); } catch (System.ComponentModel.Win32Exception) { } }

        void PickFolder(object s, RoutedEventArgs e)
        {
            using (var d = new System.Windows.Forms.FolderBrowserDialog { Description = "Where should RMW be installed?" })
                if (d.ShowDialog() == System.Windows.Forms.DialogResult.OK)
                {
                    string folder = Path.GetFileName(d.SelectedPath).Equals("RMW", StringComparison.OrdinalIgnoreCase) ? d.SelectedPath : Path.Combine(d.SelectedPath, "RMW");
                    Save.Put(FolderFile, folder);
                    UseFolder(folder);
                    FolderText.Text = folder;
                    Run(CheckUpdates());
                }
        }

        void Repair(object s, RoutedEventArgs e) { if (working || News_ == null) return; CloseNow(); if (!guest && !Who.SignedIn) return; Run(UpdateGame(true)); }

        void Minimize(object s, RoutedEventArgs e) => WindowState = WindowState.Minimized;
        void Quit(object s, RoutedEventArgs e) => Close();
    }

    /// <summary>Sparks that drift up through the picture.</summary>
    public sealed class Embers : FrameworkElement
    {
        struct Spark { public double X, Y, Size, Speed, Sway, Phase, Life; }
        readonly Spark[] all = new Spark[42];
        readonly Random rnd = new Random();
        readonly Brush[] glow = new Brush[8];
        readonly Stopwatch clock = Stopwatch.StartNew();
        double last;
        bool on;

        public Embers()
        {
            for (int i = 0; i < glow.Length; i++)
            {
                byte a = (byte)(230 * (i + 1) / glow.Length);
                var b = new RadialGradientBrush { GradientStops = { new GradientStop(Color.FromArgb(a, 255, 236, 190), 0), new GradientStop(Color.FromArgb((byte)(a * 0.7), 255, 176, 74), 0.35), new GradientStop(Color.FromArgb(0, 255, 130, 30), 1) } };
                b.Freeze(); glow[i] = b;
            }
            for (int i = 0; i < all.Length; i++) { all[i] = New(); all[i].Y = rnd.NextDouble(); }
        }

        Spark New() => new Spark { X = rnd.NextDouble(), Y = 1.03, Size = 1.2 + rnd.NextDouble() * rnd.NextDouble() * 5, Speed = 0.018 + rnd.NextDouble() * 0.04, Sway = 0.004 + rnd.NextDouble() * 0.014, Phase = rnd.NextDouble() * 6.28, Life = 0.35 + rnd.NextDouble() * 0.65 };

        public void Run(bool go)
        {
            if (go == on) return;
            on = go; last = clock.Elapsed.TotalSeconds;
            if (go) CompositionTarget.Rendering += Tick; else CompositionTarget.Rendering -= Tick;
        }

        void Tick(object s, EventArgs e)
        {
            double now = clock.Elapsed.TotalSeconds, dt = now - last;
            if (dt < 0.03) return; // thirty pictures a second are plenty for this
            last = now;
            for (int i = 0; i < all.Length; i++) { all[i].Y -= all[i].Speed * Math.Min(dt, 0.1); if (all[i].Y < 1 - all[i].Life) all[i] = New(); }
            InvalidateVisual();
        }

        protected override void OnRender(DrawingContext d)
        {
            double t = clock.Elapsed.TotalSeconds;
            foreach (var p in all)
            {
                double age = (1 - p.Y) / p.Life, light = Math.Min(1, age * 6) * Math.Min(1, (1 - age) * 2.5) * (0.75 + 0.25 * Math.Sin(t * 5 + p.Phase * 9));
                if (light <= 0.05) continue;
                d.DrawEllipse(glow[Math.Min(7, (int)(light * 8))], null, new Point((p.X + Math.Sin(t * 0.7 + p.Phase) * p.Sway) * ActualWidth, p.Y * ActualHeight), p.Size, p.Size);
            }
        }
    }
}
