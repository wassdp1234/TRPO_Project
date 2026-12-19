using System;
using System.IO;

// Процедурный генератор музыки и SFX для прототипа "Пепельный Обет".
// Запуск: dotnet run --project tools/audio_gen -- <папка вывода>
// Всё синтезируется в 16-bit mono 22050 Hz WAV, без внешних библиотек.

enum Wave { Sine, Triangle, Square, Saw }

class Synth
{
    public const int Rate = 22050;
    public double[] Buf;
    readonly Random rng = new Random(1337);

    public Synth(double seconds)
    {
        Buf = new double[Math.Max(1, (int)(seconds * Rate))];
    }

    public double Length => Buf.Length / (double)Rate;

    static double WaveValue(Wave w, double phase)
    {
        phase -= Math.Floor(phase);
        return w switch
        {
            Wave.Sine => Math.Sin(phase * Math.PI * 2),
            Wave.Triangle => 1.0 - 4.0 * Math.Abs(phase - 0.5),
            Wave.Square => phase < 0.5 ? 1.0 : -1.0,
            Wave.Saw => 2.0 * phase - 1.0,
            _ => 0.0
        };
    }

    static double NoteFreq(int midi) => 440.0 * Math.Pow(2.0, (midi - 69) / 12.0);

    public void Note(double start, double dur, int midi, Wave wave, double amp,
                     double attack = 0.008, double release = 0.08, double detune = 0.0,
                     double vibrato = 0.0)
    {
        int i0 = (int)(start * Rate);
        int total = (int)((dur + release) * Rate);
        double f = NoteFreq(midi);
        for (int i = 0; i < total; i++)
        {
            int idx = i0 + i;
            if (idx < 0 || idx >= Buf.Length) continue;
            double t = i / (double)Rate;
            double env;
            if (t < attack) env = t / attack;
            else if (t < dur) env = 1.0;
            else env = Math.Max(0.0, 1.0 - (t - dur) / release);
            if (env <= 0) continue;
            double vib = vibrato > 0 ? 1.0 + vibrato * Math.Sin(t * 2 * Math.PI * 5.5) : 1.0;
            double ph = f * vib * t + detune * f * t * 0.5;
            Buf[idx] += WaveValue(wave, ph) * amp * env;
        }
    }

    public void Sweep(double start, double dur, double f1, double f2, Wave wave, double amp)
    {
        int i0 = (int)(start * Rate);
        int total = (int)(dur * Rate);
        for (int i = 0; i < total; i++)
        {
            int idx = i0 + i;
            if (idx >= Buf.Length) break;
            double t = i / (double)Rate;
            double k = t / Math.Max(0.0001, dur);
            double f = f1 * Math.Pow(f2 / f1, k);
            double env = Math.Pow(1.0 - k, 1.6) * Math.Min(1.0, t / 0.004);
            Buf[idx] += WaveValue(wave, f * t) * amp * env;
        }
    }

    public void Noise(double start, double dur, double amp, double decay = 2.0, bool bright = false)
    {
        int i0 = (int)(start * Rate);
        int total = (int)(dur * Rate);
        double prev = 0;
        for (int i = 0; i < total; i++)
        {
            int idx = i0 + i;
            if (idx >= Buf.Length) break;
            double t = i / (double)Rate;
            double k = t / Math.Max(0.0001, dur);
            double env = Math.Pow(1.0 - k, decay);
            double n = rng.NextDouble() * 2.0 - 1.0;
            if (bright)
            {
                double hi = n - prev;
                prev = n;
                n = hi * 0.7;
            }
            Buf[idx] += n * amp * env;
        }
    }

    public void Kick(double start, double amp = 0.4)
    {
        int i0 = (int)(start * Rate);
        int total = (int)(0.18 * Rate);
        for (int i = 0; i < total; i++)
        {
            int idx = i0 + i;
            if (idx >= Buf.Length) break;
            double t = i / (double)Rate;
            double k = t / 0.18;
            double f = 130.0 * Math.Pow(40.0 / 130.0, Math.Min(1.0, k * 2.5));
            double env = Math.Pow(1.0 - k, 2.2);
            Buf[idx] += Math.Sin(2 * Math.PI * f * t) * amp * env;
        }
    }

