// ACX Raid Macro - the window: Settings, Steps editor, Help & log.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("ACX Raid Macro")]
[assembly: AssemblyProduct("ACX Raid Macro")]
[assembly: AssemblyDescription("Raid macro for Anime Champions X, made by Ashira RBX")]
[assembly: AssemblyCompany("Ashira RBX")]
[assembly: AssemblyCopyright("Made by Ashira RBX")]
[assembly: AssemblyVersion("1.9.0.0")]
[assembly: AssemblyFileVersion("1.9.0.0")]

namespace AcxRaidMacro
{
    static class Program
    {
        [STAThread]
        static void Main()
        {
            Native.SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }

    // Small "press a key" dialog. Reads the physical key (scan code) so it works on every keyboard layout.
    class KeyCaptureForm : Form
    {
        public int Code = -1;

        public KeyCaptureForm(string what)
        {
            SuspendLayout();
            Text = "Choose key";
            Font = new Font("Segoe UI", 9F);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false; MinimizeBox = false; ShowInTaskbar = false;
            StartPosition = FormStartPosition.CenterParent;
            Label l = new Label();
            l.Text = "Press the key for:\r\n" + what + "\r\n\r\n(Esc cancels)";
            l.TextAlign = ContentAlignment.MiddleCenter;
            l.SetBounds(10, 10, 300, 90);
            Controls.Add(l);
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(320, 110);
            ResumeLayout(false);
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (msg.Msg == 0x100 || msg.Msg == 0x104)
            {
                long lp = msg.LParam.ToInt64();
                int scan = (int)((lp >> 16) & 0xFF);
                bool ext = ((lp >> 24) & 1) != 0;
                if (scan == 0x01 && !ext) { DialogResult = DialogResult.Cancel; return true; }
                if (scan != 0)
                {
                    Code = scan | (ext ? 0x100 : 0);
                    DialogResult = DialogResult.OK;
                }
                return true;
            }
            return base.ProcessCmdKey(ref msg, keyData);
        }
    }

    class InputBox : Form
    {
        TextBox box = new TextBox();

        public static string Ask(IWin32Window owner, string title, string value)
        {
            using (InputBox f = new InputBox(title, value))
                return f.ShowDialog(owner) == DialogResult.OK ? f.box.Text.Trim() : null;
        }

        InputBox(string title, string value)
        {
            SuspendLayout();
            Text = title;
            Font = new Font("Segoe UI", 9F);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false; MinimizeBox = false; ShowInTaskbar = false;
            StartPosition = FormStartPosition.CenterParent;
            box.SetBounds(12, 14, 296, 23);
            box.Text = value;
            Button ok = new Button(); ok.Text = "OK"; ok.SetBounds(152, 48, 75, 26); ok.DialogResult = DialogResult.OK;
            Button cancel = new Button(); cancel.Text = "Cancel"; cancel.SetBounds(233, 48, 75, 26); cancel.DialogResult = DialogResult.Cancel;
            Controls.Add(box); Controls.Add(ok); Controls.Add(cancel);
            AcceptButton = ok; CancelButton = cancel;
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(320, 86);
            ResumeLayout(false);
        }
    }

    class MainForm : Form
    {
        const string FileFilter = "ACX macro profile (*.acxmacro)|*.acxmacro|All files (*.*)|*.*";
        const int HotkeyId = 0xACE;

        internal static bool NoSavedState = false;   // tests: ignore and do not write the saved settings
        internal static string StateDir = null;      // tests: another folder for the saved settings
        internal static uint TestLayout = 0;         // tests: pretend the game uses this keyboard layout

        Profile prof;
        string profilePath;
        bool dirty;
        bool loading;
        readonly Runner runner = new Runner();
        string lastResult = "Ready.";

        // the "Not working?" window
        HelpForm helpForm;
        bool lastRunWasTest;
        string lastRunInfo = "no run yet.";
        readonly Dictionary<string, string> appPrefs = new Dictionary<string, string>();
        float dpiScale = 1f;

        // top / bottom
        Label lblProfile = new Label();
        internal ComboBox cmbRaid = new ComboBox();
        Button btnStart = new Button();
        Label lblStatus = new Label();
        internal TabControl tabs = new TabControl();
        Timer timer = new Timer();

        // settings tab
        readonly Dictionary<string, NumericUpDown> nums = new Dictionary<string, NumericUpDown>();
        Label lblNav = new Label(), lblInteract = new Label();
        readonly Label[] lblRoom = new Label[4];
        ComboBox cmbHotkey = new ComboBox();
        RadioButton rbBig = new RadioButton(), rbSmall = new RadioButton();
        CheckBox chkGuard = new CheckBox(), chkTop = new CheckBox();

        // steps tab
        CheckedListBox clbSections = new CheckedListBox();
        ComboBox cmbWhen = new ComboBox();
        Label lblSectionInfo = new Label();
        ListView lvSteps = new ListView();
        GroupBox gEdit = new GroupBox();
        ComboBox cmbKind = new ComboBox(), cmbKey = new ComboBox(), cmbTime = new ComboBox(), cmbCount = new ComboBox();
        Label lblKey = new Label(), lblTime = new Label(), lblCount = new Label(), lblX = new Label(), lblY = new Label(), lblHint = new Label();
        NumericUpDown nudX = new NumericUpDown(), nudY = new NumericUpDown();
        TextBox txtNote = new TextBox();

        // log tab
        ListBox lstLog = new ListBox();

        static readonly StepKind[] KindOrder = new StepKind[] { StepKind.Hold, StepKind.Press, StepKind.Down, StepKind.Up, StepKind.Wait, StepKind.Click };

        public MainForm()
        {
            SuspendLayout();
            Text = "ACX Raid Macro  -  by Ashira RBX";
            Font = new Font("Segoe UI", 9F);
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            using (Graphics g = CreateGraphics()) dpiScale = g.DpiX / 96f;

            BuildTop();
            BuildSettingsTab();
            BuildStepsTab();
            BuildLogTab();
            BuildBottom();

            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(820, 640);
            ResumeLayout(false);
            PerformLayout();

            runner.Log = delegate(string s) { Post(delegate { AddLog(s); }); };
            runner.Finished = delegate(string s) { Post(delegate { OnRunFinished(s); }); };

            LoadPrefs();
            LoadStartupProfile();
            Shown += delegate
            {
                // The very first start: show the checklist once.
                if (NoSavedState || Pref("intro_seen", false)) return;
                SetPref("intro_seen", true);
                ShowHelp(HelpTopics.Checklist, 2, null);
            };
            timer.Interval = 200;
            timer.Tick += delegate { UpdateStatus(); };
            timer.Start();
        }

        // ---------------------------------------------------------------- helpers

        void Post(MethodInvoker m)
        {
            try { if (IsHandleCreated && !IsDisposed) BeginInvoke(m); }
            catch (InvalidOperationException) { }
        }

        static Label L(Control parent, string text, int x, int y)
        {
            Label l = new Label();
            l.Text = text; l.AutoSize = true; l.Location = new Point(x, y);
            parent.Controls.Add(l);
            return l;
        }

        static Button B(Control parent, string text, int x, int y, int w, int h, EventHandler click)
        {
            Button b = new Button();
            b.Text = text; b.SetBounds(x, y, w, h);
            b.Click += click;
            parent.Controls.Add(b);
            return b;
        }

        NumericUpDown Num(Control parent, string key, int x, int y, int w, decimal min, decimal max, int decimals, decimal step)
        {
            NumericUpDown n = new NumericUpDown();
            n.SetBounds(x, y, w, 23);
            n.Minimum = min; n.Maximum = max; n.DecimalPlaces = decimals; n.Increment = step;
            n.TextAlign = HorizontalAlignment.Right;
            n.ValueChanged += delegate
            {
                if (loading) return;
                prof.SetD(key, (double)n.Value);
                Changed();
            };
            parent.Controls.Add(n);
            nums[key] = n;
            return n;
        }

