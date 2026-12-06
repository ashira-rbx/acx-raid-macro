// ACX Raid Macro - the "Not working?" window: the common problems, what to check, and one-click fixes.
using System;
using System.Drawing;
using System.Windows.Forms;

namespace AcxRaidMacro
{
    class HelpTopic
    {
        public string Title, Text;
        public string[] Fixes;   // pairs: fix id, button text

        public HelpTopic(string title, string text, params string[] fixes)
        {
            Title = title; Text = text; Fixes = fixes;
        }
    }

    static class HelpTopics
    {
        public const int Checklist = 0, Cards = 1, NextRetry = 2, Walking = 3, Enemies = 4, Chest = 5, NoStart = 6, StopsAlone = 7;

        const string N = "\r\n\r\n";
        const string B = "•  ";

        public static HelpTopic[] Build(string hotkey, string layout, bool layoutIsUS)
        {
            string layoutNow = layoutIsUS
                ? "Right now it is " + layout + ", that is fine."
                : "Right now it is " + layout + ": switch it with Win + Space.";
            string autoAttack = "Auto Attack is ON in the game. Turn it on once every time you join the game (new session).";
            string uiNav = "UI Navigation is ON in the Roblox settings: press Esc in the game, open Settings and switch on \"UI Navigation Toggle\".";
            return new HelpTopic[] {
                new HelpTopic("Checklist before the first run",
                    "Check these things once. Almost every problem comes from one of them." + N +
                    "1.  Auto Sprint is ON in the game's settings. The walking in the macro is timed for sprinting." + N +
                    "2.  " + autoAttack + N +
                    "3.  " + uiNav + N +
                    "4.  The keyboard layout is English (US) while the macro runs. " + layoutNow + N +
                    "5.  Start the raid and wait until you can move in Stage 1. Do not move and do not turn the camera, then press " + hotkey + "." + N +
                    "6.  While it runs, keep Roblox the active window and do not touch the keyboard or the mouse."),

                new HelpTopic("Cards (buffs) are not picked",
                    "The macro picks the card with the Roblox UI navigation. Check these things:" + N +
                    B + uiNav + N +
                    B + "The keyboard layout is English (US). " + layoutNow + N +
                    B + "The menu navigation key is right. Press \\ in the game yourself: a selection frame has to appear on a button. " +
                        "If nothing appears, find the key that does it on your keyboard (# on some), then set it at Settings > Keys > Menu navigation key > Change." + N +
                    B + "The frame appears, but the wrong card or no card is picked: raise \"Pause between menu key presses\".",
                    "menu+0.5", "Menu pause: +0.5 seconds"),

                new HelpTopic("Next Stage or Retry is not pressed",
                    "Most of the time the enemies of the last room, or the boss, are not dead yet when the macro presses the button." + N +
                    B + autoAttack + N +
                    B + "Next Stage is not pressed: add 5 to 10 seconds to the last room (Room 3, in Marines Room 4)." + N +
                    B + "Retry is not pressed: add 5 to 10 seconds to the boss fight." + N +
                    B + "The cards are not picked either: open \"Cards (buffs) are not picked\" on the left. It is the same menu key.",
                    "room3+5", "Last room: +5 seconds", "boss+5", "Boss fight: +5 seconds"),

                new HelpTopic("The character walks the wrong way",
                    B + "Auto Sprint is ON in the game's settings. Without it every walk is too short." + N +
                    B + "Press " + hotkey + " only when you can move in Stage 1, and do not move or turn the camera before you press it." + N +
                    B + "Do not touch the keyboard or the mouse while the macro runs." + N +
                    B + "It starts walking while the stage is still loading (slow PC or internet): raise the loading times.",
                    "load+2", "Loading times: +2 seconds"),

                new HelpTopic("It walks on before the enemies are dead",
                    B + autoAttack + N +
                    B + "Raise the fight time of that room: Settings > Fight time." + N +
                    B + "Or give every room more time with \"Extra seconds added to every fight\".",
                    "extra+5", "Every fight: +5 seconds"),

                new HelpTopic("The chest is not opened",
                    B + "You have no key for the big chest: Settings > Chest > Small chest only." + N +
                    B + "The boss is still alive when the macro walks to the chest: add 5 to 10 seconds to the boss fight." + N +
                    B + "You changed the interact key in the game: set the same key at Settings > Keys > Chest key.",
                    "smallchest", "Use the small chest only", "boss+5", "Boss fight: +5 seconds"),

                new HelpTopic("It does not start",
                    B + "Roblox has to be the active window. Click into the game first, then press " + hotkey + "." + N +
                    B + hotkey + " does nothing: on some laptops you have to hold Fn as well. Or pick another hotkey at Settings > Keys." + N +
                    B + "Or click Start in this app. It switches to Roblox and starts after the countdown." + N +
                    B + "Roblox was started as administrator: start ACX Raid Macro as administrator too."),

                new HelpTopic("It stops by itself",
                    "The macro stops as soon as Roblox is no longer the active window, so that it never presses keys in another program." + N +
                    B + "Do not click on another window while it runs." + N +
                    B + "Close programs that open pop-ups or notifications over the game." + N +
                    B + "Last resort: switch off \"Stop when Roblox is no longer the active window\" at Settings > Running."),
            };
        }
    }