    public void Snare(double start, double amp = 0.2)
    {
        Noise(start, 0.13, amp, 2.5, false);
        Note(start, 0.04, 52, Wave.Triangle, amp * 0.9, 0.002, 0.05);
    }

    public void Hat(double start, double amp = 0.08, double dur = 0.035)
    {
        Noise(start, dur, amp, 3.5, true);
    }

    public void Finish(double peakTarget = 0.82, bool loopFade = false)
    {
        double peak = 0.0001;
        foreach (var v in Buf) peak = Math.Max(peak, Math.Abs(v));
        double scale = peakTarget / peak;
        for (int i = 0; i < Buf.Length; i++) Buf[i] *= scale;
        if (loopFade)
        {
            int fade = (int)(0.004 * Rate);
            for (int i = 0; i < fade; i++)
            {
                double k = i / (double)fade;
                Buf[i] *= k;
                Buf[Buf.Length - 1 - i] *= k;
            }
        }
    }

    public void WriteWav(string path)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using var fs = new FileStream(path, FileMode.Create, FileAccess.Write);
        using var bw = new BinaryWriter(fs);
        int dataSize = Buf.Length * 2;
        bw.Write("RIFF"u8.ToArray());
        bw.Write(36 + dataSize);
        bw.Write("WAVE"u8.ToArray());
        bw.Write("fmt "u8.ToArray());
        bw.Write(16);
        bw.Write((short)1);
        bw.Write((short)1);
        bw.Write(Rate);
        bw.Write(Rate * 2);
        bw.Write((short)2);
        bw.Write((short)16);
        bw.Write("data"u8.ToArray());
        bw.Write(dataSize);
        foreach (var s in Buf)
        {
            double v = Math.Clamp(s, -1.0, 1.0);
            bw.Write((short)(v * 32767));
        }
    }
}

class Chord
{
    public int Root;
    public bool Minor;
    public Chord(int root, bool minor) { Root = root; Minor = minor; }
    public int[] Tones => new[] { Root, Root + (Minor ? 3 : 4), Root + 7 };
}

class Program
{
    static int Main(string[] args)
    {
        string outDir = args.Length > 0 ? args[0] : "audio";
        Directory.CreateDirectory(outDir);

        MakeMenu(Path.Combine(outDir, "music_menu.wav"));
        MakeWastes(Path.Combine(outDir, "music_wastes.wav"));
        MakeMines(Path.Combine(outDir, "music_mines.wav"));
        MakeVow(Path.Combine(outDir, "music_vow.wav"));
        MakeTower(Path.Combine(outDir, "music_tower.wav"));
        MakeBoss(Path.Combine(outDir, "music_boss.wav"));
        MakeBossRage(Path.Combine(outDir, "music_boss_rage.wav"));
        MakeAmbients(outDir);

        MakeSfx(outDir);
        Console.WriteLine("Готово: музыка и SFX записаны в " + Path.GetFullPath(outDir));
        return 0;
    }

