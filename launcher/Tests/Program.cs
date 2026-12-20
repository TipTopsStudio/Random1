using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;

namespace Rmw
{
    /// <summary>Tests.exe update [folder of releases made from the real game] | Tests.exe account ws://127.0.0.1:port</summary>
    static class Program
    {
        static string root;
        static int Main(string[] args)
        {
            root = Path.Combine(Path.GetTempPath(), "rmw-test-" + Guid.NewGuid().ToString("N").Substring(0, 8));
            Directory.CreateDirectory(root);
            try { (args[0] == "account" ? Account(args[1]) : args[0] == "install" ? Install(args[1], args[2]) : args[0] == "real" ? Real(args[1], args[2], args[3]) : Update(args[1])).GetAwaiter().GetResult(); Console.WriteLine("PASS ALL " + args[0]); return 0; }
            catch (Exception e) { Console.WriteLine("FAIL " + e); return 1; }
            finally { try { Directory.Delete(root, true); } catch (IOException) { } }
        }

        static void Is(bool ok, string what) { if (!ok) throw new Exception("wrong: " + what); }

        /// <summary>GitHub in small: /releases/latest/download answers with a redirect, files come in ranges. Can cut or damage answers.</summary>
        sealed class Hub : IDisposable
        {
            readonly HttpListener l = new HttpListener();
            public readonly string Url;
            public string Root, Latest = "";
            public long Sent; public int Cut, Damage, Asked;
            public bool Dead;
            public Hub(string folder, int port)
            {
                Root = folder; Url = "http://127.0.0.1:" + port + "/o/r";
                l.Prefixes.Add("http://127.0.0.1:" + port + "/"); l.Start();
                Task.Run(async () => { while (l.IsListening) { HttpListenerContext c; try { c = await l.GetContextAsync(); } catch (Exception) { return; } _ = Task.Run(() => { try { Answer(c); } catch (Exception) { try { c.Response.Abort(); } catch (Exception) { } } }); } });
            }
            void Answer(HttpListenerContext c)
            {
                string p = c.Request.Url.AbsolutePath;
                Interlocked.Increment(ref Asked);
                if (Dead) { c.Response.Abort(); return; }
                if (p.StartsWith("/o/r/releases/latest/download/")) { c.Response.Redirect("/o/r/releases/download/" + Latest + "/" + p.Split('/').Last()); c.Response.Close(); return; }
                if (p.StartsWith("/o/r/releases/download/")) { c.Response.Redirect("/cdn/" + p.Substring(23)); c.Response.Close(); return; }
                string file = Path.Combine(Root, p.Substring(5).Replace('/', '\\'));
                if (!File.Exists(file)) { c.Response.StatusCode = 404; c.Response.Close(); return; }
                using (var s = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                {
                    long from = 0, to = s.Length - 1;
                    var r = Regex.Match(c.Request.Headers["Range"] ?? "", @"bytes=(\d+)-(\d+)");
                    if (r.Success) { from = long.Parse(r.Groups[1].Value); to = long.Parse(r.Groups[2].Value); c.Response.StatusCode = 206; c.Response.AddHeader("Content-Range", $"bytes {from}-{to}/{s.Length}"); }
                    var data = new byte[to - from + 1];
                    s.Position = from; Chunker.Fill(s, data, data.Length);
                    if (r.Success && Interlocked.Decrement(ref Damage) >= 0) data[data.Length / 2] ^= 255;
                    c.Response.ContentLength64 = data.Length;
                    if (r.Success && Interlocked.Decrement(ref Cut) >= 0) { c.Response.OutputStream.Write(data, 0, data.Length / 2); c.Response.Abort(); return; }
                    c.Response.OutputStream.Write(data, 0, data.Length); Interlocked.Add(ref Sent, data.Length);
                    c.Response.Close();
                }
            }
            public void Dispose() { l.Stop(); l.Close(); }
        }

