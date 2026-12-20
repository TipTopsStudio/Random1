using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;

namespace Rmw
{
    /// <summary>
    /// Makes the files of a GitHub release: only the chunks that no earlier release has, the list of the whole version and update.txt.
    /// Pack.exe out=folder version=1.0.1 launcher=RMWLauncher.exe launcher-version=1.0.1 notes=notes.txt [before=manifest.gz] file file file...
    /// </summary>
    static class Program
    {
        const long PackLimit = 1000L << 20; // GitHub takes files below 2 GB

        static int Main(string[] args)
        {
            try { Run(args); return 0; }
            catch (Exception e) { Console.Error.WriteLine("FAILED: " + e.Message); return 1; }
        }

        static void Run(string[] args)
        {
            var set = args.Where(a => a.Contains("=") && !File.Exists(a)).ToDictionary(a => a.Split('=')[0], a => a.Substring(a.IndexOf('=') + 1));
            var paths = args.Where(a => !a.Contains("=") || File.Exists(a)).ToList();
            string outDir = set["out"], version = set["version"], tag = "v" + version;
            System.Version.Parse(version);
            Directory.CreateDirectory(outDir);
            var m = new Manifest { Version = version };
            var known = new Dictionary<string, Chunk>();
            if (set.TryGetValue("before", out var before) && File.Exists(before))
            {
                var old = Manifest.Load(before);
                if (old.Version == version) throw new Exception("Version " + version + " was already published.");
                m.Packs.AddRange(old.Packs);
                foreach (var c in old.Files.SelectMany(f => f.Chunks)) known[c.Hash] = c;
            }
            FileStream pack = null;
            long fresh = 0, total = 0;
            foreach (var path in paths)
            {
                var file = Chunker.Cut(path);
                Manifest.Plain(file.Name);
                using (var s = File.OpenRead(path))
                {
                    var data = new byte[Chunker.Largest];
                    foreach (var batch in file.Chunks.Select((c, i) => (c, i)).GroupBy(x => x.i / 256, x => x.c))
                    {
                        var work = new List<(Chunk c, byte[] raw)>();
                        foreach (var c in batch)
                        {
                            total += c.Length;
                            if (known.TryGetValue(c.Hash, out var k)) { if (k != c) (c.Pack, c.Offset, c.Packed) = (k.Pack, k.Offset, k.Packed); if (k.Pack >= 0) continue; }
                            if (!known.ContainsKey(c.Hash))
                            {
                                var raw = new byte[c.Length];
                                s.Position = c.At;
                                if (!Chunker.Fill(s, raw, c.Length)) throw new IOException("Could not read " + path);
                                known[c.Hash] = c;
                                work.Add((c, raw));
                            }
                        }
                        foreach (var (c, raw, small) in work.AsParallel().AsOrdered().WithDegreeOfParallelism(Math.Max(2, Environment.ProcessorCount / 2)).Select(x => (x.c, x.raw, Chunker.Deflate(x.raw, x.raw.Length))))
                        {
                            var best = small.Length < raw.Length ? small : raw;
                            if (pack == null || pack.Position + best.Length > PackLimit)
                            {
                                pack?.Dispose();
                                m.Packs.Add(new Pack { Tag = tag, Asset = "game-" + version + "-" + (m.Packs.Count(p => p.Tag == tag) + 1) + ".pack" });
                                pack = File.Create(Path.Combine(outDir, m.Packs.Last().Asset));
                            }
                            (c.Pack, c.Offset, c.Packed) = (m.Packs.Count - 1, pack.Position, best.Length);
                            pack.Write(best, 0, best.Length);
                            fresh += best.Length;
                        }
                        // The same chunk twice in one batch: the second one learns its place now.
                        foreach (var c in batch) (c.Pack, c.Offset, c.Packed) = (known[c.Hash].Pack, known[c.Hash].Offset, known[c.Hash].Packed);
                    }
                }
                m.Files.Add(file);
            }
            pack?.Dispose();
            // Packs nothing uses any more need not be listed, but the numbers would change: keep them.
            string list = Path.Combine(outDir, "manifest.gz");
            m.Save(list);
            Manifest.Load(list);
            var text = new StringBuilder("RMW 1\n");
            text.Append("version\t" + version + "\n");
            text.Append("date\t" + DateTime.UtcNow.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) + "\n");
            text.Append("manifest\t" + Chunker.HashFile(list) + "\n");
            if (set.TryGetValue("launcher", out var exe))
            {
                string copy = Path.Combine(outDir, "RMWLauncher.exe");
                File.Copy(exe, copy, true);
                text.Append("launcher\t" + set["launcher-version"] + "\t" + Chunker.HashFile(copy) + "\n");
            }
            if (set.TryGetValue("notes", out var notes))
                foreach (var line in File.ReadAllLines(notes)) if (line.Trim().Length > 0) text.Append("note\t" + line.Trim().Replace('\t', ' ') + "\n");
            File.WriteAllText(Path.Combine(outDir, "update.txt"), text.ToString(), new UTF8Encoding(false));
            Console.WriteLine(FormattableString.Invariant($"Version {version}: {total / 1e6:0} MB, new in this release {fresh / 1e6:0.0} MB, {m.Files.Sum(f => f.Chunks.Count)} chunks, {m.Packs.Count} packs."));
        }
    }
}