    static void MusicLoop(string path, double bpm, int bars, Chord[] progression,
                          string style, int seed)
    {
        double beat = 60.0 / bpm;
        double bar = beat * 4;
        var s = new Synth(bars * bar + 0.05);
        int chordCount = progression.Length;
        bool isBoss = style == "boss" || style == "boss_rage";

        for (int b = 0; b < bars; b++)
        {
            var chord = progression[b % chordCount];
            double t0 = b * bar;
            var tones = chord.Tones;

            // --- подложка-пад ---
            foreach (int note in new[] { tones[0] + 12, tones[1] + 12, tones[2] + 12 })
                s.Note(t0, bar * 0.94, note, Wave.Triangle,
                       style == "menu" ? 0.075 : 0.05, 0.3, 0.5, 0.0, 0.004);

            // --- бас ---
            if (style == "mines" || isBoss)
            {
                for (int e = 0; e < 8; e++)
                {
                    int note = chord.Root - 24 + (e % 4 == 3 ? 7 : 0);
                    double amp = isBoss ? 0.20 : 0.17;
                    s.Note(t0 + e * beat * 0.5, beat * 0.42, note, Wave.Saw, amp, 0.004, 0.03);
                }
            }
            else if (style == "menu" || style == "vow" || style == "tower")
            {
                s.Note(t0, bar * 0.72, chord.Root - 24, Wave.Sine, 0.18, 0.03, 0.35);
                s.Note(t0 + bar * 0.5, bar * 0.38, chord.Root - 19, Wave.Sine, 0.09, 0.03, 0.28);
            }
            else
            {
                for (int e = 0; e < 4; e++)
                {
                    int note = chord.Root - 24 + (e % 2 == 1 ? 7 : 0);
                    s.Note(t0 + e * beat, beat * 0.8, note, Wave.Triangle, 0.16, 0.01, 0.08);
                }
            }

            // --- арпеджио / колокольчики ---
            if (style == "menu")
            {
                int[] seq = { 0, 1, 2, 1, 2, 0, 1, 2 };
                for (int e = 0; e < 8; e++)
                {
                    int note = tones[seq[e]] + 12;
                    s.Note(t0 + e * beat * 0.5 + 0.01, beat * 0.9, note, Wave.Sine, 0.045, 0.02, 0.5);
                }
            }
            else if (style == "vow")
            {
                int[] seq = { 0, 2, 1, 2, 0, 2, 1, 2 };
                for (int e = 0; e < 4; e++)
                {
                    int note = tones[seq[e]] + (e >= 2 ? 24 : 12);
                    s.Note(t0 + e * beat + (e % 2 == 1 ? beat * 0.25 : 0), beat * 1.6,
                           note, Wave.Sine, 0.055, 0.01, 1.2);
                }
            }
            else if (style == "tower")
            {
                // Башня Обета: торжественное арпеджио-колокольчик и высокий гонг.
                int[] seqT = { 0, 2, 1, 2, 0, 2, 1, 2 };
                for (int e = 0; e < 8; e++)
                {
                    int note = tones[seqT[e]] + (e >= 4 ? 24 : 12);
                    s.Note(t0 + e * beat * 0.5 + 0.01, beat * 0.95, note, Wave.Triangle, 0.05, 0.012, 0.7);
                }
                s.Note(t0 + beat * 3.5, beat * 0.9, tones[2] + 24, Wave.Sine, 0.045, 0.02, 0.9);
            }
            else
            {
                int[] seq = { 0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 2, 1, 0, 2 };
                int steps = (style == "mines" || style == "boss_rage") ? 16 : 8;
                for (int e = 0; e < steps; e++)
                {
                    int note = tones[seq[e % seq.Length]] + 12;
                    double amp = isBoss ? 0.05 : 0.042;
                    s.Note(t0 + e * (bar / steps), bar / steps * 0.62, note,
                           isBoss ? Wave.Square : Wave.Triangle, amp, 0.006, 0.08);
                }
            }

            // --- мелодические акценты ---
            int melodyIndex = (b + seed) % 4;
            if (style == "wastes" && melodyIndex == 1)
            {
                s.Note(t0 + beat * 3, beat * 1.5, tones[2] + 12, Wave.Sine, 0.10, 0.02, 0.4);
                s.Note(t0 + beat * 3.5, beat * 0.4, tones[1] + 24, Wave.Sine, 0.05, 0.01, 0.15);
            }
            if (style == "mines" && melodyIndex % 2 == 0)
            {
                s.Note(t0 + beat * 2.5, beat * 0.8, tones[2] + 24, Wave.Square, 0.058, 0.005, 0.12);
                s.Note(t0 + beat * 3.5, beat * 0.35, tones[1] + 24, Wave.Square, 0.045, 0.005, 0.1);
            }
            if (style == "tower" && melodyIndex % 2 == 0)
            {
                s.Note(t0 + beat * 2, beat * 1.2, tones[1] + 12, Wave.Sine, 0.07, 0.02, 0.8);
                s.Note(t0 + beat * 3, beat * 0.5, tones[2] + 24, Wave.Sine, 0.04, 0.01, 0.4);
            }
            if (isBoss)
            {
                int stab = b % 2 == 0 ? tones[2] : tones[1];
                s.Note(t0 + beat * 3.5, beat * 0.3, stab + 24, Wave.Saw, 0.06, 0.004, 0.08);
                s.Note(t0 + beat * 3.5, beat * 0.3, stab + 12, Wave.Square, 0.04, 0.004, 0.08);
            }

            // --- ритм ---
            switch (style)
            {
                case "wastes":
                    s.Kick(t0, 0.32);
                    s.Kick(t0 + beat * 2, 0.28);
                    s.Snare(t0 + beat, 0.16);
                    s.Snare(t0 + beat * 3, 0.19);
                    for (int h = 0; h < 8; h++)
                        s.Hat(t0 + h * beat * 0.5, h % 2 == 0 ? 0.055 : 0.03);
                    break;
                case "mines":
                    s.Kick(t0, 0.34);
                    s.Kick(t0 + beat * 2.5, 0.26);
                    s.Snare(t0 + beat, 0.15);
                    s.Snare(t0 + beat * 3, 0.18);
                    for (int h = 0; h < 16; h++)
                        s.Hat(t0 + h * beat * 0.25, h % 4 == 0 ? 0.06 : 0.032);
                    s.Noise(t0 + beat * 3.75, 0.05, 0.05, 2.0, true);
                    break;
                case "vow":
                    s.Kick(t0, 0.22);
                    if (b % 2 == 1) s.Kick(t0 + beat * 2, 0.16);
                    s.Noise(t0 + beat * 3.5, 0.12, 0.055, 1.2, true);
                    break;
                case "tower":
                    s.Kick(t0, 0.26);
                    s.Kick(t0 + beat * 2, 0.18);
                    s.Noise(t0 + beat * 3, 0.35, 0.045, 0.9, false);
                    for (int h = 0; h < 8; h++)
                        s.Hat(t0 + h * beat * 0.5, h % 2 == 0 ? 0.045 : 0.022);
                    break;
                case "boss":
                    for (int k = 0; k < 4; k++) s.Kick(t0 + k * beat, k == 0 ? 0.42 : 0.34);
                    s.Snare(t0 + beat, 0.2);
                    s.Snare(t0 + beat * 3, 0.22);
                    for (int h = 0; h < 8; h++)
                        s.Hat(t0 + h * beat * 0.5, h % 2 == 0 ? 0.06 : 0.035);
                    if (b % 4 == 3) s.Noise(t0 + beat * 3.5, 0.22, 0.10, 1.4, false);
                    break;
                case "boss_rage":
                    for (int k = 0; k < 8; k++) s.Kick(t0 + k * beat * 0.5, k % 2 == 0 ? 0.44 : 0.26);
                    s.Snare(t0 + beat, 0.22);
                    s.Snare(t0 + beat * 2.5, 0.16);
                    s.Snare(t0 + beat * 3, 0.24);
                    for (int h = 0; h < 16; h++)
                        s.Hat(t0 + h * beat * 0.25, h % 4 == 0 ? 0.065 : 0.034);
                    if (b % 2 == 1) s.Noise(t0 + beat * 3.5, 0.25, 0.11, 1.3, false);
                    break;
                case "menu":
                    if (b % 2 == 0) s.Kick(t0, 0.12);
                    break;
            }
        }

        s.Finish(0.78, true);
        s.WriteWav(path);
    }

