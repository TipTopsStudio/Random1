using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Threading;
using System.Threading.Tasks;

namespace Rmw
{
    /// <summary>update.txt of the newest release.</summary>
    public sealed class UpdateInfo
    {
        public string Version = "", Date = "", ManifestHash = "", LauncherVersion = "", LauncherHash = "";
        public List<string> Notes = new List<string>();

        public static UpdateInfo Parse(string text)
        {
            var u = new UpdateInfo();
            var lines = text.Replace("\r", "").Split('\n');
            if (lines[0] != "RMW 1") throw new InvalidDataException("This update needs a newer launcher.");
            foreach (var p in lines.Skip(1).Select(l => l.Split('\t')).Where(p => p.Length > 1))
                switch (p[0])
                {
                    case "version": u.Version = System.Version.Parse(p[1]).ToString(); break;
                    case "date": u.Date = p[1]; break;
                    case "manifest": u.ManifestHash = p[1]; break;
                    case "launcher": u.LauncherVersion = p[1]; u.LauncherHash = p.Length > 2 ? p[2] : ""; break;
                    case "note": if (u.Notes.Count < 40) u.Notes.Add(p[1]); break;
                }
            if (u.Version == "" || u.ManifestHash.Length != 64) throw new InvalidDataException("Damaged update list.");
            return u;
        }
    }

    public sealed class Progress
    {
        public string Stage = "";       // CHECKING, DOWNLOADING, FINISHING
        public double Part;             // 0 to 1
        public long Got, Total;         // bytes to download
        public double Speed;            // bytes a second
    }

    public sealed class Updater
    {
        /// <summary>https://github.com/owner/name - releases are public, no sign-in and no API limits.</summary>
        public readonly string Source;
        public readonly string Folder;
        /// <summary>Copies of the game outside the folder, to take pieces from.</summary>
        public readonly List<string> Extra = new List<string>();
        readonly HttpClient http;
        string Meta => Path.Combine(Folder, ".launcher");
        string Stage => Path.Combine(Meta, "stage");
        string Listed => Path.Combine(Meta, "installed.gz");
        string Stamps => Path.Combine(Meta, "stamps.txt");
        string Ready => Path.Combine(Meta, "ready.gz");
        public string Exe => Path.Combine(Folder, "RMW.exe");
        public bool HasGame => File.Exists(Exe);

        public Updater(string source, string folder)
        {
            Source = source.TrimEnd('/');
            Folder = folder;
            ServicePointManager.DefaultConnectionLimit = Math.Max(16, ServicePointManager.DefaultConnectionLimit);
            http = new HttpClient { Timeout = TimeSpan.FromSeconds(60) };
            http.DefaultRequestHeaders.UserAgent.ParseAdd("RMWLauncher");
        }

        string Latest(string asset) => Source + "/releases/latest/download/" + asset;
        string Asset(string tag, string asset) => Source + "/releases/download/" + tag + "/" + Uri.EscapeDataString(asset);

        /// <summary>The version in the folder: empty when there is none or somebody changed its files.</summary>
        public string InstalledVersion()
        {
            try
            {
                Recover();
                var m = Installed();
                return m == null ? "" : m.Version;
            }
            catch (Exception e) when (e is IOException || e is InvalidDataException || e is UnauthorizedAccessException) { return ""; }
        }

        Manifest Installed()
        {
            if (!File.Exists(Listed) || !File.Exists(Stamps)) return null;
            var m = Manifest.Load(Listed);
            return m.Files.All(f => File.Exists(Path.Combine(Folder, f.Name))) && File.ReadAllText(Stamps) == StampsOf(m) ? m : null;
        }

        string StampsOf(Manifest m) => string.Join("\n", m.Files.Select(f => new FileInfo(Path.Combine(Folder, f.Name))).Select(i => i.Name + "\t" + i.Length + "\t" + i.LastWriteTimeUtc.Ticks));

        public async Task<UpdateInfo> Check(CancellationToken stop = default)
        {
            // A new number each time keeps caches on the way from answering with an old release.
            using (var r = await http.GetAsync(Latest("update.txt") + "?t=" + DateTime.UtcNow.Ticks, stop).ConfigureAwait(false))
            {
                r.EnsureSuccessStatusCode();
                return UpdateInfo.Parse(await r.Content.ReadAsStringAsync().ConfigureAwait(false));
            }
        }

        /// <summary>The newest launcher into a file, checked.</summary>
        public async Task FetchLauncher(UpdateInfo info, string to, CancellationToken stop = default)
        {
            using (var r = await http.GetAsync(Asset("v" + info.Version, "RMWLauncher.exe"), stop).ConfigureAwait(false))
            {
                r.EnsureSuccessStatusCode();
                var data = await r.Content.ReadAsByteArrayAsync().ConfigureAwait(false);
                if (Chunker.Hash(data, data.Length) != info.LauncherHash) throw new InvalidDataException("The new launcher arrived damaged.");
                File.WriteAllBytes(to, data);
            }
        }