    class HelpForm : Form
    {
        readonly HelpTopic[] topics;
        readonly Func<string, string> applyFix;
        readonly bool passive;
        readonly Form ownerForm;
        readonly string emptyText;

        readonly ListBox lst = new ListBox();
        readonly Label lblText = new Label();
        readonly Button[] fixButtons = new Button[] { new Button(), new Button() };
        readonly Label lblResult = new Label();
        readonly CheckBox chkAsk = new CheckBox();

        public Action<bool> AskChanged;

        // passive: opened by the app itself after a stop. It then does not take the keyboard away from the game.
        public HelpForm(Form owner, HelpTopic[] topicList, string headline, string detail, string warning, int topic, bool isPassive,
                        bool askOnStop, Func<string, string> fix, Func<string> buildInfo)
        {
            topics = topicList;
            applyFix = fix;
            passive = isPassive;
            ownerForm = owner;
            emptyText = "Pick on the left what goes wrong." + "\r\n\r\n" +
                        "For every problem you get the things to check, and for most of them a button that changes the setting for you." + "\r\n\r\n" +
                        (isPassive ? "The macro works and you only stopped it? Then just close this window." : "New here? Open the checklist at the top of the list first.");

            SuspendLayout();
            Text = "ACX Raid Macro  -  Not working?";
            Font = new Font("Segoe UI", 9F);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            MinimizeBox = false;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            try { Icon = owner.Icon; } catch { }
            float scale = 1f;
            using (Graphics g = CreateGraphics()) scale = g.DpiX / 96f;

            Label head = new Label();
            head.Text = headline;
            head.Font = new Font("Segoe UI", 12F, FontStyle.Bold);
            head.SetBounds(16, 12, 728, 26);
            Controls.Add(head);

            Label det = new Label();
            det.Text = detail;
            det.SetBounds(17, 42, 727, 36);
            det.AutoEllipsis = true;
            Controls.Add(det);

            int y = 86;
            if (!string.IsNullOrEmpty(warning))
            {
                Label warn = new Label();
                warn.Text = warning;
                warn.BackColor = Color.FromArgb(255, 241, 200);
                warn.ForeColor = Color.FromArgb(110, 60, 0);
                warn.Padding = new Padding(8, 4, 8, 4);
                warn.SetBounds(16, y, 728, 44);
                Controls.Add(warn);
                y += 52;
            }

            int bottom = y + 430;
            lst.SetBounds(16, y, 246, bottom - y);
            lst.IntegralHeight = false;
            lst.DrawMode = DrawMode.OwnerDrawFixed;
            lst.ItemHeight = (int)Math.Round(30 * scale);
            foreach (HelpTopic t in topics) lst.Items.Add(t.Title);
            lst.DrawItem += DrawTopic;
            lst.SelectedIndexChanged += delegate { ShowTopic(); };
            Controls.Add(lst);

            Panel box = new Panel();
            box.BorderStyle = BorderStyle.FixedSingle;
            box.BackColor = SystemColors.Window;
            box.SetBounds(272, y, 472, bottom - y - 66);
            Controls.Add(box);
            lblText.Font = new Font("Segoe UI", 9.75F);
            lblText.SetBounds(12, 10, 446, bottom - y - 66 - 20);
            box.Controls.Add(lblText);

            for (int i = 0; i < 2; i++)
            {
                Button b = fixButtons[i];
                b.SetBounds(272 + i * 240, bottom - 58, 232, 30);
                b.Font = new Font(Font, FontStyle.Bold);
                b.Click += FixClicked;
                Controls.Add(b);
            }
            lblResult.SetBounds(272, bottom - 22, 472, 20);
            lblResult.ForeColor = Color.FromArgb(20, 110, 55);
            lblResult.AutoEllipsis = true;
            Controls.Add(lblResult);

            chkAsk.Text = "Open this window when the macro is stopped early";
            chkAsk.AutoSize = true;
            chkAsk.Location = new Point(18, bottom + 19);
            chkAsk.Checked = askOnStop;
            chkAsk.CheckedChanged += delegate { if (AskChanged != null) AskChanged(chkAsk.Checked); };
            Controls.Add(chkAsk);

            Button copy = new Button();
            copy.Text = "Copy info for Discord";
            copy.SetBounds(438, bottom + 13, 166, 30);
            copy.Click += delegate
            {
                try
                {
                    Clipboard.SetText(buildInfo());
                    lblResult.Text = "Copied. Paste it in Discord and write what goes wrong.";
                }
                catch { lblResult.Text = "Copying did not work, try again."; }
            };
            Controls.Add(copy);

            Button close = new Button();
            close.Text = isPassive ? "It works, close" : "Close";
            close.SetBounds(612, bottom + 13, 132, 30);
            close.Click += delegate { Close(); };
            Controls.Add(close);
            CancelButton = close;

            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(760, bottom + 56);
            ResumeLayout(false);
            PerformLayout();

            if (topic >= 0 && topic < topics.Length) lst.SelectedIndex = topic;
            ShowTopic();
        }