        static string Dur(double ms)
        {
            int s = (int)Math.Round(ms / 1000.0);
            if (s < 60) return s + " s";
            return (s / 60) + " min " + (s % 60).ToString("00") + " s";
        }

        void AddLog(string s)
        {
            lstLog.Items.Add(DateTime.Now.ToString("HH:mm:ss") + "  " + s);
            while (lstLog.Items.Count > 500) lstLog.Items.RemoveAt(0);
            lstLog.TopIndex = Math.Max(0, lstLog.Items.Count - 1);
        }

        void Changed()
        {
            dirty = true;
            UpdateTitle();
        }

        void UpdateTitle()
        {
            string name = profilePath == null ? "Built-in" : Path.GetFileName(profilePath);
            lblProfile.Text = name + (dirty ? "  (changed)" : "");
        }

        // ---------------------------------------------------------------- layout

        void BuildTop()
        {
            L(this, "Raid:", 12, 15);
            cmbRaid.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbRaid.SetBounds(48, 11, 112, 23);
            foreach (RaidInfo r in Raids.All) cmbRaid.Items.Add(r.Name);
            cmbRaid.SelectedIndexChanged += delegate
            {
                if (loading || cmbRaid.SelectedIndex < 0) return;
                SwitchRaid(Raids.All[cmbRaid.SelectedIndex].Id);
            };
            Controls.Add(cmbRaid);
            lblProfile.AutoEllipsis = true;
            lblProfile.SetBounds(168, 15, 164, 18);
            lblProfile.Font = new Font(Font, FontStyle.Bold);
            Controls.Add(lblProfile);
            Button help = B(this, "Not working?", 336, 9, 112, 27, delegate { ShowHelp(-1, 0, null); });
            help.Font = new Font(Font, FontStyle.Bold);
            B(this, "Open...", 456, 9, 76, 27, delegate { OpenProfile(); });
            B(this, "Save", 536, 9, 60, 27, delegate { SaveProfile(false); });
            B(this, "Save as...", 600, 9, 80, 27, delegate { SaveProfile(true); });
            B(this, "Reset to default", 684, 9, 124, 27, delegate { ResetProfile(); });
            tabs.SetBounds(8, 44, 804, 512);
            Controls.Add(tabs);
        }

        void BuildBottom()
        {
            btnStart.SetBounds(12, 566, 180, 62);
            btnStart.Font = new Font("Segoe UI", 12F, FontStyle.Bold);
            btnStart.FlatStyle = FlatStyle.Flat;
            btnStart.ForeColor = Color.White;
            btnStart.Click += delegate { ToggleRun(false); };
            Controls.Add(btnStart);
            lblStatus.SetBounds(204, 566, 416, 62);
            lblStatus.TextAlign = ContentAlignment.MiddleLeft;
            lblStatus.AutoEllipsis = true;
            Controls.Add(lblStatus);

            PictureBox logo = new PictureBox();
            logo.SetBounds(628, 566, 62, 62);
            logo.SizeMode = PictureBoxSizeMode.Zoom;
            try
            {
                Stream st = Assembly.GetExecutingAssembly().GetManifestResourceStream("AcxRaidMacro.logo.png");
                if (st != null) logo.Image = Image.FromStream(st);
            }
            catch { }
            Controls.Add(logo);
            Label madeBy = new Label();
            madeBy.Text = "Made by";
            madeBy.ForeColor = SystemColors.GrayText;
            madeBy.SetBounds(696, 578, 116, 17);
            Controls.Add(madeBy);
            Label author = new Label();
            author.Text = "Ashira RBX";
            author.Font = new Font("Segoe UI", 11F, FontStyle.Bold);
            author.SetBounds(695, 594, 120, 24);
            Controls.Add(author);
        }

        void BuildSettingsTab()
        {
            TabPage t = new TabPage("Settings");
            tabs.TabPages.Add(t);

            GroupBox gf = new GroupBox();
            gf.Text = "Fight time: seconds to wait for the enemies to die";
            gf.SetBounds(10, 8, 385, 214);
            t.Controls.Add(gf);
            for (int r = 1; r <= 4; r++) lblRoom[r - 1] = L(gf, "Room " + r, 34 + r * 88, 26);
            for (int s = 1; s <= 3; s++)
            {
                int y = 18 + s * 30;
                L(gf, "Stage " + s, 14, y + 3);
                for (int r = 1; r <= 4; r++)
                    Num(gf, "fight_s" + s + "_r" + r, 22 + r * 88, y, 72, 0, 600, 1, 0.5m);
            }
            // the fourth column is placed, or hidden, by LayoutFightGrid when a profile is shown
            L(gf, "Boss", 14, 145);
            Num(gf, "fight_boss", 110, 142, 72, 0, 600, 1, 0.5m);
            L(gf, "Extra seconds added to every fight", 14, 181);
            Num(gf, "extra_fight", 286, 178, 72, -60, 600, 1, 1m);

            GroupBox gm = new GroupBox();
            gm.Text = "Menus and loading (seconds)";
            gm.SetBounds(10, 230, 385, 180);
            t.Controls.Add(gm);
            string[][] rows = new string[][] {
                new string[] { "menu_delay", "Pause between menu key presses" },
                new string[] { "card_wait", "Wait after picking a card" },
                new string[] { "load_stage", "Loading time: next stage" },
                new string[] { "load_boss", "Loading time: boss stage" },
                new string[] { "load_retry", "Loading time: after Retry" } };
            for (int i = 0; i < rows.Length; i++)
            {
                L(gm, rows[i][1], 14, 28 + i * 29);
                Num(gm, rows[i][0], 286, 25 + i * 29, 72, 0.2m, 600, 1, i == 0 ? 0.1m : 0.5m);
            }

            Label tip = new Label();
            tip.SetBounds(12, 418, 383, 58);
            tip.ForeColor = SystemColors.GrayText;
            tip.Text = "Walks off before the enemies are dead: raise the fight times.\r\n" +
                       "Cards, Next Stage or Retry get missed: raise the menu pause.\r\n" +
                       "Slow PC: raise the loading times.";
            t.Controls.Add(tip);

            GroupBox gk = new GroupBox();
            gk.Text = "Keys";
            gk.SetBounds(405, 8, 381, 150);
            t.Controls.Add(gk);
            L(gk, "Menu navigation key", 14, 28);
            lblNav.SetBounds(160, 28, 124, 18); lblNav.Font = new Font(Font, FontStyle.Bold);
            gk.Controls.Add(lblNav);
            B(gk, "Change...", 290, 23, 78, 26, delegate { CaptureKey("nav_key", "Menu navigation (the key that turns on UI navigation in Roblox)"); });
            Label hint = L(gk, "Roblox UI navigation:  \\  on most keyboards,  #  on some.", 14, 52);
            hint.ForeColor = SystemColors.GrayText;
            L(gk, "Chest key", 14, 82);
            lblInteract.SetBounds(160, 82, 124, 18); lblInteract.Font = new Font(Font, FontStyle.Bold);
            gk.Controls.Add(lblInteract);
            B(gk, "Change...", 290, 77, 78, 26, delegate { CaptureKey("interact_key", "Opening the chest"); });
            L(gk, "Start / Stop hotkey", 14, 116);
            cmbHotkey.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbHotkey.SetBounds(160, 112, 70, 23);
            for (int i = 1; i <= 12; i++) cmbHotkey.Items.Add("F" + i);
            cmbHotkey.SelectedIndexChanged += delegate
            {
                if (loading) return;
                prof.Set("hotkey", (string)cmbHotkey.SelectedItem);
                RegisterHotkey();
                Changed();
            };
            gk.Controls.Add(cmbHotkey);

            GroupBox gc = new GroupBox();
            gc.Text = "Chest";
            gc.SetBounds(405, 166, 381, 116);
            t.Controls.Add(gc);
            rbBig.Text = "Big and small chest (needs a key)"; rbBig.AutoSize = true; rbBig.Location = new Point(14, 24);
            rbSmall.Text = "Small chest only (no key needed)"; rbSmall.AutoSize = true; rbSmall.Location = new Point(14, 48);
            gc.Controls.Add(rbBig); gc.Controls.Add(rbSmall);
            EventHandler chest = delegate
            {
                if (loading) return;
                prof.Set("chest", rbSmall.Checked ? "small" : "big");
                RefreshSections();
                Changed();
            };
            rbBig.CheckedChanged += chest;
            L(gc, "Big and small:  E presses", 14, 83);
            Num(gc, "e_presses", 160, 80, 48, 1, 100, 0, 1);
            L(gc, "clicks to continue", 216, 83);
            Num(gc, "clicks", 322, 80, 48, 0, 50, 0, 1);

            GroupBox gr = new GroupBox();
            gr.Text = "Running";
            gr.SetBounds(405, 290, 381, 120);
            t.Controls.Add(gr);
            L(gr, "Number of raids (0 = until you stop it)", 14, 27);
            Num(gr, "loops", 296, 24, 72, 0, 100000, 0, 1);
            L(gr, "Countdown when started with the button (s)", 14, 56);
            Num(gr, "countdown", 296, 53, 72, 0, 60, 0, 1);
            chkGuard.Text = "Stop when Roblox is no longer the active window";
            chkGuard.AutoSize = true; chkGuard.Location = new Point(14, 82);
            chkGuard.CheckedChanged += delegate { if (loading) return; prof.Set("focus_guard", chkGuard.Checked ? "1" : "0"); Changed(); };
            gr.Controls.Add(chkGuard);

            chkTop.Text = "Keep this window on top";
            chkTop.AutoSize = true; chkTop.Location = new Point(419, 420);
            chkTop.CheckedChanged += delegate
            {
                TopMost = chkTop.Checked;
                if (loading) return;
                prof.Set("topmost", chkTop.Checked ? "1" : "0");
                Changed();
            };
            t.Controls.Add(chkTop);
        }