        /// <summary>
        /// Brings the folder to the newest version. Everything is put together beside the game and checked first, so stopping at any
        /// moment leaves the old version playable, and the next try goes on where this one stopped.
        /// </summary>
        public async Task Update(UpdateInfo info, Action<Progress> tell, CancellationToken stop = default, bool repair = false)
        {
            Directory.CreateDirectory(Stage);
            File.SetAttributes(Meta, File.GetAttributes(Meta) | FileAttributes.Hidden);
            Recover();
            var say = new Progress { Stage = "CHECKING" };
            tell(say);
            byte[] list;
            using (var r = await http.GetAsync(Asset("v" + info.Version, "manifest.gz"), stop).ConfigureAwait(false))
            {
                r.EnsureSuccessStatusCode();
                list = await r.Content.ReadAsByteArrayAsync().ConfigureAwait(false);
            }
            if (Chunker.Hash(list, list.Length) != info.ManifestHash) throw new InvalidDataException("The update list arrived damaged. Try again.");
            var next = Manifest.Load(new MemoryStream(list));
            var now = repair ? null : Installed();

            // What is already on this computer, by content.
            var here = new Dictionary<string, (string path, Chunk c)>();
            foreach (var f in next.Files.Select(f => f.Name).Concat(now?.Files.Select(f => f.Name) ?? new string[0]).Concat(OldLibraries()).Distinct(StringComparer.OrdinalIgnoreCase))
            {
                string path = Path.Combine(Folder, f);
                if (!File.Exists(path)) continue;
                var known = now?.Files.FirstOrDefault(x => x.Name == f);
                var cut = known ?? await Task.Run(() => Chunker.Cut(path, p => { say.Part = p; tell(say); }), stop).ConfigureAwait(false);
                foreach (var c in cut.Chunks) if (!here.ContainsKey(c.Hash)) here[c.Hash] = (path, c);
            }
            if (!HasGame)
                foreach (var path in Extra.Where(File.Exists))
                    foreach (var c in (await Task.Run(() => Chunker.Cut(path, p => { say.Part = p; tell(say); }), stop).ConfigureAwait(false)).Chunks) if (!here.ContainsKey(c.Hash)) here[c.Hash] = (path, c);
            // Files that stay as they are.
            var work = next.Files.Where(f => !Same(f, now, here)).ToList();
            foreach (var stray in Directory.GetFiles(Stage)) if (!work.Any(f => f.Name == Path.GetFileName(stray))) File.Delete(stray);
            long need = work.Where(f => !File.Exists(Path.Combine(Stage, f.Name))).Sum(f => f.Size);
            var drive = new DriveInfo(Path.GetPathRoot(Path.GetFullPath(Folder)));
            if (drive.AvailableFreeSpace < need + (200L << 20)) throw new IOException($"Not enough space on {drive.Name} The update needs {(need + (200L << 20)) / 1e9:0.0} GB free.");

            var missing = new List<(GameFile f, Chunk c)>();
            foreach (var f in work)
            {
                string path = Path.Combine(Stage, f.Name);
                bool begun = File.Exists(path) && new FileInfo(path).Length == f.Size;
                using (var s = new FileStream(path, FileMode.OpenOrCreate, FileAccess.Write, FileShare.ReadWrite)) s.SetLength(f.Size);
                var open = new ConcurrentDictionary<Chunk, bool>(f.Chunks.Select(c => new KeyValuePair<Chunk, bool>(c, true)));
                await Task.Run(() =>
                {
                    long read = 0;
                    void Step(Chunk c) { say.Part = Math.Min(1, (double)Interlocked.Add(ref read, c.Length) / f.Size); if (c.At % 37 == 0) tell(say); }
                    if (begun) Chunker.Each(path, f.Chunks, (c, data) => { if (Chunker.Hash(data, c.Length) == c.Hash) open.TryRemove(c, out _); }, stop);
                    foreach (var source in f.Chunks.Where(c => open.ContainsKey(c) && here.ContainsKey(c.Hash)).GroupBy(c => here[c.Hash].path))
                    {
                        // Read where it lies now, write where it belongs.
                        var pairs = source.Select(c => new Chunk { Hash = c.Hash, At = here[c.Hash].c.At, Length = c.Length }).ToList();
                        var target = source.ToList();
                        var place = new Dictionary<Chunk, Chunk>();
                        for (int i = 0; i < pairs.Count; i++) place[pairs[i]] = target[i];
                        var writers = new ThreadLocal<FileStream>(() => Writer(path), true);
                        try
                        {
                            Chunker.Each(source.Key, pairs, (c, data) =>
                            {
                                if (Chunker.Hash(data, c.Length) != c.Hash) return; // damaged on this computer: download it
                                writers.Value.Position = place[c].At;
                                writers.Value.Write(data, 0, c.Length);
                                open.TryRemove(place[c], out _);
                                Step(c);
                            }, stop);
                        }
                        finally { foreach (var w in writers.Values) w.Dispose(); writers.Dispose(); }
                    }
                }, stop).ConfigureAwait(false);
                missing.AddRange(f.Chunks.Where(open.ContainsKey).Select(c => (f, c)));
            }
            await Download(next, missing, say, tell, stop).ConfigureAwait(false);

            say.Stage = "FINISHING"; say.Part = 1; tell(say);
            stop.ThrowIfCancellationRequested();
            File.WriteAllBytes(Ready + ".new", list);
            if (File.Exists(Ready)) File.Delete(Ready);
            File.Move(Ready + ".new", Ready); // from here on it only goes forward, also after a power cut
            await Task.Run(Recover).ConfigureAwait(false);
            if (Installed()?.Version != info.Version) throw new IOException("The update could not be put in place. Try again.");
        }