    static void MakeMenu(string path)
    {
        var prog = new[] { new Chord(57, true), new Chord(53, false), new Chord(50, true), new Chord(52, false) };
        MusicLoop(path, 72, 8, prog, "menu", 0);
    }

    static void MakeWastes(string path)
    {
        var prog = new[] { new Chord(50, true), new Chord(46, false), new Chord(53, false), new Chord(48, false) };
        MusicLoop(path, 100, 8, prog, "wastes", 1);
    }

    static void MakeMines(string path)
    {
        var prog = new[] { new Chord(52, true), new Chord(48, false), new Chord(55, false), new Chord(50, false) };
        MusicLoop(path, 116, 8, prog, "mines", 2);
    }

    static void MakeVow(string path)
    {
        var prog = new[] { new Chord(49, true), new Chord(45, false), new Chord(52, false), new Chord(47, false) };
        MusicLoop(path, 88, 8, prog, "vow", 3);
    }

    static void MakeTower(string path)
    {
        // Башня Обета: 108 BPM, Dm — A — C — G, торжественный колокольный мотив.
        var prog = new[] { new Chord(50, true), new Chord(45, false), new Chord(48, false), new Chord(43, false) };
        MusicLoop(path, 108, 8, prog, "tower", 4);
    }

    static void MakeBoss(string path)
    {
        var prog = new[] { new Chord(53, true), new Chord(49, false), new Chord(46, false), new Chord(48, false) };
        MusicLoop(path, 144, 16, prog, "boss", 0);
    }

