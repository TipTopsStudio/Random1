using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;

namespace Rmw
{
    /// <summary>A piece of a file. Pack, Offset and Packed say where a release keeps it.</summary>
    public sealed class Chunk
    {
        public string Hash;
        public long At;        // in the finished file
        public int Length;
        public int Pack = -1;
        public long Offset;
        public int Packed;     // same as Length: stored as it is
    }

    public sealed class GameFile
    {
        public string Name;
        public long Size;
        public List<Chunk> Chunks = new List<Chunk>();
    }

    public sealed class Pack
    {
        public string Tag;
        public string Asset;
    }

    /// <summary>What a version consists of. Its chunks can be in the packs of earlier releases.</summary>
    public sealed class Manifest
    {
        public string Version = "";
        public List<Pack> Packs = new List<Pack>();
        public List<GameFile> Files = new List<GameFile>();

        public void Save(string path)
        {
            string fresh = path + ".new";
            using (var zip = new GZipStream(File.Create(fresh), CompressionLevel.Optimal))
            using (var w = new StreamWriter(zip, new UTF8Encoding(false)) { NewLine = "\n" })
            {
                w.WriteLine("RMW 1");
                w.WriteLine("version\t" + Version);
                foreach (var p in Packs) w.WriteLine("pack\t" + p.Tag + "\t" + p.Asset);
                foreach (var f in Files)
                {
                    w.WriteLine("file\t" + f.Name + "\t" + f.Size.ToString(CultureInfo.InvariantCulture));
                    foreach (var c in f.Chunks) w.WriteLine(FormattableString.Invariant($"{c.Hash}\t{c.Length}\t{c.Pack}\t{c.Offset}\t{c.Packed}"));
                }
            }
            if (File.Exists(path)) File.Delete(path);
            File.Move(fresh, path);
        }

        public static Manifest Load(string path) { using (var s = File.OpenRead(path)) return Load(s); }

        public static Manifest Load(Stream from)
        {
            var m = new Manifest();
            using (var zip = new GZipStream(from, CompressionMode.Decompress))
            using (var r = new StreamReader(zip, Encoding.UTF8))
            {
                if (r.ReadLine() != "RMW 1") throw new InvalidDataException("This update needs a newer launcher.");
                GameFile file = null;
                long at = 0;
                for (string line; (line = r.ReadLine()) != null;)
                {
                    var p = line.Split('\t');
                    if (p[0] == "version") m.Version = p[1];
                    else if (p[0] == "pack") m.Packs.Add(new Pack { Tag = Plain(p[1]), Asset = Plain(p[2]) });
                    else if (p[0] == "file") { file = new GameFile { Name = Plain(p[1]), Size = Number(p[2]) }; m.Files.Add(file); at = 0; }
                    else if (p.Length == 5 && file != null)
                    {
                        var c = new Chunk { Hash = p[0], At = at, Length = (int)Number(p[1]), Pack = int.Parse(p[2], CultureInfo.InvariantCulture), Offset = Number(p[3]), Packed = (int)Number(p[4]) };
                        if (c.Length > Chunker.Largest || c.Packed > Chunker.Largest || c.Pack >= m.Packs.Count) throw new InvalidDataException("Damaged update list.");
                        file.Chunks.Add(c);
                        at += c.Length;
                    }
                    else throw new InvalidDataException("Damaged update list.");
                }
            }
            if (m.Files.Count == 0 || m.Files.Any(f => f.Chunks.Sum(c => (long)c.Length) != f.Size)) throw new InvalidDataException("Damaged update list.");
            return m;
        }

        static long Number(string s) => long.Parse(s, NumberStyles.None, CultureInfo.InvariantCulture);

        /// <summary>Names only: nothing in a list may write outside of the game's folder.</summary>
        public static string Plain(string name)
        {
            if (string.IsNullOrEmpty(name) || name.StartsWith(".") || name.EndsWith(".") || name.Any(c => !(char.IsLetterOrDigit(c) && c < 128) && "._- ".IndexOf(c) < 0))
                throw new InvalidDataException("Bad name in the update list.");
            return name;
        }
    }