        IEnumerable<string> OldLibraries() => Directory.Exists(Folder) ? Directory.GetFiles(Folder, "t6.*.template_release.x86_64.dll").Select(Path.GetFileName) : new string[0];

        bool Same(GameFile f, Manifest now, Dictionary<string, (string path, Chunk c)> here)
        {
            string path = Path.Combine(Folder, f.Name);
            if (!File.Exists(path) || new FileInfo(path).Length != f.Size) return false;
            var old = now?.Files.FirstOrDefault(x => x.Name == f.Name);
            if (old != null) return old.Chunks.Count == f.Chunks.Count && old.Chunks.Zip(f.Chunks, (a, b) => a.Hash == b.Hash).All(x => x);
            return f.Chunks.All(c => here.TryGetValue(c.Hash, out var h) && (h.path == path || f.Chunks.Count == 1) ) && Verify(path, f);
        }

        static bool Verify(string path, GameFile f)
        {
            int good = 0;
            Chunker.Each(path, f.Chunks, (c, data) => { if (Chunker.Hash(data, c.Length) == c.Hash) Interlocked.Increment(ref good); });
            return good == f.Chunks.Count;
        }

        static FileStream Writer(string path) => new FileStream(path, FileMode.Open, FileAccess.Write, FileShare.ReadWrite, 1 << 16);

        sealed class Span { public Pack From; public long Start, End; public List<(GameFile f, Chunk c)> Chunks = new List<(GameFile, Chunk)>(); }

        async Task Download(Manifest next, List<(GameFile f, Chunk c)> missing, Progress say, Action<Progress> tell, CancellationToken stop)
        {
            // Neighbours travel together, up to 8 MB at a time.
            var spans = new List<Span>();
            foreach (var pack in missing.GroupBy(x => x.c.Pack))
            {
                if (pack.Key < 0) throw new InvalidDataException("Damaged update list.");
                Span last = null;
                foreach (var x in pack.OrderBy(x => x.c.Offset))
                {
                    if (last != null && x.c.Offset < last.End) { last.Chunks.Add(x); continue; } // the same piece in two places
                    if (last == null || x.c.Offset - last.End > 4096 || x.c.Offset + x.c.Packed - last.Start > 8 << 20)
                        spans.Add(last = new Span { From = next.Packs[pack.Key], Start = x.c.Offset });
                    last.Chunks.Add(x);
                    last.End = x.c.Offset + x.c.Packed;
                }
            }
            say.Stage = "DOWNLOADING"; say.Part = 0; say.Total = spans.Sum(s => s.End - s.Start); say.Got = 0;
            tell(say);
            if (spans.Count == 0) return;
            long got = 0;
            var recent = new Queue<(double t, long b)>();
            var clock = Stopwatch.StartNew();
            using (var fail = CancellationTokenSource.CreateLinkedTokenSource(stop))
            using (var timer = new Timer(_ =>
            {
                lock (recent)
                {
                    long b = Interlocked.Read(ref got);
                    recent.Enqueue((clock.Elapsed.TotalSeconds, b));
                    while (recent.Count > 20) recent.Dequeue();
                    var first = recent.Peek();
                    double dt = clock.Elapsed.TotalSeconds - first.t;
                    say.Speed = dt > 0.2 ? Math.Max(0, (b - first.b) / dt) : 0;
                    say.Got = Math.Min(b, say.Total); say.Part = (double)say.Got / say.Total;
                    tell(say);
                }
            }, null, 100, 200))
            {
                var queue = new ConcurrentQueue<Span>(spans);
                async Task Worker()
                {
                    while (queue.TryDequeue(out var span))
                        for (int attempt = 1; ; attempt++)
                        {
                            long mine = 0;
                            try
                            {
                                fail.Token.ThrowIfCancellationRequested();
                                await Fetch(span, n => { mine += n; Interlocked.Add(ref got, n); }, fail.Token).ConfigureAwait(false);
                                break;
                            }
                            catch (Exception e) when (!fail.IsCancellationRequested && attempt < 6 && (e is HttpRequestException || e is IOException || e is InvalidDataException || e is OperationCanceledException || e is WebException))
                            {
                                Interlocked.Add(ref got, -mine);
                                await Task.Delay(500 << attempt, fail.Token).ConfigureAwait(false);
                            }
                            catch { fail.Cancel(); throw; }
                        }
                }
                var workers = Enumerable.Range(0, 6).Select(_ => Task.Run(Worker)).ToArray();
                try { await Task.WhenAll(workers).ConfigureAwait(false); }
                catch
                {
                    stop.ThrowIfCancellationRequested();
                    throw workers.Where(w => w.IsFaulted).Select(w => w.Exception.InnerException).FirstOrDefault() ?? new IOException("The download stopped. Try again.");
                }
            }
            say.Got = say.Total; say.Part = 1; tell(say);
        }