    static void MakeBossRage(string path)
    {
        var prog = new[] { new Chord(53, true), new Chord(49, false), new Chord(46, false), new Chord(48, false) };
        MusicLoop(path, 152, 16, prog, "boss_rage", 1);
    }

    static void MakeAmbients(string dir)
    {
        MakeAmbient(Path.Combine(dir, "amb_wastes.wav"), "wastes");
        MakeAmbient(Path.Combine(dir, "amb_mines.wav"), "mines");
        MakeAmbient(Path.Combine(dir, "amb_vow.wav"), "vow");
        MakeAmbient(Path.Combine(dir, "amb_tower.wav"), "tower");
    }

    static void MakeAmbient(string path, string kind)
    {
        var s = new Synth(8.0);
        for (int i = 0; i < 32; i++)
        {
            double t0 = i * 0.25;
            if (kind == "wastes")
            {
                s.Noise(t0, 0.6, 0.05, 0.6, false);
                if (i % 8 == 0) s.Note(t0, 1.4, 38, Wave.Sine, 0.05, 0.4, 0.8);
            }
            else if (kind == "mines")
            {
                if (i % 2 == 0) s.Noise(t0, 0.18, 0.035, 2.2, true);
                if (i % 16 == 3) s.Note(t0, 1.8, 45, Wave.Sine, 0.045, 0.5, 1.0);
                if (i % 16 == 11) s.Note(t0, 0.5, 74, Wave.Triangle, 0.02, 0.005, 0.4);
            }
            else if (kind == "vow")
            {
                s.Noise(t0, 0.8, 0.035, 0.5, false);
                if (i % 8 == 4) s.Note(t0, 2.0, 50, Wave.Sine, 0.04, 0.6, 1.2, 0.0, 0.005);
                if (i % 8 == 0) s.Note(t0, 1.5, 62, Wave.Triangle, 0.022, 0.5, 1.0);
            }
            else
            {
                // Башня Обета: гул залов, редкие удары колокола и шорох знамён.
                if (i % 16 == 0) s.Note(t0, 3.2, 38, Wave.Sine, 0.06, 0.7, 1.6, 0.0, 0.004);
                if (i % 8 == 2) s.Note(t0, 2.4, 62, Wave.Sine, 0.03, 0.5, 1.4, 0.0, 0.004);
                if (i % 16 == 6) s.Note(t0, 1.2, 69, Wave.Triangle, 0.022, 0.02, 0.8);
                if (i % 8 == 5) s.Noise(t0, 0.9, 0.03, 0.45, false);
            }
        }
        s.Finish(0.35, true);
        s.WriteWav(path);
    }

