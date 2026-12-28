// CatCursor for Windows — Zero-dependency single-file native .NET 4.8 animated cat cursor
// Shares the exact same `%APPDATA%\CatCursor\custom-coats.json` hot-reload schema as macOS CatCursor!
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyProduct("NekoCursor")]
[assembly: System.Reflection.AssemblyVersion("1.3.0.1")]

namespace CatCursorWin
{
    internal enum CatState
    {
        Idle, Walk, Run, Sit, LeftPaw, RightPaw, BothPaws, ScrollRoll, Purr, Dizzy, Stretch, Sleep, Meow, Wash, Lick, Brake, Peek
    }

    internal class WhiteMarkings
    {
        public string colorHex = "#FAF8F4";
        public bool belly = true;
        public double bellyScale = 1.0;
        public bool chestBib = true;
        public double chestScale = 1.0;
        public bool muzzle = true;
        public double muzzleScale = 1.0;
        public bool noseBlaze = false;
        public bool socks = true;
        public double sockHeight = 0.36;
    }

    internal class PatchMarkings
    {
        public string earLeftHex;
        public string earRightHex;
        public string faceMaskHex;
        public double faceMaskScale = 1.0;
        public string tailTipHex;
        public string saddleHex;
        public string cheekPatchHex;
        public string cheekPatchSide = "left";
        public string mouthPatchHex;
        public double mouthPatchScale = 1.0;
        public string noseHex;
    }

    internal class CustomCatProfile
    {
        public string id = "black";
        public string name = "Black";
        public string furHex = "#050505";
        public string rimHex = "#414141";
        public string eyeHex = "#EAB73C";
        public string rightEyeHex;
        public string lidHex = "#EAB73C";
        public string pupilHex;
        public string mouthHex = "#A32A38";
        public string stickerHex = "#F6F6F3";
        private string body = "round";
        public string proportion
        {
            get { return body; }
            set { body = value == "slim" || value == "classic" ? value : "round"; }
        }
        public string faceShape = "natural";
        public string furLength = "short";
        public string personality = "gentle";
        public double voicePitch = 1.0;
        public string stripeHex;
        public WhiteMarkings whiteMarkings;
        public PatchMarkings patches;
    }

    internal class CustomCoatFileDoc
    {
        public string activeCustomId;
        public List<CustomCatProfile> profiles = new List<CustomCatProfile>();
    }

    internal static class BuiltInCoats
    {
        public static readonly List<CustomCatProfile> All = new List<CustomCatProfile>
        {
            new CustomCatProfile { id = "black", name = "黑猫", furHex = "#050505", rimHex = "#414141", eyeHex = "#EAB73C", lidHex = "#EAB73C", pupilHex = null, mouthHex = "#A32A38", stickerHex = "#F6F6F3" },
            new CustomCatProfile {
                id = "lihuaWhite", name = "狸花加白", furHex = "#A18D76", rimHex = "#524538", eyeHex = "#F5EDC8", lidHex = "#2E261E", pupilHex = "#18130E",
                stripeHex = "#3D3126", mouthHex = "#A64B58", stickerHex = "#F6F6F3",
                whiteMarkings = new WhiteMarkings { colorHex = "#FAF8F4", belly = true, chestBib = true, muzzle = true, socks = true, sockHeight = 0.36 }
            },
            new CustomCatProfile { id = "orange", name = "橘猫", furHex = "#EE8E35", rimHex = "#B4520F", eyeHex = "#FFF3D6", lidHex = "#4A1F06", pupilHex = "#1D0D04", stripeHex = "#C55F14", mouthHex = "#6B1420", stickerHex = "#F6F6F3" },
            new CustomCatProfile {
                id = "tuxedo", name = "奶牛猫", furHex = "#101116", rimHex = "#4D505C", eyeHex = "#EAB73C", lidHex = "#EAB73C", pupilHex = null, mouthHex = "#A32A38", stickerHex = "#F6F6F3",
                whiteMarkings = new WhiteMarkings { colorHex = "#F6F6F3", belly = false, chestBib = true, muzzle = false, socks = true, sockHeight = 0.22 }
            },
            new CustomCatProfile { id = "white", name = "白猫", furHex = "#F7F5F0", rimHex = "#CBC7BE", eyeHex = "#285B8E", lidHex = "#3D3A35", pupilHex = "#162E47", mouthHex = "#B84A5A", stickerHex = "#DCDAD4" },
            new CustomCatProfile { id = "gray", name = "银渐层", furHex = "#888D96", rimHex = "#5E636C", eyeHex = "#FAF6E6", lidHex = "#2A2D33", pupilHex = "#1B1E22", stripeHex = "#4E535E", mouthHex = "#8F2D3A", stickerHex = "#F6F6F3" }
        };

        public static Color ParseHex(string hex, Color fallback)
        {
            if (string.IsNullOrWhiteSpace(hex)) return fallback;
            string s = hex.Trim().TrimStart('#');
            if (s.Length != 6) return fallback;
            int rgb;
            if (!int.TryParse(s, System.Globalization.NumberStyles.HexNumber, null, out rgb)) return fallback;
            return Color.FromArgb(255, (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255);
        }

        public static string CustomConfigPath()
        {
            string env = Environment.GetEnvironmentVariable("CATCURSOR_CUSTOM_COATS");
            if (!string.IsNullOrEmpty(env)) return env;
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            return Path.Combine(appData, "CatCursor", "custom-coats.json");
        }

        public static CustomCoatFileDoc LoadCustomDoc(string path)
        {
            if (string.IsNullOrEmpty(path) || !File.Exists(path)) return new CustomCoatFileDoc();
            try
            {
                string json = File.ReadAllText(path);
                var ser = new JavaScriptSerializer();
                var doc = ser.Deserialize<CustomCoatFileDoc>(json);
                if (doc != null && doc.profiles != null && ser.Deserialize<Dictionary<string, object>>(json).ContainsKey("profiles")) return doc;
                var single = ser.Deserialize<CustomCatProfile>(json);
                if (single != null && !string.IsNullOrEmpty(single.furHex))
                {
                    return new CustomCoatFileDoc { activeCustomId = single.id, profiles = new List<CustomCatProfile> { single } };
                }
            }
            catch { }
            return new CustomCoatFileDoc();
        }
    }

    internal static class CatPainter
    {
        public static void DrawCat(Graphics g, float cx, float cy, float scale, CustomCatProfile coat, CatState state, float t, float yaw, float gaitPhase, float rollAngle, bool showDot, float progress = 0f)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            Color fur = BuiltInCoats.ParseHex(coat.furHex, Color.FromArgb(5, 5, 5));
            Color rim = BuiltInCoats.ParseHex(coat.rimHex, Color.FromArgb(65, 65, 65));
            Color eyeL = BuiltInCoats.ParseHex(coat.eyeHex, Color.FromArgb(234, 183, 60));
            Color eyeR = string.IsNullOrEmpty(coat.rightEyeHex) ? eyeL : BuiltInCoats.ParseHex(coat.rightEyeHex, eyeL);
            Color lid = BuiltInCoats.ParseHex(coat.lidHex, eyeL);
            Color? pupil = string.IsNullOrEmpty(coat.pupilHex) ? (Color?)null : BuiltInCoats.ParseHex(coat.pupilHex, Color.FromArgb(20, 16, 12));
            Color? stripe = string.IsNullOrEmpty(coat.stripeHex) ? (Color?)null : BuiltInCoats.ParseHex(coat.stripeHex, Color.FromArgb(61, 49, 38));
            Color mouthCol = BuiltInCoats.ParseHex(coat.mouthHex, Color.FromArgb(163, 42, 56));
            Color sticker = BuiltInCoats.ParseHex(coat.stickerHex, Color.FromArgb(246, 246, 243));

            float facingX = (float)Math.Sin(yaw); // +right, -left
            float facingZ = (float)Math.Cos(yaw); // +toward viewer, -away
            float dirSign = facingX >= 0 ? 1f : -1f;