        static void Pack(string tool, string hub, string version, string before, string extra, params string[] files)
        {
            var p = System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(tool, $"\"out={Path.Combine(hub, "v" + version)}\" version={version} {(before == null ? "" : "\"before=" + Path.Combine(hub, "v" + before, "manifest.gz") + "\"")} {extra} " + string.Join(" ", files.Select(f => "\"" + f + "\""))) { UseShellExecute = false });
            p.WaitForExit(); Is(p.ExitCode == 0, "packing " + version);
        }

        static bool SameFile(string a, string b) => File.Exists(a) && File.Exists(b) && Chunker.HashFile(a) == Chunker.HashFile(b);

        static async Task Update(string tool)
        {
            string hub = Path.Combine(root, "hub"), src = Path.Combine(root, "src"), game = Path.Combine(root, "game");
            foreach (var d in new[] { hub, src }) Directory.CreateDirectory(d);
            var rnd = new Random(5);
            var big = new byte[40 << 20]; rnd.NextBytes(big);
            Array.Clear(big, 3 << 20, 5 << 20); // packs well, and the same piece many times
            string exe = Path.Combine(src, "RMW.exe"), dll1 = Path.Combine(src, "t6.1111.windows.template_release.x86_64.dll"), dll2 = Path.Combine(src, "t6.2222.windows.template_release.x86_64.dll"), txt = Path.Combine(src, "lobby.txt"), launcher = Path.Combine(src, "new.bin"), notes = Path.Combine(src, "notes.txt");
            File.WriteAllBytes(exe, big); File.WriteAllText(dll1, "one"); File.WriteAllText(dll2, "two"); File.WriteAllText(txt, "wss://x"); File.WriteAllText(launcher, "MZ launcher"); File.WriteAllLines(notes, new[] { "First note", "", "Second note" });
            Pack(tool, hub, "1.0.0", null, $"\"launcher={launcher}\" launcher-version=1.2.0 \"notes={notes}\"", exe, dll1, txt);
            using (var h = new Hub(hub, 28960) { Latest = "v1.0.0" })
            {
                var u = new Updater(h.Url, game);
                var info = await u.Check();
                Is(info.Version == "1.0.0" && info.Notes.Count == 2 && info.LauncherVersion == "1.2.0" && u.InstalledVersion() == "", "update.txt");
                double last = -1; bool back = false; string stage = "";
                await u.Update(info, p => { if (p.Stage == stage && p.Stage == "DOWNLOADING" && p.Part < last - 0.001) back = true; stage = p.Stage; last = p.Part; });
                Is(u.InstalledVersion() == "1.0.0" && SameFile(exe, u.Exe) && !back, "first install");
                string got = Path.Combine(root, "l.exe"); await u.FetchLauncher(info, got); Is(SameFile(got, launcher), "launcher download");
                Console.WriteLine("PASS first install, " + h.Sent / 1000000 + " MB");

                // Insert in the middle: everything behind it moves.
                var changed = big.Take(20 << 20).Concat(Encoding.ASCII.GetBytes("a few new bytes")).Concat(big.Skip(20 << 20)).ToArray();
                File.WriteAllBytes(exe, changed);
                Pack(tool, hub, "1.0.1", "1.0.0", "", exe, dll2, txt);
                h.Latest = "v1.0.1"; h.Sent = 0;
                info = await u.Check(); await u.Update(info, _ => { });
                Is(u.InstalledVersion() == "1.0.1" && SameFile(exe, u.Exe) && File.Exists(Path.Combine(game, Path.GetFileName(dll2))) && !File.Exists(Path.Combine(game, Path.GetFileName(dll1))), "update");
                Is(h.Sent < 3 << 20, "a small change must be a small download: " + h.Sent);
                Is(Directory.GetDirectories(Path.Combine(game, ".launcher")).Length == 0, "nothing left over");
                Console.WriteLine("PASS small update, " + h.Sent / 1000 + " KB");

                // Damaged file, cut and damaged answers, then repair.
                using (var s = new FileStream(u.Exe, FileMode.Open)) { s.Position = 25 << 20; s.Write(new byte[2 << 20], 0, 2 << 20); }
                Is(u.InstalledVersion() == "", "a changed file is noticed");
                h.Cut = 1; h.Damage = 1; h.Sent = 0;
                await u.Update(info, _ => { }, default, true);
                Is(SameFile(exe, u.Exe) && u.InstalledVersion() == "1.0.1" && h.Sent < 12 << 20, "repair " + h.Sent);
                Console.WriteLine("PASS repair with a cut and a damaged answer");

                // Stopped half way: the old version still runs, the next try goes on. A pre-launcher copy from the zip is used too.
                rnd.NextBytes(big); File.WriteAllBytes(exe, big);
                Pack(tool, hub, "1.0.2", "1.0.1", "", exe, dll2, txt);
                h.Latest = "v1.0.2"; info = await u.Check(); h.Sent = 0;
                string before = Chunker.HashFile(u.Exe);
                var stop = new CancellationTokenSource(); bool stopped = false;
                try { await u.Update(info, p => { if (p.Got > 12 << 20) stop.Cancel(); }, stop.Token); } catch (OperationCanceledException) { stopped = true; }
                Is(stopped && u.InstalledVersion() == "1.0.1" && Chunker.HashFile(u.Exe) == before, "stopping keeps the old version");
                long part = h.Sent; h.Sent = 0;
                u = new Updater(h.Url, game); await u.Update(info, _ => { });
                Is(SameFile(exe, u.Exe) && h.Sent < (42 << 20) - 4000000, "goes on: " + part + " then " + h.Sent);
                Console.WriteLine("PASS stop and go on, " + part / 1000000 + " MB then " + h.Sent / 1000000 + " MB");

                // The connection is gone.
                h.Dead = true; bool told = false;
                try { await u.Check(); } catch (Exception e) when (!(e is NullReferenceException)) { told = true; }
                Is(told && u.InstalledVersion() == "1.0.2", "offline"); h.Dead = false;
                // A crash while the finished download was being put in place.
                string meta = Path.Combine(game, ".launcher"), stage2 = Path.Combine(meta, "stage");
                Directory.CreateDirectory(stage2); File.Copy(u.Exe, Path.Combine(stage2, "RMW.exe")); File.Delete(u.Exe);
                File.Copy(Path.Combine(hub, "v1.0.2", "manifest.gz"), Path.Combine(meta, "ready.gz")); File.Delete(Path.Combine(meta, "installed.gz"));
                Is(new Updater(h.Url, game).InstalledVersion() == "1.0.2" && SameFile(exe, u.Exe), "crash at the end");
                Console.WriteLine("PASS offline and crash");

                // Lists that try to write elsewhere, or were changed on the way.
                foreach (var bad in new[] { "..\\x.exe", "a/b", "C:x", "", ".hidden", "x." }) { bool no = false; try { Manifest.Plain(bad); } catch (InvalidDataException) { no = true; } Is(no, "name " + bad); }
                var m = Path.Combine(hub, "v1.0.2", "manifest.gz"); var b = File.ReadAllBytes(m); b[b.Length / 2] ^= 1; File.WriteAllBytes(m, b);
                bool refused = false; try { await u.Update(info, _ => { }, default, true); } catch (InvalidDataException) { refused = true; }
                Is(refused && SameFile(exe, u.Exe), "a changed list is refused");
                Console.WriteLine("PASS bad lists");
            }
        }

        /// <summary>The real game: the old version lies in a folder without a list, like from the zip, and becomes the new one.</summary>
        static async Task Real(string hub, string old, string fresh)
        {
            string game = Path.Combine(Path.GetDirectoryName(hub.TrimEnd('\\')), "real-game");
            Directory.CreateDirectory(game);
            File.Copy(old, Path.Combine(game, "RMW.exe"), true);
            using (var h = new Hub(hub, 28961) { Latest = "v1.0.1" })
            {
                var u = new Updater(h.Url, game);
                var t = System.Diagnostics.Stopwatch.StartNew();
                var info = await u.Check(); await u.Update(info, _ => { });
                Console.WriteLine($"MEASURE real update {t.Elapsed.TotalSeconds:0.0} s, downloaded {h.Sent / 1e6:0.0} MB");
                Is(SameFile(fresh, u.Exe), "real game");
            }
            Directory.Delete(game, true);
        }

        /// <summary>A made release into an empty folder: Tests.exe install folder-with-v1.0.0 game-folder</summary>
        static async Task Install(string hub, string game)
        {
            using (var h = new Hub(hub, 28962) { Latest = "v1.0.0" })
            {
                var u = new Updater(h.Url, game); var info = await u.Check(); await u.Update(info, _ => { });
                Is(u.InstalledVersion() == info.Version && info.Notes.Count > 0, "installed");
                Console.WriteLine($"MEASURE first install {h.Sent / 1e6:0} MB, " + string.Join(", ", Directory.GetFiles(game).Select(Path.GetFileName)));
            }
        }

        static async Task Account(string url)
        {
            string progress = "[m4a1]\n\nxp=500\n\n[player]\n\nxp=5000\nprestige=2\n", stats = "[career]\n\nkills=120\ndeaths=60\nms=5\nmatches=9\nwins=4\n\n[m4a1]\n\nkills=7\n";
            Func<string, string, Session> pc = (home, user) => new Session(Path.Combine(root, home), new AccountServer(url), new Save(Path.Combine(root, user)));
            string U(string user, string f) => Path.Combine(root, user, f);
            string tail = Guid.NewGuid().ToString("N").Substring(0, 6), me = "Mason_" + tail, other = "Woods_" + tail;
            Save.Put(U("u1", "player.cfg"), "[profile]\n\nid=\"0123456789ab\"\nname=\"Old Name\"\n"); Save.Put(U("u1", "weapon_progress.cfg"), progress); Save.Put(U("u1", "find_game_stats.cfg"), stats); Save.Put(U("u1", "display.cfg"), "mine");
            var a = pc("h1", "u1");
            string code = await a.Register(me, "correct horse");
            Is(code.Length == 19 && a.SignedIn && a.Save.PlayerName() == me && a.Save.Id() == a.Id, "register takes the save along");
            Is(await a.Sync() == SyncResult.Sent && await a.Sync() == SyncResult.Same, "first sync");
            var c = Save.Read(a.Save.Read());
            Is(c.Level == 5 && c.Prestige == 2 && c.Kills == 120 && c.Wins == 4 && c.Ratio == "2.00", "career " + c.Level);
            Is(pc("h1", "u1").Name == me && !File.ReadAllText(Path.Combine(root, "h1", "account.txt")).Contains("correct"), "stays signed in");
            foreach (var bad in new Func<Task>[] { () => pc("hx", "ux").Register(me.ToUpper(), "correct horse"), () => pc("hx", "ux").Login(me, "wrong horse") })
            { string said = ""; try { await bad(); } catch (AccountException e) { said = e.Code; } Is(said == "taken" || said == "login", said); }
            Console.WriteLine("PASS register and sign in");

            // A second computer, empty.
            var b = pc("h2", "u2"); await b.Login(me.ToLower(), "correct horse");
            Is(await b.Sync() == SyncResult.Received && File.ReadAllText(U("u2", "weapon_progress.cfg")) == progress && b.Save.PlayerName() == me, "save arrives");
            Is(await b.Sync() == SyncResult.Same, "and stays");
            Save.Put(U("u2", "weapon_progress.cfg"), progress.Replace("5000", "9700")); Is(await b.Sync() == SyncResult.Sent, "plays there");
            Is(await a.Sync() == SyncResult.Received && Save.Read(a.Save.Read()).Level == 7, "back here");
            // Both played without the server.
            Save.Put(U("u1", "find_game_stats.cfg"), stats.Replace("120", "200")); Save.Put(U("u2", "find_game_stats.cfg"), stats.Replace("120", "300"));
            Is(await a.Sync() == SyncResult.Sent && await b.Sync() == SyncResult.Conflict && Save.Read(b.Theirs).Kills == 200, "conflict");
            await b.Resolve(true); Is(await a.Sync() == SyncResult.Received && Save.Read(a.Save.Read()).Kills == 300, "kept the other computer");
            Save.Put(U("u1", "friends.cfg"), "x"); Save.Put(U("u2", "friends.cfg"), "y"); await a.Sync(); Is(await b.Sync() == SyncResult.Conflict, "conflict 2"); await b.Resolve(false);
            Is(File.ReadAllText(U("u2", "friends.cfg")) == "x" && Directory.GetFiles(Path.Combine(root, "h2", "saves"), "this-computer*").Length == 1, "kept the account, with a copy");
            Console.WriteLine("PASS two computers and conflicts");

            // Two players on one computer.
            Save.Put(U("u1", "weapon_progress.cfg.bak"), "old"); Save.Put(U("u1", "find_game_stats.cfg"), stats.Replace("120", "555")); // not sent yet
            await a.Logout(); Is(!a.SignedIn && a.Name == "", "signed out");
            await a.Register(other, "password 2"); await a.Sync();
            Is(!Save.Read(a.Save.Read()).Any && a.Save.PlayerName() == other && !File.Exists(U("u1", "weapon_progress.cfg.bak")) && File.ReadAllText(U("u1", "display.cfg")) == "mine", "a new player starts new");
            await a.Logout(); await a.Login(me, "correct horse"); await a.Sync();
            Is(Save.Read(a.Save.Read()).Level == 7, "first player again");
            // An old save that belongs to nobody meets an account with progress.
            Save.Put(U("u3", "weapon_progress.cfg"), progress); var d = pc("h3", "u3"); await d.Login(me, "correct horse"); Is(await d.Sync() == SyncResult.Conflict, "asks first"); await d.Resolve(false); Is(Save.Read(d.Save.Read()).Level == 7 && d.Save.Id() == d.Id, "chosen");
            Console.WriteLine("PASS two players on one computer");
            string next = await pc("h4", "u4").Reset(me, code.ToLower().Replace("-", " "), "brand new pass"); Is(next != code, "new code");
            string gone = ""; try { await a.Sync(); } catch (AccountException e) { gone = e.Code; } Is(gone == "session", "others are signed out");
            gone = ""; try { await new AccountServer("ws://127.0.0.1:1").Ask(new Dictionary<string, object> { ["op"] = "hello" }); } catch (AccountException e) { gone = e.Code; } Is(gone == "offline", "offline");
            Console.WriteLine("PASS recovery, online " + a.Server.Online);
        }
    }
}