    static void MakeSfx(string dir)
    {
        void Save(string name, Action<Synth> build, double seconds, double peak = 0.8)
        {
            var s = new Synth(seconds);
            build(s);
            s.Finish(peak, false);
            s.WriteWav(Path.Combine(dir, "sfx_" + name + ".wav"));
        }

        Save("shoot", s => { s.Sweep(0, 0.10, 880, 320, Wave.Square, 0.35); s.Noise(0, 0.03, 0.06, 3, true); }, 0.14, 0.6);
        Save("boss_shot", s => { s.Sweep(0, 0.18, 420, 120, Wave.Saw, 0.4); s.Noise(0, 0.05, 0.08, 2, false); }, 0.22, 0.65);
        Save("hit", s => { s.Noise(0, 0.07, 0.45, 2.5, false); s.Note(0, 0.03, 43, Wave.Square, 0.2, 0.002, 0.04); }, 0.12, 0.7);
        Save("hurt", s => { s.Sweep(0, 0.22, 300, 70, Wave.Saw, 0.45); s.Noise(0, 0.1, 0.15, 1.5, false); }, 0.28, 0.8);
        Save("pickup", s => { s.Note(0, 0.05, 84, Wave.Sine, 0.4, 0.003, 0.06); s.Note(0.05, 0.08, 91, Wave.Sine, 0.32, 0.003, 0.1); }, 0.16, 0.7);
        Save("coin", s => { s.Note(0, 0.045, 88, Wave.Square, 0.28, 0.002, 0.04); s.Note(0.05, 0.09, 95, Wave.Square, 0.24, 0.002, 0.08); }, 0.16, 0.65);
        Save("item", s => { s.Note(0, 0.12, 76, Wave.Triangle, 0.3, 0.004, 0.2); s.Note(0.08, 0.16, 83, Wave.Sine, 0.26, 0.004, 0.25); s.Note(0.16, 0.22, 88, Wave.Sine, 0.22, 0.004, 0.3); }, 0.42, 0.7);
        Save("levelup", s => { s.Note(0, 0.1, 72, Wave.Square, 0.28, 0.003, 0.05); s.Note(0.09, 0.1, 76, Wave.Square, 0.28, 0.003, 0.05); s.Note(0.18, 0.1, 79, Wave.Square, 0.3, 0.003, 0.05); s.Note(0.27, 0.3, 84, Wave.Triangle, 0.35, 0.005, 0.3); }, 0.62, 0.75);
        Save("dash", s => { s.Noise(0, 0.16, 0.35, 1.2, true); s.Sweep(0, 0.14, 500, 140, Wave.Triangle, 0.12); }, 0.2, 0.5);
        Save("explosion", s => { s.Noise(0, 0.4, 0.5, 1.7, false); s.Sweep(0, 0.35, 90, 30, Wave.Sine, 0.5); }, 0.45, 0.85);
        Save("roar", s => { s.Sweep(0, 0.7, 130, 55, Wave.Saw, 0.42); s.Sweep(0.05, 0.65, 95, 40, Wave.Square, 0.22); s.Noise(0, 0.5, 0.12, 1.2, false); }, 0.78, 0.8);
        Save("gate", s => { s.Note(0, 0.5, 60, Wave.Sine, 0.3, 0.01, 1.0); s.Note(0.1, 0.7, 67, Wave.Sine, 0.25, 0.02, 1.2); s.Note(0.2, 0.6, 72, Wave.Triangle, 0.16, 0.02, 1.0); }, 1.1, 0.65);
        Save("click", s => { s.Sweep(0, 0.045, 1200, 700, Wave.Square, 0.22); }, 0.06, 0.4);
        Save("craft", s => { s.Noise(0, 0.06, 0.3, 2, true); s.Note(0, 0.15, 79, Wave.Square, 0.22, 0.003, 0.05); s.Note(0.14, 0.3, 88, Wave.Sine, 0.28, 0.004, 0.4); }, 0.5, 0.7);
        Save("death", s => { s.Sweep(0, 0.9, 420, 45, Wave.Saw, 0.4); s.Sweep(0.15, 0.8, 300, 35, Wave.Triangle, 0.22); }, 1.0, 0.8);
        Save("victory", s =>
        {
            int[] notes = { 60, 64, 67, 72, 76, 79, 84 };
            for (int i = 0; i < notes.Length; i++)
                s.Note(i * 0.12, 0.3, notes[i], i < 4 ? Wave.Square : Wave.Triangle, 0.26, 0.005, 0.4);
            s.Note(0.9, 1.2, 60, Wave.Triangle, 0.25, 0.03, 1.0);
            s.Note(0.9, 1.2, 64, Wave.Triangle, 0.2, 0.03, 1.0);
            s.Note(0.9, 1.2, 67, Wave.Triangle, 0.2, 0.03, 1.0);
        }, 2.2, 0.8);
        Save("gift", s => { s.Note(0, 0.12, 72, Wave.Sine, 0.3, 0.004, 0.2); s.Note(0.08, 0.14, 79, Wave.Sine, 0.28, 0.004, 0.25); s.Note(0.16, 0.2, 84, Wave.Triangle, 0.26, 0.004, 0.35); s.Note(0.24, 0.35, 88, Wave.Sine, 0.22, 0.004, 0.5); s.Noise(0, 0.25, 0.04, 1.5, true); }, 0.7, 0.7);
        Save("altar", s => { s.Note(0, 0.7, 36, Wave.Saw, 0.3, 0.05, 0.6); s.Note(0.1, 0.7, 43, Wave.Sine, 0.22, 0.08, 0.6); s.Noise(0, 0.5, 0.12, 1.2, false); s.Sweep(0.25, 0.45, 180, 90, Wave.Triangle, 0.16); }, 1.0, 0.75);
        Save("block", s => { s.Note(0, 0.03, 96, Wave.Square, 0.35, 0.001, 0.05); s.Noise(0, 0.05, 0.3, 3.0, true); s.Note(0.01, 0.14, 103, Wave.Triangle, 0.18, 0.002, 0.18); }, 0.2, 0.65);
        Save("heal", s => { s.Note(0, 0.1, 76, Wave.Sine, 0.28, 0.01, 0.2); s.Note(0.09, 0.14, 81, Wave.Sine, 0.26, 0.01, 0.3); s.Note(0.18, 0.3, 88, Wave.Triangle, 0.22, 0.01, 0.5); }, 0.6, 0.6);
        Save("crit", s => { s.Sweep(0, 0.08, 1400, 2100, Wave.Square, 0.3); s.Note(0.02, 0.12, 91, Wave.Triangle, 0.28, 0.002, 0.2); s.Noise(0, 0.06, 0.2, 2.5, true); }, 0.25, 0.7);
        Save("whistle", s => { s.Sweep(0, 0.62, 1500, 520, Wave.Sine, 0.3); s.Sweep(0.05, 0.5, 1480, 540, Wave.Triangle, 0.1); }, 0.7, 0.55);
        Save("campfire", s => { for (int i = 0; i < 6; i++) s.Noise(i * 0.07, 0.045, 0.22, 2.0, true); s.Note(0, 0.4, 55, Wave.Sine, 0.18, 0.03, 0.4); }, 0.55, 0.55);
        Save("fork", s => { s.Note(0, 0.05, 55, Wave.Triangle, 0.32, 0.002, 0.06); s.Note(0.09, 0.05, 62, Wave.Triangle, 0.3, 0.002, 0.06); s.Note(0.2, 0.25, 79, Wave.Sine, 0.24, 0.005, 0.35); }, 0.55, 0.6);
        Save("legendary", s => { int[] ns = { 67, 71, 74, 79, 83, 86 }; for (int i = 0; i < ns.Length; i++) s.Note(i * 0.08, 0.22, ns[i], i < 3 ? Wave.Square : Wave.Triangle, 0.24, 0.004, 0.3); s.Note(0.5, 0.6, 67, Wave.Triangle, 0.22, 0.02, 0.6); }, 1.15, 0.75);
        Save("dodge", s => { s.Noise(0, 0.18, 0.32, 1.1, true); s.Sweep(0, 0.16, 600, 1500, Wave.Sine, 0.2); s.Note(0.1, 0.2, 88, Wave.Sine, 0.2, 0.004, 0.3); }, 0.36, 0.55);
    }
}