        // Three columns of fight times, or four narrower ones for a raid with four rooms in a stage.
        void LayoutFightGrid(int rooms)
        {
            bool four = rooms >= 4;
            for (int r = 1; r <= 4; r++)
            {
                int x = four ? 26 + r * 70 : 22 + r * 88;
                int w = four ? 62 : 72;
                bool show = r <= 3 || four;
                lblRoom[r - 1].Left = Scaled(x + (four ? 7 : 12));
                lblRoom[r - 1].Visible = show;
                for (int s = 1; s <= 3; s++)
                {
                    NumericUpDown n = nums["fight_s" + s + "_r" + r];
                    n.Left = Scaled(x);
                    n.Width = Scaled(w);
                    n.Visible = show;
                }
            }
        }

        // Positions are written for 100 % scaling. Windows scales the controls once the window is laid out,
        // so the factor is read from a box that is 72 wide at 100 %.
        int Scaled(int v)
        {
            return (int)Math.Round(v * (nums["fight_boss"].Width / 72.0));
        }

        void BuildStepsTab()
        {
            TabPage t = new TabPage("Steps (advanced)");
            tabs.TabPages.Add(t);
            tabs.SelectedIndexChanged += delegate { if (tabs.SelectedTab == t) { RefreshSections(); RefreshSteps(); } };

            L(t, "Sections (run from top to bottom)", 10, 8);
            clbSections.SetBounds(10, 28, 222, 184);
            clbSections.IntegralHeight = false;
            clbSections.SelectedIndexChanged += delegate { if (!loading) { LoadSectionUi(); RefreshSteps(); } };
            clbSections.ItemCheck += delegate(object o, ItemCheckEventArgs e)
            {
                if (loading || e.Index < 0 || e.Index >= prof.Sections.Count) return;
                prof.Sections[e.Index].Enabled = e.NewValue == CheckState.Checked;
                Changed();
            };
            t.Controls.Add(clbSections);
            B(t, "Add", 10, 218, 48, 26, delegate { AddSection(); });
            B(t, "Rename", 60, 218, 62, 26, delegate { RenameSection(); });
            B(t, "Delete", 124, 218, 54, 26, delegate { DeleteSection(); });
            B(t, "▲", 180, 218, 25, 26, delegate { MoveSection(-1); });
            B(t, "▼", 207, 218, 25, 26, delegate { MoveSection(1); });
            L(t, "Runs:", 10, 256);
            cmbWhen.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbWhen.SetBounds(52, 252, 180, 23);
            cmbWhen.Items.AddRange(new object[] { "Always", "Big and small chest only", "Small chest only" });
            cmbWhen.SelectedIndexChanged += delegate
            {
                Section s = CurSection();
                if (loading || s == null) return;
                s.When = cmbWhen.SelectedIndex == 1 ? "chest:big" : cmbWhen.SelectedIndex == 2 ? "chest:small" : "always";
                RefreshSections();
                Changed();
            };
            t.Controls.Add(cmbWhen);
            B(t, "Test this section", 10, 286, 222, 30, delegate { TestSection(); });
            B(t, "Import TinyTask .rec...", 10, 322, 222, 28, delegate { ImportRec(); });
            lblSectionInfo.SetBounds(10, 360, 222, 110);
            lblSectionInfo.ForeColor = SystemColors.GrayText;
            t.Controls.Add(lblSectionInfo);

            lvSteps.SetBounds(242, 8, 546, 288);
            lvSteps.View = View.Details;
            lvSteps.FullRowSelect = true;
            lvSteps.HideSelection = false;
            lvSteps.MultiSelect = false;
            lvSteps.HeaderStyle = ColumnHeaderStyle.Nonclickable;
            lvSteps.Columns.Add("#", (int)(34 * dpiScale));
            lvSteps.Columns.Add("Action", (int)(78 * dpiScale));
            lvSteps.Columns.Add("What", (int)(232 * dpiScale));
            lvSteps.Columns.Add("Note", (int)(176 * dpiScale));
            lvSteps.SelectedIndexChanged += delegate { if (!loading) LoadEditor(); };
            t.Controls.Add(lvSteps);
            B(t, "Add step", 242, 302, 80, 26, delegate { AddStep(false); });
            B(t, "Duplicate", 326, 302, 80, 26, delegate { AddStep(true); });
            B(t, "Delete", 410, 302, 66, 26, delegate { DeleteStep(); });
            B(t, "▲", 480, 302, 30, 26, delegate { MoveStep(-1); });
            B(t, "▼", 514, 302, 30, 26, delegate { MoveStep(1); });

            gEdit.Text = "Selected step";
            gEdit.SetBounds(242, 334, 546, 142);
            t.Controls.Add(gEdit);
            L(gEdit, "Action", 12, 27);
            cmbKind.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbKind.SetBounds(60, 23, 112, 23);
            foreach (StepKind k in KindOrder) cmbKind.Items.Add(Profile.KindLabel(k));
            cmbKind.SelectedIndexChanged += delegate { EditKind(); };
            gEdit.Controls.Add(cmbKind);
            lblKey.Text = "Key"; lblKey.AutoSize = true; lblKey.Location = new Point(188, 27);
            gEdit.Controls.Add(lblKey);
            cmbKey.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbKey.SetBounds(220, 23, 112, 23);
            cmbKey.Items.Add(KeyTable.Nav); cmbKey.Items.Add(KeyTable.Interact);
            foreach (KeyInfo k in KeyTable.All) cmbKey.Items.Add(k.Name);
            cmbKey.SelectedIndexChanged += delegate
            {
                Step st = CurStep();
                if (loading || st == null || cmbKey.SelectedItem == null) return;
                st.Key = (string)cmbKey.SelectedItem;
                StepEdited();
            };
            gEdit.Controls.Add(cmbKey);
            lblX.Text = "X %"; lblX.AutoSize = true; lblX.Location = new Point(348, 27);
            lblY.Text = "Y %"; lblY.AutoSize = true; lblY.Location = new Point(448, 27);
            gEdit.Controls.Add(lblX); gEdit.Controls.Add(lblY);
            nudX.SetBounds(378, 23, 60, 23); nudY.SetBounds(478, 23, 60, 23);
            foreach (NumericUpDown n in new NumericUpDown[] { nudX, nudY })
            {
                n.Minimum = 0; n.Maximum = 100; n.DecimalPlaces = 1; n.TextAlign = HorizontalAlignment.Right;
                n.ValueChanged += delegate
                {
                    Step st = CurStep();
                    if (loading || st == null) return;
                    st.X = (double)nudX.Value; st.Y = (double)nudY.Value;
                    StepEdited();
                };
                gEdit.Controls.Add(n);
            }
            lblTime.SetBounds(12, 59, 156, 18); lblTime.Text = "Time (ms)";
            gEdit.Controls.Add(lblTime);
            cmbTime.SetBounds(172, 55, 160, 23);
            foreach (string v in Profile.TimeVars) cmbTime.Items.Add(v);
            cmbTime.TextChanged += delegate { EditTokens(); };
            gEdit.Controls.Add(cmbTime);
            lblCount.Text = "Repeat"; lblCount.AutoSize = true; lblCount.Location = new Point(348, 59);
            gEdit.Controls.Add(lblCount);
            cmbCount.SetBounds(400, 55, 138, 23);
            cmbCount.Items.Add("1");
            foreach (string v in Profile.CountVars) cmbCount.Items.Add(v);
            cmbCount.TextChanged += delegate { EditTokens(); };
            gEdit.Controls.Add(cmbCount);
            L(gEdit, "Note", 12, 91);
            txtNote.SetBounds(60, 87, 478, 23);
            txtNote.TextChanged += delegate
            {
                Step st = CurStep();
                if (loading || st == null) return;
                st.Note = txtNote.Text.Replace(";", ",");
                StepEdited();
            };
            gEdit.Controls.Add(txtNote);
            lblHint.SetBounds(12, 116, 526, 18);
            lblHint.ForeColor = SystemColors.GrayText;
            gEdit.Controls.Add(lblHint);
        }

