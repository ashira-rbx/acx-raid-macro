// ACX Raid Macro - core: keys, steps, profiles, input sending and the macro runner.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace AcxRaidMacro
{
    // ------------------------------------------------------------------ Win32

    static class Native
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Sequential)]
        public struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Explicit)]
        public struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
        [StructLayout(LayoutKind.Sequential)]
        public struct INPUT { public uint type; public InputUnion U; }
        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left, Top, Right, Bottom; }
        [StructLayout(LayoutKind.Sequential)]
        public struct POINT { public int X, Y; }

        [DllImport("user32.dll", SetLastError = true)]
        static extern uint SendInput(uint n, INPUT[] inputs, int size);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
        [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
        [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
        [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern int GetKeyNameText(int lParam, StringBuilder sb, int n);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll")] static extern IntPtr GetKeyboardLayout(uint thread);
        [DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint ms);

        // The keyboard layout of the program that owns a window (no window: of this app). 0 when Windows does not tell.
        public static uint LayoutOf(IntPtr hwnd)
        {
            uint pid, tid = 0;
            if (hwnd != IntPtr.Zero) tid = GetWindowThreadProcessId(hwnd, out pid);
            return (uint)(GetKeyboardLayout(tid).ToInt64() & 0xFFFFFFFF);
        }

        // The upper half of the value is the layout itself, the lower half the language it is listed under.
        public static bool LayoutIsUS(uint hkl)
        {
            if (hkl == 0) return true;   // unknown: do not warn
            uint dev = hkl >> 16, lang = hkl & 0xFFFF;
            return dev == 0x0409 || (dev >= 0xE000 && lang == 0x0409);
        }

        public static string LayoutName(uint hkl)
        {
            if (hkl == 0) return "unknown";
            int dev = (int)(hkl >> 16), lang = (int)(hkl & 0xFFFF);
            if (dev == 0x0409) return "English (US)";
            try { return CultureInfo.GetCultureInfo(dev < 0xE000 ? dev : lang).EnglishName; }
            catch { return "0x" + hkl.ToString("X8"); }
        }
        [DllImport("winmm.dll")] public static extern uint timeEndPeriod(uint ms);

        static readonly int InputSize = Marshal.SizeOf(typeof(INPUT));

        // Keys are sent by scan code (physical key position), the same way a real key press arrives.
        public static void Key(int scan, bool ext, bool up)
        {
            INPUT[] a = new INPUT[1];
            a[0].type = 1;
            a[0].U.ki.wScan = (ushort)scan;
            a[0].U.ki.dwFlags = 0x0008u | (ext ? 0x0001u : 0u) | (up ? 0x0002u : 0u);
            SendInput(1, a, InputSize);
        }

        public static void MouseMoveRelative(int dx, int dy)
        {
            INPUT[] a = new INPUT[1];
            a[0].type = 0;
            a[0].U.mi.dx = dx;
            a[0].U.mi.dy = dy;
            a[0].U.mi.dwFlags = 0x0001u;
            SendInput(1, a, InputSize);
        }

        public static void MouseLeft(bool down)
        {
            INPUT[] a = new INPUT[1];
            a[0].type = 0;
            a[0].U.mi.dwFlags = down ? 0x0002u : 0x0004u;
            SendInput(1, a, InputSize);
        }

        // Name of a physical key in the user's current keyboard layout ("\" on a US board, "#" on a UK one).
        public static string KeyName(int code)
        {
            int scan = code & 0xFF;
            bool ext = (code & 0x100) != 0;
            StringBuilder sb = new StringBuilder(64);
            int n = GetKeyNameText((scan << 16) | (ext ? (1 << 24) : 0), sb, sb.Capacity);
            if (n <= 0) return "key " + scan.ToString("X2");
            return sb.ToString();
        }
    }

    // ------------------------------------------------------------------ Keys

    class KeyInfo
    {
        public string Name;
        public int Scan;
        public bool Ext;
        public int Vk;
    }

    static class KeyTable
    {
        public const string Nav = "NAV";
        public const string Interact = "INTERACT";

        public static readonly List<KeyInfo> All = new List<KeyInfo>();
        static readonly Dictionary<string, KeyInfo> byName = new Dictionary<string, KeyInfo>(StringComparer.OrdinalIgnoreCase);
        static readonly Dictionary<int, KeyInfo> byVk = new Dictionary<int, KeyInfo>();

        static void Add(string name, int scan, bool ext, int vk)
        {
            KeyInfo k = new KeyInfo();
            k.Name = name; k.Scan = scan; k.Ext = ext; k.Vk = vk;
            All.Add(k);
            byName[name] = k;
            if (vk != 0 && !byVk.ContainsKey(vk)) byVk[vk] = k;
        }

        static KeyTable()
        {
            string letters = "QWERTYUIOP";
            for (int i = 0; i < letters.Length; i++) Add(letters[i].ToString(), 0x10 + i, false, letters[i]);
            letters = "ASDFGHJKL";
            for (int i = 0; i < letters.Length; i++) Add(letters[i].ToString(), 0x1E + i, false, letters[i]);
            letters = "ZXCVBNM";
            for (int i = 0; i < letters.Length; i++) Add(letters[i].ToString(), 0x2C + i, false, letters[i]);
            All.Sort(delegate(KeyInfo a, KeyInfo b) { return string.CompareOrdinal(a.Name, b.Name); });
            for (int i = 1; i <= 9; i++) Add(i.ToString(), 0x01 + i, false, 0x30 + i);
            Add("0", 0x0B, false, 0x30);
            Add("Up", 0x48, true, 0x26);
            Add("Down", 0x50, true, 0x28);
            Add("Left", 0x4B, true, 0x25);
            Add("Right", 0x4D, true, 0x27);
            Add("Enter", 0x1C, false, 0x0D);
            Add("Space", 0x39, false, 0x20);
            Add("Esc", 0x01, false, 0x1B);
            Add("Tab", 0x0F, false, 0x09);
            Add("Shift", 0x2A, false, 0x10);
            Add("Ctrl", 0x1D, false, 0x11);
            Add("Alt", 0x38, false, 0x12);
            Add("Backspace", 0x0E, false, 0x08);
            for (int i = 1; i <= 10; i++) Add("F" + i, 0x3A + i, false, 0x6F + i);
            Add("F11", 0x57, false, 0x7A);
            Add("F12", 0x58, false, 0x7B);
            Add("Backslash", 0x2B, false, 0);   // 0xDC is imported as the menu key instead
            Add("Minus", 0x0C, false, 0xBD);
            Add("Equals", 0x0D, false, 0xBB);
            Add("LBracket", 0x1A, false, 0xDB);
            Add("RBracket", 0x1B, false, 0xDD);
            Add("Semicolon", 0x27, false, 0xBA);
            Add("Quote", 0x28, false, 0xDE);
            Add("Backquote", 0x29, false, 0xC0);
            Add("Comma", 0x33, false, 0xBC);
            Add("Period", 0x34, false, 0xBE);
            Add("Slash", 0x35, false, 0xBF);
        }

        public static bool IsKnown(string name)
        {
            if (name == null) return false;
            if (string.Equals(name, Nav, StringComparison.OrdinalIgnoreCase)) return true;
            if (string.Equals(name, Interact, StringComparison.OrdinalIgnoreCase)) return true;
            return byName.ContainsKey(name);
        }

        public static KeyInfo Find(string name)
        {
            KeyInfo k;
            return byName.TryGetValue(name, out k) ? k : null;
        }

        public static string NameFromVk(int vk)
        {
            if (vk == 0xDC) return Nav;
            if (vk == 0xA0 || vk == 0xA1) vk = 0x10;
            if (vk == 0xA2 || vk == 0xA3) vk = 0x11;
            if (vk == 0xA4 || vk == 0xA5) vk = 0x12;
            KeyInfo k;
            return byVk.TryGetValue(vk, out k) ? k.Name : null;
        }

        // Canonical spelling of a key name ("nav" -> "NAV", "enter" -> "Enter").
        public static string Canon(string name)
        {
            if (string.Equals(name, Nav, StringComparison.OrdinalIgnoreCase)) return Nav;
            if (string.Equals(name, Interact, StringComparison.OrdinalIgnoreCase)) return Interact;
            KeyInfo k = Find(name);
            return k != null ? k.Name : name;
        }
    }

    // ------------------------------------------------------------------ Steps

    enum StepKind { Hold, Press, Down, Up, Wait, Click }

    class Step
    {
        public StepKind Kind = StepKind.Wait;
        public string Key = "";
        public string Time = "";    // milliseconds, or a setting name, or setting+ms / setting-ms
        public string Count = "";   // number, or a setting name
        public double X = 50, Y = 50; // click position in % of the game window
        public string Note = "";

        public Step Clone() { return (Step)MemberwiseClone(); }

        static string F(double d) { return d.ToString("0.##", CultureInfo.InvariantCulture); }

        public string ToLine()
        {
            string s;
            switch (Kind)
            {
                case StepKind.Hold: s = "hold " + Key + " " + Time; break;
                case StepKind.Press:
                    s = "press " + Key;
                    if (Count != "" || Time != "") s += " " + (Count == "" ? "1" : Count);
                    if (Time != "") s += " " + Time;
                    break;
                case StepKind.Down: s = "down " + Key; break;
                case StepKind.Up: s = "up " + Key; break;
                case StepKind.Click:
                    s = "click " + F(X) + " " + F(Y) + " " + (Count == "" ? "1" : Count);
                    if (Time != "") s += " " + Time;
                    break;
                default: s = "wait " + Time; break;
            }
            if (Note != "") s += " ; " + Note.Replace('\r', ' ').Replace('\n', ' ');
            return s;
        }

        public static Step Parse(string line)
        {
            Step st = new Step();
            int semi = line.IndexOf(';');
            if (semi >= 0)
            {
                st.Note = line.Substring(semi + 1).Trim();
                line = line.Substring(0, semi);
            }
            string[] t = line.Split(new char[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
            if (t.Length == 0) throw new FormatException("empty step");
            string kind = t[0].ToLowerInvariant();
            if (kind == "hold")
            {
                if (t.Length != 3) throw new FormatException("use: hold KEY MILLISECONDS");
                st.Kind = StepKind.Hold; st.Key = KeyTable.Canon(t[1]); st.Time = t[2];
            }
            else if (kind == "press")
            {
                if (t.Length < 2 || t.Length > 4) throw new FormatException("use: press KEY [COUNT [GAP]]");
                st.Kind = StepKind.Press; st.Key = KeyTable.Canon(t[1]);
                if (t.Length > 2) st.Count = t[2];
                if (t.Length > 3) st.Time = t[3];
            }
            else if (kind == "down" || kind == "up")
            {
                if (t.Length != 2) throw new FormatException("use: " + kind + " KEY");
                st.Kind = kind == "down" ? StepKind.Down : StepKind.Up; st.Key = KeyTable.Canon(t[1]);
            }
            else if (kind == "wait")
            {
                if (t.Length != 2) throw new FormatException("use: wait MILLISECONDS");
                st.Kind = StepKind.Wait; st.Time = t[1];
            }
            else if (kind == "click")
            {
                if (t.Length < 3 || t.Length > 5) throw new FormatException("use: click X% Y% [COUNT [GAP]]");
                st.Kind = StepKind.Click;
                if (!double.TryParse(t[1], NumberStyles.Float, CultureInfo.InvariantCulture, out st.X) ||
                    !double.TryParse(t[2], NumberStyles.Float, CultureInfo.InvariantCulture, out st.Y))
                    throw new FormatException("click position must be two numbers (percent of the game window)");
                if (t.Length > 3) st.Count = t[3];
                if (t.Length > 4) st.Time = t[4];
            }
            else throw new FormatException("unknown step '" + t[0] + "'");
            if (st.Count == "1") st.Count = "";
            return st;
        }
    }

    class Section
    {
        public string Name = "Section";
        public string When = "always";   // always | chest:big | chest:small
        public bool Enabled = true;
        public List<Step> Steps = new List<Step>();

        public Section Clone()
        {
            Section s = new Section();
            s.Name = Name; s.When = When; s.Enabled = Enabled;
            foreach (Step st in Steps) s.Steps.Add(st.Clone());
            return s;
        }
    }

    // ------------------------------------------------------------------ Raids

    class RaidInfo
    {
        public string Id, Name, Steps;
        public int Rooms;             // rooms in a stage: the last one is the room before the card
        public string[][] Settings;   // the default settings of this raid that differ from Profile.Defaults
    }

    static class Raids
    {
        public static readonly RaidInfo[] All = new RaidInfo[] {
            Make("curse", "Curse City", 3, DefaultProfile.Text, new string[0][]),
            Make("fire", "Fire Clan", 3, DefaultProfile.Fire, new string[0][]),   // same default times as Curse City
            // Marines has four rooms: 10 seconds for rooms 1 to 3, 20 for the last one (fight_sN_r4 is 20 already)
            Make("marines", "Marines", 4, DefaultProfile.Marines, new string[][] {
                new string[] { "fight_s1_r3", "10" }, new string[] { "fight_s2_r3", "10" }, new string[] { "fight_s3_r3", "10" } }),
            // Ant Hive: the default times of Curse City, but room 2 of stage 3 took 13 seconds in the recorded run
            Make("ant", "Ant Hive", 3, DefaultProfile.Ant, new string[][] { new string[] { "fight_s3_r2", "15" } }),
        };

        static RaidInfo Make(string id, string name, int rooms, string steps, string[][] settings)
        {
            RaidInfo r = new RaidInfo();
            r.Id = id; r.Name = name; r.Rooms = rooms; r.Steps = steps; r.Settings = settings;
            return r;
        }

        // An unknown or missing name is the first raid: files from before 1.7 have no raid line and are Curse City.
        public static RaidInfo Find(string id)
        {
            foreach (RaidInfo r in All) if (string.Equals(r.Id, id, StringComparison.OrdinalIgnoreCase)) return r;
            return All[0];
        }

        public static int IndexOf(string id) { return Array.IndexOf(All, Find(id)); }
    }

    // ------------------------------------------------------------------ Profile

    class Profile
    {
        public const string Header = "ACX-RAID-MACRO 1";

        // name, default. Times are in seconds unless the name ends in _ms.
        public static readonly string[][] Defaults = new string[][] {
            new string[] { "nav_key", "43" },        // scan code 0x2B: the \ key (# on UK/EU keyboards)
            new string[] { "interact_key", "18" },   // scan code 0x12: E
            new string[] { "hotkey", "F8" },
            new string[] { "raid", "curse" },        // which raid the steps and times are for, see Raids
            new string[] { "fight_s1_r1", "10" }, new string[] { "fight_s1_r2", "10" }, new string[] { "fight_s1_r3", "20" },
            new string[] { "fight_s2_r1", "10" }, new string[] { "fight_s2_r2", "10" }, new string[] { "fight_s2_r3", "20" },
            new string[] { "fight_s3_r1", "10" }, new string[] { "fight_s3_r2", "10" }, new string[] { "fight_s3_r3", "20" },
            // a fourth room, only used by raids with four rooms in a stage (Marines)
            new string[] { "fight_s1_r4", "20" }, new string[] { "fight_s2_r4", "20" }, new string[] { "fight_s3_r4", "20" },
            new string[] { "fight_boss", "30" },
            new string[] { "extra_fight", "0" },
            new string[] { "menu_delay", "2" },
            new string[] { "card_wait", "5" },
            new string[] { "load_stage", "6" },
            new string[] { "load_boss", "9" },
            new string[] { "load_retry", "13" },
            new string[] { "chest", "big" },
            new string[] { "e_presses", "10" },
            new string[] { "clicks", "3" },
            new string[] { "tap_ms", "140" },
            new string[] { "loops", "0" },
            new string[] { "countdown", "5" },
            new string[] { "focus_guard", "1" },
            new string[] { "topmost", "1" },
            new string[] { "settings_ver", SettingsVer },   // which built-in macro the file was saved with, see SavedSettingsVer
        };

        // Which built-in macro a file was saved with: no line = before 1.3, 2 = 1.3 and 1.4,
        // 3 = 1.5 (the game got an update log button: one more Right when picking the card),
        // 4 = 1.6 (one more Right before Next Stage as well).
        public const string SettingsVer = "4";
        public static readonly int SettingsVerNumber = int.Parse(SettingsVer);

        // The settings_ver of a saved file, 0 when it has none.
        public static int SavedSettingsVer(string text)
        {
            foreach (string raw in text.Split('\n'))
            {
                string line = raw.Trim();
                if (line.StartsWith("[section]", StringComparison.OrdinalIgnoreCase)) break;
                if (line.StartsWith("settings_ver=", StringComparison.OrdinalIgnoreCase))
                {
                    int v;
                    return int.TryParse(line.Substring("settings_ver=".Length).Trim(), out v) ? v : 0;
                }
            }
            return 0;
        }

        // What a person chose for their own computer. Kept when an old save is replaced by the built-in macro.
        public static readonly string[] PersonalKeys = new string[] {
            "nav_key", "interact_key", "hotkey", "chest", "mac_nav_key", "mac_interact_key", "mac_key_mode" };

        public void KeepPersonal(Profile old)
        {
            foreach (string k in PersonalKeys)
                if (old.S.ContainsKey(k)) S[k] = old.S[k];
        }

        // What stays the same when the raid is switched: the keys and how the app runs.
        // The steps, the times and the chest choice belong to each raid.
        public static readonly string[] SharedKeys = new string[] {
            "nav_key", "interact_key", "hotkey", "mac_nav_key", "mac_interact_key", "mac_key_mode",
            "tap_ms", "loops", "countdown", "focus_guard", "topmost" };

        public void KeepShared(Profile old)
        {
            foreach (string k in SharedKeys)
                if (old.S.ContainsKey(k)) S[k] = old.S[k];
        }

        public static readonly string[] TimeVars = new string[] {
            "fight_s1_r1", "fight_s1_r2", "fight_s1_r3", "fight_s2_r1", "fight_s2_r2", "fight_s2_r3",
            "fight_s3_r1", "fight_s3_r2", "fight_s3_r3", "fight_s1_r4", "fight_s2_r4", "fight_s3_r4", "fight_boss",
            "menu_delay", "card_wait", "load_stage", "load_boss", "load_retry" };
        public static readonly string[] CountVars = new string[] { "e_presses", "clicks" };

        public Dictionary<string, string> S = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        public List<Section> Sections = new List<Section>();

        public Profile()
        {
            foreach (string[] d in Defaults) S[d[0]] = d[1];
        }

        public static string FriendlyVar(string name)
        {
            name = name.ToLowerInvariant();
            if (name == "fight_boss") return "Boss fight";
            if (name.StartsWith("fight_s") && name.Length == 11)
                return "Fight: stage " + name[7] + ", room " + name[10];
            if (name == "menu_delay") return "Menu pause";
            if (name == "card_wait") return "Wait after card";
            if (name == "load_stage") return "Loading next stage";
            if (name == "load_boss") return "Loading boss stage";
            if (name == "load_retry") return "Loading after Retry";
            if (name == "e_presses") return "E presses";
            if (name == "clicks") return "clicks to continue";
            return name;
        }

        public string Get(string k)
        {
            string v;
            return S.TryGetValue(k, out v) ? v : "";
        }

        public double GetD(string k)
        {
            double d;
            return double.TryParse(Get(k), NumberStyles.Float, CultureInfo.InvariantCulture, out d) ? d : 0;
        }

        public int GetI(string k) { return (int)Math.Round(GetD(k)); }

        public void Set(string k, string v) { S[k] = v; }

        public void SetD(string k, double v) { S[k] = v.ToString("0.###", CultureInfo.InvariantCulture); }

        public bool IsActive(Section s)
        {
            if (!s.Enabled) return false;
            if (s.When == "chest:big") return Get("chest") != "small";
            if (s.When == "chest:small") return Get("chest") == "small";
            return true;
        }

        static bool IsVar(string[] list, string name)
        {
            foreach (string v in list) if (string.Equals(v, name, StringComparison.OrdinalIgnoreCase)) return true;
            return false;
        }

        // Time token -> milliseconds. Accepts "1500", "fight_boss", "fight_boss-11400", "menu_delay+200".
        public bool TryMs(string token, out double ms)
        {
            ms = 0;
            if (token == null) return false;
            token = token.Trim();
            if (token == "") return false;
            double d;
            if (double.TryParse(token, NumberStyles.Float, CultureInfo.InvariantCulture, out d))
            {
                if (d < 0 || d > 86400000) return false;
                ms = d;
                return true;
            }
            string name = token;
            double offset = 0;
            int op = Math.Max(token.LastIndexOf('+'), token.LastIndexOf('-'));
            if (op > 0)
            {
                name = token.Substring(0, op).Trim();
                if (!double.TryParse(token.Substring(op + 1).Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out offset)) return false;
                if (token[op] == '-') offset = -offset;
            }
            if (!IsVar(TimeVars, name)) return false;
            double v = GetD(name) * 1000.0;
            if (name.StartsWith("fight_", StringComparison.OrdinalIgnoreCase)) v += GetD("extra_fight") * 1000.0;
            ms = Math.Max(0, v + offset);
            return true;
        }

        public bool TryCount(string token, out int n)
        {
            n = 1;
            if (token == null) return false;
            token = token.Trim();
            if (token == "") return true;
            if (int.TryParse(token, NumberStyles.Integer, CultureInfo.InvariantCulture, out n)) return n >= 0 && n <= 10000;
            if (!IsVar(CountVars, token)) return false;
            n = Math.Max(0, GetI(token));
            return true;
        }

        public double GapMs(Step st)
        {
            double g;
            if (st.Time != "" && TryMs(st.Time, out g)) return g;
            return st.Kind == StepKind.Click ? 1000 : 300;
        }

        public static string FormatMs(double ms)
        {
            if (ms < 10000) return ((long)Math.Round(ms)).ToString(CultureInfo.InvariantCulture) + " ms";
            return (ms / 1000.0).ToString("0.#", CultureInfo.InvariantCulture) + " s";
        }

        public string DescribeTime(string token)
        {
            double ms;
            if (!TryMs(token, out ms)) return "?? " + token;
            double d;
            if (double.TryParse(token, NumberStyles.Float, CultureInfo.InvariantCulture, out d)) return FormatMs(ms);
            string name = token;
            string tail = "";
            int op = Math.Max(token.LastIndexOf('+'), token.LastIndexOf('-'));
            if (op > 0)
            {
                name = token.Substring(0, op).Trim();
                double off;
                double.TryParse(token.Substring(op + 1).Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out off);
                tail = (token[op] == '-' ? " - " : " + ") + (off / 1000.0).ToString("0.###", CultureInfo.InvariantCulture) + " s";
            }
            return FriendlyVar(name) + tail + "  (" + (ms / 1000.0).ToString("0.#", CultureInfo.InvariantCulture) + " s)";
        }

        public string KeyLabel(string key)
        {
            if (key == KeyTable.Nav) return "Menu key [" + Native.KeyName(GetI("nav_key")) + "]";
            if (key == KeyTable.Interact) return "Chest key [" + Native.KeyName(GetI("interact_key")) + "]";
            return key;
        }

        public string DescribeStep(Step st)
        {
            int n;
            switch (st.Kind)
            {
                case StepKind.Hold: return KeyLabel(st.Key) + "  for " + DescribeTime(st.Time);
                case StepKind.Press:
                    if (st.Count == "") return KeyLabel(st.Key);
                    TryCount(st.Count, out n);
                    return KeyLabel(st.Key) + "  x " + n + (IsVar(CountVars, st.Count) ? " (" + FriendlyVar(st.Count) + ")" : "") + ", gap " + FormatMs(GapMs(st));
                case StepKind.Down:
                case StepKind.Up: return KeyLabel(st.Key);
                case StepKind.Click:
                    TryCount(st.Count, out n);
                    return "at " + st.X.ToString("0.#", CultureInfo.InvariantCulture) + "%, " + st.Y.ToString("0.#", CultureInfo.InvariantCulture) + "%" +
                        (st.Count == "" ? "" : "  x " + n + (IsVar(CountVars, st.Count) ? " (" + FriendlyVar(st.Count) + ")" : "") + ", gap " + FormatMs(GapMs(st)));
                default: return DescribeTime(st.Time);
            }
        }

        public static string KindLabel(StepKind k)
        {
            switch (k)
            {
                case StepKind.Hold: return "Hold key";
                case StepKind.Press: return "Press key";
                case StepKind.Down: return "Key down";
                case StepKind.Up: return "Key up";
                case StepKind.Click: return "Mouse click";
                default: return "Wait";
            }
        }

        // Returns null if the step can run, otherwise what is wrong with it.
        public string CheckStep(Step st)
        {
            double ms;
            int n;
            bool needsKey = st.Kind == StepKind.Hold || st.Kind == StepKind.Press || st.Kind == StepKind.Down || st.Kind == StepKind.Up;
            if (needsKey && !KeyTable.IsKnown(st.Key)) return "unknown key '" + st.Key + "'";
            if ((st.Kind == StepKind.Hold || st.Kind == StepKind.Wait) && !TryMs(st.Time, out ms))
                return "'" + st.Time + "' is not a time (use milliseconds or a setting name)";
            if ((st.Kind == StepKind.Press || st.Kind == StepKind.Click))
            {
                if (st.Time != "" && !TryMs(st.Time, out ms)) return "'" + st.Time + "' is not a time (use milliseconds or a setting name)";
                if (!TryCount(st.Count, out n)) return "'" + st.Count + "' is not a count";
            }
            if (st.Kind == StepKind.Click && (st.X < 0 || st.X > 100 || st.Y < 0 || st.Y > 100)) return "click position must be 0-100 %";
            return null;
        }

        public string Validate()
        {
            foreach (Section s in Sections)
                for (int i = 0; i < s.Steps.Count; i++)
                {
                    string e = CheckStep(s.Steps[i]);
                    if (e != null) return "Section \"" + s.Name + "\", step " + (i + 1) + ": " + e;
                }
            return null;
        }

        public double StepMs(Step st)
        {
            double ms = 0;
            int n;
            double tap = Math.Max(20, GetD("tap_ms"));
            switch (st.Kind)
            {
                case StepKind.Hold:
                case StepKind.Wait: TryMs(st.Time, out ms); return ms;
                case StepKind.Press: TryCount(st.Count, out n); return n <= 0 ? 0 : n * tap + (n - 1) * GapMs(st);
                case StepKind.Click: TryCount(st.Count, out n); return n <= 0 ? 0 : n * (tap + 40) + (n - 1) * GapMs(st);
                default: return 0;
            }
        }

        public double SectionMs(Section s)
        {
            double t = 0;
            foreach (Step st in s.Steps) t += StepMs(st);
            return t;
        }

        public double LoopMs()
        {
            double t = 0;
            foreach (Section s in Sections) if (IsActive(s)) t += SectionMs(s);
            return t;
        }

        // Fingerprints of the built-in steps of earlier versions and the raid they are for:
        // Curse City before 1.6, and Marines of 1.8 (it could get stuck in the fountain).
        static readonly string[][] OldBuiltInSteps = new string[][] {
            new string[] { "14593edbdae53050", "curse" }, new string[] { "ef23fdc1b5823dda", "curse" },
            new string[] { "29db7a705c9064b2", "curse" }, new string[] { "b3777978f4e39094", "curse" },
            new string[] { "58388aed02817f5f", "marines" } };

        // Fingerprint of the sections (names, conditions and steps), without the on/off ticks.
        public string StepsHash()
        {
            StringBuilder sb = new StringBuilder();
            foreach (Section s in Sections)
            {
                sb.Append(s.Name).Append('\n').Append(s.When).Append('\n');
                foreach (Step st in s.Steps) sb.Append(st.ToLine()).Append('\n');
            }
            ulong h = 14695981039346656037UL;
            unchecked
            {
                for (int i = 0; i < sb.Length; i++) { h ^= sb[i]; h *= 1099511628211UL; }
            }
            return h.ToString("x16");
        }

        // If the steps are still exactly the built-in steps of an older version (nobody edited them),
        // replace them with the current built-in steps. Settings are kept.
        public bool UpgradeUntouchedSteps()
        {
            string hash = StepsHash(), raid = null;
            foreach (string[] old in OldBuiltInSteps) if (old[0] == hash) raid = old[1];
            if (raid == null) return false;
            Profile fresh = BuiltIn(raid);
            if (fresh.Sections.Count == Sections.Count)
                for (int i = 0; i < Sections.Count; i++) fresh.Sections[i].Enabled = Sections[i].Enabled;
            Sections = fresh.Sections;
            return true;
        }

        public Profile Clone()
        {
            Profile p = new Profile();
            foreach (KeyValuePair<string, string> kv in S) p.S[kv.Key] = kv.Value;
            foreach (Section s in Sections) p.Sections.Add(s.Clone());
            return p;
        }

        public string Serialize()
        {
            StringBuilder sb = new StringBuilder();
            sb.AppendLine(Header);
            sb.AppendLine("# Times in [settings] are seconds. Times in steps are milliseconds or a setting name.");
            sb.AppendLine("[settings]");
            foreach (string[] d in Defaults) sb.AppendLine(d[0] + "=" + Get(d[0]));
            sb.AppendLine();
            foreach (Section s in Sections)
            {
                sb.AppendLine("[section] " + s.Name);
                sb.AppendLine("when=" + s.When);
                sb.AppendLine("enabled=" + (s.Enabled ? "1" : "0"));
                foreach (Step st in s.Steps) sb.AppendLine(st.ToLine());
                sb.AppendLine();
            }
            return sb.ToString();
        }

        public static Profile Parse(string text)
        {
            Profile p = new Profile();
            Section cur = null;
            bool inSettings = false;
            string[] lines = text.Replace("\r", "").Split('\n');
            for (int i = 0; i < lines.Length; i++)
            {
                string line = lines[i].Trim();
                if (line == "" || line.StartsWith("#") || line.StartsWith("ACX-RAID-MACRO")) continue;
                if (line.StartsWith("["))
                {
                    if (line.Equals("[settings]", StringComparison.OrdinalIgnoreCase)) { inSettings = true; cur = null; continue; }
                    if (line.StartsWith("[section]", StringComparison.OrdinalIgnoreCase))
                    {
                        inSettings = false;
                        cur = new Section();
                        cur.Name = line.Substring(9).Trim();
                        if (cur.Name == "") cur.Name = "Section " + (p.Sections.Count + 1);
                        p.Sections.Add(cur);
                        continue;
                    }
                    throw new FormatException("Line " + (i + 1) + ": unknown block " + line);
                }
                if (inSettings)
                {
                    int eq = line.IndexOf('=');
                    if (eq <= 0) throw new FormatException("Line " + (i + 1) + ": expected name=value");
                    string k = line.Substring(0, eq).Trim();
                    if (p.S.ContainsKey(k)) p.S[k] = line.Substring(eq + 1).Trim();
                    continue;
                }
                if (cur == null) throw new FormatException("Line " + (i + 1) + ": step outside of a [section]");
                if (line.StartsWith("when=", StringComparison.OrdinalIgnoreCase))
                {
                    string w = line.Substring(5).Trim().ToLowerInvariant();
                    cur.When = (w == "chest:big" || w == "chest:small") ? w : "always";
                    continue;
                }
                if (line.StartsWith("enabled=", StringComparison.OrdinalIgnoreCase))
                {
                    cur.Enabled = line.Substring(8).Trim() != "0";
                    continue;
                }
                try { cur.Steps.Add(Step.Parse(line)); }
                catch (FormatException e) { throw new FormatException("Line " + (i + 1) + ": " + e.Message); }
            }
            p.S["settings_ver"] = SettingsVer;
            p.S["raid"] = Raids.Find(p.Get("raid")).Id;
            string err = p.Validate();
            if (err != null) throw new FormatException(err);
            return p;
        }

        public static Profile BuiltIn()
        {
            return BuiltIn("curse");
        }

        // The built-in macro of one raid: its steps and its default times.
        public static Profile BuiltIn(string raid)
        {
            RaidInfo r = Raids.Find(raid);
            Profile p = Parse(r.Steps);
            p.S["raid"] = r.Id;
            foreach (string[] d in r.Settings) p.S[d[0]] = d[1];
            return p;
        }
    }

    // ------------------------------------------------------------------ TinyTask import

    static class RecImport
    {
        class Ev { public int Kind; public string Key; public int X, Y; public uint T; } // 0 down, 1 up, 2 mouse down, 3 mouse up

        // Converts a TinyTask .rec recording into one section. Mouse positions become percentages of refW x refH.
        public static Section Import(string path, int refW, int refH, out int skipped)
        {
            byte[] b = File.ReadAllBytes(path);
            if (b.Length < 20 || b.Length % 20 != 0) throw new FormatException("This does not look like a TinyTask .rec file.");
            skipped = 0;
            List<Ev> ev = new List<Ev>();
            for (int i = 0; i + 20 <= b.Length; i += 20)
            {
                uint msg = BitConverter.ToUInt32(b, i);
                int pl = (int)BitConverter.ToUInt32(b, i + 4);
                int ph = (int)BitConverter.ToUInt32(b, i + 8);
                uint t = BitConverter.ToUInt32(b, i + 12);
                Ev e = new Ev();
                e.T = t;
                if (msg == 0x100 || msg == 0x104 || msg == 0x101 || msg == 0x105)
                {
                    e.Kind = (msg == 0x100 || msg == 0x104) ? 0 : 1;
                    e.Key = KeyTable.NameFromVk(pl & 0xFF);
                    if (e.Key == null) { skipped++; continue; }
                }
                else if (msg == 0x201 || msg == 0x202)
                {
                    e.Kind = msg == 0x201 ? 2 : 3;
                    e.X = pl; e.Y = ph;
                }
                else continue; // mouse moves and other buttons are not replayed
                ev.Add(e);
            }
            if (ev.Count == 0) throw new FormatException("The recording has no key presses or clicks.");

            // A key that goes down and never comes up at the very end is the hotkey that stopped the recording.
            double tailWait = 0;
            while (ev.Count > 0 && ev[ev.Count - 1].Kind == 0)
            {
                Ev last = ev[ev.Count - 1];
                ev.RemoveAt(ev.Count - 1);
                if (ev.Count > 0) tailWait = Math.Max(tailWait, (double)(last.T - ev[ev.Count - 1].T));
            }

            Section s = new Section();
            s.Name = Path.GetFileNameWithoutExtension(path);
            uint prev = ev.Count > 0 ? ev[0].T : 0;
            int idx = 0;
            while (idx < ev.Count)
            {
                Ev e = ev[idx];
                long gap = (long)e.T - (long)prev;
                if (gap > 0) AddWait(s, gap);
                Ev next = idx + 1 < ev.Count ? ev[idx + 1] : null;
                Step st = new Step();
                if (e.Kind == 0 && next != null && next.Kind == 1 && next.Key == e.Key)
                {
                    long d = (long)next.T - (long)e.T;
                    bool menu = e.Key == KeyTable.Nav || e.Key == "Enter" || e.Key == "Up" || e.Key == "Down" || e.Key == "Left" || e.Key == "Right";
                    if (menu && d <= 300) { st.Kind = StepKind.Press; st.Key = e.Key; }
                    else { st.Kind = StepKind.Hold; st.Key = e.Key; st.Time = d.ToString(CultureInfo.InvariantCulture); }
                    s.Steps.Add(st);
                    prev = next.T; idx += 2;
                    continue;
                }
                if (e.Kind == 2 && next != null && next.Kind == 3)
                {
                    st.Kind = StepKind.Click;
                    st.X = Math.Round(Math.Max(0, Math.Min(100, e.X * 100.0 / refW)), 1);
                    st.Y = Math.Round(Math.Max(0, Math.Min(100, e.Y * 100.0 / refH)), 1);
                    s.Steps.Add(st);
                    prev = next.T; idx += 2;
                    continue;
                }
                if (e.Kind == 0 || e.Kind == 1)
                {
                    st.Kind = e.Kind == 0 ? StepKind.Down : StepKind.Up;
                    st.Key = e.Key;
                    s.Steps.Add(st);
                }
                prev = e.T; idx++;
            }
            if (tailWait > 0) AddWait(s, (long)tailWait);
            return s;
        }

        static void AddWait(Section s, long ms)
        {
            Step w = new Step();
            w.Kind = StepKind.Wait;
            w.Time = ms.ToString(CultureInfo.InvariantCulture);
            s.Steps.Add(w);
        }
    }

    // ------------------------------------------------------------------ Runner

    class StopRun : Exception
    {
        public StopRun(string why) : base(why) { }
    }

    class Runner
    {
        public volatile bool Running;
        public volatile int Loop;
        public volatile int StepIndex;
        public volatile int StepCount;
        public volatile string SectionName = "";
        public volatile string StepText = "";
        public volatile string State = "";
        public volatile uint Layout;   // keyboard layout of the game when the run started
        public Stopwatch Clock = new Stopwatch();

        public Action<string> Log;        // called on the runner thread
        public Action<string> Finished;   // called on the runner thread
        public IntPtr TargetOverride = IntPtr.Zero; // used by tests: send to this window instead of looking for Roblox

        volatile bool stopReq;
        Thread thread;
        Profile p;
        int onlySection;
        int countdown;
        IntPtr own;
        IntPtr target;
        bool guard;
        double due;
        double tap;
        readonly List<int> held = new List<int>();
        bool mouseHeld;

        public void Start(Profile snapshot, int onlySectionIndex, IntPtr ownWindow, int countdownSeconds)
        {
            if (Running) return;
            p = snapshot;
            onlySection = onlySectionIndex;
            own = ownWindow;
            countdown = countdownSeconds;
            stopReq = false;
            Running = true;
            Loop = 0; StepIndex = 0; StepCount = 0; SectionName = ""; StepText = ""; State = "Starting";
            thread = new Thread(Run);
            thread.IsBackground = true;
            thread.Name = "MacroRunner";
            thread.Start();
        }

        public void Stop() { stopReq = true; }

        public bool Join(int ms)
        {
            Thread t = thread;
            return t == null || t.Join(ms);
        }

        public static IntPtr FindRoblox()
        {
            try
            {
                foreach (Process pr in Process.GetProcessesByName("RobloxPlayerBeta"))
                    if (pr.MainWindowHandle != IntPtr.Zero) return pr.MainWindowHandle;
                foreach (Process pr in Process.GetProcesses())
                {
                    try { if (pr.MainWindowHandle != IntPtr.Zero && pr.MainWindowTitle == "Roblox") return pr.MainWindowHandle; }
                    catch { }
                }
            }
            catch { }
            return IntPtr.Zero;
        }

        void Say(string s)
        {
            Action<string> l = Log;
            if (l != null) l(s);
        }

        void Run()
        {
            string reason = "Stopped.";
            Native.timeBeginPeriod(1);
            try
            {
                tap = Math.Max(20, p.GetD("tap_ms"));
                IntPtr game = TargetOverride != IntPtr.Zero ? TargetOverride : FindRoblox();
                if (game != IntPtr.Zero)
                {
                    if (Native.IsIconic(game)) Native.ShowWindow(game, 9);
                    Native.SetForegroundWindow(game);
                }
                else Say("Roblox window not found. Click on the game before the countdown ends.");

                for (int i = countdown; i > 0; i--)
                {
                    State = "Starting in " + i + "...";
                    PlainSleep(1000);
                }
                PlainSleep(300);
                target = Native.GetForegroundWindow();
                if (target == IntPtr.Zero || target == own)
                    throw new StopRun("Not started: the game was not the active window. Click on Roblox, or press the hotkey while you are in the game.");
                if (game != IntPtr.Zero && target != game)
                    throw new StopRun("Not started: Roblox was not the active window.");
                guard = p.GetI("focus_guard") != 0;
                Layout = Native.LayoutOf(target);
                if (!Native.LayoutIsUS(Layout))
                    Say("Keyboard layout: " + Native.LayoutName(Layout) + ". If the cards, Next Stage or Retry are not selected, switch to English (US) with Win + Space.");

                State = "Running";
                Clock.Restart();
                due = 0;
                int loops = p.GetI("loops");
                for (int loop = 1; loops <= 0 || loop <= loops; loop++)
                {
                    Loop = loop;
                    bool any = false;
                    for (int si = 0; si < p.Sections.Count; si++)
                    {
                        Section s = p.Sections[si];
                        if (onlySection >= 0 ? si != onlySection : !p.IsActive(s)) continue;
                        if (s.Steps.Count == 0) continue;
                        any = true;
                        RunSection(s);
                    }
                    if (!any) throw new StopRun("Nothing to run: no section is switched on.");
                    if (onlySection >= 0) break;
                    Say("Run " + loop + " finished after " + FormatClock(Clock.Elapsed) + ".");
                }
                reason = onlySection >= 0 ? "Section test finished." : "Finished all runs.";
            }
            catch (StopRun e) { reason = e.Message; }
            catch (Exception e) { reason = "Error: " + e.Message; }
            finally
            {
                ReleaseAll();
                Native.timeEndPeriod(1);
                Clock.Stop();
                State = "";
                Running = false;
                Action<string> f = Finished;
                if (f != null) f(reason);
            }
        }

        public static string FormatClock(TimeSpan t)
        {
            return ((int)t.TotalHours) + ":" + t.Minutes.ToString("00") + ":" + t.Seconds.ToString("00");
        }

        void RunSection(Section s)
        {
            SectionName = s.Name;
            StepCount = s.Steps.Count;
            for (int i = 0; i < s.Steps.Count; i++)
            {
                Step st = s.Steps[i];
                StepIndex = i + 1;
                StepText = Profile.KindLabel(st.Kind) + ": " + p.DescribeStep(st);
                Check();
                double ms;
                int n;
                switch (st.Kind)
                {
                    case StepKind.Down: KeyDown(st.Key); break;
                    case StepKind.Up: KeyUp(st.Key); break;
                    case StepKind.Hold:
                        p.TryMs(st.Time, out ms);
                        KeyDown(st.Key);
                        Wait(ms);
                        KeyUp(st.Key);
                        break;
                    case StepKind.Press:
                        p.TryCount(st.Count, out n);
                        for (int k = 0; k < n; k++)
                        {
                            if (k > 0) Wait(p.GapMs(st));
                            KeyDown(st.Key);
                            Wait(tap);
                            KeyUp(st.Key);
                        }
                        break;
                    case StepKind.Click:
                        p.TryCount(st.Count, out n);
                        for (int k = 0; k < n; k++)
                        {
                            if (k > 0) Wait(p.GapMs(st));
                            MoveMouse(st.X, st.Y);
                            Wait(40);
                            Native.MouseLeft(true); mouseHeld = true;
                            Wait(tap);
                            Native.MouseLeft(false); mouseHeld = false;
                        }
                        break;
                    default:
                        p.TryMs(st.Time, out ms);
                        Wait(ms);
                        break;
                }
            }
        }

        void MoveMouse(double xPct, double yPct)
        {
            Native.RECT r;
            Native.POINT o = new Native.POINT();
            if (!Native.GetClientRect(target, out r) || !Native.ClientToScreen(target, ref o)) return;
            int x = o.X + (int)Math.Round((r.Right - r.Left) * xPct / 100.0);
            int y = o.Y + (int)Math.Round((r.Bottom - r.Top) * yPct / 100.0);
            Native.SetCursorPos(x, y);
            // A tiny real movement makes the game notice the cursor, then put it exactly on the spot.
            Native.MouseMoveRelative(1, 0);
            Native.MouseMoveRelative(-1, 0);
            Native.SetCursorPos(x, y);
        }

        int Code(string key)
        {
            if (key == KeyTable.Nav) return p.GetI("nav_key");
            if (key == KeyTable.Interact) return p.GetI("interact_key");
            KeyInfo k = KeyTable.Find(key);
            if (k == null) throw new StopRun("Stopped: unknown key '" + key + "'.");
            return k.Scan | (k.Ext ? 0x100 : 0);
        }

        void KeyDown(string key)
        {
            int c = Code(key);
            Native.Key(c & 0xFF, (c & 0x100) != 0, false);
            if (!held.Contains(c)) held.Add(c);
        }

        void KeyUp(string key)
        {
            int c = Code(key);
            Native.Key(c & 0xFF, (c & 0x100) != 0, true);
            held.Remove(c);
        }

        void ReleaseAll()
        {
            foreach (int c in held) Native.Key(c & 0xFF, (c & 0x100) != 0, true);
            held.Clear();
            if (mouseHeld) { Native.MouseLeft(false); mouseHeld = false; }
        }

        void Check()
        {
            if (stopReq) throw new StopRun("Stopped.");
            if (guard && Native.GetForegroundWindow() != target)
                throw new StopRun("Stopped: Roblox is no longer the active window.");
        }

        // Waits are scheduled on one running clock, so small delays never add up over a long run.
        void Wait(double ms)
        {
            due += ms;
            while (true)
            {
                Check();
                double left = due - Clock.Elapsed.TotalMilliseconds;
                if (left <= 0) break;
                Thread.Sleep(left > 20 ? 10 : 1);
            }
        }

        void PlainSleep(int ms)
        {
            Stopwatch sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < ms)
            {
                if (stopReq) throw new StopRun("Stopped.");
                Thread.Sleep(20);
            }
        }
    }
}
