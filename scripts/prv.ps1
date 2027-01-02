# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    prv - Zero-firewall local + mobile live preview with offline QR code & Quick Tunnel (PS 5.1+).
.DESCRIPTION
    Serves a local folder via Python 3 (Static mode) or Cloudflare Pages Wrangler (CF mode, with
    smart KV auto-binding) bound strictly to 127.0.0.1, optionally opens a zero-account cloudflared
    HTTPS Quick Tunnel, renders an offline TrueColor half-block QR code in the terminal, and tears
    down the entire process tree atomically on exit via a Win32 Job Object.
.PARAMETER Target
    Directory path, '.', exact folder name, or unambiguous substring under RootDir (default: '.').
.PARAMETER Port
    Local TCP port on 127.0.0.1 (default: 0 = deterministic per-project 20000..29999; alias: -p).
.PARAMETER CF
    Force Cloudflare Pages mode (wrangler pages dev).
.PARAMETER Static
    Force Python 3 static HTTP server mode.
.PARAMETER KV
    Explicit Cloudflare KV binding name(s), comma-separated or repeated (e.g. -KV DATA).
.PARAMETER LocalOnly
    Skip the cloudflared Quick Tunnel and serve locally only (alias: -L).
.PARAMETER Timeout
    Auto-stop idle public tunnel after N minutes (default: 30; 0 = off).
.PARAMETER Open
    Auto-open the local URL in the default browser once ready (alias: -o).
.PARAMETER Path
    Initial URL route appended to local URL, tunnel URL, and QR code (default: '/').
.PARAMETER Menu
    Open the interactive project picker over RootDir (alias: -m).
.PARAMETER RootDir
    Directory scanned for named/substring targets (default: CTX_ROOT_DIR or %USERPROFILE%\Documents\GitHub).
.PARAMETER Help
    Display the TrueColor command reference and cheat sheet (alias: -h).
.EXAMPLE
    prv
.EXAMPLE
    prv -Menu
.EXAMPLE
    prv my-site -LocalOnly
.EXAMPLE
    prv my-site -Path /admin -Open
.EXAMPLE
    prv my-app -CF -KV DATA
#>
param(
    [Parameter(Position = 0)]
    [string]$Target = '.',

    [Alias('p')]
    [int]$Port = 0,

    [switch]$CF,
    [switch]$Static,

    [string[]]$KV,

    [Alias('L')]
    [switch]$LocalOnly,

    [int]$Timeout = 30,

    [Alias('o')]
    [switch]$Open,

    [string]$Path = '/',

    [Alias('m')]
    [switch]$Menu,

    [string]$RootDir = $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }),

    [Alias('h')]
    [switch]$Help
)

$script:TargetExplicit = $PSBoundParameters.ContainsKey('Target')

$origOutEnc = [Console]::OutputEncoding
$origInEnc  = [Console]::InputEncoding
$origTreatC = $null
$utf8NoBom  = [System.Text.UTF8Encoding]::new($false)
try {
    [Console]::OutputEncoding = $utf8NoBom
    [Console]::InputEncoding  = $utf8NoBom
} catch {}

$script:ExitCode = 0
$script:UseColor = $false
try {
    if (-not [Console]::IsOutputRedirected) {
        if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
        elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
    }
} catch {}
$script:Esc = [char]27

$script:Sym = @{
    Dot   = [char]0x25CF
    Check = [char]0x2713
    Cross = [char]0x2717
    Arrow = [char]0x2192
    Mid   = [char]0x00B7
    Em    = [char]0x2014
    TL    = [char]0x256D
    TR    = [char]0x256E
    BL    = [char]0x2570
    BR    = [char]0x256F
    H     = [char]0x2500
    V     = [char]0x2502
}

$script:Pal = @{
    Cyan   = '38;2;56;189;248'
    Violet = '38;2;167;139;250'
    Green  = '38;2;74;222;128'
    Amber  = '38;2;251;191;36'
    Red    = '38;2;248;113;113'
    Muted  = '38;2;148;163;184'
    Bold   = '1;38;2;248;250;252'
    Dim    = '2'
}

function C {
    param([string]$Style, [string]$Text)
    if (-not $script:UseColor -or [string]::IsNullOrEmpty($Text)) { return $Text }
    return "$($script:Esc)[${Style}m$Text$($script:Esc)[0m"
}