        async Task Fetch(Span span, Action<int> count, CancellationToken stop)
        {
            var ask = new HttpRequestMessage(HttpMethod.Get, Asset(span.From.Tag, span.From.Asset));
            ask.Headers.Range = new RangeHeaderValue(span.Start, span.End - 1);
            var data = new byte[span.End - span.Start];
            using (var limit = CancellationTokenSource.CreateLinkedTokenSource(stop))
            {
                limit.CancelAfter(30000); // silent for so long: ask again
                using (var r = await http.SendAsync(ask, HttpCompletionOption.ResponseHeadersRead, limit.Token).ConfigureAwait(false))
                {
                    r.EnsureSuccessStatusCode();
                    if (r.StatusCode != HttpStatusCode.PartialContent) throw new IOException("The download server sent something else than asked.");
                    using (var s = await r.Content.ReadAsStreamAsync().ConfigureAwait(false))
                    using (limit.Token.Register(() => s.Dispose())) // streams of .NET Framework do not listen to the token
                        for (int at = 0; at < data.Length;)
                        {
                            int n;
                            try { n = await s.ReadAsync(data, at, Math.Min(65536, data.Length - at), limit.Token).ConfigureAwait(false); }
                            catch (Exception) when (limit.IsCancellationRequested) { throw new IOException("The connection went silent."); }
                            if (n <= 0) throw new IOException("The connection was cut.");
                            at += n;
                            count(n);
                            limit.CancelAfter(30000);
                        }
                }
            }
            foreach (var file in span.Chunks.GroupBy(x => x.f))
                using (var s = Writer(Path.Combine(Stage, file.Key.Name)))
                    foreach (var (_, c) in file)
                    {
                        int at = (int)(c.Offset - span.Start);
                        var raw = new byte[c.Length];
                        if (c.Packed == c.Length) Buffer.BlockCopy(data, at, raw, 0, c.Length);
                        else raw = Chunker.Inflate(data, at, c.Packed, c.Length);
                        if (Chunker.Hash(raw, raw.Length) != c.Hash) throw new InvalidDataException("A part arrived damaged.");
                        s.Position = c.At;
                        s.Write(raw, 0, raw.Length);
                    }
        }

        /// <summary>Puts a finished download in place. Also ends one that a crash interrupted.</summary>
        void Recover()
        {
            if (!File.Exists(Ready)) return;
            var next = Manifest.Load(Ready);
            string old = Path.Combine(Meta, "old");
            Directory.CreateDirectory(old);
            foreach (var f in next.Files)
            {
                string fresh = Path.Combine(Stage, f.Name), target = Path.Combine(Folder, f.Name);
                if (!File.Exists(fresh)) continue;
                if (File.Exists(target)) Away(target, old);
                File.Move(fresh, target);
            }
            // Libraries of earlier versions are never used again.
            foreach (var name in OldLibraries().ToList()) if (!next.Files.Any(f => f.Name == name)) Away(Path.Combine(Folder, name), old);
            if (File.Exists(Listed)) File.Delete(Listed);
            File.Copy(Ready, Listed);
            File.WriteAllText(Stamps, StampsOf(next));
            File.Delete(Ready);
            foreach (var dir in new[] { old, Stage }) try { Directory.Delete(dir, true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }

        static void Away(string file, string old)
        {
            string to = Path.Combine(old, Path.GetFileName(file) + "." + DateTime.UtcNow.Ticks);
            for (int i = 0; ; i++)
                try { File.Move(file, to); return; }
                catch (IOException) when (i < 10) { Thread.Sleep(200); } // a virus scanner, or the game is just closing
        }
    }
}