    /// <summary>Cuts a file where its content says so. A change only touches the pieces around it, even if everything behind it moves.</summary>
    public static class Chunker
    {
        public const int Smallest = 64 << 10, Largest = 1 << 20;
        const ulong Mask = 0xFFFFUL << 46; // a cut about every 64 KB after the smallest size
        static readonly ulong[] Gear = MakeGear();

        static ulong[] MakeGear()
        {
            var gear = new ulong[256];
            ulong x = 0x9E3779B97F4A7C15;
            for (int i = 0; i < 256; i++)
            {
                x += 0x9E3779B97F4A7C15;
                ulong z = x;
                z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9;
                z = (z ^ (z >> 27)) * 0x94D049BB133111EB;
                gear[i] = z ^ (z >> 31);
            }
            return gear;
        }

        public static GameFile Cut(string path, Action<double> progress = null)
        {
            var file = new GameFile { Name = Path.GetFileName(path), Size = new FileInfo(path).Length };
            var buffer = new byte[4 << 20];
            ulong h = 0;
            long start = 0, pos = 0;
            using (var s = Open(path))
            {
                for (int n; (n = s.Read(buffer, 0, buffer.Length)) > 0;)
                {
                    for (int i = 0; i < n; i++)
                    {
                        h = (h << 1) + Gear[buffer[i]];
                        long length = pos + i + 1 - start;
                        if (length >= Smallest && ((h & Mask) == 0 || length >= Largest))
                        {
                            file.Chunks.Add(new Chunk { At = start, Length = (int)length });
                            start += length;
                        }
                    }
                    pos += n;
                    progress?.Invoke(0.5 * pos / Math.Max(1, file.Size));
                }
            }
            if (pos > start) file.Chunks.Add(new Chunk { At = start, Length = (int)(pos - start) });
            int done = 0;
            Each(path, file.Chunks, (c, data) =>
            {
                c.Hash = Hash(data, c.Length);
                int d = System.Threading.Interlocked.Increment(ref done);
                if (d % 200 == 0) progress?.Invoke(0.5 + 0.5 * d / file.Chunks.Count);
            });
            return file;
        }

        /// <summary>Reads the chunks of a file on a few threads. A chunk that cannot be read in full is skipped.</summary>
        public static void Each(string path, IList<Chunk> chunks, Action<Chunk, byte[]> act, System.Threading.CancellationToken stop = default)
        {
            Parallel.For(0, chunks.Count, new ParallelOptions { MaxDegreeOfParallelism = Math.Min(4, Environment.ProcessorCount), CancellationToken = stop },
                () => (Open(path), new byte[Largest]),
                (i, _, local) =>
                {
                    var c = chunks[i];
                    local.Item1.Position = c.At;
                    if (Fill(local.Item1, local.Item2, c.Length)) act(c, local.Item2);
                    return local;
                },
                local => local.Item1.Dispose());
        }

        static FileStream Open(string path) => new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete, 1 << 16);

        public static bool Fill(Stream s, byte[] into, int count)
        {
            for (int got = 0; got < count;)
            {
                int n = s.Read(into, got, count - got);
                if (n <= 0) return false;
                got += n;
            }
            return true;
        }

        [ThreadStatic] static SHA256 sha;

        public static string Hash(byte[] data, int count)
        {
            if (sha == null) sha = new SHA256Cng();
            return Hex(sha.ComputeHash(data, 0, count));
        }

        public static string HashFile(string path) { using (var s = Open(path)) using (var one = new SHA256Cng()) return Hex(one.ComputeHash(s)); }

        public static string Hex(byte[] bytes) => BitConverter.ToString(bytes).Replace("-", "").ToLowerInvariant();

        public static byte[] Deflate(byte[] data, int count)
        {
            var o = new MemoryStream();
            using (var d = new DeflateStream(o, CompressionLevel.Optimal, true)) d.Write(data, 0, count);
            return o.ToArray();
        }

        public static byte[] Inflate(byte[] data, int at, int count, int length)
        {
            var o = new byte[length];
            using (var d = new DeflateStream(new MemoryStream(data, at, count), CompressionMode.Decompress))
                if (!Fill(d, o, length)) throw new InvalidDataException("Damaged download.");
            return o;
        }
    }
}