            float bob = 0f;
            float bodySquashY = 1f;
            float bodyStretchX = 1f;
            float headOffX = facingX * 6.5f;
            float headOffY = -12f;
            float tiltDeg = 0f;
            bool sleeping = (state == CatState.Sleep);
            bool happy = (state == CatState.Purr);
            bool dizzy = (state == CatState.Dizzy);
            bool rolling = (state == CatState.ScrollRoll);
            bool stretching = (state == CatState.Stretch);
            bool meowing = (state == CatState.Meow);
            bool pawHit = (state == CatState.LeftPaw || state == CatState.RightPaw || state == CatState.BothPaws);

            if (state == CatState.Walk) bob = -(float)Math.Abs(Math.Sin(gaitPhase)) * 3.0f;
            else if (state == CatState.Run) { bob = -(float)Math.Abs(Math.Sin(gaitPhase)) * 5.2f; bodyStretchX = 1.12f; bodySquashY = 0.92f; }
            else if (sleeping) { bodySquashY = 0.72f + (float)Math.Sin(t * 2.2) * 0.03f; bodyStretchX = 1.15f; headOffY = -2.5f; headOffX = dirSign * 5f; }
            else if (stretching) { bodyStretchX = 1.24f; bodySquashY = 0.85f; headOffY = -4f; headOffX = dirSign * 13f; }
            else if (rolling) { tiltDeg = rollAngle * 57.3f; bodySquashY = 0.92f; bodyStretchX = 0.96f; headOffY = -5f; }
            else if (dizzy) { tiltDeg = 180f + (float)Math.Sin(t * 7f) * 8f; bob = 6f; }
            else if (happy) { tiltDeg = (float)Math.Sin(t * 10f) * 9f; bob = -(float)Math.Abs(Math.Sin(t * 8f)) * 2.5f; }

            float mass = coat.proportion == "slim" ? -0.18f : coat.proportion == "classic" ? -0.09f : 0f;
            bool washing = state == CatState.Wash;
            bool licking = state == CatState.Lick;
            float pulse = (float)Math.Sin(Math.PI * progress);
            float stroke = (float)Math.Sin(6 * Math.PI * progress);
            bodyStretchX *= 1f + mass + (coat.furLength == "long" ? 0.08f : 0f);
            bodySquashY *= 1f + mass * 0.32f;
            if (state == CatState.Brake)
            {
                bodyStretchX *= 1f + (0.19f + mass * 0.2f) * pulse;
                bodySquashY *= 1f - 0.24f * pulse;
                tiltDeg = -dirSign * 19f * pulse;
                headOffY += 4f * pulse;
            }
            if (state == CatState.Peek)
            {
                headOffX += dirSign * 7f * pulse;
                headOffY -= 5f * pulse;
                tiltDeg = dirSign * 11f * pulse;
            }
            if (washing)
            {
                happy = true;
                bool combStage = progress >= 0.42f;
                float u = combStage ? ((progress - 0.42f) / 0.24f) % 1f : (progress / 0.42f);
                float bobWave = (float)Math.Sin(2f * Math.PI * u);
                headOffY += (combStage ? 3.5f + bobWave * 1.6f : 3.0f + Math.Abs(bobWave) * 1.4f) * pulse;
                tiltDeg = (combStage ? -11f - bobWave * 4f : -4f) * pulse;
            }
            else if (licking)
            {
                happy = true;
                headOffY += (3f + stroke * 1.5f) * pulse;
                tiltDeg = 5f * pulse;
            }
            GraphicsState saved = g.Save();
            g.TranslateTransform(cx, cy);
            g.ScaleTransform(scale, scale);

            // 1. Soft ground shadow
            using (var shBrush = new SolidBrush(Color.FromArgb(36, 0, 0, 0)))
            {
                float shW = (sleeping || stretching) ? 46f : 38f;
                g.FillEllipse(shBrush, -shW * 0.5f + 2f, 12f, shW, 13f);
            }

