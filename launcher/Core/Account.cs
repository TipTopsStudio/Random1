using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net.WebSockets;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace Rmw
{
    public sealed class AccountException : Exception
    {
        public readonly string Code;
        public AccountException(string code, int seconds = 0) : base(Text(code, seconds)) { Code = code; }

        static string Text(string code, int seconds)
        {
            switch (code)
            {
                case "taken": return "That name is already taken.";
                case "login": return "Wrong name or password.";
                case "code": return "Wrong name or recovery code.";
                case "wait": return "Too many tries. Wait " + (seconds > 90 ? (seconds + 59) / 60 + " minutes." : seconds + " seconds.");
                case "busy": return "Too many new accounts right now. Try again in a few minutes.";
                case "session": return "You were signed out. Please sign in again.";
                case "offline": return "The account server is offline right now.";
                case "disk": return "The account server could not save that. Try again.";
                default: return "The account server did not understand that. Update the launcher and the server.";
            }
        }
    }

    /// <summary>Talks to the matchmaking server, which keeps the accounts (sunset/accounts.gd).</summary>
    public sealed class AccountServer
    {
        readonly Uri address;
        public int Online { get; private set; } = -1;
        public AccountServer(string url) { address = new Uri(url); }

        static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = 1 << 20 };

        public async Task<Dictionary<string, object>> Ask(Dictionary<string, object> what)
        {
            string text;
            try
            {
                using (var stop = new CancellationTokenSource(12000))
                using (var ws = new ClientWebSocket())
                {
                    await ws.ConnectAsync(address, stop.Token).ConfigureAwait(false);
                    var send = Encoding.UTF8.GetBytes("ACCOUNT " + Json.Serialize(what));
                    await ws.SendAsync(new ArraySegment<byte>(send), WebSocketMessageType.Text, true, stop.Token).ConfigureAwait(false);
                    var all = new MemoryStream();
                    var buffer = new byte[16384];
                    WebSocketReceiveResult r;
                    do
                    {
                        r = await ws.ReceiveAsync(new ArraySegment<byte>(buffer), stop.Token).ConfigureAwait(false);
                        if (r.MessageType == WebSocketMessageType.Close) throw new AccountException("offline"); // a server from before accounts
                        all.Write(buffer, 0, r.Count);
                        if (all.Length > 1 << 20) throw new AccountException("bad");
                    } while (!r.EndOfMessage);
                    text = Encoding.UTF8.GetString(all.ToArray());
                    try { await ws.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "", stop.Token).ConfigureAwait(false); } catch (Exception) { }
                }
            }
            catch (AccountException) { Online = -1; throw; }
            catch (Exception) { Online = -1; throw new AccountException("offline"); }
            if (!(Read(text) is Dictionary<string, object> answer)) throw new AccountException("bad");
            if (answer.TryGetValue("online", out var n)) Online = Convert.ToInt32(n, CultureInfo.InvariantCulture);
            if (answer.TryGetValue("error", out var error) && (string)error != "conflict")
                throw new AccountException((string)error, answer.TryGetValue("seconds", out var s) ? Convert.ToInt32(s, CultureInfo.InvariantCulture) : 0);
            return answer;
        }

        static object Read(string text) { try { return Json.DeserializeObject(text); } catch (Exception) { return null; } }

        [DllImport("bcrypt.dll")] static extern int BCryptOpenAlgorithmProvider(out IntPtr handle, [MarshalAs(UnmanagedType.LPWStr)] string id, string implementation, int flags);
        [DllImport("bcrypt.dll")] static extern int BCryptCloseAlgorithmProvider(IntPtr handle, int flags);
        [DllImport("bcrypt.dll")] static extern int BCryptDeriveKeyPBKDF2(IntPtr prf, byte[] password, int passwordLength, byte[] salt, int saltLength, ulong rounds, byte[] key, int keyLength, int flags);

        /// <summary>What the server gets in place of the password. Slow on purpose, and different for every account.</summary>
        public static Task<string> Key(string name, string password) => Task.Run(() =>
        {
            byte[] pass = Encoding.UTF8.GetBytes(password.Normalize(NormalizationForm.FormKC)), salt = Encoding.UTF8.GetBytes("rmw:" + name.Trim().ToLowerInvariant()), key = new byte[32];
            if (BCryptOpenAlgorithmProvider(out var prf, "SHA256", null, 8) != 0) throw new CryptographicException("Windows cannot derive a key.");
            try { if (BCryptDeriveKeyPBKDF2(prf, pass, pass.Length, salt, salt.Length, 600000, key, key.Length, 0) != 0) throw new CryptographicException("Windows cannot derive a key."); }
            finally { BCryptCloseAlgorithmProvider(prf, 0); Array.Clear(pass, 0, pass.Length); }
            return Chunker.Hex(key);
        });

        public static string NameProblem(string name) => Regex.IsMatch(name ?? "", "^[A-Za-z0-9_-]{3,16}$") ? null : "Names have 3 to 16 letters, numbers, - or _";
        public static string PasswordProblem(string password) => (password ?? "").Length >= 8 ? null : "Use at least 8 characters.";
    }

    /// <summary>What the home screen shows of a save.</summary>
    public sealed class Career
    {
        public int Level = 1, Prestige, Kills, Deaths, Wins, Matches;
        public bool Any => Level > 1 || Prestige > 0 || Kills > 0 || Matches > 0;
        public string Ratio => (Kills / (double)Math.Max(1, Deaths)).ToString("0.00", CultureInfo.InvariantCulture);
    }

    /// <summary>The player's files of the game: classes, settings, levels, camos, statistics and friends.</summary>
    public sealed class Save
    {
        // The same table as RANKS in sunset/progress.gd. The launcher's test compares them.
        public static readonly int[] Ranks = RanksTable.Values;
        static readonly string[] Names = { "player.cfg", "controls.cfg", "weapon_progress.cfg", "find_game_stats.cfg", "friends.cfg" };
        public readonly string Folder;
        public Save(string folder) { Folder = folder; }

        static string ControlsName(string id)
        {
            using (var sha = new SHA256Cng()) return "controls_" + Chunker.Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(id))) + ".cfg";
        }

        string At(string name, string id) => Path.Combine(Folder, name == "controls.cfg" ? ControlsName(id) : name);

        public string Id() => Field("profile", "id", Text("player.cfg"));
        public string PlayerName() => Field("profile", "name", Text("player.cfg"));
        string Text(string name) { var p = Path.Combine(Folder, name); return File.Exists(p) ? File.ReadAllText(p) : ""; }

        static string Field(string section, string key, string text)
        {
            var m = Regex.Match(text, @"^\[" + section + @"\][^\[]*?^" + key + @"=""?([^""\r\n]*)""?\s*$", RegexOptions.Multiline);
            return m.Success ? m.Groups[1].Value : "";
        }

        public Dictionary<string, string> Read()
        {
            var files = new Dictionary<string, string>();
            string id = Id();
            foreach (var n in Names) { var p = At(n, id); if (File.Exists(p)) files[n] = File.ReadAllText(p); }
            return files;
        }

        /// <summary>Replaces the files on this computer. The name and id are those of the account.</summary>
        public void Write(Dictionary<string, string> files, string id, string name)
        {
            Directory.CreateDirectory(Folder);
            string before = Id();
            string player = files.TryGetValue("player.cfg", out var p) && Field("profile", "name", p) is string n && n != "" ? n : name;
            var all = new Dictionary<string, string>(files) { ["player.cfg"] = "[profile]\n\nid=\"" + id + "\"\nname=\"" + player + "\"\n" };
            foreach (var key in Names)
            {
                string path = At(key, id);
                // The copy the game falls back to belongs to the other save.
                if (File.Exists(path + ".bak")) File.Delete(path + ".bak");
                if (all.TryGetValue(key, out var text)) Put(path, text);
                else if (File.Exists(path)) File.Delete(path);
            }
            if (before != "" && before != id && File.Exists(At("controls.cfg", before))) File.Delete(At("controls.cfg", before));
        }

        public static void Put(string path, string text)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllText(path + ".part", text, new UTF8Encoding(false));
            if (File.Exists(path)) File.Replace(path + ".part", path, null); else File.Move(path + ".part", path);
        }

        static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = 8 << 20 };

        public static string Pack(Dictionary<string, string> files)
        {
            var raw = Encoding.UTF8.GetBytes(Json.Serialize(files));
            return Convert.ToBase64String(Chunker.Deflate(raw, raw.Length));
        }

        public static Dictionary<string, string> Unpack(string packed)
        {
            var files = new Dictionary<string, string>();
            if (string.IsNullOrEmpty(packed)) return files;
            using (var d = new DeflateStream(new MemoryStream(Convert.FromBase64String(packed)), CompressionMode.Decompress))
            {
                var all = new MemoryStream();
                var buffer = new byte[65536];
                for (int n; (n = d.Read(buffer, 0, buffer.Length)) > 0;) { all.Write(buffer, 0, n); if (all.Length > 8 << 20) throw new InvalidDataException("Damaged save."); }
                foreach (var f in Json.Deserialize<Dictionary<string, string>>(Encoding.UTF8.GetString(all.ToArray()))) if (Names.Contains(f.Key)) files[f.Key] = f.Value;
            }
            return files;
        }

        public static string Mark(Dictionary<string, string> files)
        {
            var b = Encoding.UTF8.GetBytes(string.Join("\0", Names.Select(n => files.TryGetValue(n, out var t) ? n + "\n" + t : n)));
            return Chunker.Hash(b, b.Length);
        }

        public static Career Read(Dictionary<string, string> files)
        {
            var c = new Career();
            if (files.TryGetValue("weapon_progress.cfg", out var levels))
            {
                int xp = Number(Field("player", "xp", levels));
                c.Prestige = Number(Field("player", "prestige", levels));
                c.Level = Math.Max(1, Ranks.Count(r => r <= xp));
            }
            if (files.TryGetValue("find_game_stats.cfg", out var stats))
            {
                c.Kills = Number(Field("career", "kills", stats)); c.Deaths = Number(Field("career", "deaths", stats));
                c.Wins = Number(Field("career", "wins", stats)); c.Matches = Number(Field("career", "matches", stats));
            }
            return c;
        }

        static int Number(string s) => int.TryParse(s, NumberStyles.Integer, CultureInfo.InvariantCulture, out int n) ? n : 0;
    }

    public enum SyncResult { Same, Sent, Received, Conflict }

    /// <summary>The signed-in player of this computer, and the save that goes with the account.</summary>
    public sealed class Session
    {
        readonly string home;       // the launcher's own folder
        public readonly AccountServer Server;
        public readonly Save Save;
        public string Name = "", Id = "";
        string token = "";
        // Whose save lies in the game's folder, which revision of it, and what it looked like then.
        string owner = "", mark = "";
        int rev;
        public Dictionary<string, string> Theirs;   // the account's save while there is a conflict
        int theirRev;

        public Session(string home, AccountServer server, Save save)
        {
            this.home = home; Server = server; Save = save;
            try
            {
                var f = File.ReadAllLines(Path.Combine(home, "account.txt"));
                owner = f[0]; rev = int.Parse(f[1], CultureInfo.InvariantCulture); mark = f[2];
                if (f.Length > 5 && f[5] != "")
                {
                    token = Encoding.UTF8.GetString(ProtectedData.Unprotect(Convert.FromBase64String(f[5]), null, DataProtectionScope.CurrentUser));
                    Name = f[3]; Id = f[4];
                }
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is IndexOutOfRangeException || e is FormatException || e is CryptographicException) { token = Name = Id = ""; }
        }

        public bool SignedIn => token != "";

        void Keep()
        {
            // Only this Windows user can read the session.
            string secret = token == "" ? "" : Convert.ToBase64String(ProtectedData.Protect(Encoding.UTF8.GetBytes(token), null, DataProtectionScope.CurrentUser));
            Save.Put(Path.Combine(home, "account.txt"), string.Join("\n", owner, rev.ToString(CultureInfo.InvariantCulture), mark, Name, Id, secret));
        }

        static Dictionary<string, object> Map(params object[] p)
        {
            var d = new Dictionary<string, object>();
            for (int i = 0; i < p.Length; i += 2) d[(string)p[i]] = p[i + 1];
            return d;
        }

        static string S(Dictionary<string, object> d, string k) => d.TryGetValue(k, out var v) ? v as string ?? "" : "";
        static int N(Dictionary<string, object> d, string k) => d.TryGetValue(k, out var v) ? Convert.ToInt32(v, CultureInfo.InvariantCulture) : 0;

        void Enter(Dictionary<string, object> a) { token = S(a, "token"); Name = S(a, "name"); Id = S(a, "id"); Keep(); }

        /// <summary>Returns the recovery code. A save on this computer that belongs to nobody becomes the new account's.</summary>
        public async Task<string> Register(string name, string password)
        {
            string key = await AccountServer.Key(name, password);
            var a = await Server.Ask(Map("op", "register", "name", name, "key", key, "id", owner == "" ? Save.Id() : ""));
            Enter(a);
            if (owner == "")
            {
                var mine = Save.Read();
                mine.Remove("player.cfg"); // the name in the game becomes the account's
                Backup("before-account");
                Save.Write(mine, Id, Name);
                owner = Id; rev = 0; mark = "";
                Keep();
            }
            else Exchange(new Dictionary<string, string>(), 0);
            return S(a, "code");
        }

        public async Task Login(string name, string password) => Enter(await Server.Ask(Map("op", "login", "name", name, "key", await AccountServer.Key(name, password))));

        public async Task<string> Reset(string name, string code, string password)
        {
            var a = await Server.Ask(Map("op", "reset", "name", name, "code", code, "key", await AccountServer.Key(name, password)));
            Enter(a);
            return S(a, "code");
        }

        public async Task Logout()
        {
            try { await Server.Ask(Map("op", "logout", "token", token)); } catch (AccountException) { }
            Forget();
        }

        public void Forget() { token = ""; Name = ""; Id = ""; Keep(); }

        /// <summary>Evens out the save here and the one of the account. Conflict: both changed, and the player decides.</summary>
        public async Task<SyncResult> Sync()
        {
            Theirs = null;
            if (owner != Id)
            {
                // Another save lies here. If it belongs to somebody it waits for them, otherwise the player may want to keep it.
                var full = await Server.Ask(Map("op", "load", "token", token, "rev", -1));
                var account = Save.Unpack(S(full, "save"));
                var here = Save.Read();
                if (owner == "" && Save.Read(here).Any)
                {
                    if (account.Count > 0 && Save.Read(account).Any) { Theirs = account; theirRev = N(full, "rev"); return SyncResult.Conflict; }
                    here.Remove("player.cfg");
                    Backup("before-account");
                    Save.Write(here, Id, Name);
                    owner = Id; rev = N(full, "rev"); mark = ""; Keep();
                }
                else { Exchange(account, N(full, "rev")); return SyncResult.Received; }
            }
            var mine = Save.Read();
            bool changed = Save.Mark(mine) != mark;
            var a = await Server.Ask(Map("op", "load", "token", token, "rev", rev));
            if (N(a, "rev") != rev)
            {
                var account = Save.Unpack(S(a, "save"));
                if (changed && Save.Mark(account) != Save.Mark(mine)) { Theirs = account; theirRev = N(a, "rev"); return SyncResult.Conflict; }
                Take(account, N(a, "rev"));
                return SyncResult.Received;
            }
            return changed ? await Send(mine, rev) : SyncResult.Same;
        }

        async Task<SyncResult> Send(Dictionary<string, string> mine, int onto)
        {
            var a = await Server.Ask(Map("op", "store", "token", token, "base", onto, "save", Save.Pack(mine)));
            if (a.ContainsKey("error")) { Theirs = Save.Unpack(S(a, "save")); theirRev = N(a, "rev"); return SyncResult.Conflict; }
            owner = Id; rev = N(a, "rev"); mark = Save.Mark(mine); Keep();
            return SyncResult.Sent;
        }

        public async Task Resolve(bool keepThisComputer)
        {
            if (keepThisComputer)
            {
                Put("account", Theirs);
                var mine = Save.Read();
                if (owner != Id) { mine.Remove("player.cfg"); Backup("before-account"); Save.Write(mine, Id, Name); mine = Save.Read(); }
                if (await Send(mine, theirRev) == SyncResult.Conflict) throw new AccountException("disk");
            }
            else { Backup("this-computer"); Take(Theirs, theirRev); }
            Theirs = null;
        }

        void Take(Dictionary<string, string> files, int revision)
        {
            Save.Write(files, Id, Name);
            owner = Id; rev = revision;
            // The account of a new player has nothing yet: whatever is here now is sent with the first sync.
            mark = files.Count == 0 ? "" : Save.Mark(Save.Read());
            Keep();
        }

        // Somebody else signs in on this computer: the save of the one before stays in its own folder.
        void Exchange(Dictionary<string, string> files, int revision)
        {
            if (owner != "") Put(owner, Save.Read()); else Backup("before-account");
            string own = Path.Combine(home, "saves", Id + ".txt");
            Take(files.Count == 0 && File.Exists(own) ? Save.Unpack(File.ReadAllText(own)) : files, revision);
            if (files.Count == 0) { mark = ""; Keep(); }
        }

        void Backup(string why) { var files = Save.Read(); if (files.Count > 0) Put(why + "-" + DateTime.Now.ToString("yyyy-MM-dd-HHmmss", CultureInfo.InvariantCulture), files); }
        void Put(string name, Dictionary<string, string> files) => Save.Put(Path.Combine(home, "saves", name + ".txt"), Save.Pack(files));
    }
}