        void BuildLogTab()
        {
            TabPage t = new TabPage("Help");
            tabs.TabPages.Add(t);
            TextBox help = new TextBox();
            help.Multiline = true; help.ReadOnly = true; help.TabStop = false;
            help.BorderStyle = BorderStyle.None;
            help.ScrollBars = ScrollBars.Vertical;
            help.BackColor = SystemColors.Window;
            t.BackColor = SystemColors.Window;
            help.SetBounds(14, 12, 770, 462);
            tabs.SelectedIndexChanged += delegate { help.Select(0, 0); };
            help.Text =
                "HOW TO USE\r\n" +
                "1. Turn on Auto Sprint in the game's settings. The walking in the macro is timed for sprinting.\r\n" +
                "2. Turn on Auto Attack in the game. Do this once every time you join the game (new session).\r\n" +
                "3. Pick your raid in the Raid list at the top left. Every raid keeps its own times, steps and chest choice.\r\n" +
                "4. Start the raid in Anime Champions X and wait until you can move in Stage 1.\r\n" +
                "5. Press the hotkey (F8 unless you changed it). The macro starts right away.\r\n" +
                "    Or click Start here: the app switches to Roblox and starts after the countdown.\r\n" +
                "6. Press the hotkey again to stop. Without a stop the macro repeats the raid forever.\r\n" +
                "Roblox has to stay the active window. If you switch away, the macro stops and lets go of all keys.\r\n" +
                "\r\n" +
                "WHAT TO CHANGE WHEN SOMETHING GOES WRONG\r\n" +
                "The button \"Not working?\" at the top lists the common problems, what to check and one-click fixes.\r\n" +
                "- It walks on before the enemies are dead: Settings > Fight time. Raise one room, or use \"Extra seconds\" for all of them.\r\n" +
                "- The card, Next Stage or Retry is not selected: raise \"Pause between menu key presses\".\r\n" +
                "- The UI navigation does not open: Settings > Keys > Menu navigation key > Change, then press the key that opens it for you.\r\n" +
                "- You have no key for the big chest: Settings > Chest > Small chest only (no key needed).\r\n" +
                "- It starts walking while the stage is still loading: raise the loading times.\r\n" +
                "\r\n" +
                "CHANGING THE MACRO ITSELF\r\n" +
                "The Steps tab shows every key press. Pick a section, pick a step and edit it below the list.\r\n" +
                "A time is a number of milliseconds, or the name of a setting such as fight_s1_r1 or menu_delay,\r\n" +
                "optionally with + or - milliseconds (fight_boss-6400). \"Test this section\" plays only that section once.\r\n" +
                "NAV is the menu navigation key and INTERACT is the chest key from the Settings tab.\r\n" +
                "Click positions are percentages of the game window, so they fit every screen size.\r\n" +
                "\r\n" +
                "SHARING\r\n" +
                "\"Save as\" writes all settings and steps to a small .acxmacro file. Others load it with \"Open\".\r\n" +
                "A file called default.acxmacro next to the .exe replaces the built-in macro.\r\n" +
                "\r\n" +
                "Made by Ashira RBX.";
            t.Controls.Add(help);

            TabPage tl = new TabPage("Log");
            tabs.TabPages.Add(tl);
            lstLog.SetBounds(10, 10, 778, 464);
            lstLog.IntegralHeight = false;
            tl.Controls.Add(lstLog);
        }

        // ---------------------------------------------------------------- profile files

        static string StatePath()
        {
            string dir = StateDir != null ? StateDir : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "AcxRaidMacro");
            return Path.Combine(dir, "last.acxmacro");
        }

        static string SideDefaultPath()
        {
            return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "default.acxmacro");
        }

        // The saved settings of a raid that is not the one on screen.
        static string RaidStatePath(string raid)
        {
            return Path.Combine(Path.GetDirectoryName(StatePath()), "raid-" + raid + ".acxmacro");
        }

        Profile DefaultProfileOrSide(string raid)
        {
            raid = Raids.Find(raid).Id;
            try
            {
                if (File.Exists(SideDefaultPath()))
                {
                    Profile side = Profile.Parse(File.ReadAllText(SideDefaultPath()));
                    if (side.Get("raid") == raid) return side;
                }
            }
            catch (Exception e) { AddLog("default.acxmacro could not be read: " + e.Message); }
            return Profile.BuiltIn(raid);
        }