            // Target rolling editorial yarn ball at click point
            if (showDot)
            {
                float yx = -24f, yy = 12f, yr = 7.0f;
                float spinDeg = gaitPhase * 32f;
                using (var tailPenW = new Pen(Color.FromArgb(246, 246, 243), 4.2f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                using (var tailPen = new Pen(Color.FromArgb(233, 181, 58), 1.8f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                {
                    float sway = (float)Math.Sin(gaitPhase * 1.4f + t * 2.0f) * 2.5f;
                    g.DrawBezier(tailPenW, yx + 3.5f, yy + 3f, yx + 8f, yy + 6f + sway, yx + 11f, yy + 2f - sway, yx + 15f, yy + 5f);
                    g.DrawBezier(tailPen, yx + 3.5f, yy + 3f, yx + 8f, yy + 6f + sway, yx + 11f, yy + 2f - sway, yx + 15f, yy + 5f);
                }
                GraphicsState ys = g.Save();
                g.TranslateTransform(yx, yy);
                g.RotateTransform(spinDeg);
                using (var rimB = new SolidBrush(Color.FromArgb(246, 246, 243)))
                using (var yarnB = new SolidBrush(Color.FromArgb(233, 181, 58)))
                using (var grooveP = new Pen(Color.FromArgb(140, 143, 86, 13), 1.05f))
                using (var hiP = new Pen(Color.FromArgb(145, 255, 242, 190), 0.85f))
                {
                    g.FillEllipse(rimB, -yr - 2.0f, -yr - 2.0f, (yr + 2.0f) * 2, (yr + 2.0f) * 2);
                    g.FillEllipse(yarnB, -yr, -yr, yr * 2, yr * 2);
                    g.DrawArc(grooveP, -yr + 1f, -yr + 1f, (yr - 1f) * 2, (yr - 1f) * 2, 15, 150);
                    g.DrawArc(grooveP, -yr + 1.5f, -yr + 2.5f, (yr - 1.5f) * 2, (yr - 2.5f) * 2, 195, 150);
                    g.DrawArc(grooveP, -yr + 2.8f, -yr + 0.5f, (yr - 2.8f) * 2, (yr - 0.5f) * 2, 75, 160);
                    g.DrawArc(hiP, -yr + 2f, -yr + 2f, (yr - 2f) * 2, (yr - 2f) * 2, 205, 95);
                }
                g.Restore(ys);
            }

            g.TranslateTransform(0, bob);
            g.RotateTransform(tiltDeg);

            // Build unified silhouette path (body + head + ears + legs + tail) for crisp die-cut sticker outline!
            using (var silPath = BuildCatSilhouette(facingX, facingZ, dirSign, bodyStretchX, bodySquashY, headOffX, headOffY, state, t, gaitPhase, sleeping, stretching, pawHit, coat, mass))
            {
                // 2. Die-cut white sticker border
                using (var stickerPen = new Pen(sticker, 7.2f) { LineJoin = LineJoin.Round, StartCap = LineCap.Round, EndCap = LineCap.Round })
                {
                    g.DrawPath(stickerPen, silPath);
                }

                // 3. Base fur fill
                using (var furBrush = new SolidBrush(fur))
                {
                    g.FillPath(furBrush, silPath);
                }

                // 4. Clipped coat markings (stripes, custom patches, white markings)
                GraphicsState clipState = g.Save();
                g.SetClip(silPath);

                if (stripe.HasValue)
                {
                    using (var stPen = new Pen(stripe.Value, 2.7f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                    {
                        // Back tabby stripes
                        for (int i = -1; i <= 2; i++)
                        {
                            float sx = -dirSign * (2f + i * 5.2f);
                            g.DrawArc(stPen, sx - 6f, -6f, 12f, 20f, 200, 140);
                        }
                        // Forehead M stripes
                        if (facingZ > -0.25f)
                        {
                            for (int m = -1; m <= 1; m++)
                            {
                                float mx = headOffX + m * 3.8f;
                                g.DrawLine(stPen, mx, headOffY - 12f, mx + m * 0.6f, headOffY - 6.5f);
                            }
                        }
                    }
                }

                if (coat.patches != null)
                {
                    var p = coat.patches;
                    if (!string.IsNullOrEmpty(p.saddleHex))
                    {
                        using (var b = new SolidBrush(BuiltInCoats.ParseHex(p.saddleHex, fur)))
                            g.FillEllipse(b, -dirSign * 14f - 8f, -5f, 26f, 18f);
                    }
                    if (!string.IsNullOrEmpty(p.faceMaskHex) && facingZ > -0.2f)
                    {
                        using (var b = new SolidBrush(BuiltInCoats.ParseHex(p.faceMaskHex, fur)))
                        {
                            float ms = (float)Math.Max(0.4, Math.Min(1.5, p.faceMaskScale));
                            g.FillEllipse(b, headOffX - 10f * ms, headOffY - 8f * ms, 20f * ms, 16f * ms);
                        }
                    }
                    if (!string.IsNullOrEmpty(p.cheekPatchHex))
                    {
                        using (var b = new SolidBrush(BuiltInCoats.ParseHex(p.cheekPatchHex, fur)))
                        {
                            float cs = p.cheekPatchSide == "right" ? 1f : -1f;
                            g.FillEllipse(b, headOffX + cs * 7f - 8f, headOffY - 9f, 16f, 16f);
                        }
                    }
                    if (!string.IsNullOrEmpty(p.earLeftHex))
                    {
                        using (var b = new SolidBrush(BuiltInCoats.ParseHex(p.earLeftHex, fur)))
                            g.FillEllipse(b, headOffX - 15f, headOffY - 26f, 14f, 16f);
                    }
                    if (!string.IsNullOrEmpty(p.earRightHex))
                    {
                        using (var b = new SolidBrush(BuiltInCoats.ParseHex(p.earRightHex, fur)))
                            g.FillEllipse(b, headOffX + 1f, headOffY - 26f, 14f, 16f);
                    }
                }

                if (coat.whiteMarkings != null)
                {
                    var wm = coat.whiteMarkings;
                    using (var wb = new SolidBrush(BuiltInCoats.ParseHex(wm.colorHex, Color.White)))
                    {
                        if (wm.belly)
                        {
                            float bs = (float)Math.Max(0.3, Math.Min(1.8, wm.bellyScale));
                            g.FillEllipse(wb, -10f * bs, 4f, 20f * bs, 12f * bs);
                        }
                        if (wm.chestBib && facingZ > -0.2f)
                        {
                            float cs = (float)Math.Max(0.3, Math.Min(1.8, wm.chestScale));
                            g.FillEllipse(wb, headOffX - 8.5f * cs, -3f, 17f * cs, 19f * cs);
                        }
                        if (wm.muzzle && facingZ > -0.15f)
                        {
                            float ms = (float)Math.Max(0.3, Math.Min(1.8, wm.muzzleScale));
                            g.FillEllipse(wb, headOffX - 7.5f * ms, headOffY + 1.5f, 15f * ms, 10f * ms);
                        }
                        if (wm.noseBlaze && facingZ > -0.15f)
                        {
                            PointF[] tri = new[] {
                                new PointF(headOffX, headOffY - 7.5f),
                                new PointF(headOffX - 6.5f, headOffY + 5.5f),
                                new PointF(headOffX + 6.5f, headOffY + 5.5f)
                            };
                            g.FillPolygon(wb, tri);
                        }
                        if (wm.socks && !sleeping)
                        {
                            float sh = (float)(6.5 + Math.Max(0.12, Math.Min(0.75, wm.sockHeight)) * 10.0);
                            g.FillEllipse(wb, -13f, 18f - sh, 9.5f, sh);
                            g.FillEllipse(wb, 3.5f, 18f - sh, 9.5f, sh);
                        }
                    }
                }

                g.Restore(clipState);

                // Subtle rim definition line
                using (var rimPen = new Pen(Color.FromArgb(110, rim), 1.3f))
                {
                    g.DrawPath(rimPen, silPath);
                }
            }

            // 5. Expressive eyes & mouth (when facing roughly forward)
            if (facingZ > -0.22f)
            {
                float eyeShiftX = facingX * 3.0f;
                float eyeY = headOffY - 1.0f;
                float sep = 6.2f;
                DrawSingleEye(g, headOffX - sep + eyeShiftX, eyeY, eyeL, lid, pupil, sleeping, happy, dizzy, pawHit, t, -1f);
                DrawSingleEye(g, headOffX + sep + eyeShiftX, eyeY, eyeR, lid, pupil, sleeping, happy, dizzy, pawHit, t, 1f);

                if (!meowing && coat.patches != null)
                {
                    float ms = (float)Math.Max(0.5, Math.Min(1.6, coat.patches.mouthPatchScale <= 0 ? 1.0 : coat.patches.mouthPatchScale));
                    float mx = headOffX + eyeShiftX;
                    float my = eyeY + 5.8f;
                    if (!string.IsNullOrEmpty(coat.patches.mouthPatchHex))
                    {
                        using (var xcb = new SolidBrush(BuiltInCoats.ParseHex(coat.patches.mouthPatchHex, rim)))
                        {
                            g.FillEllipse(xcb, mx - 3.6f * ms, my - 1.2f * ms, 3.8f * ms, 2.6f * ms);
                            g.FillEllipse(xcb, mx - 0.2f * ms, my - 1.0f * ms, 4.4f * ms, 2.8f * ms);
                        }
                    }
                    if (!string.IsNullOrEmpty(coat.patches.noseHex))
                    {
                        using (var nb = new SolidBrush(BuiltInCoats.ParseHex(coat.patches.noseHex, mouthCol)))
                            g.FillEllipse(nb, mx - 1.8f * ms, my - 2.3f * ms, 3.6f * ms, 2.2f * ms);
                    }
                }

                if (meowing)
                {
                    using (var mb = new SolidBrush(mouthCol))
                    using (var tb = new SolidBrush(Color.FromArgb(245, 130, 145)))
                    {
                        g.FillEllipse(mb, headOffX + eyeShiftX - 3.6f, eyeY + 5.2f, 7.2f, 6.4f);
                        g.FillEllipse(tb, headOffX + eyeShiftX - 2.2f, eyeY + 8.0f, 4.4f, 3.2f);
                        g.FillPolygon(Brushes.White, new[] {
                            new PointF(headOffX + eyeShiftX - 2.4f, eyeY + 5.5f),
                            new PointF(headOffX + eyeShiftX - 1.2f, eyeY + 5.5f),
                            new PointF(headOffX + eyeShiftX - 1.8f, eyeY + 7.6f)
                        });
                    }
                }
            }

            if ((washing || licking) && facingZ > -0.22f)
            {
                float px, py;
                bool showLick = licking;
                float lickAmp = (5f + 2f * stroke) * pulse;
                if (washing)
                {
                    if (progress < 0.42f)
                    {
                        float uL = progress / 0.42f;
                        float lickWave = (float)Math.Max(0.0, Math.Sin(2.0 * Math.PI * uL));
                        px = headOffX + facingX * 3f - 1.5f;
                        py = 12f + (headOffY + 10.5f - lickWave * 1.5f - 12f) * pulse;
                        showLick = lickWave > 0.15f;
                        lickAmp = (4.5f + 2.2f * lickWave) * pulse;
                    }
                    else
                    {
                        float uC = ((progress - 0.42f) / 0.24f) % 1f;
                        double ang = uC * Math.PI * 2.0;
                        float earArcX = -10.5f - (float)Math.Sin(ang) * 4.5f;
                        float earArcY = headOffY - 4.5f - (float)Math.Cos(ang) * 7.5f;
                        px = headOffX + facingX * 3f + earArcX;
                        py = 12f + (earArcY - 12f) * pulse;
                    }
                }
                else
                {
                    px = headOffX + facingX * 3f - 1f;
                    py = 12f + (headOffY + 11f - 12f) * pulse;
                }
                Color paw = coat.whiteMarkings != null && coat.whiteMarkings.socks
                    ? BuiltInCoats.ParseHex(coat.whiteMarkings.colorHex, Color.White) : fur;
                using (var outline = new Pen(rim, 9f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                using (var arm = new Pen(fur, 7f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                using (var mitt = new SolidBrush(paw))
                {
                    g.DrawLine(outline, -7f, 9f, px, py);
                    g.DrawLine(arm, -7f, 9f, px, py);
                    g.FillEllipse(mitt, px - 3.6f, py - 3.6f, 7.2f, 7.2f);
                    if (showLick) g.FillEllipse(Brushes.LightCoral, px - 1f, headOffY + 4f, 4f, lickAmp);
                }
            }

            // 6. Comic FX (impact lines, sleep zZz, purr hearts, dizzy stars, MEOW bubble!)
            g.RotateTransform(-tiltDeg);
            if (pawHit)
            {
                using (var impPen = new Pen(Color.FromArgb(225, 20, 20, 24), 2.0f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                {
                    float[] angs = { 155f, 122f, 90f, 58f, 25f };
                    foreach (float deg in angs)
                    {
                        double r = deg * Math.PI / 180.0;
                        float x0 = -16f + (float)Math.Cos(r) * 7f;
                        float y0 = 15f + (float)Math.Sin(r) * 7f;
                        float x1 = -16f + (float)Math.Cos(r) * 14f;
                        float y1 = 15f + (float)Math.Sin(r) * 14f;
                        g.DrawLine(impPen, x0, y0, x1, y1);
                    }
                }
            }
            if (sleeping)
            {
                using (var f1 = new Font("Segoe UI", 8.5f, FontStyle.Bold | FontStyle.Italic))
                using (var f2 = new Font("Segoe UI", 11.5f, FontStyle.Bold | FontStyle.Italic))
                using (var zb = new SolidBrush(Color.FromArgb(200, 35, 35, 42)))
                {
                    float drift = (float)Math.Sin(t * 2.5) * 2.5f;
                    g.DrawString("z", f1, zb, 8f + drift, -24f);
                    g.DrawString("Z", f2, zb, 15f - drift, -36f);
                }
            }
            if (happy)
            {
                using (var hb = new SolidBrush(Color.FromArgb(235, 234, 183, 60)))
                {
                    float fy = -34f - (float)((t * 14f) % 10f);
                    g.FillEllipse(hb, -14f, fy, 6.5f, 6.5f);
                    g.FillEllipse(hb, -10.5f, fy, 6.5f, 6.5f);
                    g.FillPolygon(hb, new[] { new PointF(-14f, fy + 4f), new PointF(-4f, fy + 4f), new PointF(-9f, fy + 10f) });
                    g.FillEllipse(hb, 12f, fy + 4f, 6f, 6f);
                    g.FillEllipse(hb, 15f, fy + 4f, 6f, 6f);
                    g.FillPolygon(hb, new[] { new PointF(12f, fy + 7.5f), new PointF(21f, fy + 7.5f), new PointF(16.5f, fy + 13f) });
                }
            }
            if (dizzy)
            {
                using (var sb = new SolidBrush(Color.FromArgb(245, 238, 188, 52)))
                {
                    for (int k = 0; k < 3; k++)
                    {
                        double a = t * 5.0 + k * Math.PI * 2.0 / 3.0;
                        float sx = (float)Math.Cos(a) * 18f;
                        float sy = -22f + (float)Math.Sin(a) * 6f;
                        g.FillEllipse(sb, sx - 3.5f, sy - 3.5f, 7f, 7f);
                    }
                }
            }
            if (meowing)
            {
                using (var bb = new SolidBrush(Color.White))
                using (var bp = new Pen(Color.FromArgb(230, 15, 15, 18), 1.8f))
                using (var mf = new Font("Segoe UI", 8.5f, FontStyle.Bold))
                {
                    var rect = new RectangleF(-26f, -52f, 48f, 19f);
                    g.FillEllipse(bb, rect);
                    g.DrawEllipse(bp, rect);
                    g.DrawString("MEOW!", mf, Brushes.Black, -21f, -49.5f);
                }
            }

            g.Restore(saved);
        }

        private static GraphicsPath BuildCatSilhouette(
            float facingX, float facingZ, float dirSign,
            float sx, float sy, float headX, float headY,
            CatState state, float t, float gaitPhase,
            bool sleeping, bool stretching, bool pawHit, CustomCatProfile coat, float mass)
        {
            var path = new GraphicsPath();
            path.FillMode = FillMode.Winding;

            // Body torso
            float bw = 30f * sx;
            float bh = 25f * sy;
            path.AddEllipse(-bw * 0.5f, -bh * 0.35f, bw, bh);

            // Legs (hidden neatly when sleeping)
            if (!sleeping)
            {
                float swing = (state == CatState.Walk || state == CatState.Run) ? (float)Math.Sin(gaitPhase) * 5.5f : 0f;
                float flY = (state == CatState.LeftPaw || state == CatState.BothPaws) ? 10f : 15f;
                float frY = (state == CatState.RightPaw || state == CatState.BothPaws) ? 10f : 15f;
                float flX = (state == CatState.LeftPaw || state == CatState.BothPaws) ? -14f : (-11f + swing);
                float frX = (state == CatState.RightPaw || state == CatState.BothPaws) ? 5f : (2f - swing);
                if (stretching) { flX = dirSign * 14f - 6f; flY = 12f; }

                path.AddEllipse(flX, flY - 6f, 9.5f, 11f);
                path.AddEllipse(frX, frY - 6f, 9.5f, 11f);
                path.AddEllipse(-13f - swing * 0.7f, 6f, 9.5f, 11f);
                path.AddEllipse(4f + swing * 0.7f, 6f, 9.5f, 11f);
            }

            // Upright curved whip tail (smoothed circles along Bezier arc)
            float tailBaseX = -dirSign * (sleeping ? 14f : 12f);
            float tailBaseY = sleeping ? 6f : 1f;
            float tailSway = (float)Math.Sin(t * 2.8) * 3.5f;
            for (int i = 0; i <= 8; i++)
            {
                float u = i / 8f;
                float tx = tailBaseX - dirSign * (u * (sleeping ? 12f : 10f)) + (float)Math.Sin(u * 2.2) * tailSway;
                float ty = sleeping
                    ? (tailBaseY + (float)Math.Sin(u * Math.PI) * 3f - u * 4f)
                    : (tailBaseY - u * 24f - (float)Math.Sin(u * Math.PI) * 2.5f);
                float r = coat.furLength == "long" ? 5f + (float)Math.Sin(u * Math.PI) * 1.5f : 3.8f - u * 1.3f;
                path.AddEllipse(tx - r, ty - r, r * 2, r * 2);
            }

            // Chubby kitten head
            float half = coat.faceShape == "pointed" ? 13f : coat.faceShape == "round" ? 16.5f :
                         coat.faceShape == "bun" ? 19f : 15f + mass * 7f;
            path.AddEllipse(headX - half, headY - 13f, half * 2f, 25f);
            if (coat.furLength == "long")
            {
                foreach (int side in new[] { -1, 1 })
                    path.AddPolygon(new[] {
                        new PointF(headX + side * (half - 4), headY - 7),
                        new PointF(headX + side * (half + 4), headY + 2),
                        new PointF(headX + side * (half - 1), headY + 2),
                        new PointF(headX + side * (half + 2), headY + 7),
                        new PointF(headX + side * 5, headY + 12)
                    });
            }

            // Pointy-yet-soft kitten ears
            path.AddPolygon(new[] {
                new PointF(headX - 13.5f, headY - 4f),
                new PointF(headX - 11.5f, headY - 22.5f),
                new PointF(headX - 2.5f, headY - 10.5f)
            });
            path.AddPolygon(new[] {
                new PointF(headX + 13.5f, headY - 4f),
                new PointF(headX + 11.5f, headY - 22.5f),
                new PointF(headX + 2.5f, headY - 10.5f)
            });

            return path;
        }

        private static void DrawSingleEye(Graphics g, float x, float y, Color iris, Color lid, Color? pupil, bool sleeping, bool happy, bool dizzy, bool squint, float t, float side)
        {
            if (sleeping)
            {
                using (var p = new Pen(lid, 2.0f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                    g.DrawArc(p, x - 3.6f, y - 2.5f, 7.2f, 5.0f, 15, 150);
                return;
            }
            if (happy)
            {
                using (var p = new Pen(lid, 2.1f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                    g.DrawArc(p, x - 3.6f, y - 2.0f, 7.2f, 5.2f, 195, 150);
                return;
            }
            if (dizzy)
            {
                using (var p = new Pen(lid, 1.5f))
                {
                    float a = (t * 360f * side) % 360f;
                    g.DrawArc(p, x - 3.5f, y - 3.5f, 7f, 7f, a, 270);
                    g.DrawArc(p, x - 1.8f, y - 1.8f, 3.6f, 3.6f, a + 120, 240);
                }
                return;
            }

            float ry = squint ? 3.0f : 4.2f;
            float rx = 4.2f;
            if (pupil.HasValue)
            {
                using (var ib = new SolidBrush(iris))
                using (var pb = new SolidBrush(pupil.Value))
                {
                    g.FillEllipse(ib, x - rx, y - ry, rx * 2, ry * 2);
                    g.FillEllipse(pb, x - rx * 0.68f, y - ry * 0.68f, rx * 1.36f, ry * 1.36f);
                }
            }
            else
            {
                // Iconic Midnight hollow golden ring eye!
                using (var ring = new Pen(iris, 1.75f))
                    g.DrawEllipse(ring, x - rx + 0.5f, y - ry + 0.5f, (rx - 0.5f) * 2, (ry - 0.5f) * 2);
            }
        }

        public static void RenderCustomPreviewSheet(string jsonPath, string outPath)
        {
            var doc = BuiltInCoats.LoadCustomDoc(jsonPath);
            CustomCatProfile coat = null;
            if (!string.IsNullOrEmpty(doc.activeCustomId))
                coat = doc.profiles.Find(p => p.id == doc.activeCustomId);
            if (coat == null && doc.profiles.Count > 0) coat = doc.profiles[0];
            if (coat == null) coat = BuiltInCoats.All[0];

            int cell = 240;
            using (var bmp = new Bitmap(cell * 3, cell * 2, PixelFormat.Format32bppArgb))
            using (var g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.FromArgb(234, 234, 234));
                var poses = new Tuple<CatState, float>[] {
                    Tuple.Create(CatState.Sit, -0.55f),
                    Tuple.Create(CatState.Walk, -0.9f),
                    Tuple.Create(CatState.LeftPaw, -0.55f),
                    Tuple.Create(CatState.Sleep, -0.55f),
                    Tuple.Create(CatState.Stretch, -0.8f),
                    Tuple.Create(CatState.Meow, -0.45f)
                };
                for (int i = 0; i < poses.Length; i++)
                {
                    int col = i % 3, row = i / 3;
                    using (var cardB = new SolidBrush(Color.FromArgb(246, 246, 243)))
                        g.FillRectangle(cardB, col * cell + 12, row * cell + 12, cell - 24, cell - 24);
                    DrawCat(g, col * cell + cell * 0.5f, row * cell + cell * 0.56f, 2.3f, coat, poses[i].Item1, 0.8f, poses[i].Item2, 1.2f, 0f, false);
                }
                Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(outPath)));
                bmp.Save(outPath, ImageFormat.Png);
            }
        }
    }

    internal class CatOverlayForm : Form
    {
        private const int WS_EX_LAYERED = 0x80000;
        private const int WS_EX_TRANSPARENT = 0x20;
        private const int WS_EX_TOPMOST = 0x8;
        private const int WS_EX_TOOLWINDOW = 0x80;
        private const int WS_EX_NOACTIVATE = 0x08000000;

        private const int WH_MOUSE_LL = 14;
        private const int WM_LBUTTONDOWN = 0x0201;
        private const int WM_LBUTTONUP = 0x0202;
        private const int WM_RBUTTONDOWN = 0x0204;
        private const int WM_RBUTTONUP = 0x0205;
        private const int WM_MBUTTONDOWN = 0x0207;
        private const int WM_MOUSEWHEEL = 0x020A;

        [StructLayout(LayoutKind.Sequential)] private struct POINT { public int X, Y; }
        [StructLayout(LayoutKind.Sequential)] private struct SIZE { public int cx, cy; }
        [StructLayout(LayoutKind.Sequential, Pack = 1)] private struct BLENDFUNCTION { public byte BlendOp, BlendFlags, SourceConstantAlpha, AlphaFormat; }
        [StructLayout(LayoutKind.Sequential)] private struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData, flags, time; public IntPtr dwExtraInfo; }

        private delegate IntPtr LowLevelMouseProc(int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll")] private static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref POINT pptDst, ref SIZE psize, IntPtr hdcSrc, ref POINT pptSrc, int crKey, ref BLENDFUNCTION pblend, int dwFlags);
        [DllImport("user32.dll")] private static extern IntPtr GetDC(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
        [DllImport("gdi32.dll")] private static extern IntPtr CreateCompatibleDC(IntPtr hDC);
        [DllImport("gdi32.dll")] private static extern bool DeleteDC(IntPtr hdc);
        [DllImport("gdi32.dll")] private static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);
        [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);
        [DllImport("user32.dll")] private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelMouseProc lpfn, IntPtr hMod, uint dwThreadId);
        [DllImport("user32.dll")] private static extern bool UnhookWindowsHookEx(IntPtr hhk);
        [DllImport("user32.dll")] private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
        [DllImport("kernel32.dll")] private static extern IntPtr GetModuleHandle(string lpModuleName);

        private readonly Timer _timer = new Timer { Interval = 16 };
        private readonly NotifyIcon _tray = new NotifyIcon();
        private readonly ContextMenuStrip _menu = new ContextMenuStrip();
        private IntPtr _mouseHook = IntPtr.Zero;
        private LowLevelMouseProc _hookProc;

        private CustomCatProfile _activeCoat = BuiltInCoats.All[0];
        private List<CustomCatProfile> _customCoats = new List<CustomCatProfile>();
        private DateTime _lastCustomMTime = DateTime.MinValue;
        private int _pollCounter = 0;

        private bool _enabled = true;
        private bool _showDot = true;
        private float _scale = 1.25f;

        private float _catX, _catY;
        private float _yaw = -0.55f;
        private float _gaitPhase = 0f;
        private float _rollAngle = 0f;
        private float _rollVel = 0f;
        private float _time = 0f;
        private float _idleSec = 0f;
        private float _stateTimer = 0f;
        private float _stateDuration = 0f;
        private CatState _state = CatState.Sit;

        private Point _lastMouse;
        private int _lastDirX = 0;
        private int _heldButton = 0; // 0 = none, 1 = left, 2 = right
        private Point _holdDownPoint;
        private bool _isDragging = false;
        private readonly List<double> _shakeFlips = new List<double>();
        private double _shakePeakSpeed = 0;
        private DateTime? _reminderAt = null;
        private int _reminderMeowsLeft = 0;
        private float _reminderMeowTimer = 0f;
        private Bitmap _frameBmp = null;
        private Graphics _frameG = null;
        private int _frameSide = 0;

        public CatOverlayForm()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            TopMost = true;
            Width = 180;
            Height = 180;

            var p = Cursor.Position;
            _catX = p.X + 20;
            _catY = p.Y + 20;
            _lastMouse = p;

            LoadCustomCoats(true);
            LoadPreferences();
            SetupTray();
            InstallMouseHook();

            _timer.Tick += (s, e) => TickFrame();
            _timer.Start();
        }

        protected override CreateParams CreateParams
        {
            get
            {
                var cp = base.CreateParams;
                cp.ExStyle |= WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE;
                return cp;
            }
        }

        private void SetupTray()
        {
            using (var iconBmp = new Bitmap(32, 32, PixelFormat.Format32bppArgb))
            using (var g = Graphics.FromImage(iconBmp))
            {
                CatPainter.DrawCat(g, 16, 18, 0.42f, BuiltInCoats.All[0], CatState.Sit, 0f, -0.4f, 0f, 0f, false);
                _tray.Icon = Icon.FromHandle(iconBmp.GetHicon());
            }
            _tray.Text = "NekoCursor 1.3";
            _tray.ContextMenuStrip = _menu;
            _tray.Visible = true;
            RebuildTrayMenu();
        }

        private bool _avoidEditing = true, _editing, _didGroom, _nextWash, _atEdge, _automatic;
        private float _fastUntil;

        [StructLayout(LayoutKind.Sequential)]
        private struct CursorInfo { public int size, flags; public IntPtr handle; public Point point; }

        [DllImport("user32.dll")]
        private static extern bool GetCursorInfo(ref CursorInfo info);

        private static bool EditingCursor()
        {
            var info = new CursorInfo { size = Marshal.SizeOf(typeof(CursorInfo)) };
            if (!GetCursorInfo(ref info) || info.flags != 1) return false;
            var h = info.handle;
            return h == Cursors.IBeam.Handle || h == Cursors.Cross.Handle || h == Cursors.SizeWE.Handle ||
                   h == Cursors.SizeNS.Handle || h == Cursors.SizeNWSE.Handle || h == Cursors.SizeNESW.Handle;
        }

        // Save only menu choices. A newer AI profile takes precedence over the last manual selection.
        private const string PreferencesKey = @"Software\NekoCursor";
        private void LoadPreferences()
        {
            try
            {
                using (var key = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(PreferencesKey))
                {
                    if (key == null) return;
                    _avoidEditing = (int)key.GetValue("AvoidEditing", 1) != 0;
                    _showDot = (int)key.GetValue("ShowDot", 1) != 0;
                    _scale = Math.Max(1f, Math.Min(1.6f, (int)key.GetValue("Scale", 125) / 100f));
                    if ((string)key.GetValue("CoatTimestamp") != _lastCustomMTime.Ticks.ToString()) return;
                    string id = (string)key.GetValue("Selected");
                    var coats = (int)key.GetValue("Custom", 0) == 1 ? _customCoats : BuiltInCoats.All;
                    var selected = coats.Find(c => c.id == id);
                    if (selected == null) return;
                    _activeCoat = selected;
                    selected.proportion = (string)key.GetValue("Body", selected.proportion);
                    selected.faceShape = (string)key.GetValue("Face", selected.faceShape);
                    selected.furLength = (string)key.GetValue("Fur", selected.furLength);
                    selected.personality = (string)key.GetValue("Personality", selected.personality);
                }
            }
            catch (Exception ex) { Debug.WriteLine(ex); }
        }

        private void SavePreferences()
        {
            try
            {
                using (var key = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(PreferencesKey))
                {
                    key.SetValue("AvoidEditing", _avoidEditing ? 1 : 0);
                    key.SetValue("ShowDot", _showDot ? 1 : 0);
                    key.SetValue("Scale", (int)Math.Round(_scale * 100));
                    key.SetValue("CoatTimestamp", _lastCustomMTime.Ticks.ToString());
                    key.SetValue("Selected", _activeCoat.id);
                    key.SetValue("Custom", _customCoats.Contains(_activeCoat) ? 1 : 0);
                    key.SetValue("Body", _activeCoat.proportion ?? "round");
                    key.SetValue("Face", _activeCoat.faceShape ?? "natural");
                    key.SetValue("Fur", _activeCoat.furLength ?? "short");
                    key.SetValue("Personality", _activeCoat.personality ?? "gentle");
                }
            }
            catch (Exception ex) { Debug.WriteLine(ex); }
        }

        private void Choice(string title, string current, string[] options, Action<string> select)
        {
            var parent = new ToolStripMenuItem(title);
            foreach (var option in options)
            {
                var pair = option.Split('|');
                var item = new ToolStripMenuItem(pair[1]) { Checked = current == pair[0] };
                item.Click += (s, e) => { select(pair[0]); SavePreferences(); RebuildTrayMenu(); };
                parent.DropDownItems.Add(item);
            }
            _menu.Items.Add(parent);
        }

        private static bool IsReaction(CatState state)
        {
            return state == CatState.Wash || state == CatState.Lick || state == CatState.Peek || state == CatState.Brake;
        }

        private void React(CatState state, bool automatic)
        {
            float dur = state == CatState.Brake ? 0.45f : state == CatState.Peek ? 1.15f : state == CatState.Wash ? 2.45f : 1.85f;
            TriggerState(state, dur);
            _automatic = automatic;
            _fastUntil = 0;
        }

        private void RebuildTrayMenu()
        {
            _menu.Items.Clear();

            var toggleItem = new ToolStripMenuItem(_enabled ? "暂停小猫" : "唤醒小猫");
            toggleItem.Click += (s, e) => { _enabled = !_enabled; Visible = _enabled; RebuildTrayMenu(); };
            _menu.Items.Add(toggleItem);
            _menu.Items.Add(new ToolStripSeparator());

            var coatsMenu = new ToolStripMenuItem("选择毛色");
            foreach (var c in BuiltInCoats.All)
            {
                var coat = c;
                var mi = new ToolStripMenuItem(coat.name) { Checked = (_activeCoat.id == coat.id) };
                mi.Click += (s, e) => { _activeCoat = coat; SavePreferences(); RebuildTrayMenu(); };
                coatsMenu.DropDownItems.Add(mi);
            }
            if (_customCoats.Count > 0)
            {
                coatsMenu.DropDownItems.Add(new ToolStripSeparator());
                foreach (var c in _customCoats)
                {
                    var coat = c;
                    var mi = new ToolStripMenuItem("★ " + coat.name) { Checked = (_activeCoat.id == coat.id) };
                    mi.Click += (s, e) => { _activeCoat = coat; SavePreferences(); RebuildTrayMenu(); };
                    coatsMenu.DropDownItems.Add(mi);
                }
            }
            _menu.Items.Add(coatsMenu);

            Choice("体型", _activeCoat.proportion, new[] { "slim|纤细", "classic|经典", "round|圆润" }, v => _activeCoat.proportion = v);
            Choice("脸型", _activeCoat.faceShape, new[] { "natural|随体型", "pointed|尖脸", "round|圆脸", "bun|包子脸" }, v => _activeCoat.faceShape = v);
            Choice("毛长", _activeCoat.furLength, new[] { "short|短毛", "long|长毛" }, v => _activeCoat.furLength = v);
            Choice("性格", _activeCoat.personality, new[] { "calm|安静", "gentle|温顺", "lively|活泼" }, v => _activeCoat.personality = v);
            Choice("试试动作", "", new[] { "Wash|洗脸", "Lick|舔爪", "Brake|急刹车", "Peek|探头" }, v => React((CatState)Enum.Parse(typeof(CatState), v), false));
            var avoid = new ToolStripMenuItem("编辑时避让") { Checked = _avoidEditing };
            avoid.Click += (s, e) => { _avoidEditing = !_avoidEditing; SavePreferences(); RebuildTrayMenu(); };
            _menu.Items.Add(avoid);

            var sizeMenu = new ToolStripMenuItem("小猫尺寸");
            foreach (var pair in new[] { Tuple.Create("小巧 (85%)", 1.0f), Tuple.Create("标准 (100%)", 1.25f), Tuple.Create("大只 (130%)", 1.6f) })
            {
                var p = pair;
                var mi = new ToolStripMenuItem(p.Item1) { Checked = Math.Abs(_scale - p.Item2) < 0.05f };
                mi.Click += (s, e) => { _scale = p.Item2; SavePreferences(); RebuildTrayMenu(); };
                sizeMenu.DropDownItems.Add(mi);
            }
            _menu.Items.Add(sizeMenu);

            var dotItem = new ToolStripMenuItem("显示毛线球指针") { Checked = _showDot };
            dotItem.Click += (s, e) => { _showDot = !_showDot; SavePreferences(); RebuildTrayMenu(); };
            _menu.Items.Add(dotItem);

            var remindTitle = _reminderAt.HasValue
                ? string.Format("喵喵提醒（{0:HH:mm}）", _reminderAt.Value)
                : "喵喵提醒（到点叫 3 声）";
            var remindMenu = new ToolStripMenuItem(remindTitle);
            foreach (var preset in new[] { Tuple.Create("5 分钟后", 5), Tuple.Create("15 分钟后", 15), Tuple.Create("30 分钟后", 30), Tuple.Create("1 小时后", 60) })
            {
                var p = preset;
                var mi = new ToolStripMenuItem(p.Item1);
                mi.Click += (s, e) => { _reminderAt = DateTime.Now.AddMinutes(p.Item2); RebuildTrayMenu(); };
                remindMenu.DropDownItems.Add(mi);
            }
            var customRemind = new ToolStripMenuItem("指定时间 (HH:mm)...");
            customRemind.Click += (s, e) => PromptCustomReminderTime();
            remindMenu.DropDownItems.Add(customRemind);
            if (_reminderAt.HasValue)
            {
                remindMenu.DropDownItems.Add(new ToolStripSeparator());
                var cancelRemind = new ToolStripMenuItem("取消提醒");
                cancelRemind.Click += (s, e) => { _reminderAt = null; RebuildTrayMenu(); };
                remindMenu.DropDownItems.Add(cancelRemind);
            }
            _menu.Items.Add(remindMenu);

            var folderItem = new ToolStripMenuItem("打开自定义毛色目录");
            folderItem.Click += (s, e) =>
            {
                string dir = Path.GetDirectoryName(BuiltInCoats.CustomConfigPath());
                Directory.CreateDirectory(dir);
                Process.Start("explorer.exe", dir);
            };
            _menu.Items.Add(folderItem);

            _menu.Items.Add(new ToolStripSeparator());
            var quitItem = new ToolStripMenuItem("退出 NekoCursor");
            quitItem.Click += (s, e) => { _tray.Visible = false; Application.Exit(); };
            _menu.Items.Add(quitItem);
        }

        private void PromptCustomReminderTime()
        {
            using (var dlg = new Form { Text = "设定喵喵提醒", Width = 280, Height = 150, FormBorderStyle = FormBorderStyle.FixedDialog, StartPosition = FormStartPosition.CenterScreen, MaximizeBox = false, MinimizeBox = false, TopMost = true })
            using (var lbl = new Label { Text = "选择提醒时间（到点喵喵叫 3 声）：", Left = 16, Top = 14, Width = 235 })
            using (var picker = new DateTimePicker { Format = DateTimePickerFormat.Custom, CustomFormat = "HH:mm", ShowUpDown = true, Left = 16, Top = 42, Width = 100, Value = DateTime.Now.AddMinutes(15) })
            using (var okBtn = new Button { Text = "设定提醒", Left = 132, Top = 40, Width = 110, DialogResult = DialogResult.OK })
            {
                dlg.Controls.AddRange(new Control[] { lbl, picker, okBtn });
                dlg.AcceptButton = okBtn;
                if (dlg.ShowDialog() == DialogResult.OK)
                {
                    var now = DateTime.Now;
                    var target = new DateTime(now.Year, now.Month, now.Day, picker.Value.Hour, picker.Value.Minute, 0);
                    if (target <= now) target = target.AddDays(1);
                    _reminderAt = target;
                    RebuildTrayMenu();
                }
            }
        }

        private void LoadCustomCoats(bool syncActive)
        {
            string path = BuiltInCoats.CustomConfigPath();
            if (!File.Exists(path)) return;
            var mtime = File.GetLastWriteTimeUtc(path);
            if (!syncActive && mtime == _lastCustomMTime) return;
            _lastCustomMTime = mtime;

            var doc = BuiltInCoats.LoadCustomDoc(path);
            _customCoats = doc.profiles ?? new List<CustomCatProfile>();
            if (!string.IsNullOrEmpty(doc.activeCustomId))
            {
                var found = _customCoats.Find(c => c.id == doc.activeCustomId);
                if (found != null) _activeCoat = found;
            }
            else if (!_customCoats.Contains(_activeCoat) && !BuiltInCoats.All.Contains(_activeCoat))
                _activeCoat = BuiltInCoats.All[0];
            if (_menu.Items.Count > 0) RebuildTrayMenu();
        }

        private void InstallMouseHook()
        {
            _hookProc = HookCallback;
            using (var proc = Process.GetCurrentProcess())
            using (var mod = proc.MainModule)
            {
                _mouseHook = SetWindowsHookEx(WH_MOUSE_LL, _hookProc, GetModuleHandle(mod.ModuleName), 0);
            }
        }

        private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
        {
            if (nCode >= 0 && _enabled)
            {
                int msg = wParam.ToInt32();
                if (msg == WM_LBUTTONDOWN)
                {
                    _heldButton = 1;
                    _holdDownPoint = Cursor.Position;
                    _isDragging = false;
                    TriggerState(CatState.LeftPaw, 0.34f);
                }
                else if (msg == WM_LBUTTONUP)
                {
                    if (_heldButton == 1) { _heldButton = 0; _isDragging = false; }
                }
                else if (msg == WM_RBUTTONDOWN)
                {
                    _heldButton = 2;
                    _holdDownPoint = Cursor.Position;
                    _isDragging = false;
                    TriggerState(CatState.RightPaw, 0.34f);
                }
                else if (msg == WM_RBUTTONUP)
                {
                    if (_heldButton == 2) { _heldButton = 0; _isDragging = false; }
                }
                else if (msg == WM_MBUTTONDOWN) TriggerState(CatState.BothPaws, 0.45f);
                else if (msg == WM_MOUSEWHEEL)
                {
                    var hs = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
                    short delta = (short)((hs.mouseData >> 16) & 0xffff);
                    _rollVel = Math.Max(-18f, Math.Min(18f, _rollVel + (delta > 0 ? 10f : -10f)));
                    TriggerState(CatState.ScrollRoll, 0.55f);
                }
            }
            return CallNextHookEx(_mouseHook, nCode, wParam, lParam);
        }

        private void TriggerState(CatState st, float duration)
        {
            _automatic = false;
            _state = st;
            _stateTimer = 0f;
            _stateDuration = duration;
            _idleSec = 0f;
        }

        private void TickFrame()
        {
            float dt = 0.016f;
            if (_reminderAt.HasValue && DateTime.Now >= _reminderAt.Value)
            {
                _reminderAt = null;
                _reminderMeowsLeft = 3;
                _reminderMeowTimer = 0f;
                RebuildTrayMenu();
            }
            if (_reminderMeowsLeft > 0)
            {
                _reminderMeowTimer -= dt;
                if (_reminderMeowTimer <= 0f)
                {
                    _reminderMeowsLeft--;
                    _reminderMeowTimer = 1.15f;
                    try { System.Media.SystemSounds.Asterisk.Play(); } catch { }
                    if (_enabled) TriggerState(CatState.Meow, 1.0f);
                }
            }

            if (!_enabled) return;

            _time += dt;
            _stateTimer += dt;

            if (++_pollCounter >= 40)
            {
                _pollCounter = 0;
                LoadCustomCoats(false);
            }

            Point mouse = Cursor.Position;
            float mdx = mouse.X - _lastMouse.X;
            float mdy = mouse.Y - _lastMouse.Y;
            float mDist = (float)Math.Sqrt(mdx * mdx + mdy * mdy);
            _lastMouse = mouse;

            if (mDist > 2f)
            {
                _idleSec = 0f;
                if (Math.Abs(mdx) > 4f)
                {
                    int dir = mdx > 0 ? 1 : -1;
                    if (_lastDirX != 0 && dir != _lastDirX)
                    {
                        _shakeFlips.Add(_time);
                        _shakePeakSpeed = Math.Max(_shakePeakSpeed, mDist / dt);
                    }
                    _lastDirX = dir;
                }
            }
            else
            {
                _idleSec += dt;
            }

            _shakeFlips.RemoveAll(ts => _time - ts > 0.65);
            if (_shakeFlips.Count == 0) _shakePeakSpeed = 0;

            if (_shakeFlips.Count >= 5 && _state != CatState.Dizzy)
            {
                bool hard = _shakePeakSpeed > 1800;
                _shakeFlips.Clear();
                TriggerState(hard ? CatState.Dizzy : CatState.Purr, hard ? 2.0f : 1.5f);
            }
            else if (_shakeFlips.Count >= 3 && _shakePeakSpeed <= 1800 && _state != CatState.Purr && _state != CatState.Dizzy)
            {
                _shakeFlips.Clear();
                TriggerState(CatState.Purr, 1.5f);
            }

            if (_pollCounter % 5 == 0) _editing = _avoidEditing && EditingCursor();
            var bounds = Screen.FromPoint(mouse).Bounds;
            float gap = (_editing ? 60f : 20f) * _scale;
            float targetX = mouse.X + (mouse.X + gap + 36f * _scale > bounds.Right ? -gap : gap);
            float targetY = mouse.Y + (mouse.Y + 54f * _scale > bounds.Bottom ? -30f : 14f) * _scale;
            float dx = targetX - _catX;
            float dy = targetY - _catY;
            float dist = (float)Math.Sqrt(dx * dx + dy * dy);

            if (_state == CatState.Sleep && (mDist > 4f || dist > 16f))
            {
                TriggerState(CatState.Stretch, 0.9f);
            }

            if (_state != CatState.Dizzy && dist > 1.0f)
            {
                float rate = dist > 160f ? 15f : 11f;
                float f = 1f - (float)Math.Exp(-rate * dt);
                _catX += dx * f;
                _catY += dy * f;
                if (dist > 5f)
                {
                    float wantYaw = (float)Math.Atan2(dx, dy);
                    float diff = wantYaw - _yaw;
                    while (diff > Math.PI) diff -= (float)(2 * Math.PI);
                    while (diff < -Math.PI) diff += (float)(2 * Math.PI);
                    _yaw += diff * Math.Min(1f, dt * 14f);
                }
            }

            if (_heldButton != 0)
            {
                float hdx = mouse.X - _holdDownPoint.X;
                float hdy = mouse.Y - _holdDownPoint.Y;
                if (!_isDragging && (hdx * hdx + hdy * hdy) >= 36f)
                {
                    _isDragging = true;
                }
                if (_isDragging)
                {
                    // Always two-paw clutch once dragging, with lively leg boost kicking in around 180-200 px/s!
                    bool fastDrag = (mDist / dt) > 180f;
                    _state = CatState.BothPaws;
                    _gaitPhase += dt * (fastDrag ? 18f : 11f);
                    _stateTimer = 0f;
                    _stateDuration = 0.25f;
                    _idleSec = 0f;
                }
                else if (_state == CatState.LeftPaw || _state == CatState.RightPaw)
                {
                    // Hold the paw down until button release!
                    _stateTimer = Math.Min(_stateTimer, _stateDuration * 0.6f);
                    _idleSec = 0f;
                }
            }

            bool lively = _activeCoat.personality == "lively";
            bool available = _heldButton == 0 && !_isDragging && !_editing && _activeCoat.personality != "calm";
            bool edge = mouse.X <= bounds.Left + 8 || mouse.X >= bounds.Right - 9 ||
                        mouse.Y <= bounds.Top + 8 || mouse.Y >= bounds.Bottom - 9;
            if (!edge) _atEdge = false;
            if (mDist > 2 || _heldButton != 0) _didGroom = false;
            if (_automatic && IsReaction(_state) && (!available || mDist > 2)) _state = CatState.Idle;
            if (available && (_state == CatState.Sit || _state == CatState.Run || _state == CatState.Walk))
            {
                if (mDist > (lively ? 9f : 15f)) _fastUntil = _time + 0.45f;
                if (mDist <= 2f && dist < 22 && _time < _fastUntil) React(CatState.Brake, true);
                else if (edge && !_atEdge && dist < 6 && _idleSec > 0.15f)
                {
                    _atEdge = true;
                    React(CatState.Peek, true);
                }
                else if (!_didGroom && dist < 6 && _idleSec > (lively ? 1.6f : 3.2f))
                {
                    _didGroom = true;
                    React(_nextWash ? CatState.Wash : CatState.Lick, true);
                    _nextWash = !_nextWash;
                }
            }
            if (IsReaction(_state) && _state != CatState.Brake)
                _yaw += ((edge && mouse.X < _catX ? -0.4f : 0.4f) - _yaw) * Math.Min(1f, dt * 14f);
            if (_state == CatState.ScrollRoll)
            {
                _rollAngle += _rollVel * dt;
                _rollVel *= (float)Math.Exp(-4.2 * dt);
                if (_stateTimer >= _stateDuration && Math.Abs(_rollVel) < 1f) { _state = CatState.Sit; _rollAngle = 0f; }
            }
            else if (_state == CatState.LeftPaw || _state == CatState.RightPaw || _state == CatState.BothPaws ||
                     _state == CatState.Purr || _state == CatState.Dizzy || _state == CatState.Stretch || _state == CatState.Meow || IsReaction(_state))
            {
                if (_stateTimer >= _stateDuration) _state = CatState.Sit;
            }
            else if (_state != CatState.Sleep)
            {
                if (dist > 36f) { _state = CatState.Run; _gaitPhase += dt * 18f; }
                else if (dist > 5f) { _state = CatState.Walk; _gaitPhase += dt * 12f; }
                else
                {
                    _state = CatState.Sit;
                    if (_idleSec >= 8.0f) TriggerState(CatState.Sleep, 999f);
                }
            }

            RenderLayeredFrame();
        }

        private void RenderLayeredFrame()
        {
            int side = (int)Math.Ceiling(160 * _scale);
            if (_frameBmp == null || _frameSide != side)
            {
                if (_frameG != null) { _frameG.Dispose(); _frameG = null; }
                if (_frameBmp != null) { _frameBmp.Dispose(); _frameBmp = null; }
                _frameBmp = new Bitmap(side, side, PixelFormat.Format32bppPArgb);
                _frameG = Graphics.FromImage(_frameBmp);
                _frameSide = side;
            }
            _frameG.Clear(Color.Transparent);
            CatPainter.DrawCat(_frameG, side * 0.5f, side * 0.54f, _scale, _activeCoat, _state, _time, _yaw, _gaitPhase, _rollAngle, _showDot && !_editing,
                IsReaction(_state) ? Math.Min(1f, _stateTimer / _stateDuration) : 0f);

            IntPtr screenDc = GetDC(IntPtr.Zero);
            IntPtr memDc = CreateCompatibleDC(screenDc);
            IntPtr hBmp = _frameBmp.GetHbitmap(Color.FromArgb(0));
            IntPtr oldBmp = SelectObject(memDc, hBmp);
            try
            {
                var topPos = new POINT { X = (int)Math.Round(_catX - side * 0.5f), Y = (int)Math.Round(_catY - side * 0.54f) };
                var size = new SIZE { cx = side, cy = side };
                var srcPos = new POINT { X = 0, Y = 0 };
                var blend = new BLENDFUNCTION { BlendOp = 0, BlendFlags = 0, SourceConstantAlpha = (byte)(_editing ? 82 : 255), AlphaFormat = 1 };
                UpdateLayeredWindow(Handle, screenDc, ref topPos, ref size, memDc, ref srcPos, 0, ref blend, 2);
            }
            finally
            {
                SelectObject(memDc, oldBmp);
                DeleteObject(hBmp);
                DeleteDC(memDc);
                ReleaseDC(IntPtr.Zero, screenDc);
            }
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            _timer.Stop();
            if (_mouseHook != IntPtr.Zero) UnhookWindowsHookEx(_mouseHook);
            if (_frameG != null) { _frameG.Dispose(); _frameG = null; }
            if (_frameBmp != null) { _frameBmp.Dispose(); _frameBmp = null; }
            _tray.Visible = false;
            base.OnFormClosed(e);
        }
    }

    internal static class Program
    {
        [STAThread]
        private static void Main(string[] args)
        {
            for (int i = 0; i < args.Length - 2; i++)
            {
                if (args[i] == "--preview-custom")
                {
                    CatPainter.RenderCustomPreviewSheet(args[i + 1], args[i + 2]);
                    return;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new CatOverlayForm());
        }
    }
}