function Strip-Ansi {
    param([AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    return [regex]::Replace($Text, "\x1B\[[0-9;?]*[ -/]*[@-~]", '')
}

function ConvertTo-Win32Arg {
    param([AllowEmptyString()][string]$Arg)
    if ($null -eq $Arg -or $Arg -eq '') { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    return '"' + ($Arg -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

if (-not ('PrvJob' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

public sealed class PrvJob : IDisposable {
    private const int JobObjectExtendedLimitInformation = 9;
    private const uint JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000;
    private const uint PROCESS_SET_QUOTA = 0x0100;
    private const uint PROCESS_TERMINATE = 0x0001;

    [StructLayout(LayoutKind.Sequential)]
    private struct IO_COUNTERS {
        public ulong ReadOperationCount;
        public ulong WriteOperationCount;
        public ulong OtherOperationCount;
        public ulong ReadTransferCount;
        public ulong WriteTransferCount;
        public ulong OtherTransferCount;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct JOBOBJECT_BASIC_LIMIT_INFORMATION {
        public long PerProcessUserTimeLimit;
        public long PerJobUserTimeLimit;
        public uint LimitFlags;
        public UIntPtr MinimumWorkingSetSize;
        public UIntPtr MaximumWorkingSetSize;
        public uint ActiveProcessLimit;
        public UIntPtr Affinity;
        public uint PriorityClass;
        public uint SchedulingClass;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION {
        public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation;
        public IO_COUNTERS IoInfo;
        public UIntPtr ProcessMemoryLimit;
        public UIntPtr JobMemoryLimit;
        public UIntPtr PeakProcessMemoryUsed;
        public UIntPtr PeakJobMemoryUsed;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr CreateJobObjectW(IntPtr lpJobAttributes, string lpName);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetInformationJobObject(
        IntPtr hJob,
        int infoType,
        ref JOBOBJECT_EXTENDED_LIMIT_INFORMATION lpJobObjectInfo,
        uint cbJobObjectInfoLength);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint dwDesiredAccess, [MarshalAs(UnmanagedType.Bool)] bool bInheritHandle, int dwProcessId);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool AssignProcessToJobObject(IntPtr hJob, IntPtr hProcess);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr hObject);

    private IntPtr _handle;

    public IntPtr Handle { get { return _handle; } }
    public bool IsValid { get { return _handle != IntPtr.Zero; } }

    public PrvJob() {
        IntPtr h = CreateJobObjectW(IntPtr.Zero, null);
        if (h == IntPtr.Zero) {
            _handle = IntPtr.Zero;
            return;
        }
        JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
        info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        uint len = (uint)Marshal.SizeOf(typeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION));
        if (!SetInformationJobObject(h, JobObjectExtendedLimitInformation, ref info, len)) {
            CloseHandle(h);
            _handle = IntPtr.Zero;
            return;
        }
        _handle = h;
    }

    public bool Assign(int pid) {
        if (_handle == IntPtr.Zero || pid <= 0) return false;
        IntPtr proc = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE, false, pid);
        if (proc == IntPtr.Zero) return false;
        try {
            return AssignProcessToJobObject(_handle, proc);
        } finally {
            CloseHandle(proc);
        }
    }

    public void Dispose() {
        IntPtr h = _handle;
        if (h != IntPtr.Zero) {
            _handle = IntPtr.Zero;
            CloseHandle(h);
        }
        GC.SuppressFinalize(this);
    }

    ~PrvJob() {
        IntPtr h = _handle;
        if (h != IntPtr.Zero) {
            _handle = IntPtr.Zero;
            CloseHandle(h);
        }
    }
}

public sealed class PrvProc : IDisposable {
    private readonly Process _process;
    private readonly ConcurrentQueue<string> _queue = new ConcurrentQueue<string>();
    private readonly Queue<string> _tail = new Queue<string>();
    private readonly object _tailLock = new object();
    private readonly int _maxQueue;
    private readonly int _maxTail;

    public Process Process { get { return _process; } }
    public int Id { get { return _process != null ? _process.Id : 0; } }
    public bool HasExited {
        get {
            try { return _process == null || _process.HasExited; }
            catch { return true; }
        }
    }
    public int ExitCode {
        get {
            try { return _process.ExitCode; }
            catch { return -1; }
        }
    }

    public PrvProc(string fileName, string arguments, string workingDirectory)
        : this(fileName, arguments, workingDirectory, 200, 60) {
    }

    public PrvProc(string fileName, string arguments, string workingDirectory, int maxQueue, int maxTail) {
        _maxQueue = maxQueue > 10 ? maxQueue : 200;
        _maxTail = maxTail > 10 ? maxTail : 60;

        ProcessStartInfo psi = new ProcessStartInfo();
        psi.FileName = fileName;
        psi.Arguments = arguments;
        if (!string.IsNullOrEmpty(workingDirectory)) {
            psi.WorkingDirectory = workingDirectory;
        }
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.RedirectStandardOutput = true;
        psi.RedirectStandardError = true;
        psi.StandardOutputEncoding = new UTF8Encoding(false);
        psi.StandardErrorEncoding = new UTF8Encoding(false);

        _process = new Process();
        _process.StartInfo = psi;
        _process.OutputDataReceived += delegate(object sender, DataReceivedEventArgs e) {
            if (e.Data != null) EnqueueLine(e.Data);
        };
        _process.ErrorDataReceived += delegate(object sender, DataReceivedEventArgs e) {
            if (e.Data != null) EnqueueLine(e.Data);
        };

        _process.Start();
        _process.BeginOutputReadLine();
        _process.BeginErrorReadLine();
    }

    private void EnqueueLine(string line) {
        _queue.Enqueue(line);
        string dropped;
        while (_queue.Count > _maxQueue && _queue.TryDequeue(out dropped)) {
        }
        lock (_tailLock) {
            _tail.Enqueue(line);
            while (_tail.Count > _maxTail) {
                _tail.Dequeue();
            }
        }
    }

    public string[] DrainLines() {
        List<string> list = new List<string>();
        string line;
        while (_queue.TryDequeue(out line)) {
            list.Add(line);
        }
        return list.ToArray();
    }

    public string[] GetTail(int count) {
        lock (_tailLock) {
            string[] arr = _tail.ToArray();
            if (count <= 0 || arr.Length <= count) return arr;
            string[] slice = new string[count];
            Array.Copy(arr, arr.Length - count, slice, 0, count);
            return slice;
        }
    }

    public void Dispose() {
        try {
            if (_process != null) _process.Dispose();
        } catch {
        }
    }
}

public static class PrvQr {
    private static readonly int[] Sizes = new int[] { 21, 25, 29, 33, 37 };
    private static readonly int[] DataCodewords = new int[] { 19, 34, 55, 80, 108 };
    private static readonly int[] EccCodewords = new int[] { 7, 10, 15, 20, 26 };
    private static readonly int[] MaxBytes = new int[] { 17, 32, 53, 78, 106 };
    private static readonly int[] MaxAlpha = new int[] { 25, 47, 77, 114, 154 };
    private const string AlphaCharset = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:";
    private static readonly Regex RootUrlRegex = new Regex(@"^https?://[A-Za-z0-9.-]+(?::\d+)?/?$", RegexOptions.IgnoreCase);

    private static readonly byte[] GfExp = new byte[512];
    private static readonly byte[] GfLog = new byte[256];

    static PrvQr() {
        int x = 1;
        for (int i = 0; i < 255; i++) {
            GfExp[i] = (byte)x;
            GfLog[x] = (byte)i;
            x <<= 1;
            if ((x & 0x100) != 0) x ^= 0x11D;
        }
        for (int i = 255; i < 512; i++) {
            GfExp[i] = GfExp[i - 255];
        }
    }

    private static byte GfMul(byte a, byte b) {
        if (a == 0 || b == 0) return 0;
        return GfExp[GfLog[a] + GfLog[b]];
    }

    private static byte[] ComputeEcc(byte[] data, int ecCount) {
        byte[] gen = new byte[ecCount + 1];
        gen[0] = 1;
        for (int i = 0; i < ecCount; i++) {
            byte root = GfExp[i];
            for (int j = i + 1; j >= 1; j--) {
                gen[j] = (byte)(gen[j] ^ GfMul(gen[j - 1], root));
            }
        }
        byte[] ecc = new byte[ecCount];
        for (int i = 0; i < data.Length; i++) {
            byte factor = (byte)(data[i] ^ ecc[0]);
            Array.Copy(ecc, 1, ecc, 0, ecCount - 1);
            ecc[ecCount - 1] = 0;
            if (factor != 0) {
                for (int j = 0; j < ecCount; j++) {
                    ecc[j] = (byte)(ecc[j] ^ GfMul(gen[j + 1], factor));
                }
            }
        }
        return ecc;
    }

    private static void AppendBits(List<bool> bits, int val, int len) {
        for (int i = len - 1; i >= 0; i--) {
            bits.Add(((val >> i) & 1) != 0);
        }
    }

    private static void SetFinder(bool[,] mod, bool[,] isFunc, int size, int top, int left) {
        for (int dr = -1; dr <= 7; dr++) {
            for (int dc = -1; dc <= 7; dc++) {
                int r = top + dr;
                int c = left + dc;
                if (r < 0 || r >= size || c < 0 || c >= size) continue;
                bool dark = (dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6) &&
                    (dr == 0 || dr == 6 || dc == 0 || dc == 6 || (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
                mod[r, c] = dark;
                isFunc[r, c] = true;
            }
        }
    }

    private static void ReserveFormat(bool[,] isFunc, int size) {
        for (int i = 0; i <= 8; i++) {
            isFunc[8, i] = true;
            isFunc[i, 8] = true;
        }
        for (int i = 0; i < 8; i++) {
            isFunc[8, size - 1 - i] = true;
        }
        for (int i = 0; i < 7; i++) {
            isFunc[size - 1 - i, 8] = true;
        }
    }

    private static bool MaskBit(int mask, int r, int c) {
        switch (mask) {
            case 0: return (r + c) % 2 == 0;
            case 1: return r % 2 == 0;
            case 2: return c % 3 == 0;
            case 3: return (r + c) % 3 == 0;
            case 4: return ((r / 2) + (c / 3)) % 2 == 0;
            case 5: return ((r * c) % 2) + ((r * c) % 3) == 0;
            case 6: return (((r * c) % 2) + ((r * c) % 3)) % 2 == 0;
            default: return (((r + c) % 2) + ((r * c) % 3)) % 2 == 0;
        }
    }

    private static void WriteFormat(bool[,] mod, int size, int mask) {
        int data = (1 << 3) | mask;
        int rem = data;
        for (int i = 0; i < 10; i++) {
            rem = (rem << 1) ^ (((rem >> 9) & 1) * 0x537);
        }
        int bits = ((data << 10) | rem) ^ 0x5412;

        // Copy 1 (top-left, MSB bit 14 at (8,0) down to LSB bit 0 at (0,8))
        for (int i = 0; i <= 5; i++) mod[8, i] = ((bits >> (14 - i)) & 1) != 0;
        mod[8, 7] = ((bits >> 8) & 1) != 0;
        mod[8, 8] = ((bits >> 7) & 1) != 0;
        mod[7, 8] = ((bits >> 6) & 1) != 0;
        for (int i = 0; i <= 5; i++) mod[5 - i, 8] = ((bits >> (5 - i)) & 1) != 0;

        // Copy 2 (bottom-left MSB bit 14..8, top-right bit 7..0)
        for (int i = 0; i < 7; i++) mod[size - 1 - i, 8] = ((bits >> (14 - i)) & 1) != 0;
        for (int i = 0; i < 8; i++) mod[8, size - 8 + i] = ((bits >> (7 - i)) & 1) != 0;
    }

    private static int FinderPatternPenalty(bool[] line, int len) {
        int pen = 0;
        for (int i = 0; i <= len - 11; i++) {
            bool p1 = line[i] && !line[i + 1] && line[i + 2] && line[i + 3] && line[i + 4] && !line[i + 5] && line[i + 6] &&
                !line[i + 7] && !line[i + 8] && !line[i + 9] && !line[i + 10];
            bool p2 = !line[i] && !line[i + 1] && !line[i + 2] && !line[i + 3] &&
                line[i + 4] && !line[i + 5] && line[i + 6] && line[i + 7] && line[i + 8] && !line[i + 9] && line[i + 10];
            if (p1 || p2) pen += 40;
        }
        return pen;
    }

    private static int ComputePenalty(bool[,] mod, int size) {
        int pen = 0;
        bool[] line = new bool[size];

        // Rule 1 & Rule 3 (rows)
        for (int r = 0; r < size; r++) {
            int runLen = 1;
            bool runColor = mod[r, 0];
            line[0] = runColor;
            for (int c = 1; c < size; c++) {
                bool v = mod[r, c];
                line[c] = v;
                if (v == runColor) {
                    runLen++;
                } else {
                    if (runLen >= 5) pen += 3 + (runLen - 5);
                    runColor = v;
                    runLen = 1;
                }
            }
            if (runLen >= 5) pen += 3 + (runLen - 5);
            pen += FinderPatternPenalty(line, size);
        }

        // Rule 1 & Rule 3 (cols)
        for (int c = 0; c < size; c++) {
            int runLen = 1;
            bool runColor = mod[0, c];
            line[0] = runColor;
            for (int r = 1; r < size; r++) {
                bool v = mod[r, c];
                line[r] = v;
                if (v == runColor) {
                    runLen++;
                } else {
                    if (runLen >= 5) pen += 3 + (runLen - 5);
                    runColor = v;
                    runLen = 1;
                }
            }
            if (runLen >= 5) pen += 3 + (runLen - 5);
            pen += FinderPatternPenalty(line, size);
        }

        // Rule 2 (2x2 blocks)
        for (int r = 0; r < size - 1; r++) {
            for (int c = 0; c < size - 1; c++) {
                bool v = mod[r, c];
                if (v == mod[r, c + 1] && v == mod[r + 1, c] && v == mod[r + 1, c + 1]) {
                    pen += 3;
                }
            }
        }

        // Rule 4 (dark/light balance)
        int dark = 0;
        for (int r = 0; r < size; r++) {
            for (int c = 0; c < size; c++) {
                if (mod[r, c]) dark++;
            }
        }
        int total = size * size;
        int k = Math.Abs(dark * 20 - total * 10) / total;
        pen += k * 10;
        return pen;
    }

    public static bool[,] Encode(string text) {
        if (text == null) throw new ArgumentNullException("text");
        bool useAlpha = RootUrlRegex.IsMatch(text);
        int idx = -1;
        string alphaText = null;
        byte[] payload = null;

        if (useAlpha) {
            alphaText = text.ToUpperInvariant();
            for (int i = 0; i < alphaText.Length; i++) {
                if (AlphaCharset.IndexOf(alphaText[i]) < 0) {
                    useAlpha = false;
                    break;
                }
            }
        }

        if (useAlpha) {
            for (int i = 0; i < MaxAlpha.Length; i++) {
                if (alphaText.Length <= MaxAlpha[i]) {
                    idx = i;
                    break;
                }
            }
            if (idx < 0) {
                throw new ArgumentException("QR payload exceeds 154 Alphanumeric chars (Version 5-L limit).");
            }
        } else {
            payload = Encoding.UTF8.GetBytes(text);
            for (int i = 0; i < MaxBytes.Length; i++) {
                if (payload.Length <= MaxBytes[i]) {
                    idx = i;
                    break;
                }
            }
            if (idx < 0) {
                throw new ArgumentException("QR payload exceeds 106 UTF-8 bytes (Version 5-L limit).");
            }
        }

        int version = idx + 1;
        int size = Sizes[idx];
        int dataCap = DataCodewords[idx];
        int ecCount = EccCodewords[idx];

        List<bool> bits = new List<bool>(dataCap * 8);
        if (useAlpha) {
            AppendBits(bits, 2, 4); // Alphanumeric mode
            AppendBits(bits, alphaText.Length, 9); // Char count (V1-V9)
            int i = 0;
            while (i + 1 < alphaText.Length) {
                int v1 = AlphaCharset.IndexOf(alphaText[i]);
                int v2 = AlphaCharset.IndexOf(alphaText[i + 1]);
                AppendBits(bits, v1 * 45 + v2, 11);
                i += 2;
            }
            if (i < alphaText.Length) {
                AppendBits(bits, AlphaCharset.IndexOf(alphaText[i]), 6);
            }
        } else {
            AppendBits(bits, 4, 4); // Byte mode
            AppendBits(bits, payload.Length, 8); // Char count (V1-V9)
            for (int i = 0; i < payload.Length; i++) {
                AppendBits(bits, payload[i], 8);
            }
        }
        int capBits = dataCap * 8;
        int termLen = Math.Min(4, capBits - bits.Count);
        AppendBits(bits, 0, termLen);
        while (bits.Count % 8 != 0) bits.Add(false);

        byte[] data = new byte[dataCap];
        int byteCount = bits.Count / 8;
        for (int i = 0; i < byteCount; i++) {
            int b = 0;
            for (int j = 0; j < 8; j++) {
                if (bits[i * 8 + j]) b |= (1 << (7 - j));
            }
            data[i] = (byte)b;
        }
        int padToggle = 0;
        for (int i = byteCount; i < dataCap; i++) {
            data[i] = (padToggle % 2 == 0) ? (byte)0xEC : (byte)0x11;
            padToggle++;
        }

        byte[] ecc = ComputeEcc(data, ecCount);
        byte[] all = new byte[data.Length + ecc.Length];
        Array.Copy(data, 0, all, 0, data.Length);
        Array.Copy(ecc, 0, all, data.Length, ecc.Length);

        bool[,] baseMod = new bool[size, size];
        bool[,] isFunc = new bool[size, size];

        SetFinder(baseMod, isFunc, size, 0, 0);
        SetFinder(baseMod, isFunc, size, 0, size - 7);
        SetFinder(baseMod, isFunc, size, size - 7, 0);
        ReserveFormat(isFunc, size);

        // Timing patterns
        for (int i = 8; i < size - 8; i++) {
            bool dark = (i % 2 == 0);
            baseMod[6, i] = dark;
            isFunc[6, i] = true;
            baseMod[i, 6] = dark;
            isFunc[i, 6] = true;
        }

        // Dark module
        baseMod[size - 8, 8] = true;
        isFunc[size - 8, 8] = true;

        // Alignment pattern (V2..V5: single bottom-right center at size - 7)
        if (version >= 2) {
            int center = size - 7;
            for (int dr = -2; dr <= 2; dr++) {
                for (int dc = -2; dc <= 2; dc++) {
                    bool dark = (Math.Abs(dr) == 2 || Math.Abs(dc) == 2 || (dr == 0 && dc == 0));
                    baseMod[center + dr, center + dc] = dark;
                    isFunc[center + dr, center + dc] = true;
                }
            }
        }

        // Zigzag data + ECC placement
        int bitIdx = 0;
        int totalBits = all.Length * 8;
        int dir = -1;
        for (int col = size - 1; col >= 1; col -= 2) {
            if (col == 6) col--;
            for (int step = 0; step < size; step++) {
                int r = (dir < 0) ? (size - 1 - step) : step;
                for (int offset = 0; offset < 2; offset++) {
                    int c = col - offset;
                    if (c < 0 || isFunc[r, c]) continue;
                    bool dark = false;
                    if (bitIdx < totalBits) {
                        dark = ((all[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) != 0;
                        bitIdx++;
                    }
                    baseMod[r, c] = dark;
                }
            }
            dir = -dir;
        }

        bool[,] bestMod = null;
        int bestPen = int.MaxValue;
        for (int mask = 0; mask < 8; mask++) {
            bool[,] cand = (bool[,])baseMod.Clone();
            for (int r = 0; r < size; r++) {
                for (int c = 0; c < size; c++) {
                    if (!isFunc[r, c] && MaskBit(mask, r, c)) {
                        cand[r, c] = !cand[r, c];
                    }
                }
            }
            WriteFormat(cand, size, mask);
            int pen = ComputePenalty(cand, size);
            if (pen < bestPen) {
                bestPen = pen;
                bestMod = cand;
            }
        }
        return bestMod;
    }
}
"@
}

if (-not ('PrvDnsProbe' -as [type])) {
    $dnsRefs = if ($PSVersionTable.PSVersion.Major -ge 6) {
        @(
            'System.Net.Http',
            'System.Net.Primitives',
            'System.Text.RegularExpressions',
            'System.Runtime',
            'System.Threading',
            'System.Threading.Thread'
        )
    } else {
        @('System.Net.Http')
    }
    Add-Type -ReferencedAssemblies $dnsRefs -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Net.Http;
using System.Text.RegularExpressions;
using System.Threading;

public sealed class PrvDnsProbe : IDisposable {
    private static readonly Regex StatusOkRx = new Regex("\"Status\"\\s*:\\s*0\\b");
    private static readonly Regex AnswerDataRx = new Regex("\"Answer\"\\s*:\\s*\\[[^\\]]*\"data\"\\s*:\\s*\"");

    private readonly string _hostName;
    private readonly int _maxWaitMs;
    private readonly object _lock = new object();
    private readonly CancellationTokenSource _cts = new CancellationTokenSource();
    private readonly HttpClient _http;
    private readonly Stopwatch _sw = Stopwatch.StartNew();
    private readonly Thread _thread;

    private string _state = "pending";
    private double _elapsedSeconds = 0.0;
    private int _disposed = 0;
    private int _refs = 1;

    private enum QueryOutcome { Ready, NotReady, TransportError, Stopped }

    public string State {
        get { lock (_lock) { return _state; } }
    }

    public double ElapsedSeconds {
        get { lock (_lock) { return _elapsedSeconds; } }
    }

    public PrvDnsProbe(string hostName, int maxWaitSec) {
        _hostName = hostName ?? string.Empty;
        _maxWaitMs = (maxWaitSec < 1 ? 1 : maxWaitSec) * 1000;
        if (string.IsNullOrWhiteSpace(_hostName)) {
            _state = "skipped";
            _elapsedSeconds = 0.0;
            return;
        }
        HttpClientHandler handler = new HttpClientHandler();
        handler.AllowAutoRedirect = false;
        _http = new HttpClient(handler, true);
        _http.Timeout = TimeSpan.FromSeconds(2);
        _refs = 2;
        _thread = new Thread(RunLoop);
        _thread.IsBackground = true;
        _thread.Name = "PrvDnsProbe";
        _thread.Start();
    }

    private void ReleaseRefs() {
        if (Interlocked.Decrement(ref _refs) == 0) {
            if (_http != null) {
                try { _http.Dispose(); } catch { }
            }
            try { _cts.Dispose(); } catch { }
        }
    }

    private void SetFinalState(string state) {
        lock (_lock) {
            if (_state == "pending") {
                _elapsedSeconds = _sw.Elapsed.TotalSeconds;
                _state = state;
            }
        }
    }

    private QueryOutcome QueryProvider(string url) {
        if (_cts.IsCancellationRequested) return QueryOutcome.Stopped;
        try {
            using (HttpRequestMessage req = new HttpRequestMessage(HttpMethod.Get, url)) {
                req.Headers.TryAddWithoutValidation("Accept", "application/dns-json");
                using (HttpResponseMessage resp = _http.SendAsync(req, HttpCompletionOption.ResponseContentRead, _cts.Token).GetAwaiter().GetResult()) {
                    if (!resp.IsSuccessStatusCode) {
                        return QueryOutcome.TransportError;
                    }
                    string body = resp.Content.ReadAsStringAsync().GetAwaiter().GetResult();
                    if (StatusOkRx.IsMatch(body) && AnswerDataRx.IsMatch(body)) {
                        return QueryOutcome.Ready;
                    }
                    return QueryOutcome.NotReady;
                }
            }
        } catch {
            if (_cts.IsCancellationRequested) return QueryOutcome.Stopped;
            return QueryOutcome.TransportError;
        }
    }

    private void RunLoop() {
        try {
            string escaped = Uri.EscapeDataString(_hostName);
            string cfUrl = "https://cloudflare-dns.com/dns-query?name=" + escaped + "&type=A";
            string ggUrl = "https://dns.google/resolve?name=" + escaped + "&type=A";
            int consecutiveBothErrors = 0;

            while (!_cts.IsCancellationRequested) {
                QueryOutcome cfOut = QueryProvider(cfUrl);
                if (cfOut == QueryOutcome.Stopped) return;
                if (cfOut == QueryOutcome.Ready) {
                    SetFinalState("ready");
                    return;
                }

                if (cfOut == QueryOutcome.TransportError) {
                    QueryOutcome ggOut = QueryProvider(ggUrl);
                    if (ggOut == QueryOutcome.Stopped) return;
                    if (ggOut == QueryOutcome.Ready) {
                        SetFinalState("ready");
                        return;
                    }
                    if (ggOut == QueryOutcome.TransportError) {
                        consecutiveBothErrors++;
                        if (consecutiveBothErrors >= 2) {
                            SetFinalState("skipped");
                            return;
                        }
                    } else {
                        consecutiveBothErrors = 0;
                    }
                } else {
                    consecutiveBothErrors = 0;
                }

                long remaining = _maxWaitMs - _sw.ElapsedMilliseconds;
                if (remaining <= 0) {
                    SetFinalState("timeout");
                    return;
                }
                int waitMs = (int)(remaining < 1500 ? remaining : 1500);
                if (_cts.Token.WaitHandle.WaitOne(waitMs)) return;
            }
        } finally {
            ReleaseRefs();
        }
    }

    public void Dispose() {
        if (Interlocked.Exchange(ref _disposed, 1) != 0) return;
        try { _cts.Cancel(); } catch { }
        ReleaseRefs();
        GC.SuppressFinalize(this);
    }
}
"@
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  PRV  $($S.Mid)  Local + Mobile Live Preview"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'prv [target] [flags]    '), 'Serve current folder or repo by name/substring/path')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'prv -Menu  (-m)         '), 'Pick a project from RootDir (auto-opens inside RootDir)')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'MODES & BINDINGS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-CF                     '), 'Force Cloudflare Pages mode (wrangler pages dev)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Static                 '), 'Force Python 3 static HTTP server (no-store headers)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-KV <NAME[,NAME2]>      '), 'Explicit KV binding(s); auto-detected if no wrangler config')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-LocalOnly  (-L)        '), 'Skip cloudflared tunnel (127.0.0.1 only)')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'SERVER & OUTPUT'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Port <N>   (-p)        '), 'Local port on 127.0.0.1 (0 = per-project 20000..29999)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Path <route>           '), 'Initial route appended to URLs & QR (default: /)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Timeout <mins>         '), 'Auto-stop idle public tunnel after N min (default: 30; 0 = off)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Open       (-o)        '), 'Auto-open local URL in default browser when ready')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Menu       (-m)        '), 'Interactive numbered project picker under RootDir')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-RootDir <dir>          '), 'Target scan root (default: CTX_ROOT_DIR or GitHub)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Help       (-h)        '), 'Show this command reference')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'LIVE HOTKEYS'))
    Write-Host ('    ' + (C $script:Pal.Muted '[o] Browser  [e] Edge  [f] Firefox  [c] Copy URL  [l] Logs  [q] Quit'))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'prv                         '), (C $script:Pal.Muted '# Auto-detect mode + tunnel + QR (or menu in RootDir)'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'prv -m                      '), (C $script:Pal.Muted '# Open interactive project picker'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'prv my-site -LocalOnly -o   '), (C $script:Pal.Muted '# Local server + open browser'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'prv my-app -Path /admin     '), (C $script:Pal.Muted '# Deep-link URL & QR to /admin'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'prv my-app -CF -KV DATA     '), (C $script:Pal.Muted '# Force Pages dev with explicit KV'))
    Write-Host ''
}

function Write-ErrorLine {
    param([string]$Message, [string]$Hint = '')
    Write-Host ('  {0} {1}' -f (C $script:Pal.Red $script:Sym.Cross), (C $script:Pal.Red $Message))
    if (-not [string]::IsNullOrWhiteSpace($Hint)) {
        Write-Host ('    {0}' -f (C $script:Pal.Muted $Hint))
    }
}

function Normalize-RoutePath {
    param([string]$RawPath)
    if ([string]::IsNullOrEmpty($RawPath)) {
        return [pscustomobject]@{ Ok = $true; Path = '/'; Error = '' }
    }
    if ($RawPath -match '[\s"''<>\x00-\x1F\x7F]') {
        return [pscustomobject]@{ Ok = $false; Path = ''; Error = "Invalid -Path '$RawPath'. Whitespace, quotes, angle brackets, and control characters are not allowed." }
    }
    $p = $RawPath -replace '\\', '/'
    if (-not $p.StartsWith('/')) { $p = '/' + $p }
    return [pscustomobject]@{ Ok = $true; Path = $p; Error = '' }
}

function Normalize-KvList {
    param([string[]]$RawList)
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
    $out = New-Object System.Collections.Generic.List[string]
    if ($null -eq $RawList) { return [pscustomobject]@{ Ok = $true; Names = @(); Error = '' } }
    foreach ($entry in $RawList) {
        if ([string]::IsNullOrWhiteSpace($entry)) { continue }
        foreach ($part in ($entry -split ',')) {
            $name = $part.Trim()
            if ([string]::IsNullOrEmpty($name)) { continue }
            if ($name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
                return [pscustomobject]@{ Ok = $false; Names = @(); Error = "Invalid -KV binding name '$name'. Must match ^[A-Za-z_][A-Za-z0-9_]*$." }
            }
            if ($seen.Add($name)) {
                $out.Add($name)
            }
        }
    }
    return [pscustomobject]@{ Ok = $true; Names = @($out.ToArray()); Error = '' }
}

function Format-MaskedPath {
    param([string]$FullPath)
    if ([string]::IsNullOrEmpty($FullPath) -or [string]::IsNullOrEmpty($env:USERPROFILE)) { return $FullPath }
    $homeClean = $env:USERPROFILE.TrimEnd('\', '/')
    if ($FullPath -ieq $homeClean) { return '~' }
    if ($FullPath.StartsWith($homeClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return '~' + $FullPath.Substring($homeClean.Length)
    }
    return $FullPath
}

function Test-BlockedRoot {
    param([string]$DirPath)
    if ([string]::IsNullOrWhiteSpace($DirPath)) { return $true }
    $norm = [System.IO.Path]::GetFullPath($DirPath)
    if ($norm -match '^[A-Za-z]:\\?$') { return $true }
    $normClean = $norm.TrimEnd('\', '/')

    $candidates = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        $candidates.Add($env:USERPROFILE)
        $candidates.Add((Join-Path $env:USERPROFILE 'Desktop'))
        $candidates.Add((Join-Path $env:USERPROFILE 'Documents'))
        $candidates.Add((Join-Path $env:USERPROFILE 'Downloads'))
    }
    foreach ($special in @('Desktop', 'MyDocuments')) {
        try {
            $sp = [Environment]::GetFolderPath($special)
            if (-not [string]::IsNullOrWhiteSpace($sp)) { $candidates.Add($sp) }
        } catch {}
    }
    foreach ($ev in @($env:SystemRoot, $env:WINDIR, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not [string]::IsNullOrWhiteSpace($ev)) { $candidates.Add($ev) }
    }

    foreach ($c in $candidates) {
        try {
            $cNorm = [System.IO.Path]::GetFullPath($c).TrimEnd('\', '/')
            if ($normClean -ieq $cNorm) { return $true }
        } catch {}
    }
    return $false
}

function Select-RepoFromMenu {
    param([string]$ScanRoot)
    if ([Console]::IsInputRedirected) {
        return [pscustomobject]@{ Ok = $false; Cancelled = $false; Dir = $null; Error = 'Interactive -Menu requires a console (stdin is redirected). Pass a folder name or path.' }
    }
    if (-not (Test-Path -LiteralPath $ScanRoot -PathType Container)) {
        return [pscustomobject]@{ Ok = $false; Cancelled = $false; Dir = $null; Error = "RootDir not found: $ScanRoot" }
    }
    $dirs = @(Get-ChildItem -LiteralPath $ScanRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($dirs.Count -eq 0) {
        return [pscustomobject]@{ Ok = $false; Cancelled = $false; Dir = $null; Error = "No subdirectories found under: $ScanRoot" }
    }

    $S = $script:Sym
    $w = 70
    $horiz = [string]::new($S.H, $w)
    $hdrLeft = "  PRV  $($S.Mid)  Select Project"
    $hdrRight = "$(Format-MaskedPath $ScanRoot)  "
    $maxRight = $w - $hdrLeft.Length - 2
    if ($hdrRight.Length -gt $maxRight -and $maxRight -gt 6) {
        $hdrRight = '...' + $hdrRight.Substring($hdrRight.Length - ($maxRight - 3))
    }
    $gap = ' ' * [Math]::Max(1, $w - $hdrLeft.Length - $hdrRight.Length)

    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdrLeft) + $gap + (C $script:Pal.Muted $hdrRight) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''

    for ($i = 0; $i -lt $dirs.Count; $i++) {
        $d = $dirs[$i]
        $isCf = (Test-WranglerConfig -Dir $d.FullName) -or (Test-Path -LiteralPath (Join-Path $d.FullName 'functions') -PathType Container)
        $badge = if ($isCf) { C $script:Pal.Violet 'CF Pages' } else { C $script:Pal.Muted 'Static' }
        $num = ('{0,2}' -f ($i + 1))
        $nameCol = if ($d.Name.Length -gt 38) { $d.Name.Substring(0, 35) + '...' } else { $d.Name.PadRight(38) }
        Write-Host ("   {0}  {1}  {2}" -f (C $script:Pal.Cyan $num), $nameCol, $badge)
    }

    Write-Host ''
    while ($true) {
        Write-Host (C $script:Pal.Muted '  Pick <#>, name, or substring [Enter/q = quit]: ') -NoNewline
        $raw = Read-Host
        if ($null -eq $raw) {
            return [pscustomobject]@{ Ok = $false; Cancelled = $true; Dir = $null; Error = '' }
        }
        $ans = $raw.Trim()
        if ([string]::IsNullOrEmpty($ans) -or $ans -ieq 'q') {
            return [pscustomobject]@{ Ok = $false; Cancelled = $true; Dir = $null; Error = '' }
        }
        if ($ans -match '^\d+$') {
            $idx = [int]$ans
            if ($idx -ge 1 -and $idx -le $dirs.Count) {
                return [pscustomobject]@{ Ok = $true; Cancelled = $false; Dir = $dirs[$idx - 1].FullName.TrimEnd('\', '/'); Error = '' }
            }
            Write-Host (C $script:Pal.Amber "  Enter a number between 1 and $($dirs.Count).")
            continue
        }
        $exact = @($dirs | Where-Object { $_.Name -ieq $ans })
        if ($exact.Count -eq 1) {
            return [pscustomobject]@{ Ok = $true; Cancelled = $false; Dir = $exact[0].FullName.TrimEnd('\', '/'); Error = '' }
        }
        $hits = @($dirs | Where-Object { $_.Name -like "*$ans*" })
        if ($hits.Count -eq 1) {
            return [pscustomobject]@{ Ok = $true; Cancelled = $false; Dir = $hits[0].FullName.TrimEnd('\', '/'); Error = '' }
        }
        if ($hits.Count -gt 1) {
            $names = ($hits | ForEach-Object { $_.Name }) -join ', '
            Write-Host (C $script:Pal.Amber "  Ambiguous '$ans'. Matches: $names")
            continue
        }
        Write-Host (C $script:Pal.Amber "  No match for '$ans'.")
    }
}

function Resolve-FullDirectoryPath {
    param([string]$RawPath)
    $cwd = (Get-Location).ProviderPath
    $combined = if ([System.IO.Path]::IsPathRooted($RawPath)) { $RawPath } else { Join-Path $cwd $RawPath }
    $full = [System.IO.Path]::GetFullPath($combined)
    if ($full -match '^[A-Za-z]:\\$') { return $full }
    return $full.TrimEnd('\', '/')
}

function Resolve-TargetDir {
    param([string]$RawTarget, [string]$ScanRoot)
    if ([string]::IsNullOrWhiteSpace($RawTarget)) { $RawTarget = '.' }
    $t = $RawTarget.Trim()
    $cwd = (Get-Location).ProviderPath

    $directProbe = if ([System.IO.Path]::IsPathRooted($t)) { $t } else { Join-Path $cwd $t }
    if (Test-Path -LiteralPath $directProbe) {
        if (Test-Path -LiteralPath $directProbe -PathType Leaf) {
            return [pscustomobject]@{ Ok = $false; Dir = $null; Error = "Target is a file, not a directory: $t" }
        }
        return [pscustomobject]@{ Ok = $true; Dir = (Resolve-FullDirectoryPath $t); Error = '' }
    }

    if ($t -notmatch '[/\\:*?]' -and $t -ne '.' -and $t -ne '..' -and (Test-Path -LiteralPath $ScanRoot -PathType Container)) {
        $exact = Join-Path $ScanRoot $t
        if (Test-Path -LiteralPath $exact) {
            if (Test-Path -LiteralPath $exact -PathType Leaf) {
                return [pscustomobject]@{ Ok = $false; Dir = $null; Error = "Target is a file, not a directory: $exact" }
            }
            return [pscustomobject]@{ Ok = $true; Dir = ([System.IO.Path]::GetFullPath($exact).TrimEnd('\', '/')); Error = '' }
        }

        $hits = @(Get-ChildItem -LiteralPath $ScanRoot -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "*$t*" } |
            Sort-Object Name)
        if ($hits.Count -eq 1) {
            return [pscustomobject]@{ Ok = $true; Dir = $hits[0].FullName.TrimEnd('\', '/'); Error = '' }
        }
        if ($hits.Count -gt 1) {
            $names = ($hits | ForEach-Object { $_.Name }) -join ', '
            return [pscustomobject]@{ Ok = $false; Dir = $null; Error = "Ambiguous target '$t'. Matches: $names" }
        }
    }

    return [pscustomobject]@{ Ok = $false; Dir = $null; Error = "Directory not found: $t" }
}

function Test-PortFree {
    param([int]$PortNum)
    $listener = $null
    try {
        $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $PortNum)
        $listener.Start()
        return $true
    } catch {
        return $false
    } finally {
        if ($null -ne $listener) {
            try { $listener.Stop() } catch {}
        }
    }
}

function Select-LocalPort {
    param([int]$Requested, [string]$SeedPath = '')
    if ($Requested -lt 0 -or $Requested -gt 65535) {
        return [pscustomobject]@{ Ok = $false; Port = 0; Preferred = 0; Error = "Invalid port '$Requested'. Use 0 (auto) or 1..65535." }
    }
    if ($Requested -gt 0) {
        if (Test-PortFree -PortNum $Requested) {
            return [pscustomobject]@{ Ok = $true; Port = $Requested; Preferred = $Requested; Error = '' }
        }
        return [pscustomobject]@{ Ok = $false; Port = 0; Preferred = $Requested; Error = "Port $Requested is already in use on 127.0.0.1." }
    }
    $normSeed = if ([string]::IsNullOrWhiteSpace($SeedPath)) { '' } else { [System.IO.Path]::GetFullPath($SeedPath).TrimEnd('\', '/').ToLowerInvariant() }
    $seedBytes = $utf8NoBom.GetBytes($normSeed)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash($seedBytes)
    } finally {
        $sha.Dispose()
    }
    $preferred = 20000 + [int]([BitConverter]::ToUInt32($hash, 0) % 10000)
    for ($offset = 0; $offset -lt 256; $offset++) {
        $cand = 20000 + (($preferred - 20000 + $offset) % 10000)
        if (Test-PortFree -PortNum $cand) {
            return [pscustomobject]@{ Ok = $true; Port = $cand; Preferred = $preferred; Error = '' }
        }
    }
    return [pscustomobject]@{ Ok = $false; Port = 0; Preferred = $preferred; Error = "No free local port found near $preferred (20000..29999, 256 attempts). Pass -Port <N>." }
}

function Find-Python3 {
    $candidates = @(
        @{ Name = 'python'; Prefix = @() },
        @{ Name = 'py';     Prefix = @('-3') }
    )
    foreach ($cand in $candidates) {
        $cmd = Get-Command $cand.Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { continue }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $cmd.Source
        $verArgs = @($cand.Prefix) + @('--version')
        $psi.Arguments = ($verArgs | ForEach-Object { ConvertTo-Win32Arg $_ }) -join ' '
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $proc = $null
        try {
            $proc = [System.Diagnostics.Process]::Start($psi)
            $outTask = $proc.StandardOutput.ReadToEndAsync()
            $errTask = $proc.StandardError.ReadToEndAsync()
            $null = $proc.WaitForExit(3000)
            if (-not $proc.HasExited) {
                try { $proc.Kill() } catch {}
                continue
            }
            $combined = ($outTask.Result + ' ' + $errTask.Result).Trim()
            if ($proc.ExitCode -eq 0 -and $combined -match 'Python\s+3\.') {
                return [pscustomobject]@{ Exe = $cmd.Source; Prefix = @($cand.Prefix); Version = $combined }
            }
        } catch {
            continue
        } finally {
            if ($null -ne $proc) { $proc.Dispose() }
        }
    }
    return $null
}

function Find-WranglerLaunch {
    $wr = Get-Command 'wrangler' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($wr) {
        return [pscustomobject]@{ Exe = $wr.Source; Prefix = @(); Label = 'wrangler' }
    }
    $npx = Get-Command 'npx' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($npx) {
        return [pscustomobject]@{ Exe = $npx.Source; Prefix = @('--yes', 'wrangler'); Label = 'npx wrangler' }
    }
    return $null
}

function Start-ManagedTool {
    param(
        [string]$ExePath,
        [string[]]$ToolArgs,
        [string]$WorkDir
    )
    $argLine = ($ToolArgs | ForEach-Object { ConvertTo-Win32Arg $_ }) -join ' '
    if ($ExePath -match '\.(cmd|bat)$') {
        $cmdExe = if ($env:ComSpec) { $env:ComSpec } else { 'cmd.exe' }
        $cmdArgs = '/d /c ""' + $ExePath + '" ' + $argLine + '"'
        return [PrvProc]::new($cmdExe, $cmdArgs, $WorkDir)
    }
    return [PrvProc]::new($ExePath, $argLine, $WorkDir)
}

function Register-JobProcess {
    param([PrvJob]$Job, [PrvProc]$Managed)
    if ($null -eq $Job -or -not $Job.IsValid -or $null -eq $Managed -or $Managed.Id -le 0) { return $false }
    try { return $Job.Assign($Managed.Id) } catch { return $false }
}

function Test-ManagedExited {
    param([PrvProc]$Managed, [int]$WaitMs = 150)
    if ($null -eq $Managed -or $null -eq $Managed.Process) { return $true }
    try { return $Managed.Process.WaitForExit($WaitMs) } catch { return $false }
}

function Stop-ProcessTreeFallback {
    param([int]$ProcessId)
    if ($ProcessId -le 0) { return }
    try {
        $null = & taskkill.exe /PID $ProcessId /T /F 2>$null
    } catch {}
}

function Test-WranglerConfig {
    param([string]$Dir)
    foreach ($name in @('wrangler.toml', 'wrangler.json', 'wrangler.jsonc')) {
        if (Test-Path -LiteralPath (Join-Path $Dir $name) -PathType Leaf) { return $true }
    }
    return $false
}

function Find-KvBindings {
    param([string]$Dir)
    $fnDir = Join-Path $Dir 'functions'
    if (-not (Test-Path -LiteralPath $fnDir -PathType Container)) { return @() }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
    $found = New-Object System.Collections.Generic.List[string]
    $rx = [regex]'\benv\.([A-Za-z_][A-Za-z0-9_]*)(?:\?\.|\.)(get|put|delete|list|getWithMetadata)\s*\('
    $files = Get-ChildItem -LiteralPath $fnDir -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in @('.js', '.ts', '.mjs') }
    foreach ($f in $files) {
        try {
            $content = [System.IO.File]::ReadAllText($f.FullName, $utf8NoBom)
            foreach ($m in $rx.Matches($content)) {
                $name = $m.Groups[1].Value
                if ($seen.Add($name)) { $found.Add($name) }
            }
        } catch {}
    }
    return @($found.ToArray() | Sort-Object)
}

function Test-TcpPortReady {
    param([int]$PortNum, [int]$TimeoutMs = 150)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $task = $client.ConnectAsync('127.0.0.1', $PortNum)
        if ($task.Wait($TimeoutMs) -and $client.Connected) { return $true }
        return $false
    } catch {
        return $false
    } finally {
        try { $client.Close() } catch {}
        try { $client.Dispose() } catch {}
    }
}

function Print-LogTail {
    param([string[]]$Lines, [string]$Label)
    if ($null -eq $Lines -or $Lines.Length -eq 0) { return }
    Write-Host (C $script:Pal.Amber "  Last output from ${Label}:")
    foreach ($l in $Lines) {
        $clean = Strip-Ansi $l
        if (-not [string]::IsNullOrWhiteSpace($clean)) {
            Write-Host ('    ' + (C $script:Pal.Muted $clean))
        }
    }
}

function Find-BrowserExe {
    param([string]$Kind)
    if ($Kind -eq 'edge') {
        $cmd = Get-Command 'msedge' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
        foreach ($cand in @(
            (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe')
        )) {
            if (-not [string]::IsNullOrWhiteSpace($cand) -and (Test-Path -LiteralPath $cand -PathType Leaf)) { return $cand }
        }
        return $null
    }
    if ($Kind -eq 'firefox') {
        $cmd = Get-Command 'firefox' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
        foreach ($cand in @(
            (Join-Path $env:ProgramFiles 'Mozilla Firefox\firefox.exe'),
            (Join-Path ${env:ProgramFiles(x86)} 'Mozilla Firefox\firefox.exe')
        )) {
            if (-not [string]::IsNullOrWhiteSpace($cand) -and (Test-Path -LiteralPath $cand -PathType Leaf)) { return $cand }
        }
        return $null
    }
    return $null
}

function Open-UrlInBrowser {
    param([string]$Url, [string]$Kind)
    try {
        if ($Kind -eq 'default') {
            Start-Process -FilePath $Url | Out-Null
            return $true
        }
        $exe = Find-BrowserExe -Kind $Kind
        if (-not $exe) {
            Write-Host (C $script:Pal.Amber "  $Kind not found on PATH or standard install path.")
            return $false
        }
        Start-Process -FilePath $exe -ArgumentList (ConvertTo-Win32Arg $Url) | Out-Null
        return $true
    } catch {
        Write-Host (C $script:Pal.Amber "  Could not open browser: $($_.Exception.Message)")
        return $false
    }
}

function Show-PreviewDisplay {
    param(
        [string]$ModeBadge,
        [string]$ModeColor,
        [string]$ServedDir,
        [string]$LocalUrl,
        [string]$TunnelUrl,
        [string]$QrUrl,
        [string[]]$KvNames,
        [string]$KvSource
    )
    $S = $script:Sym
    $maskedDir = Format-MaskedPath -FullPath $ServedDir

    $right = New-Object System.Collections.Generic.List[object]
    $hdrPlain = "PRV  $($S.Mid)  Live Preview  $ModeBadge"
    $hdrStyle = (C $script:Pal.Bold "PRV  $($S.Mid)  Live Preview") + '  ' + (C $ModeColor $ModeBadge)
    $right.Add([pscustomobject]@{ Plain = $hdrPlain; Styled = $hdrStyle })

    $infoRows = New-Object System.Collections.Generic.List[object]
    $infoRows.Add([pscustomobject]@{ Plain = "Folder:  $maskedDir"; Styled = (C $script:Pal.Muted 'Folder:  ') + $maskedDir })
    $infoRows.Add([pscustomobject]@{ Plain = "Local:   $LocalUrl"; Styled = (C $script:Pal.Muted 'Local:   ') + (C $script:Pal.Green $LocalUrl) })
    if (-not [string]::IsNullOrEmpty($TunnelUrl)) {
        $infoRows.Add([pscustomobject]@{ Plain = "Tunnel:  $TunnelUrl"; Styled = (C $script:Pal.Muted 'Tunnel:  ') + (C $script:Pal.Cyan $TunnelUrl) })
    }
    if ($KvNames -and $KvNames.Count -gt 0) {
        $kvText = ($KvNames -join ', ') + " ($KvSource)"
        $infoRows.Add([pscustomobject]@{ Plain = "KV:      $kvText"; Styled = (C $script:Pal.Muted 'KV:      ') + (C $script:Pal.Violet $kvText) })
    }

    $hk1 = '[o] Browser  [e] Edge  [f] Firefox'
    $hk2 = '[c] Copy URL  [l] Logs  [q] Quit'

    $maxPlain = $hdrPlain.Length
    foreach ($ir in $infoRows) { if ($ir.Plain.Length -gt $maxPlain) { $maxPlain = $ir.Plain.Length } }
    if ($hk1.Length -gt $maxPlain) { $maxPlain = $hk1.Length }
    if ($hk2.Length -gt $maxPlain) { $maxPlain = $hk2.Length }

    $divPlain = [string]::new($S.H, [Math]::Max(20, $maxPlain))
    $right.Add([pscustomobject]@{ Plain = $divPlain; Styled = (C $script:Pal.Cyan $divPlain) })
    foreach ($ir in $infoRows) { $right.Add($ir) }
    $right.Add([pscustomobject]@{ Plain = ''; Styled = '' })
    $right.Add([pscustomobject]@{ Plain = $hk1; Styled = (C $script:Pal.Muted $hk1) })
    $right.Add([pscustomobject]@{ Plain = $hk2; Styled = (C $script:Pal.Muted $hk2) })

    $qrLines = New-Object System.Collections.Generic.List[string]
    $qrCols = 0
    if ($script:UseColor) {
        try {
            $matrix = [PrvQr]::Encode($QrUrl)
            $n = $matrix.GetLength(0)
            $quiet = 1
            $qrCols = $n + ($quiet * 2)
            $upper = [char]0x2580
            $lower = [char]0x2584
            $full  = [char]0x2588
            $style = "$($script:Esc)[38;2;0;0;0;48;2;255;255;255m"
            $reset = "$($script:Esc)[0m"
            for ($r = 0; $r -lt $qrCols; $r += 2) {
                if (($r + 1) -ge $qrCols) {
                    $qrLines.Add("$($script:Esc)[38;2;255;255;255;49m" + ([string]::new($upper, $qrCols)) + $reset)
                    continue
                }
                $sb = New-Object System.Text.StringBuilder($qrCols + 24)
                [void]$sb.Append($style)
                for ($c = 0; $c -lt $qrCols; $c++) {
                    $mr = $r - $quiet
                    $mc = $c - $quiet
                    $top = ($mr -ge 0 -and $mr -lt $n -and $mc -ge 0 -and $mc -lt $n -and $matrix[$mr, $mc])
                    $br  = $mr + 1
                    $bot = ($br -ge 0 -and $br -lt $n -and $mc -ge 0 -and $mc -lt $n -and $matrix[$br, $mc])
                    if ($top -and $bot) { [void]$sb.Append($full) }
                    elseif ($top)       { [void]$sb.Append($upper) }
                    elseif ($bot)       { [void]$sb.Append($lower) }
                    else                { [void]$sb.Append(' ') }
                }
                [void]$sb.Append($reset)
                $qrLines.Add($sb.ToString())
            }
        } catch {
            Write-Host (C $script:Pal.Amber "  QR skipped ($($_.Exception.Message)).")
        }
    }

    $winWidth = 0
    $winHeight = 0
    try { $winWidth = [Console]::WindowWidth } catch {}
    try { $winHeight = [Console]::WindowHeight } catch {}

    $neededRows = $qrLines.Count + 2
    $sizeTipPlain = ''
    $sizeTipStyled = ''
    if ($qrLines.Count -gt 0 -and $winHeight -gt 0 -and $winHeight -lt $neededRows) {
        $sizeTipPlain = "Tip: window is $winHeight rows (need $neededRows) $($S.Mid) Ctrl+- or scroll up"
        $sizeTipStyled = C $script:Pal.Amber $sizeTipPlain
        if ($sizeTipPlain.Length -gt $maxPlain) { $maxPlain = $sizeTipPlain.Length }
    }

    $sideBySide = ($qrLines.Count -gt 0 -and $winWidth -gt 0 -and (2 + $qrCols + 3 + $maxPlain) -le $winWidth)

    Write-Host ''
    if ($sideBySide) {
        if ($sizeTipPlain) {
            $right.Add([pscustomobject]@{ Plain = $sizeTipPlain; Styled = $sizeTipStyled })
        }
        $totalRows = [Math]::Max($qrLines.Count, $right.Count)
        $rightPadTop = if ($qrLines.Count -gt $right.Count) { [int][Math]::Floor(($qrLines.Count - $right.Count) / 2) } else { 0 }
        $blankQr = ' ' * $qrCols
        for ($i = 0; $i -lt $totalRows; $i++) {
            $qPart = if ($i -lt $qrLines.Count) { $qrLines[$i] } else { $blankQr }
            $ri = $i - $rightPadTop
            if ($ri -ge 0 -and $ri -lt $right.Count -and -not [string]::IsNullOrEmpty($right[$ri].Styled)) {
                Write-Host ('  ' + $qPart + '   ' + $right[$ri].Styled)
            } else {
                Write-Host ('  ' + $qPart)
            }
        }
    } else {
        for ($i = 0; $i -lt $right.Count - 3; $i++) {
            Write-Host ('  ' + $right[$i].Styled)
        }
        if ($qrLines.Count -gt 0) {
            Write-Host ''
            foreach ($ql in $qrLines) {
                Write-Host ('  ' + $ql)
            }
        }
        Write-Host ''
        Write-Host ('  ' + (C $script:Pal.Muted $hk1))
        Write-Host ('  ' + (C $script:Pal.Muted $hk2))
        if ($sizeTipPlain) {
            Write-Host ('  ' + $sizeTipStyled)
        }
    }
}

$job = $null
$serverProc = $null
$tunnelProc = $null
$dnsProbe = $null
$serverAssigned = $false
$tunnelAssigned = $false
$sessionStarted = $false

try {
    do {
    $helpToken = $false
    if (-not [string]::IsNullOrWhiteSpace($Target)) {
        $helpToken = @('--help', '-help', '/?', '-?', '/h', '-h') -contains $Target.Trim().ToLowerInvariant()
    }
    if ($Help -or $helpToken) {
        Show-HelpCheatSheet
        $script:ExitCode = 0
        break
    }

    if ($CF -and $Static) {
        Write-ErrorLine -Message 'Cannot combine -CF and -Static.' -Hint 'Choose one mode or omit both to auto-detect.'
        $script:ExitCode = 1
        break
    }

    if ($Timeout -lt 0) {
        Write-ErrorLine -Message "Invalid -Timeout '$Timeout'." -Hint 'Use 0 (disable auto-stop) or a positive number of minutes.'
        $script:ExitCode = 1
        break
    }

    $kvRes = Normalize-KvList -RawList $KV
    if (-not $kvRes.Ok) {
        Write-ErrorLine -Message $kvRes.Error
        $script:ExitCode = 1
        break
    }

    $pathRes = Normalize-RoutePath -RawPath $Path
    if (-not $pathRes.Ok) {
        Write-ErrorLine -Message $pathRes.Error
        $script:ExitCode = 1
        break
    }
    $normPath = $pathRes.Path

    $rootResolved = if (-not [string]::IsNullOrWhiteSpace($RootDir) -and (Test-Path -LiteralPath $RootDir -PathType Container)) {
        Resolve-FullDirectoryPath $RootDir
    } else { '' }
    $cwdResolved = Resolve-FullDirectoryPath (Get-Location).ProviderPath

    if ($Menu -or ((-not $script:TargetExplicit) -and $rootResolved -and ($cwdResolved -ieq $rootResolved))) {
        $menuRes = Select-RepoFromMenu -ScanRoot $RootDir
        if ($menuRes.Cancelled) {
            $script:ExitCode = 0
            break
        }
        if (-not $menuRes.Ok) {
            Write-ErrorLine -Message $menuRes.Error
            $script:ExitCode = 1
            break
        }
        $servedDir = $menuRes.Dir
    } else {
        $targetRes = Resolve-TargetDir -RawTarget $Target -ScanRoot $RootDir
        if (-not $targetRes.Ok) {
            Write-ErrorLine -Message $targetRes.Error
            $script:ExitCode = 1
            break
        }
        $servedDir = $targetRes.Dir
    }

    if ($rootResolved -and ($servedDir -ieq $rootResolved)) {
        Write-ErrorLine -Message "Refusing to serve RootDir: $(Format-MaskedPath $servedDir)" -Hint 'Pass a project folder name or run prv -Menu.'
        $script:ExitCode = 1
        break
    }

    if (Test-BlockedRoot -DirPath $servedDir) {
        Write-ErrorLine -Message "Blocked sensitive root directory: $(Format-MaskedPath $servedDir)" -Hint 'Select a project subfolder instead of a drive or OS/user root.'
        $script:ExitCode = 1
        break
    }

    $portRes = Select-LocalPort -Requested $Port -SeedPath $servedDir
    if (-not $portRes.Ok) {
        Write-ErrorLine -Message $portRes.Error
        $script:ExitCode = 1
        break
    }
    $activePort = $portRes.Port
    if ($Port -eq 0 -and $activePort -ne $portRes.Preferred) {
        Write-Host (C $script:Pal.Amber "  Note: project port $($portRes.Preferred) in use $($script:Sym.Arrow) using $activePort (check for an open tab)")
    }
    $localUrl = "http://127.0.0.1:$activePort$normPath"

    $hasWranglerCfg = Test-WranglerConfig -Dir $servedDir
    $hasFunctions   = Test-Path -LiteralPath (Join-Path $servedDir 'functions') -PathType Container
    $isCfMode       = $CF.IsPresent -or ((-not $Static.IsPresent) -and ($hasWranglerCfg -or $hasFunctions))

    $kvNames = @($kvRes.Names)
    $kvSource = 'explicit'
    if ($isCfMode -and $kvNames.Count -eq 0 -and -not $hasWranglerCfg) {
        $kvNames = @(Find-KvBindings -Dir $servedDir)
        $kvSource = 'auto'
    }

    $pyInfo = $null
    $wrInfo = $null
    $cfBin  = $null

    if ($isCfMode) {
        $wrInfo = Find-WranglerLaunch
        if (-not $wrInfo) {
            Write-ErrorLine -Message 'Cloudflare Pages mode requires wrangler or npx.' -Hint 'Install Node.js: winget install OpenJS.NodeJS.LTS   then: npm i -g wrangler   (or pass -Static)'
            $script:ExitCode = 1
            break
        }
    } else {
        $pyInfo = Find-Python3
        if (-not $pyInfo) {
            Write-ErrorLine -Message 'Python 3 was not found (Windows Store stub ignored).' -Hint 'Install with: winget install Python.Python.3.12'
            $script:ExitCode = 1
            break
        }
    }

    if (-not $LocalOnly) {
        $cfCmd = Get-Command 'cloudflared' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cfCmd) {
            Write-ErrorLine -Message 'cloudflared was not found on PATH.' -Hint 'Install with: winget install Cloudflare.cloudflared   (or pass -LocalOnly to skip tunnel)'
            $script:ExitCode = 1
            break
        }
        $cfBin = $cfCmd.Source
    }

    if ($isCfMode) {
        $giPath = Join-Path $servedDir '.gitignore'
        if (Test-Path -LiteralPath $giPath -PathType Leaf) {
            try {
                $giText = [System.IO.File]::ReadAllText($giPath, $utf8NoBom)
                if ($giText -notmatch '\.wrangler') {
                    Write-Host (C $script:Pal.Amber "  Note: .gitignore does not list .wrangler (Wrangler creates local state there).")
                }
            } catch {}
        }
    }

    $job = [PrvJob]::new()
    $sessionStarted = $true
    $backendLabel = if ($isCfMode) { "$($wrInfo.Label) pages dev" } else { 'Python static server' }
    $startupSuffix = if ($LocalOnly) { '' } else { ' + Quick Tunnel' }
    Write-Host (C $script:Pal.Muted "  Starting $backendLabel$startupSuffix on 127.0.0.1:$activePort ...")

    if ($isCfMode) {
        $toolArgs = New-Object System.Collections.Generic.List[string]
        foreach ($p in $wrInfo.Prefix) { $toolArgs.Add($p) }
        $toolArgs.Add('pages')
        $toolArgs.Add('dev')
        $toolArgs.Add('.')
        $toolArgs.Add('--ip')
        $toolArgs.Add('127.0.0.1')
        $toolArgs.Add('--port')
        $toolArgs.Add([string]$activePort)
        foreach ($name in $kvNames) { $toolArgs.Add("--kv=$name") }

        $serverProc = Start-ManagedTool -ExePath $wrInfo.Exe -ToolArgs $toolArgs.ToArray() -WorkDir $servedDir
        $serverAssigned = Register-JobProcess -Job $job -Managed $serverProc
        $modeBadge = "CF Pages $($script:Sym.Mid) $($wrInfo.Label)"
        $modeColor = $script:Pal.Violet
    } else {
        $pyScript = @'
import datetime, functools, http.server, os, re, sys, urllib.parse
PORT = int(sys.argv[1])
SECRET_EXT_RX = re.compile(r'\.(pem|key|p12|pfx|jks|keystore|kdbx|ppk)$', re.IGNORECASE)
SECRET_NAME_RX = re.compile(r'^(secrets?\.(json|ya?ml|toml)|(credentials|service[-_]account.*)\.json)$', re.IGNORECASE)
SAFE_TPL_RX = re.compile(r'\.(example|sample|template)$', re.IGNORECASE)
class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = dict(http.server.SimpleHTTPRequestHandler.extensions_map)
    extensions_map.update({
        '.html': 'text/html; charset=utf-8',
        '.htm': 'text/html; charset=utf-8',
        '.md': 'text/markdown; charset=utf-8',
        '.txt': 'text/plain; charset=utf-8',
        '.xml': 'application/xml; charset=utf-8',
        '.js': 'text/javascript; charset=utf-8',
        '.mjs': 'text/javascript; charset=utf-8',
        '.css': 'text/css; charset=utf-8',
        '.json': 'application/json; charset=utf-8',
        '.webmanifest': 'application/manifest+json',
        '.wasm': 'application/wasm',
        '.svg': 'image/svg+xml',
        '.woff2': 'font/woff2',
        '.ico': 'image/x-icon',
        '.png': 'image/png',
        '.jpg': 'image/jpeg',
        '.jpeg': 'image/jpeg',
        '.gif': 'image/gif',
        '.webp': 'image/webp',
        '.avif': 'image/avif',
    })
    def _is_blocked_path(self, raw_path):
        clean = raw_path.split('?', 1)[0].split('#', 1)[0]
        decoded = urllib.parse.unquote(clean)
        parts = [p for p in re.split(r'[/\\]+', decoded) if p]
        for p in parts:
            if p.startswith('.') and p.lower() != '.well-known':
                return True
        if parts:
            leaf = parts[-1]
            if not SAFE_TPL_RX.search(leaf):
                if SECRET_EXT_RX.search(leaf) or SECRET_NAME_RX.search(leaf):
                    return True
        return False
    def list_directory(self, path):
        self.send_error(404, 'Not Found')
        return None
    def translate_path(self, path):
        res = super().translate_path(path)
        root_real = os.path.realpath(self.directory)
        root_nc = os.path.normcase(root_real)
        res_nc = os.path.normcase(os.path.realpath(res))
        try:
            if os.path.commonpath([root_nc, res_nc]) != root_nc:
                return os.path.join(root_real, '__prv_blocked_escape__')
        except ValueError:
            return os.path.join(root_real, '__prv_blocked_escape__')
        raw_clean = path.split('?', 1)[0].split('#', 1)[0]
        if not raw_clean.endswith('/') and not os.path.exists(res) and not os.path.splitext(res)[1]:
            html_cand = res + '.html'
            if os.path.isfile(html_cand):
                try:
                    cand_nc = os.path.normcase(os.path.realpath(html_cand))
                    if os.path.commonpath([root_nc, cand_nc]) == root_nc:
                        return html_cand
                except ValueError:
                    pass
        return res
    def send_head(self):
        if self._is_blocked_path(self.path):
            self.send_error(404, 'Not Found')
            return None
        for h in ('If-Modified-Since', 'If-None-Match', 'If-Unmodified-Since', 'If-Match'):
            if h in self.headers:
                del self.headers[h]
        return super().send_head()
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
        self.send_header('CDN-Cache-Control', 'no-store')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        super().end_headers()
    def log_message(self, fmt, *args):
        ts = datetime.datetime.now().strftime('%H:%M:%S')
        status = args[1] if len(args) > 1 else ''
        print(f'{ts}  {self.command} {self.path} -> {status}', flush=True)
    def send_error(self, code, message=None, explain=None):
        if code == 404:
            p404 = os.path.join(self.directory, '404.html')
            if os.path.isfile(p404):
                with open(p404, 'rb') as f:
                    body = f.read()
                self.send_response(404)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(body)))
                self.end_headers()
                if self.command != 'HEAD':
                    self.wfile.write(body)
                return
        super().send_error(code, message, explain)
    def copyfile(self, source, outputfile):
        try:
            super().copyfile(source, outputfile)
        except (BrokenPipeError, ConnectionResetError):
            pass
class Server(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True
handler = functools.partial(Handler, directory=os.getcwd())
with Server(('127.0.0.1', PORT), handler) as httpd:
    print(f'READY 127.0.0.1:{PORT}', flush=True)
    httpd.serve_forever()
'@
        $pyB64 = [Convert]::ToBase64String($utf8NoBom.GetBytes($pyScript))
        $toolArgs = New-Object System.Collections.Generic.List[string]
        foreach ($p in $pyInfo.Prefix) { $toolArgs.Add($p) }
        $toolArgs.Add('-u')
        $toolArgs.Add('-c')
        $toolArgs.Add("import base64;exec(base64.b64decode('$pyB64').decode('utf-8'))")
        $toolArgs.Add([string]$activePort)

        $serverProc = Start-ManagedTool -ExePath $pyInfo.Exe -ToolArgs $toolArgs.ToArray() -WorkDir $servedDir
        $serverAssigned = Register-JobProcess -Job $job -Managed $serverProc
        $modeBadge = "Static $($script:Sym.Mid) Python 3"
        $modeColor = $script:Pal.Cyan
    }

    $tunnelBase = ''
    $tunnelUrl  = ''
    if (-not $LocalOnly) {
        $cfArgs = @('tunnel', '--no-autoupdate', '--url', "http://127.0.0.1:$activePort")
        $tunnelProc = Start-ManagedTool -ExePath $cfBin -ToolArgs $cfArgs -WorkDir $servedDir
        $tunnelAssigned = Register-JobProcess -Job $job -Managed $tunnelProc
    }

    $combinedTimeoutMs = if ($isCfMode) { 35000 } else { 20000 }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $serverReady = $false
    $tunnelReady = $LocalOnly.IsPresent
    $urlAtMs = -1
    $registered = $false
    $tunnelRx = [regex]'https?://(?!api\.)[a-z0-9-]+\.trycloudflare\.com'
    while ($sw.ElapsedMilliseconds -lt $combinedTimeoutMs) {
        if ($serverProc.HasExited) {
            Start-Sleep -Milliseconds 150
            Write-ErrorLine -Message "Local server exited early (code $($serverProc.ExitCode))."
            Print-LogTail -Lines ($serverProc.GetTail(12)) -Label 'server'
            $script:ExitCode = 1
            break
        }
        if ($tunnelProc) {
            foreach ($line in $tunnelProc.DrainLines()) {
                $clean = Strip-Ansi $line
                if (-not $tunnelBase) {
                    $m = $tunnelRx.Match($clean)
                    if ($m.Success) {
                        $tunnelBase = $m.Value.TrimEnd('/')
                        $urlAtMs = $sw.ElapsedMilliseconds
                    }
                }
                if ($clean -match 'Registered tunnel connection') {
                    $registered = $true
                }
            }
            if ($tunnelProc.HasExited) {
                Start-Sleep -Milliseconds 150
                foreach ($line in $tunnelProc.DrainLines()) {
                    $clean = Strip-Ansi $line
                    if (-not $tunnelBase) {
                        $m = $tunnelRx.Match($clean)
                        if ($m.Success) { $tunnelBase = $m.Value.TrimEnd('/') }
                    }
                }
                Write-ErrorLine -Message "cloudflared exited early (code $($tunnelProc.ExitCode))."
                Print-LogTail -Lines ($tunnelProc.GetTail(12)) -Label 'cloudflared'
                $script:ExitCode = 1
                break
            }
            if (-not $tunnelReady -and $tunnelBase -and ($registered -or ($sw.ElapsedMilliseconds - $urlAtMs) -ge 3000)) {
                $tunnelReady = $true
            }
        }
        if (-not $serverReady -and (Test-TcpPortReady -PortNum $activePort -TimeoutMs 100)) {
            $serverReady = $true
        }
        if ($serverReady -and $tunnelReady) {
            break
        }
        Start-Sleep -Milliseconds 120
    }
    if ($script:ExitCode -ne 0) { break }
    if (-not $serverReady -or -not $tunnelReady) {
        $timeoutSec = [math]::Round($combinedTimeoutMs / 1000)
        if (-not $serverReady) {
            Write-ErrorLine -Message "Timed out waiting for local server on 127.0.0.1:$activePort (${timeoutSec}s)."
            Print-LogTail -Lines ($serverProc.GetTail(12)) -Label 'server'
        }
        if (-not $tunnelReady -and $tunnelProc) {
            if (-not $tunnelBase) {
                Write-ErrorLine -Message "Timed out waiting for trycloudflare.com URL from cloudflared (${timeoutSec}s)."
            } else {
                Write-ErrorLine -Message "Timed out waiting for cloudflared tunnel registration (${timeoutSec}s)."
            }
            Print-LogTail -Lines ($tunnelProc.GetTail(12)) -Label 'cloudflared'
        }
        $script:ExitCode = 1
        break
    }
    if (-not $LocalOnly) {
        $tunnelUrl = "$tunnelBase$normPath"
    }

    $activeUrl = if ($tunnelUrl) { $tunnelUrl } else { $localUrl }
    $null = $serverProc.DrainLines()

    Show-PreviewDisplay -ModeBadge $modeBadge -ModeColor $modeColor -ServedDir $servedDir `
        -LocalUrl $localUrl -TunnelUrl $tunnelUrl -QrUrl $activeUrl -KvNames $kvNames -KvSource $kvSource

    $dnsReported = $false
    if (-not $LocalOnly -and -not [string]::IsNullOrEmpty($tunnelBase)) {
        $tunnelHost = ''
        try { $tunnelHost = ([Uri]$tunnelBase).Host } catch {}
        if (-not [string]::IsNullOrEmpty($tunnelHost)) {
            if ($PSVersionTable.PSVersion.Major -lt 6) {
                try {
                    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                } catch {}
            }
            $dnsProbe = [PrvDnsProbe]::new($tunnelHost, 60)
            Write-Host (C $script:Pal.Muted "  $($script:Sym.Dot) Tunnel DNS: propagating... (local [o]/[e]/[f] ready now)")
        }
    }

    if ($Open) {
        $null = Open-UrlInBrowser -Url $localUrl -Kind 'default'
    }

    $showLogs = $false
    $warnedServerDead = $false
    $warnedTunnelDead = $false
    $idleSw = [System.Diagnostics.Stopwatch]::StartNew()

    if (-not [Console]::IsInputRedirected) {
        $origTreatC = [Console]::TreatControlCAsInput
        [Console]::TreatControlCAsInput = $true
        while ($true) {
            if ($null -ne $dnsProbe -and -not $dnsReported -and $dnsProbe.State -ne 'pending') {
                $dState = $dnsProbe.State
                $dSec = $dnsProbe.ElapsedSeconds
                if ($dState -eq 'ready') {
                    Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Check) Tunnel DNS ready ($('{0:0.0}' -f $dSec)s) $($script:Sym.Em) scan QR now"))
                } else {
                    Write-Host ('  ' + (C $script:Pal.Amber "$($script:Sym.Dot) Tunnel DNS still propagating $($script:Sym.Em) if phone shows ERR_NAME_NOT_RESOLVED, wait a moment and reload"))
                }
                $dnsReported = $true
                try { $dnsProbe.Dispose() } catch {}
                $dnsProbe = $null
            }
            if (-not $warnedServerDead -and $serverProc.HasExited) {
                $warnedServerDead = $true
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Warning: local server exited unexpectedly (code $($serverProc.ExitCode)).")
                Print-LogTail -Lines ($serverProc.GetTail(8)) -Label 'server'
            }
            if ($tunnelProc -and -not $warnedTunnelDead -and $tunnelProc.HasExited) {
                $warnedTunnelDead = $true
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Warning: cloudflared tunnel exited unexpectedly (code $($tunnelProc.ExitCode)).")
                Print-LogTail -Lines ($tunnelProc.GetTail(8)) -Label 'cloudflared'
            }

            $lines = $serverProc.DrainLines()
            if ($lines.Length -gt 0) { $idleSw.Restart() }
            if ($showLogs -and $lines.Length -gt 0) {
                foreach ($l in $lines) {
                    $clean = Strip-Ansi $l
                    if (-not [string]::IsNullOrWhiteSpace($clean)) {
                        Write-Host ('  ' + (C $script:Pal.Muted $clean))
                    }
                }
            }
            if ($tunnelProc) { $null = $tunnelProc.DrainLines() }

            if ([Console]::KeyAvailable) {
                $key = [Console]::ReadKey($true)
                $isCtrlC = ($key.Key -eq [ConsoleKey]::C -and ($key.Modifiers -band [ConsoleModifiers]::Control)) -or ([int]$key.KeyChar -eq 3)
                if ($isCtrlC) {
                    break
                }
                if (($key.Modifiers -band ([ConsoleModifiers]::Control -bor [ConsoleModifiers]::Alt)) -ne 0) { continue }
                if ($key.Key -eq [ConsoleKey]::Q) {
                    break
                }
                $handledKey = $false
                switch ($key.Key) {
                    ([ConsoleKey]::O) {
                        $handledKey = $true
                        if (Open-UrlInBrowser -Url $localUrl -Kind 'default') {
                            Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Arrow) Opened default browser: $localUrl"))
                        }
                    }
                    ([ConsoleKey]::E) {
                        $handledKey = $true
                        if (Open-UrlInBrowser -Url $localUrl -Kind 'edge') {
                            Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Arrow) Opened Edge: $localUrl"))
                        }
                    }
                    ([ConsoleKey]::F) {
                        $handledKey = $true
                        if (Open-UrlInBrowser -Url $localUrl -Kind 'firefox') {
                            Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Arrow) Opened Firefox: $localUrl"))
                        }
                    }
                    ([ConsoleKey]::C) {
                        $handledKey = $true
                        try {
                            Set-Clipboard -Value $activeUrl
                            Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Check) Copied URL: $activeUrl"))
                        } catch {
                            Write-Host (C $script:Pal.Amber "  Clipboard failed: $($_.Exception.Message)")
                        }
                    }
                    ([ConsoleKey]::L) {
                        $handledKey = $true
                        $showLogs = -not $showLogs
                        $stateLabel = if ($showLogs) { 'ON' } else { 'OFF' }
                        $stateColor = if ($showLogs) { $script:Pal.Green } else { $script:Pal.Muted }
                        Write-Host ('  ' + (C $stateColor "$($script:Sym.Dot) Live server logs: $stateLabel"))
                    }
                }
                if ($handledKey) { $idleSw.Restart() }
            }
            if (-not $LocalOnly -and $Timeout -gt 0 -and $idleSw.Elapsed.TotalMinutes -ge $Timeout) {
                Write-Host ('  ' + (C $script:Pal.Amber "$($script:Sym.Dot) Idle timeout (${Timeout}m with no requests) $($script:Sym.Mid) stopping tunnel."))
                break
            }
            Start-Sleep -Milliseconds 100
        }
    } else {
        Write-Host (C $script:Pal.Muted "  Input redirected $($script:Sym.Mid) hotkeys disabled; terminate process to stop.")
        while (-not $serverProc.HasExited) {
            if ($null -ne $dnsProbe -and -not $dnsReported -and $dnsProbe.State -ne 'pending') {
                $dState = $dnsProbe.State
                $dSec = $dnsProbe.ElapsedSeconds
                if ($dState -eq 'ready') {
                    Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Check) Tunnel DNS ready ($('{0:0.0}' -f $dSec)s) $($script:Sym.Em) scan QR now"))
                } else {
                    Write-Host ('  ' + (C $script:Pal.Amber "$($script:Sym.Dot) Tunnel DNS still propagating $($script:Sym.Em) if phone shows ERR_NAME_NOT_RESOLVED, wait a moment and reload"))
                }
                $dnsReported = $true
                try { $dnsProbe.Dispose() } catch {}
                $dnsProbe = $null
            }
            $lines = $serverProc.DrainLines()
            if ($lines.Length -gt 0) { $idleSw.Restart() }
            if ($tunnelProc) { $null = $tunnelProc.DrainLines() }
            if (-not $LocalOnly -and $Timeout -gt 0 -and $idleSw.Elapsed.TotalMinutes -ge $Timeout) {
                Write-Host ('  ' + (C $script:Pal.Amber "$($script:Sym.Dot) Idle timeout (${Timeout}m with no requests) $($script:Sym.Mid) stopping tunnel."))
                break
            }
            Start-Sleep -Milliseconds 250
        }
    }
    } while ($false)
} finally {
    if ($null -ne $dnsProbe) {
        try { $dnsProbe.Dispose() } catch {}
        $dnsProbe = $null
    }
    if ($null -ne $origTreatC) {
        try { [Console]::TreatControlCAsInput = $origTreatC } catch {}
    }

    $srvPid = if ($null -ne $serverProc) { $serverProc.Id } else { 0 }
    $tunPid = if ($null -ne $tunnelProc) { $tunnelProc.Id } else { 0 }

    if ($null -ne $job) {
        try { $job.Dispose() } catch {}
    }
    if ($srvPid -gt 0 -and (-not $serverAssigned -or -not (Test-ManagedExited -Managed $serverProc -WaitMs 150))) {
        Stop-ProcessTreeFallback -ProcessId $srvPid
    }
    if ($tunPid -gt 0 -and (-not $tunnelAssigned -or -not (Test-ManagedExited -Managed $tunnelProc -WaitMs 150))) {
        Stop-ProcessTreeFallback -ProcessId $tunPid
    }
    if ($null -ne $tunnelProc) { try { $tunnelProc.Dispose() } catch {} }
    if ($null -ne $serverProc) { try { $serverProc.Dispose() } catch {} }

    if ($sessionStarted) {
        Write-Host ('  ' + (C $script:Pal.Green "$($script:Sym.Check) Stopped cleanly"))
    }
    try {
        [Console]::OutputEncoding = $origOutEnc
        [Console]::InputEncoding  = $origInEnc
    } catch {}
}

exit $script:ExitCode