        // Every raid keeps its own steps, times and chest choice: the raid that was on screen is saved in its own file,
        // and the other raid comes back the way it was left (the first time: its built-in macro).
        // The keys and the "Running" settings go along.
        internal void SwitchRaid(string raid)
        {
            RaidInfo to = Raids.Find(raid);
            string from = Raids.Find(prof.Get("raid")).Id;
            if (to.Id == from) return;
            if (runner.Running)
            {
                LoadSettingsUi();   // puts the list back
                AddLog("Stop the macro before you switch the raid.");
                return;
            }
            Profile p = null;
            bool upgraded = false;
            if (!NoSavedState)
            {
                try
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(StatePath()));
                    File.WriteAllText(RaidStatePath(from), prof.Serialize(), Encoding.UTF8);
                }
                catch { }
                try
                {
                    if (File.Exists(RaidStatePath(to.Id)))
                    {
                        string text = File.ReadAllText(RaidStatePath(to.Id));
                        if (Profile.SavedSettingsVer(text) >= Profile.SettingsVerNumber)
                        {
                            Profile q = Profile.Parse(text);
                            if (q.Get("raid") == to.Id && q.Sections.Count > 0)
                            {
                                p = q;
                                upgraded = p.UpgradeUntouchedSteps();   // built-in steps of an older version: take the new ones
                            }
                        }
                    }
                }
                catch { p = null; upgraded = false; }
            }
            bool saved = p != null;
            if (!saved)
            {
                p = DefaultProfileOrSide(to.Id);
                p.Set("chest", prof.Get("chest"));
            }
            p.KeepShared(prof);
            SetProfile(p, null, false);
            SaveState();
            AddLog("Raid: " + to.Name + (saved ? ", with the steps and times you last used for it." : ", with its built-in steps and times.") +
                " One raid takes about " + Dur(prof.LoopMs()) + ".");
            if (upgraded) AddLog("The macro steps of this raid were updated to the new version. Your times were kept.");
        }

        void LoadStartupProfile()
        {
            Profile p = null;
            bool replaced = false;
            string backup = null;
            try
            {
                if (!NoSavedState && File.Exists(StatePath()))
                {
                    string text = File.ReadAllText(StatePath());
                    if (Profile.SavedSettingsVer(text) < Profile.SettingsVerNumber)
                    {
                        // Saved by a version before 1.6. The game changed since then, so the old steps no longer
                        // pick a card or press Next Stage, and old times were a common reason for failed runs: start from the new
                        // built-in macro. Only what belongs to this computer is kept, and the old file is kept as a copy.
                        replaced = true;
                        try
                        {
                            string copy = Path.Combine(Path.GetDirectoryName(StatePath()), "before-1.6.acxmacro");
                            File.Copy(StatePath(), copy, true);
                            backup = copy;
                        }
                        catch { }
                        p = DefaultProfileOrSide("curse");
                        try { p.KeepPersonal(Profile.Parse(text)); } catch { }
                    }
                    else p = Profile.Parse(text);
                }
            }
            catch (Exception e) { AddLog("Saved settings could not be read: " + e.Message); }
            if (p == null) p = DefaultProfileOrSide("curse");
            foreach (Section s in p.Sections)
                if (s.Name == "Boss + big chest" && s.When == "chest:big") s.Name = "Boss + big and small chest";
            bool upgraded = !replaced && p.UpgradeUntouchedSteps();
            SetProfile(p, null, false);
            if (replaced)
            {
                SaveState();
                AddLog("Version 1.6: the game got a new button, so your saved steps and times were replaced with the new macro.");
                AddLog("Your keys, your hotkey and your chest choice were kept.");
                if (backup != null) AddLog("A copy of your old save: " + backup);
            }
            if (upgraded) AddLog("The macro steps were updated to the new version. Your settings were kept.");
            AddLog("Ready. Start the raid, then press " + prof.Get("hotkey") + ".");
        }

        void SetProfile(Profile p, string path, bool isDirty)
        {
            prof = p;
            profilePath = path;
            dirty = isDirty;
            LoadSettingsUi();
            RefreshSections();
            if (clbSections.Items.Count > 0) clbSections.SelectedIndex = 0;
            RefreshSteps();
            RegisterHotkey();
            UpdateTitle();
        }

        void SaveState()
        {
            if (NoSavedState) return;
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(StatePath()));
                File.WriteAllText(StatePath(), prof.Serialize(), Encoding.UTF8);
            }
            catch { }
        }

        void OpenProfile()
        {
            using (OpenFileDialog d = new OpenFileDialog())
            {
                d.Filter = FileFilter;
                if (d.ShowDialog(this) != DialogResult.OK) return;
                try
                {
                    OpenProfileFile(d.FileName);
                }
                catch (Exception e)
                {
                    MessageBox.Show(this, "This profile could not be opened.\r\n\r\n" + e.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
            }
        }

        internal void OpenProfileFile(string path)
        {
            string text = File.ReadAllText(path);
            Profile p = Profile.Parse(text);
            bool oldFile = Profile.SavedSettingsVer(text) < Profile.SettingsVerNumber;
            bool upgraded = p.UpgradeUntouchedSteps();
            SetProfile(p, path, false);
            AddLog("Opened " + Path.GetFileName(path) + ".");
            if (upgraded)
                AddLog("The file had the built-in steps of an older version. They were replaced with the new steps. The settings in the file were kept.");
            else if (oldFile)
                AddLog("This file is from before version 1.6. If the game's Updates window opens during the raid, click Reset to default.");
        }

        void SaveProfile(bool saveAs)
        {
            string path = profilePath;
            if (saveAs || path == null)
            {
                using (SaveFileDialog d = new SaveFileDialog())
                {
                    d.Filter = FileFilter;
                    d.FileName = path == null ? "ACX Raid.acxmacro" : Path.GetFileName(path);
                    if (d.ShowDialog(this) != DialogResult.OK) return;
                    path = d.FileName;
                }
            }
            try
            {
                File.WriteAllText(path, prof.Serialize(), Encoding.UTF8);
                profilePath = path;
                dirty = false;
                UpdateTitle();
                AddLog("Saved " + Path.GetFileName(path) + ".");
            }
            catch (Exception e)
            {
                MessageBox.Show(this, "The profile could not be saved.\r\n\r\n" + e.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        void ResetProfile()
        {
            RaidInfo raid = Raids.Find(prof.Get("raid"));
            if (MessageBox.Show(this, "Throw away all changes to settings and steps and go back to the default macro for " + raid.Name + "?", Text,
                MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            SetProfile(DefaultProfileOrSide(raid.Id), null, false);
            AddLog("Back to the default macro for " + raid.Name + ".");
        }

        // ---------------------------------------------------------------- settings tab

        void LoadSettingsUi()
        {
            loading = true;
            cmbRaid.SelectedIndex = Raids.IndexOf(prof.Get("raid"));
            LayoutFightGrid(Raids.Find(prof.Get("raid")).Rooms);
            foreach (KeyValuePair<string, NumericUpDown> kv in nums)
            {
                decimal v = (decimal)prof.GetD(kv.Key);
                kv.Value.Value = Math.Max(kv.Value.Minimum, Math.Min(kv.Value.Maximum, v));
            }
            lblNav.Text = Native.KeyName(prof.GetI("nav_key"));
            lblInteract.Text = Native.KeyName(prof.GetI("interact_key"));
            int hk = cmbHotkey.Items.IndexOf(prof.Get("hotkey"));
            cmbHotkey.SelectedIndex = hk >= 0 ? hk : 7;
            rbSmall.Checked = prof.Get("chest") == "small";
            rbBig.Checked = !rbSmall.Checked;
            chkGuard.Checked = prof.GetI("focus_guard") != 0;
            chkTop.Checked = prof.GetI("topmost") != 0;
            TopMost = chkTop.Checked;
            loading = false;
        }

        void CaptureKey(string setting, string what)
        {
            UnregisterHotkey();
            using (KeyCaptureForm f = new KeyCaptureForm(what))
            {
                DialogResult res = f.ShowDialog(this);
                int code = f.Code;
                if (res == DialogResult.OK && code > 0)
                {
                    prof.Set(setting, code.ToString(CultureInfo.InvariantCulture));
                    Changed();
                    LoadSettingsUi();
                }
            }
            RegisterHotkey();
        }

        void UnregisterHotkey()
        {
            if (IsHandleCreated) Native.UnregisterHotKey(Handle, HotkeyId);
        }

        void RegisterHotkey()
        {
            if (prof == null) return;
            Native.UnregisterHotKey(Handle, HotkeyId);
            string name = prof.Get("hotkey");
            int n;
            if (!name.StartsWith("F") || !int.TryParse(name.Substring(1), out n) || n < 1 || n > 12) { n = 8; name = "F8"; }
            if (!Native.RegisterHotKey(Handle, HotkeyId, 0x4000, (uint)(0x6F + n)))
                AddLog("The hotkey " + name + " is used by another program. Pick another one in Settings > Keys.");
            UpdateStartButton();
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x0312 && m.WParam.ToInt32() == HotkeyId)
            {
                ToggleRun(true);
                return;
            }
            base.WndProc(ref m);
        }

        // ---------------------------------------------------------------- running

        void UpdateStartButton()
        {
            string hk = prof == null ? "F8" : prof.Get("hotkey");
            btnStart.Text = (runner.Running ? "Stop  (" : "Start  (") + hk + ")";
            btnStart.BackColor = runner.Running ? Color.FromArgb(192, 57, 43) : Color.FromArgb(39, 134, 76);
            btnStart.FlatAppearance.BorderColor = btnStart.BackColor;
        }

        void ToggleRun(bool viaHotkey)
        {
            if (runner.Running) { runner.Stop(); return; }
            StartRun(-1, viaHotkey ? 0 : prof.GetI("countdown"));
        }

        void StartRun(int onlySection, int countdown)
        {
            if (runner.Running) return;
            string err = prof.Validate();
            if (err != null)
            {
                AddLog("Cannot start. " + err);
                lastResult = "Cannot start. " + err;
                return;
            }
            if (helpForm != null) helpForm.Close();
            lastRunWasTest = onlySection >= 0;
            SaveState();
            AddLog(onlySection >= 0 ? "Testing section \"" + prof.Sections[onlySection].Name + "\"." : "Macro started.");
            runner.Start(prof.Clone(), onlySection, Handle, countdown);
            UpdateStartButton();
            UpdateStatus();
        }

        void OnRunFinished(string reason)
        {
            lastResult = reason;
            AddLog(reason);
            UpdateStartButton();
            UpdateStatus();
            lastRunInfo = DescribeLastRun(reason);
            if (!lastRunWasTest && !NoSavedState && Pref("ask_on_stop", true)) AskAfterEarlyStop(reason);
        }

        // ---------------------------------------------------------------- the "Not working?" window

        static string PrefsPath()
        {
            return Path.Combine(Path.GetDirectoryName(StatePath()), "app.txt");
        }

        // Things the app remembers about itself (not part of a macro profile).
        void LoadPrefs()
        {
            if (NoSavedState) return;
            try
            {
                if (!File.Exists(PrefsPath())) return;
                foreach (string line in File.ReadAllLines(PrefsPath()))
                {
                    int eq = line.IndexOf('=');
                    if (eq > 0) appPrefs[line.Substring(0, eq).Trim()] = line.Substring(eq + 1).Trim();
                }
            }
            catch { }
        }

        bool Pref(string key, bool def)
        {
            string v;
            return appPrefs.TryGetValue(key, out v) ? v != "0" : def;
        }

        void SetPref(string key, bool value)
        {
            appPrefs[key] = value ? "1" : "0";
            if (NoSavedState) return;
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(PrefsPath()));
                List<string> lines = new List<string>();
                foreach (KeyValuePair<string, string> kv in appPrefs) lines.Add(kv.Key + "=" + kv.Value);
                File.WriteAllLines(PrefsPath(), lines.ToArray());
            }
            catch { }
        }

        // The keyboard layout the game uses right now. Without a game window: the one it had at the last start, or this app's own.
        uint CurrentLayout()
        {
            if (TestLayout != 0) return TestLayout;
            IntPtr game = Runner.FindRoblox();
            if (game != IntPtr.Zero) return Native.LayoutOf(game);
            return runner.Layout != 0 ? runner.Layout : Native.LayoutOf(IntPtr.Zero);
        }

        string DescribeLastRun(string reason)
        {
            if (runner.Loop == 0) return reason;
            string where = "raid " + runner.Loop + ", " + runner.SectionName + ", step " + runner.StepIndex + " of " + runner.StepCount +
                " (" + runner.StepText + "), after " + Runner.FormatClock(runner.Clock.Elapsed) + ".";
            if (reason == "Stopped.") return "Stopped by you in " + where;
            return reason + " It was in " + where;
        }

        // A run that ends during the first two raids usually means that something went wrong:
        // a missed Retry, for example, only shows after the first raid.
        void AskAfterEarlyStop(string reason)
        {
            int topic = -1;
            if (reason.StartsWith("Not started")) topic = HelpTopics.NoStart;
            else if (runner.Loop < 1 || runner.Loop > 2) return;
            else if (reason.StartsWith("Stopped: Roblox")) topic = HelpTopics.StopsAlone;
            else if (reason != "Stopped.") return;
            ShowHelp(topic, 1, reason);
        }

        // mode 0: opened with the button, 1: by the app after an early stop, 2: at the very first start
        internal HelpForm ShowHelp(int topic, int mode, string reason)
        {
            if (helpForm != null) helpForm.Close();
            uint layout = CurrentLayout();
            bool us = Native.LayoutIsUS(layout);
            string head, detail;
            if (mode == 2)
            {
                head = "Before your first run";
                detail = "A few things to check once. You find this window again under \"Not working?\" at the top.";
            }
            else if (mode == 1 && reason != null && reason.StartsWith("Not started"))
            {
                head = "The macro did not start";
                detail = reason;
            }
            else if (mode == 1)
            {
                head = "Is the macro working?";
                detail = lastRunInfo + "\r\nIf something went wrong, pick it on the left. If it works, just close this window.";
            }
            else
            {
                head = "What goes wrong?";
                detail = "Pick the problem on the left.\r\nLast run: " + lastRunInfo;
            }
            string warn = us ? null : "Your keyboard layout is " + Native.LayoutName(layout) + ", not English (US). With another layout the cards, " +
                "Next Stage and Retry are often not selected. Switch it with Win + Space.";
            HelpForm f = new HelpForm(this, HelpTopics.Build(prof.Get("hotkey"), Native.LayoutName(layout), us), head, detail, warn, topic,
                mode == 1, Pref("ask_on_stop", true), ApplyFix, BuildInfo);
            f.AskChanged = delegate(bool v) { SetPref("ask_on_stop", v); };
            f.FormClosed += delegate { if (helpForm == f) helpForm = null; };
            helpForm = f;
            f.TopMost = TopMost;
            f.Show(this);
            return f;
        }

        void Bump(string key, double by)
        {
            NumericUpDown n;
            double max = nums.TryGetValue(key, out n) ? (double)n.Maximum : 600;
            prof.SetD(key, Math.Min(max, prof.GetD(key) + by));
        }

        // The one-click fixes of the "Not working?" window. Returns the text shown under the button.
        string ApplyFix(string id)
        {
            if (runner.Running) return "Stop the macro first.";
            string msg;
            switch (id)
            {
                case "room3+5":
                    // the last room of a stage: room 3, or room 4 in a raid with four rooms
                    string last = "_r" + Raids.Find(prof.Get("raid")).Rooms;
                    for (int s = 1; s <= 3; s++) Bump("fight_s" + s + last, 5);
                    msg = "Room " + last.Substring(2) + " now waits " + prof.Get("fight_s1" + last) + " / " + prof.Get("fight_s2" + last) + " / " + prof.Get("fight_s3" + last) + " seconds (stage 1 / 2 / 3).";
                    break;
                case "boss+5":
                    Bump("fight_boss", 5);
                    msg = "The boss fight now waits " + prof.Get("fight_boss") + " seconds.";
                    break;
                case "extra+5":
                    Bump("extra_fight", 5);
                    msg = "Every fight now gets " + prof.Get("extra_fight") + " extra seconds.";
                    break;
                case "menu+0.5":
                    Bump("menu_delay", 0.5);
                    msg = "The pause between menu key presses is now " + prof.Get("menu_delay") + " seconds.";
                    break;
                case "load+2":
                    Bump("load_stage", 2); Bump("load_boss", 2); Bump("load_retry", 2);
                    msg = "Loading times are now " + prof.Get("load_stage") + " / " + prof.Get("load_boss") + " / " + prof.Get("load_retry") + " seconds (next stage / boss / after Retry).";
                    break;
                case "smallchest":
                    prof.Set("chest", "small");
                    msg = "The macro now opens the small chest only.";
                    break;
                default:
                    return "";
            }
            Changed();
            LoadSettingsUi();
            RefreshSections();
            SaveState();
            AddLog("Changed from the \"Not working?\" window: " + msg);
            return "Done. " + msg;
        }

        // A few lines for the "Copy info for Discord" button.
        string BuildInfo()
        {
            StringBuilder sb = new StringBuilder();
            Version v = Assembly.GetExecutingAssembly().GetName().Version;
            sb.AppendLine("ACX Raid Macro " + v.Major + "." + v.Minor + " for Windows");
            sb.AppendLine("Keyboard layout: " + Native.LayoutName(CurrentLayout()));
            sb.AppendLine("Last run: " + lastRunInfo);
            sb.AppendLine("Raid: " + Raids.Find(prof.Get("raid")).Name);
            sb.AppendLine("Chest: " + (prof.Get("chest") == "small" ? "small only" : "big and small") +
                ", menu key: " + Native.KeyName(prof.GetI("nav_key")) + ", chest key: " + Native.KeyName(prof.GetI("interact_key")) +
                ", hotkey: " + prof.Get("hotkey"));
            List<string> diff = new List<string>();
            Profile def = Profile.BuiltIn(prof.Get("raid"));
            foreach (string[] d in Profile.Defaults)
            {
                string k = d[0];
                if (k == "settings_ver" || k == "raid" || k == "nav_key" || k == "interact_key" || k == "hotkey" || k == "chest") continue;
                if (prof.Get(k) != def.Get(k)) diff.Add(k + "=" + prof.Get(k));
            }
            sb.AppendLine("Changed settings: " + (diff.Count == 0 ? "none" : string.Join(", ", diff.ToArray())));
            sb.AppendLine("Steps: " + (prof.StepsHash() == def.StepsHash() ? "built-in" : "edited"));
            return sb.ToString();
        }

        void UpdateStatus()
        {
            string s;
            if (runner.Running)
            {
                if (runner.Loop == 0) s = runner.State;
                else
                {
                    int loops = prof.GetI("loops");
                    s = "Raid " + runner.Loop + (loops > 0 ? " of " + loops : "") + "   |   " + runner.SectionName +
                        "   |   step " + runner.StepIndex + " of " + runner.StepCount + "\r\n" + runner.StepText +
                        "\r\nRunning for " + Runner.FormatClock(runner.Clock.Elapsed);
                }
            }
            else
            {
                s = lastResult + "\r\nOne raid takes about " + Dur(prof.LoopMs()) + " with these settings.";
            }
            if (lblStatus.Text != s) lblStatus.Text = s;
            bool running = runner.Running;
            if (btnStart.Text.StartsWith("Stop") != running) UpdateStartButton();
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            runner.Stop();
            runner.Join(1500);
            SaveState();
            UnregisterHotkey();
            base.OnFormClosing(e);
        }

        // ---------------------------------------------------------------- sections

        Section CurSection()
        {
            int i = clbSections.SelectedIndex;
            return i >= 0 && i < prof.Sections.Count ? prof.Sections[i] : null;
        }

        void RefreshSections()
        {
            bool was = loading;
            loading = true;
            int sel = clbSections.SelectedIndex;
            clbSections.BeginUpdate();
            clbSections.Items.Clear();
            foreach (Section s in prof.Sections)
            {
                bool chestOff = (s.When == "chest:big" && prof.Get("chest") == "small") || (s.When == "chest:small" && prof.Get("chest") != "small");
                clbSections.Items.Add(s.Name + (chestOff ? "  (off)" : ""), s.Enabled);
            }
            clbSections.EndUpdate();
            if (sel >= clbSections.Items.Count) sel = clbSections.Items.Count - 1;
            if (sel >= 0) clbSections.SelectedIndex = sel;
            loading = was;
            LoadSectionUi();
        }

        void LoadSectionUi()
        {
            bool was = loading;
            loading = true;
            Section s = CurSection();
            cmbWhen.Enabled = s != null;
            cmbWhen.SelectedIndex = s == null ? -1 : s.When == "chest:big" ? 1 : s.When == "chest:small" ? 2 : 0;
            loading = was;
            UpdateSectionInfo();
        }

        void UpdateSectionInfo()
        {
            Section s = CurSection();
            if (s == null) { lblSectionInfo.Text = ""; return; }
            lblSectionInfo.Text = s.Steps.Count + " steps, about " + Dur(prof.SectionMs(s)) + ".\r\n\r\n" +
                "Untick a section to skip it.\r\nTimes written as a setting name follow the Settings tab.";
        }

        void AddSection()
        {
            string name = InputBox.Ask(this, "Name of the new section", "New section");
            if (string.IsNullOrEmpty(name)) return;
            Section s = new Section();
            s.Name = name;
            int at = clbSections.SelectedIndex + 1;
            if (at <= 0) at = prof.Sections.Count;
            prof.Sections.Insert(at, s);
            RefreshSections();
            clbSections.SelectedIndex = at;
            Changed();
        }

        void RenameSection()
        {
            Section s = CurSection();
            if (s == null) return;
            string name = InputBox.Ask(this, "Rename section", s.Name);
            if (string.IsNullOrEmpty(name)) return;
            s.Name = name;
            RefreshSections();
            Changed();
        }

        void DeleteSection()
        {
            Section s = CurSection();
            if (s == null) return;
            if (MessageBox.Show(this, "Delete the section \"" + s.Name + "\" with its " + s.Steps.Count + " steps?", Text,
                MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            prof.Sections.Remove(s);
            RefreshSections();
            RefreshSteps();
            Changed();
        }

        void MoveSection(int dir)
        {
            int i = clbSections.SelectedIndex;
            int j = i + dir;
            if (i < 0 || j < 0 || j >= prof.Sections.Count) return;
            Section s = prof.Sections[i];
            prof.Sections.RemoveAt(i);
            prof.Sections.Insert(j, s);
            RefreshSections();
            clbSections.SelectedIndex = j;
            Changed();
        }

        void TestSection()
        {
            int i = clbSections.SelectedIndex;
            if (i < 0) return;
            if (runner.Running) { AddLog("Stop the macro first."); return; }
            StartRun(i, Math.Max(3, prof.GetI("countdown")));
        }

        void ImportRec()
        {
            using (OpenFileDialog d = new OpenFileDialog())
            {
                d.Filter = "TinyTask recording (*.rec)|*.rec|All files (*.*)|*.*";
                if (d.ShowDialog(this) != DialogResult.OK) return;
                try
                {
                    // TinyTask stores mouse positions in scaled screen units, so use the scaled size of the main screen.
                    Rectangle scr = Screen.PrimaryScreen.Bounds;
                    int skipped;
                    Section s = RecImport.Import(d.FileName, (int)Math.Round(scr.Width / dpiScale), (int)Math.Round(scr.Height / dpiScale), out skipped);
                    s.Enabled = false;
                    prof.Sections.Add(s);
                    RefreshSections();
                    clbSections.SelectedIndex = prof.Sections.Count - 1;
                    Changed();
                    AddLog("Imported " + Path.GetFileName(d.FileName) + " as a new section with " + s.Steps.Count + " steps" +
                        (skipped > 0 ? " (" + skipped + " events with unsupported keys were left out)" : "") + ". It is switched off until you tick it.");
                    MessageBox.Show(this, "The recording was added as the section \"" + s.Name + "\" at the end of the list.\r\n\r\n" +
                        "It is switched off for now. Tick it (and untick the sections it should replace) to use it.", Text,
                        MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
                catch (Exception e)
                {
                    MessageBox.Show(this, "The recording could not be imported.\r\n\r\n" + e.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
            }
        }

        // ---------------------------------------------------------------- steps

        Step CurStep()
        {
            Section s = CurSection();
            if (s == null || lvSteps.SelectedIndices.Count == 0) return null;
            int i = lvSteps.SelectedIndices[0];
            return i < s.Steps.Count ? s.Steps[i] : null;
        }

        void FillItem(ListViewItem it, int index, Step st)
        {
            while (it.SubItems.Count < 4) it.SubItems.Add("");
            it.Text = (index + 1).ToString();
            it.SubItems[1].Text = Profile.KindLabel(st.Kind);
            it.SubItems[2].Text = prof.DescribeStep(st);
            it.SubItems[3].Text = st.Note;
            it.ForeColor = prof.CheckStep(st) == null ? SystemColors.WindowText : Color.Firebrick;
        }

        void RefreshSteps()
        {
            bool was = loading;
            loading = true;
            int sel = lvSteps.SelectedIndices.Count > 0 ? lvSteps.SelectedIndices[0] : -1;
            Section s = CurSection();
            lvSteps.BeginUpdate();
            lvSteps.Items.Clear();
            if (s != null)
                for (int i = 0; i < s.Steps.Count; i++)
                {
                    ListViewItem it = new ListViewItem();
                    FillItem(it, i, s.Steps[i]);
                    lvSteps.Items.Add(it);
                }
            lvSteps.EndUpdate();
            if (sel >= lvSteps.Items.Count) sel = lvSteps.Items.Count - 1;
            if (sel < 0 && lvSteps.Items.Count > 0) sel = 0;
            if (sel >= 0) { lvSteps.Items[sel].Selected = true; lvSteps.EnsureVisible(sel); }
            loading = was;
            LoadEditor();
            UpdateSectionInfo();
        }

        void SelectStep(int i)
        {
            if (i < 0 || i >= lvSteps.Items.Count) return;
            lvSteps.Items[i].Selected = true;
            lvSteps.Items[i].Focused = true;
            lvSteps.EnsureVisible(i);
        }

        void LoadEditor()
        {
            bool was = loading;
            loading = true;
            Step st = CurStep();
            gEdit.Enabled = st != null;
            if (st != null)
            {
                cmbKind.SelectedIndex = Array.IndexOf(KindOrder, st.Kind);
                cmbKey.SelectedIndex = cmbKey.Items.IndexOf(st.Key);
                cmbTime.Text = st.Time;
                cmbCount.Text = st.Count == "" ? "1" : st.Count;
                nudX.Value = (decimal)Math.Max(0, Math.Min(100, st.X));
                nudY.Value = (decimal)Math.Max(0, Math.Min(100, st.Y));
                txtNote.Text = st.Note;
            }
            loading = was;
            UpdateEditorFields();
        }

        void UpdateEditorFields()
        {
            Step st = CurStep();
            if (st == null) { lblHint.Text = "Pick a step in the list to edit it."; return; }
            bool key = st.Kind != StepKind.Wait && st.Kind != StepKind.Click;
            bool time = st.Kind != StepKind.Down && st.Kind != StepKind.Up;
            bool count = st.Kind == StepKind.Press || st.Kind == StepKind.Click;
            bool pos = st.Kind == StepKind.Click;
            lblKey.Enabled = cmbKey.Enabled = key;
            lblTime.Enabled = cmbTime.Enabled = time;
            lblCount.Enabled = cmbCount.Enabled = count;
            lblX.Enabled = lblY.Enabled = nudX.Enabled = nudY.Enabled = pos;
            lblTime.Text = st.Kind == StepKind.Hold ? "Hold for (ms or setting)"
                : st.Kind == StepKind.Wait ? "Wait (ms or setting)"
                : st.Kind == StepKind.Press ? "Gap between presses (ms)"
                : st.Kind == StepKind.Click ? "Gap between clicks (ms)" : "Time";
            string err = prof.CheckStep(st);
            if (err != null) { lblHint.ForeColor = Color.Firebrick; lblHint.Text = "Not valid yet: " + err; }
            else
            {
                lblHint.ForeColor = SystemColors.GrayText;
                lblHint.Text = Profile.KindLabel(st.Kind) + ":  " + prof.DescribeStep(st);
            }
        }

        void StepEdited()
        {
            Section s = CurSection();
            if (s == null || lvSteps.SelectedIndices.Count == 0) return;
            int i = lvSteps.SelectedIndices[0];
            FillItem(lvSteps.Items[i], i, s.Steps[i]);
            UpdateEditorFields();
            UpdateSectionInfo();
            Changed();
        }

        void EditKind()
        {
            Step st = CurStep();
            if (loading || st == null || cmbKind.SelectedIndex < 0) return;
            st.Kind = KindOrder[cmbKind.SelectedIndex];
            bool needsKey = st.Kind != StepKind.Wait && st.Kind != StepKind.Click;
            if (needsKey && !KeyTable.IsKnown(st.Key)) st.Key = "W";
            double ms;
            if ((st.Kind == StepKind.Hold || st.Kind == StepKind.Wait) && !prof.TryMs(st.Time, out ms)) st.Time = "1000";
            if (st.Kind == StepKind.Down || st.Kind == StepKind.Up) { st.Time = ""; st.Count = ""; }
            LoadEditor();
            StepEdited();
        }

        void EditTokens()
        {
            Step st = CurStep();
            if (loading || st == null) return;
            st.Time = cmbTime.Text.Trim().Replace(" ", "");
            string c = cmbCount.Text.Trim();
            st.Count = c == "1" ? "" : c;
            StepEdited();
        }

        void AddStep(bool duplicate)
        {
            Section s = CurSection();
            if (s == null) return;
            Step cur = CurStep();
            Step st;
            if (duplicate)
            {
                if (cur == null) return;
                st = cur.Clone();
            }
            else
            {
                st = new Step();
                st.Kind = StepKind.Wait;
                st.Time = "1000";
            }
            int at = lvSteps.SelectedIndices.Count > 0 ? lvSteps.SelectedIndices[0] + 1 : s.Steps.Count;
            s.Steps.Insert(at, st);
            RefreshSteps();
            SelectStep(at);
            Changed();
        }

        void DeleteStep()
        {
            Section s = CurSection();
            if (s == null || lvSteps.SelectedIndices.Count == 0) return;
            int i = lvSteps.SelectedIndices[0];
            s.Steps.RemoveAt(i);
            RefreshSteps();
            SelectStep(Math.Min(i, s.Steps.Count - 1));
            Changed();
        }

        void MoveStep(int dir)
        {
            Section s = CurSection();
            if (s == null || lvSteps.SelectedIndices.Count == 0) return;
            int i = lvSteps.SelectedIndices[0];
            int j = i + dir;
            if (j < 0 || j >= s.Steps.Count) return;
            Step st = s.Steps[i];
            s.Steps.RemoveAt(i);
            s.Steps.Insert(j, st);
            RefreshSteps();
            SelectStep(j);
            Changed();
        }
    }
}