        protected override bool ShowWithoutActivation { get { return passive; } }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            Rectangle o = ownerForm.Bounds;
            Rectangle wa = Screen.FromControl(ownerForm).WorkingArea;
            int x = o.Left + (o.Width - Width) / 2, y = o.Top + (o.Height - Height) / 2;
            x = Math.Max(wa.Left, Math.Min(x, wa.Right - Width));
            y = Math.Max(wa.Top, Math.Min(y, wa.Bottom - Height));
            Location = new Point(x, y);
        }

        void DrawTopic(object sender, DrawItemEventArgs e)
        {
            if (e.Index < 0) return;
            bool sel = (e.State & DrawItemState.Selected) != 0;
            using (Brush b = new SolidBrush(sel ? Color.FromArgb(39, 134, 76) : SystemColors.Window))
                e.Graphics.FillRectangle(b, e.Bounds);
            Rectangle r = new Rectangle(e.Bounds.Left + 8, e.Bounds.Top, e.Bounds.Width - 10, e.Bounds.Height);
            TextRenderer.DrawText(e.Graphics, topics[e.Index].Title, e.Font, r, sel ? Color.White : SystemColors.WindowText,
                TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
        }

        void ShowTopic()
        {
            int i = lst.SelectedIndex;
            lblResult.Text = "";
            if (i < 0)
            {
                lblText.Text = emptyText;
                fixButtons[0].Visible = fixButtons[1].Visible = false;
                return;
            }
            HelpTopic t = topics[i];
            lblText.Text = t.Text;
            for (int k = 0; k < 2; k++)
            {
                bool has = t.Fixes.Length >= (k + 1) * 2;
                fixButtons[k].Visible = has;
                if (has)
                {
                    fixButtons[k].Tag = t.Fixes[k * 2];
                    fixButtons[k].Text = t.Fixes[k * 2 + 1];
                }
            }
        }

        void FixClicked(object sender, EventArgs e)
        {
            string id = ((Button)sender).Tag as string;
            if (id != null) lblResult.Text = applyFix(id);
        }
    }
}
