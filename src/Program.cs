using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

namespace CodexHostArchiveAssistant
{
    public class Settings
    {
        public string CodexHostDir = @"D:\CodexHost";
        public string WorkspaceDir = @"D:\Codex工作区";
        public string GroupName = "导演工作室";
        public string ReviewTime = "23:30";
        public string Reviewer = "@codex-3";
        public string PresetName = "影视创作";
        public string ImagesFolder = "图片";
        public string VideosFolder = "视频";
        public string AudioFolder = "音频";
        public string DocumentsFolder = "文档";
        public string OtherFolder = "其他";
        public string ChatsFolder = "聊天记录";
        public string ReviewFolder = "沉淀";
        public string StoryboardFolder = "分镜";
        public string ScriptFolder = "剧本";
        public string ExtraFolders = "";
        public bool EnableStoryboard = true;
        public bool EnableScript = true;

        public static string CleanFolder(string name)
        {
            if (name == null) return "";
            string s = name.Trim();
            foreach (char c in Path.GetInvalidFileNameChars()) s = s.Replace(c, '_');
            s = s.Replace("\\", "_").Replace("/", "_").Trim();
            if (s == "." || s == "..") return "";
            return s;
        }

        public List<string> GetExtraFolderList()
        {
            List<string> list = new List<string>();
            if (string.IsNullOrEmpty(ExtraFolders)) return list;
            string[] parts = ExtraFolders.Split(new char[] { ',', '，', ';', '；', '、', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (string p in parts)
            {
                string c = CleanFolder(p);
                if (c.Length > 0 && !list.Contains(c)) list.Add(c);
            }
            return list;
        }

        public List<string> GetAllFolders()
        {
            List<string> list = new List<string>();
            Action<string> add = delegate(string n)
            {
                string c = CleanFolder(n);
                if (c.Length > 0 && !list.Contains(c)) list.Add(c);
            };
            add(ImagesFolder.Length > 0 ? ImagesFolder : "图片");
            if (EnableStoryboard) add(StoryboardFolder.Length > 0 ? StoryboardFolder : "分镜");
            if (EnableScript) add(ScriptFolder.Length > 0 ? ScriptFolder : "剧本");
            add(ChatsFolder.Length > 0 ? ChatsFolder : "聊天记录");
            add(VideosFolder.Length > 0 ? VideosFolder : "视频");
            add(AudioFolder.Length > 0 ? AudioFolder : "音频");
            add(DocumentsFolder.Length > 0 ? DocumentsFolder : "文档");
            add(OtherFolder.Length > 0 ? OtherFolder : "其他");
            add(ReviewFolder.Length > 0 ? ReviewFolder : "沉淀");
            foreach (string e in GetExtraFolderList()) add(e);
            return list;
        }
    }

    public class Preset
    {
        public string Name;
        public string Images;
        public string Videos;
        public string Audio;
        public string Documents;
        public string Other;
        public string Chats;
        public string Review;
        public string Storyboard;
        public string Script;
        public string Extra;
        public bool EnableStoryboard;
        public bool EnableScript;
    }

    public static class Presets
    {
        public static readonly List<Preset> All = Build();
        private static List<Preset> Build()
        {
            List<Preset> l = new List<Preset>();
            l.Add(new Preset { Name = "影视创作", Images = "图片", Videos = "视频", Audio = "音频", Documents = "文档", Other = "其他", Chats = "聊天记录", Review = "沉淀", Storyboard = "分镜", Script = "剧本", Extra = "", EnableStoryboard = true, EnableScript = true });
            l.Add(new Preset { Name = "通用办公", Images = "图片", Videos = "视频", Audio = "录音", Documents = "文档", Other = "附件", Chats = "群聊记录", Review = "每日复盘", Storyboard = "", Script = "", Extra = "表格,PDF,项目资料", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "教育教研", Images = "图片素材", Videos = "课程视频", Audio = "音频", Documents = "课件文档", Other = "其他", Chats = "群聊记录", Review = "教研沉淀", Storyboard = "", Script = "", Extra = "教案,课件,试题,学情分析", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "设计创意", Images = "成品图", Videos = "视频", Audio = "音频", Documents = "需求文档", Other = "其他", Chats = "群聊记录", Review = "复盘沉淀", Storyboard = "", Script = "", Extra = "参考图,源文件,文案", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "电商运营", Images = "商品图", Videos = "短视频", Audio = "音频", Documents = "运营文档", Other = "其他", Chats = "群聊记录", Review = "每日复盘", Storyboard = "", Script = "", Extra = "详情页,文案,数据报表", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "自媒体内容", Images = "封面配图", Videos = "视频素材", Audio = "音频", Documents = "脚本文案", Other = "其他", Chats = "选题记录", Review = "复盘沉淀", Storyboard = "", Script = "", Extra = "标题库,发布清单,数据截图", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "学习研究", Images = "图表", Videos = "课程视频", Audio = "录音", Documents = "资料文献", Other = "其他", Chats = "讨论记录", Review = "学习沉淀", Storyboard = "", Script = "", Extra = "笔记,作业,题库", EnableStoryboard = false, EnableScript = false });
            l.Add(new Preset { Name = "自由自定义", Images = "图片", Videos = "视频", Audio = "音频", Documents = "文档", Other = "其他", Chats = "聊天记录", Review = "沉淀", Storyboard = "分镜", Script = "剧本", Extra = "", EnableStoryboard = false, EnableScript = false });
            return l;
        }
        public static Preset Find(string name)
        {
            foreach (Preset p in All) if (p.Name == name) return p;
            return null;
        }
        public static void Apply(Preset p, Settings s)
        {
            if (p == null) return;
            s.PresetName = p.Name;
            s.ImagesFolder = p.Images;
            s.VideosFolder = p.Videos;
            s.AudioFolder = p.Audio;
            s.DocumentsFolder = p.Documents;
            s.OtherFolder = p.Other;
            s.ChatsFolder = p.Chats;
            s.ReviewFolder = p.Review;
            s.StoryboardFolder = p.Storyboard;
            s.ScriptFolder = p.Script;
            s.ExtraFolders = p.Extra;
            s.EnableStoryboard = p.EnableStoryboard;
            s.EnableScript = p.EnableScript;
        }
    }

    public class CheckItem
    {
        public string Key;
        public string Status;
        public string Detail;
    }

    public class ProcessResult
    {
        public int ExitCode;
        public string StdOut;
        public string StdErr;
    }

    public static class ProcessRunner
    {
        public static ProcessResult Run(string fileName, string arguments, int timeoutMs)
        {
            ProcessResult result = new ProcessResult();
            StringBuilder stdout = new StringBuilder();
            StringBuilder stderr = new StringBuilder();
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(fileName, arguments);
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                psi.RedirectStandardInput = true;
                psi.StandardOutputEncoding = Encoding.UTF8;
                psi.StandardErrorEncoding = Encoding.UTF8;
                psi.WorkingDirectory = Path.GetDirectoryName(fileName);
                using (Process p = new Process())
                {
                    p.StartInfo = psi;
                    p.OutputDataReceived += delegate(object s, DataReceivedEventArgs e) { if (e.Data != null) stdout.AppendLine(e.Data); };
                    p.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e) { if (e.Data != null) stderr.AppendLine(e.Data); };
                    p.Start();
                    p.BeginOutputReadLine();
                    p.BeginErrorReadLine();
                    if (!p.WaitForExit(timeoutMs))
                    {
                        try { p.Kill(); } catch { }
                        result.ExitCode = -999;
                        result.StdErr = "timeout";
                        result.StdOut = stdout.ToString();
                        return result;
                    }
                    p.WaitForExit();
                    result.ExitCode = p.ExitCode;
                }
            }
            catch (Exception ex)
            {
                result.ExitCode = -1;
                result.StdErr = ex.Message;
            }
            result.StdOut = stdout.ToString();
            result.StdErr = stderr.ToString();
            return result;
        }

        public static string PowerShellPath()
        {
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
        }
    }

    public static class SettingsStore
    {
        private static string FilePath()
        {
            string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "CodexHost自动归档助手");
            return Path.Combine(dir, "settings.ini");
        }

        public static void Save(Settings s)
        {
            try
            {
                string path = FilePath();
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                StringBuilder sb = new StringBuilder();
                sb.AppendLine("CodexHostDir=" + s.CodexHostDir);
                sb.AppendLine("WorkspaceDir=" + s.WorkspaceDir);
                sb.AppendLine("GroupName=" + s.GroupName);
                sb.AppendLine("ReviewTime=" + s.ReviewTime);
                sb.AppendLine("Reviewer=" + s.Reviewer);
                sb.AppendLine("PresetName=" + s.PresetName);
                sb.AppendLine("ImagesFolder=" + s.ImagesFolder);
                sb.AppendLine("VideosFolder=" + s.VideosFolder);
                sb.AppendLine("AudioFolder=" + s.AudioFolder);
                sb.AppendLine("DocumentsFolder=" + s.DocumentsFolder);
                sb.AppendLine("OtherFolder=" + s.OtherFolder);
                sb.AppendLine("ChatsFolder=" + s.ChatsFolder);
                sb.AppendLine("ReviewFolder=" + s.ReviewFolder);
                sb.AppendLine("StoryboardFolder=" + s.StoryboardFolder);
                sb.AppendLine("ScriptFolder=" + s.ScriptFolder);
                sb.AppendLine("ExtraFolders=" + s.ExtraFolders);
                sb.AppendLine("EnableStoryboard=" + (s.EnableStoryboard ? "1" : "0"));
                sb.AppendLine("EnableScript=" + (s.EnableScript ? "1" : "0"));
                File.WriteAllText(path, sb.ToString(), new UTF8Encoding(false));
            }
            catch { }
        }

        public static Settings Load()
        {
            Settings s = new Settings();
            try
            {
                string path = FilePath();
                if (!File.Exists(path)) return s;
                string[] lines = File.ReadAllLines(path, Encoding.UTF8);
                Dictionary<string, string> d = new Dictionary<string, string>();
                foreach (string line in lines)
                {
                    int idx = line.IndexOf('=');
                    if (idx > 0) d[line.Substring(0, idx).Trim()] = line.Substring(idx + 1);
                }
                string v;
                if (d.TryGetValue("CodexHostDir", out v) && v.Length > 0) s.CodexHostDir = v;
                if (d.TryGetValue("WorkspaceDir", out v) && v.Length > 0) s.WorkspaceDir = v;
                if (d.TryGetValue("GroupName", out v) && v.Length > 0) s.GroupName = v;
                if (d.TryGetValue("ReviewTime", out v) && v.Length > 0) s.ReviewTime = v;
                if (d.TryGetValue("Reviewer", out v)) s.Reviewer = v;
                if (d.TryGetValue("PresetName", out v) && v.Length > 0) s.PresetName = v;
                if (d.TryGetValue("ImagesFolder", out v)) s.ImagesFolder = v;
                if (d.TryGetValue("VideosFolder", out v)) s.VideosFolder = v;
                if (d.TryGetValue("AudioFolder", out v)) s.AudioFolder = v;
                if (d.TryGetValue("DocumentsFolder", out v)) s.DocumentsFolder = v;
                if (d.TryGetValue("OtherFolder", out v)) s.OtherFolder = v;
                if (d.TryGetValue("ChatsFolder", out v)) s.ChatsFolder = v;
                if (d.TryGetValue("ReviewFolder", out v)) s.ReviewFolder = v;
                if (d.TryGetValue("StoryboardFolder", out v)) s.StoryboardFolder = v;
                if (d.TryGetValue("ScriptFolder", out v)) s.ScriptFolder = v;
                if (d.TryGetValue("ExtraFolders", out v)) s.ExtraFolders = v;
                if (d.TryGetValue("EnableStoryboard", out v)) s.EnableStoryboard = (v == "1");
                if (d.TryGetValue("EnableScript", out v)) s.EnableScript = (v == "1");
            }
            catch { }
            return s;
        }
    }

    public class Engine
    {
        private static readonly Dictionary<string, string> PayloadMap = new Dictionary<string, string>
        {
            {"CodexHostArchive.syncGroupImages", "sync-group-images.ps1"},
            {"CodexHostArchive.syncVideos", "sync-videos.ps1"},
            {"CodexHostArchive.exportGroupChat", "export-group-chat.ps1"},
            {"CodexHostArchive.syncStoryboard", "sync-storyboard.ps1"},
            {"CodexHostArchive.syncScript", "sync-script.ps1"},
            {"CodexHostArchive.dailyReview", "daily-review.ps1"},
            {"CodexHostArchive.wakeReview", "wake-review.ps1"},
            {"CodexHostArchive.checkAutoShutdown", "check-auto-shutdown.ps1"},
            {"CodexHostArchive.watcher", "image-sync-watcher.ps1"},
            {"CodexHostArchive.supervisor", "watcher-supervisor.ps1"},
            {"CodexHostArchive.startClean", "start-codexhost-clean.ps1"},
            {"CodexHostArchive.restartOnce", "restart-codexhost-once.ps1"},
            {"CodexHostArchive.deployApply", "deploy-apply.ps1"},
            {"CodexHostArchive.detect", "detect.ps1"}
        };

        public Settings Settings;

        public Engine(Settings s) { Settings = s; }

        private static string GetResourceText(string name)
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream st = asm.GetManifestResourceStream(name))
            {
                if (st == null) throw new Exception("内置资源缺失: " + name);
                using (StreamReader sr = new StreamReader(st, Encoding.UTF8, true))
                {
                    return sr.ReadToEnd();
                }
            }
        }

        private string ApplyReplacements(string raw)
        {
            string text = raw;
            string ch = Settings.CodexHostDir.TrimEnd('\\');
            string ws = Settings.WorkspaceDir.TrimEnd('\\');
            string profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile).TrimEnd('\\');
            text = text.Replace(@"D:\CodexHost", ch);
            text = text.Replace(@"D:\Codex工作区", ws);
            text = text.Replace(@"C:\Users\Administrator", profile);
            text = text.Replace("导演工作室", Settings.GroupName);
            text = text.Replace("23:30", Settings.ReviewTime);
            string[] parts = Settings.ReviewTime.Split(':');
            int hh = 23, mm = 30;
            if (parts.Length == 2)
            {
                int.TryParse(parts[0], out hh);
                int.TryParse(parts[1], out mm);
            }
            text = text.Replace("23 * 60 + 30", hh.ToString() + " * 60 + " + mm.ToString());
            text = text.Replace("AddHours(23).AddMinutes(30)", "AddHours(" + hh.ToString() + ").AddMinutes(" + mm.ToString() + ")");
            return text;
        }

        private static void WriteUtf8Bom(string path, string content)
        {
            File.WriteAllText(path, content, new UTF8Encoding(true));
        }

        private static void WriteUtf8NoBom(string path, string content)
        {
            File.WriteAllText(path, content, new UTF8Encoding(false));
        }

        private static string J(string s)
        {
            if (s == null) s = "";
            StringBuilder sb = new StringBuilder();
            sb.Append("\"");
            foreach (char c in s)
            {
                if (c == '\\') sb.Append("\\\\");
                else if (c == '"') sb.Append("\\\"");
                else if (c == '\r') sb.Append("\\r");
                else if (c == '\n') sb.Append("\\n");
                else if (c == '\t') sb.Append("\\t");
                else sb.Append(c);
            }
            sb.Append("\"");
            return sb.ToString();
        }

        private static string JArray(List<string> items)
        {
            List<string> q = new List<string>();
            foreach (string it in items) q.Add(J(it));
            return "[" + string.Join(", ", q.ToArray()) + "]";
        }

        public string BuildConfigJson(Settings s)
        {
            List<string> all = s.GetAllFolders();
            StringBuilder sb = new StringBuilder();
            sb.AppendLine("{");
            sb.AppendLine("  \"preset\": " + J(s.PresetName) + ",");
            sb.AppendLine("  \"workspace\": " + J(s.WorkspaceDir.TrimEnd('\\')) + ",");
            sb.AppendLine("  \"group\": " + J(s.GroupName) + ",");
            sb.AppendLine("  \"reviewTime\": " + J(s.ReviewTime) + ",");
            sb.AppendLine("  \"reviewer\": " + J(s.Reviewer) + ",");
            sb.AppendLine("  \"images\": " + J(s.ImagesFolder) + ",");
            sb.AppendLine("  \"videos\": " + J(s.VideosFolder) + ",");
            sb.AppendLine("  \"audio\": " + J(s.AudioFolder) + ",");
            sb.AppendLine("  \"documents\": " + J(s.DocumentsFolder) + ",");
            sb.AppendLine("  \"other\": " + J(s.OtherFolder) + ",");
            sb.AppendLine("  \"chats\": " + J(s.ChatsFolder) + ",");
            sb.AppendLine("  \"review\": " + J(s.ReviewFolder) + ",");
            sb.AppendLine("  \"storyboard\": " + J(s.StoryboardFolder.Length > 0 ? s.StoryboardFolder : "分镜") + ",");
            sb.AppendLine("  \"script\": " + J(s.ScriptFolder.Length > 0 ? s.ScriptFolder : "剧本") + ",");
            sb.AppendLine("  \"extraFolders\": " + JArray(s.GetExtraFolderList()) + ",");
            sb.AppendLine("  \"allFolders\": " + JArray(all) + ",");
            sb.AppendLine("  \"enableStoryboard\": " + (s.EnableStoryboard ? "true" : "false") + ",");
            sb.AppendLine("  \"enableScript\": " + (s.EnableScript ? "true" : "false"));
            sb.AppendLine("}");
            return sb.ToString();
        }

        private string BuildFolderTree(Settings s)
        {
            List<string> folders = s.GetAllFolders();
            StringBuilder sb = new StringBuilder();
            sb.AppendLine(s.WorkspaceDir.TrimEnd('\\') + "\\");
            sb.AppendLine("└─ 2026年12月22日\\        ← 当天的日期大文件夹");
            for (int i = 0; i < folders.Count; i++)
            {
                string branch = (i == folders.Count - 1) ? "   └─ " : "   ├─ ";
                sb.AppendLine(branch + folders[i] + "\\");
            }
            return sb.ToString().TrimEnd();
        }

        private string BuildAgentsContent(Settings s)
        {
            string tpl = GetResourceText("CodexHostArchive.agentsTemplate");
            List<string> folders = s.GetAllFolders();
            string folderList = string.Join("、", folders.ToArray());
            StringBuilder tree = new StringBuilder();
            tree.AppendLine(s.WorkspaceDir.TrimEnd('\\') + "\\");
            tree.AppendLine("└─ 2026年12月22日\\        ← 当天日期大文件夹（每天自动新建）");
            for (int i = 0; i < folders.Count; i++)
            {
                string branch = (i == folders.Count - 1) ? "   └─ " : "   ├─ ";
                tree.AppendLine(branch + folders[i] + "\\");
            }
            string special;
            string filmSection;
            if (s.EnableStoryboard || s.EnableScript)
            {
                special = "4. 定稿归档（影视创作工作流）：\n" +
                    "   - 分镜：用户在群里说「本段分镜确认」或明确说「确认 / ok / 没问题」确认通过后，后台脚本会把确认前最近一条分镜正文写入 `日期\\" + s.StoryboardFolder + "\\分镜定稿.md`，按镜头范围分小节；草稿、讨论、未确认版本不存档。\n" +
                    "   - 剧本：用户说「本段剧本确认」（或明确说「确认 / ok / 没问题」）后，后台脚本把最近一条编剧正文写入 `日期\\" + s.ScriptFolder + "\\剧本定稿.md`，按场次分小节；草稿不存档。";
                filmSection = "\n## 影视创作定稿口令（自动归档）\n" +
                    "- 分镜：只认用户确认口令；同一天的分镜都写进同一个 `分镜定稿.md`，按镜头范围分小节；修订后再次确认会更新对应小节并追加修订记录。\n" +
                    "- 剧本：只认用户确认口令；同一天/同场次写进同一个 `剧本定稿.md`，按场次分小节；修订同样更新对应小节。\n" +
                    "- 分镜/剧本的自动归档由后台脚本完成，其他 AI 不要重复生成定稿文件。\n";
            }
            else
            {
                special = "4. 专项文件夹说明：上述分类文件夹已由软件自动创建；AI 的专项产出（如 " + folderList + " 中的专项资料）直接存进对应文件夹，不另外新建重复目录，也不要改变分类命名。";
                filmSection = "";
            }
            string reviewer = string.IsNullOrEmpty(s.Reviewer) ? "（未配置，自动复盘已关闭，仅保留归档）" : s.Reviewer;
            string content = tpl;
            content = content.Replace("{{PRESET}}", s.PresetName);
            content = content.Replace("{{TREE}}", tree.ToString().TrimEnd());
            content = content.Replace("{{IMAGES}}", s.ImagesFolder);
            content = content.Replace("{{VIDEOS}}", s.VideosFolder);
            content = content.Replace("{{CHATS}}", s.ChatsFolder);
            content = content.Replace("{{REVIEW}}", s.ReviewFolder);
            content = content.Replace("{{FOLDERS}}", folderList);
            content = content.Replace("{{SPECIAL_RULES}}", special);
            content = content.Replace("{{FILM_SECTION}}", filmSection);
            content = content.Replace("{{REVIEWER}}", reviewer);
            content = content.Replace("{{REVIEWTIME}}", s.ReviewTime);
            return ApplyReplacements(content);
        }

        public string DetectRoomId()
        {
            try
            {
                string exe = Path.Combine(Settings.CodexHostDir, @"bin\codexhost.exe");
                if (!File.Exists(exe)) return "";
                ProcessResult pr = ProcessRunner.Run(exe, "group list --format json", 15000);
                if (pr.ExitCode != 0) return "";
                MatchCollection matches = Regex.Matches(pr.StdOut, "\"roomId\"\\s*:\\s*\"([^\"]+)\"[\\s\\S]{0,400}?\"title\"\\s*:\\s*\"([^\"]*)\"");
                string first = "";
                foreach (Match m in matches)
                {
                    string rid = m.Groups[1].Value;
                    string title = m.Groups[2].Value;
                    if (first == "") first = rid;
                    if (title == Settings.GroupName) return rid;
                }
                return first;
            }
            catch { return ""; }
        }

        public List<CheckItem> Detect()
        {
            List<CheckItem> list = new List<CheckItem>();
            string temp = Path.Combine(Path.GetTempPath(), "codexhost_archive_detect_" + Process.GetCurrentProcess().Id + ".ps1");
            try
            {
                WriteUtf8Bom(temp, ApplyReplacements(GetResourceText("CodexHostArchive.detect")));
                string args = string.Format("-NoProfile -ExecutionPolicy Bypass -File \"{0}\" -CodexHostDir \"{1}\" -WorkspaceDir \"{2}\" -GroupName \"{3}\" -ReviewTime \"{4}\"",
                    temp, Settings.CodexHostDir, Settings.WorkspaceDir, Settings.GroupName, Settings.ReviewTime);
                ProcessResult pr = ProcessRunner.Run(ProcessRunner.PowerShellPath(), args, 30000);
                foreach (string line in (pr.StdOut ?? "").Split(new string[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries))
                {
                    string[] parts = line.Split(new char[] { '|' }, 3);
                    if (parts.Length == 3 && parts[0] != "END")
                    {
                        CheckItem it = new CheckItem();
                        it.Key = parts[0].Trim();
                        it.Status = parts[1].Trim();
                        it.Detail = parts[2].Trim();
                        list.Add(it);
                    }
                }
                if (list.Count == 0 && !string.IsNullOrEmpty(pr.StdErr))
                {
                    CheckItem it = new CheckItem();
                    it.Key = "detect";
                    it.Status = "err";
                    it.Detail = "检测脚本执行失败: " + pr.StdErr.Trim();
                    list.Add(it);
                }
            }
            catch (Exception ex)
            {
                CheckItem it = new CheckItem();
                it.Key = "detect";
                it.Status = "err";
                it.Detail = "检测异常: " + ex.Message;
                list.Add(it);
            }
            finally
            {
                try { if (File.Exists(temp)) File.Delete(temp); } catch { }
            }
            return list;
        }

        public bool Deploy(Action<string> log)
        {
            string chExe = Path.Combine(Settings.CodexHostDir, @"bin\codexhost.exe");
            log("=== 开始一键部署 / 修复 ===");
            if (!File.Exists(chExe))
            {
                log("❌ 未找到 CodexHost：" + chExe + "，请先确认 CodexHost 目录。");
                return false;
            }
            string toolsDir = Path.Combine(Settings.CodexHostDir, "tools");
            try
            {
                Directory.CreateDirectory(toolsDir);
                Directory.CreateDirectory(Settings.WorkspaceDir);
            }
            catch (Exception ex)
            {
                log("❌ 创建目录失败：" + ex.Message);
                return false;
            }

            try
            {
                string configPath = Path.Combine(toolsDir, "archive-config.json");
                WriteUtf8NoBom(configPath, BuildConfigJson(Settings));
                log("✔ 写入归档配置 archive-config.json（行业模板：" + Settings.PresetName + "）");
            }
            catch (Exception ex)
            {
                log("❌ 写入归档配置失败：" + ex.Message);
                return false;
            }

            foreach (KeyValuePair<string, string> kv in PayloadMap)
            {
                try
                {
                    string content = ApplyReplacements(GetResourceText(kv.Key));
                    WriteUtf8Bom(Path.Combine(toolsDir, kv.Value), content);
                    log("✔ 写入脚本 " + kv.Value);
                }
                catch (Exception ex)
                {
                    log("❌ 写入 " + kv.Value + " 失败：" + ex.Message);
                    return false;
                }
            }

            try
            {
                string agentsPath = Path.Combine(Settings.WorkspaceDir, "AGENTS.md");
                if (!File.Exists(agentsPath))
                {
                    WriteUtf8NoBom(agentsPath, BuildAgentsContent(Settings));
                    log("✔ 已按行业模板生成工作区规则 AGENTS.md");
                }
                else
                {
                    string existingAgents = "";
                    try { existingAgents = File.ReadAllText(agentsPath, Encoding.UTF8); } catch { }
                    if (existingAgents.IndexOf("本文件由「CodexHost自动归档助手」按行业模板", StringComparison.Ordinal) >= 0)
                    {
                        WriteUtf8NoBom(agentsPath, BuildAgentsContent(Settings));
                        log("✔ 已按新行业模板更新软件生成的 AGENTS.md");
                    }
                    else log("ℹ 已存在自定义 AGENTS.md，保留原文件（不覆盖你现有的规则）");
                }

                string expPath = Path.Combine(Settings.WorkspaceDir, "经验库.md");
                if (!File.Exists(expPath))
                {
                    WriteUtf8NoBom(expPath, ApplyReplacements(GetResourceText("CodexHostArchive.expTemplate")));
                    log("✔ 已创建经验库骨架 经验库.md");
                }
                else log("ℹ 已存在 经验库.md，保留原文件");
            }
            catch (Exception ex) { log("⚠ 初始化工作区规则文件失败：" + ex.Message); }

            string deployScript = Path.Combine(toolsDir, "deploy-apply.ps1");
            string configFile = Path.Combine(toolsDir, "archive-config.json");
            string args = string.Format("-NoProfile -ExecutionPolicy Bypass -File \"{0}\" -CodexHostDir \"{1}\" -WorkspaceDir \"{2}\" -GroupName \"{3}\" -ReviewTime \"{4}\" -ConfigFile \"{5}\" -AppExe \"{6}\"",
                deployScript, Settings.CodexHostDir, Settings.WorkspaceDir, Settings.GroupName, Settings.ReviewTime, configFile, Application.ExecutablePath);
            log("行业模板：" + Settings.PresetName + "　分类目录：" + string.Join("、", Settings.GetAllFolders().ToArray()));
            log("正在执行系统配置（计划任务 / 休眠 / 自动登录 / 快捷方式 / 守护重启）...");
            ProcessResult pr = ProcessRunner.Run(ProcessRunner.PowerShellPath(), args, 120000);
            if (!string.IsNullOrEmpty(pr.StdOut))
            {
                foreach (string line in pr.StdOut.Split(new string[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries))
                {
                    string l = line.Trim();
                    int prefixEnd = l.IndexOf("] ");
                    if (l.StartsWith("[20") && prefixEnd > 0) l = l.Substring(prefixEnd + 2);
                    if (l.StartsWith("OK|")) log("✔ " + l.Substring(3));
                    else if (l.StartsWith("WARN|")) log("⚠ " + l.Substring(5));
                    else if (l.StartsWith("ERR|")) log("❌ " + l.Substring(4));
                    else if (l.Contains("START deploy") || l.Contains("DONE deploy")) log("ℹ " + l);
                    else if (l.Length > 0) log("  " + l);
                }
            }
            if (!string.IsNullOrEmpty(pr.StdErr)) log("stderr: " + pr.StdErr.Trim());
            if (pr.ExitCode != 0)
            {
                log("❌ 部署脚本退出码 " + pr.ExitCode + "，请查看上方日志。");
                return false;
            }
            log("✅ 一键部署完成。建议关闭杀毒/安全软件误拦截并重启一次验证全链路。");
            return true;
        }

        public void ConfirmBios()
        {
            string toolsDir = Path.Combine(Settings.CodexHostDir, "tools");
            try
            {
                Directory.CreateDirectory(toolsDir);
                WriteUtf8NoBom(Path.Combine(toolsDir, "bios-rtc-confirmed.txt"),
                    "confirmedAt=" + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "\r\nreviewTime=" + Settings.ReviewTime + "\r\n");
            }
            catch { }
        }

        public string GetBoardInfo()
        {
            try
            {
                using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"HARDWARE\DESCRIPTION\System\BIOS"))
                {
                    if (k != null)
                    {
                        string vendor = Convert.ToString(k.GetValue("BaseBoardManufacturer"));
                        string product = Convert.ToString(k.GetValue("BaseBoardProduct"));
                        string biosVendor = Convert.ToString(k.GetValue("BIOSVendor"));
                        return (vendor + " " + product + " / BIOS: " + biosVendor).Trim();
                    }
                }
            }
            catch { }
            return "未知主板";
        }
    }

    public class MainForm : Form
    {
        private TextBox txtCodexHost;
        private TextBox txtWorkspace;
        private TextBox txtGroup;
        private DateTimePicker dtReview;
        private ComboBox cboPreset;
        private TextBox txtReviewer;
        private CheckBox chkWorkflow;
        private TextBox txtImages;
        private TextBox txtVideos;
        private TextBox txtAudio;
        private TextBox txtDocs;
        private TextBox txtOther;
        private TextBox txtChats;
        private TextBox txtReview;
        private TextBox txtStoryboard;
        private TextBox txtScript;
        private TextBox txtExtra;
        private Button btnDeploy;
        private Button btnDetect;
        private Button btnBios;
        private Button btnOpen;
        private ListView listStatus;
        private TextBox txtLog;
        private Label lblFooter;
        private Engine engine;
        private bool loadingSettings = false;

        public MainForm()
        {
            Text = "CodexHost 自动归档助手 v2.0（多行业模板）";
            Font = new Font("Microsoft YaHei UI", 9F);
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(1000, 850);
            MinimumSize = new Size(980, 820);
            BackColor = Color.FromArgb(245, 247, 250);
            Icon = null;

            Panel header = new Panel();
            header.Dock = DockStyle.Top;
            header.Height = 72;
            header.BackColor = Color.FromArgb(24, 43, 74);
            Label lblTitle = new Label();
            lblTitle.Text = "CodexHost 自动归档助手";
            lblTitle.ForeColor = Color.White;
            lblTitle.Font = new Font("Microsoft YaHei UI", 17F, FontStyle.Bold);
            lblTitle.AutoSize = true;
            lblTitle.Location = new Point(22, 12);
            header.Controls.Add(lblTitle);
            Label lblSub = new Label();
            lblSub.Text = "多行业目录模板 · 图片/视频哈希去重归档 · 聊天记录增量存档 · 一键自动建目录 · 每日复盘 · 守护保活 · 开机清锁 · 定时开机/休眠";
            lblSub.ForeColor = Color.FromArgb(190, 205, 225);
            lblSub.Font = new Font("Microsoft YaHei UI", 8.5F);
            lblSub.AutoSize = true;
            lblSub.Location = new Point(24, 43);
            header.Controls.Add(lblSub);
            Label lblCredit = new Label();
            lblCredit.Text = "抖音：作者灵感大王AiGC";
            lblCredit.ForeColor = Color.FromArgb(255, 208, 112);
            lblCredit.Font = new Font("Microsoft YaHei UI", 9.5F, FontStyle.Bold);
            lblCredit.AutoSize = true;
            lblCredit.Location = new Point(796, 15);
            header.Controls.Add(lblCredit);
            Controls.Add(header);

            GroupBox grp = new GroupBox();
            grp.Text = "部署设置";
            grp.Location = new Point(14, 82);
            grp.Size = new Size(972, 150);
            grp.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            Controls.Add(grp);

            Label l1 = new Label(); l1.Text = "CodexHost 目录："; l1.AutoSize = true; l1.Location = new Point(16, 29); grp.Controls.Add(l1);
            txtCodexHost = new TextBox(); txtCodexHost.Location = new Point(130, 25); txtCodexHost.Size = new Size(270, 25); grp.Controls.Add(txtCodexHost);
            Label l2 = new Label(); l2.Text = "工作区目录："; l2.AutoSize = true; l2.Location = new Point(416, 29); grp.Controls.Add(l2);
            txtWorkspace = new TextBox(); txtWorkspace.Location = new Point(510, 25); txtWorkspace.Size = new Size(430, 25); grp.Controls.Add(txtWorkspace);

            Label l3 = new Label(); l3.Text = "群聊名称："; l3.AutoSize = true; l3.Location = new Point(16, 68); grp.Controls.Add(l3);
            txtGroup = new TextBox(); txtGroup.Location = new Point(130, 64); txtGroup.Size = new Size(180, 25); grp.Controls.Add(txtGroup);
            Label l4 = new Label(); l4.Text = "每日复盘点："; l4.AutoSize = true; l4.Location = new Point(326, 68); grp.Controls.Add(l4);
            dtReview = new DateTimePicker(); dtReview.Format = DateTimePickerFormat.Custom; dtReview.CustomFormat = "HH:mm"; dtReview.ShowUpDown = true; dtReview.Location = new Point(424, 64); dtReview.Size = new Size(78, 25);
            grp.Controls.Add(dtReview);
            Label l5 = new Label(); l5.Text = "复盘员句柄："; l5.AutoSize = true; l5.Location = new Point(518, 68); grp.Controls.Add(l5);
            txtReviewer = new TextBox(); txtReviewer.Location = new Point(616, 64); txtReviewer.Size = new Size(110, 25); txtReviewer.Text = "@codex-3"; grp.Controls.Add(txtReviewer);
            Label l5b = new Label(); l5b.Text = "（留空=不自动@复盘员）"; l5b.AutoSize = true; l5b.ForeColor = Color.DimGray; l5b.Location = new Point(734, 68); grp.Controls.Add(l5b);

            Label l6 = new Label(); l6.Text = "行业模板："; l6.AutoSize = true; l6.Location = new Point(16, 108); grp.Controls.Add(l6);
            cboPreset = new ComboBox(); cboPreset.DropDownStyle = ComboBoxStyle.DropDownList; cboPreset.Location = new Point(130, 104); cboPreset.Size = new Size(180, 25);
            foreach (Preset p in Presets.All) cboPreset.Items.Add(p.Name);
            cboPreset.SelectedIndexChanged += delegate { OnPresetChanged(); };
            grp.Controls.Add(cboPreset);
            Label l6b = new Label(); l6b.Text = "选模板会自动填好下面各行业的分类文件夹，也可以手动改"; l6b.AutoSize = true; l6b.ForeColor = Color.DimGray; l6b.Location = new Point(326, 108); grp.Controls.Add(l6b);
            chkWorkflow = new CheckBox(); chkWorkflow.Text = "启用分镜/剧本确认归档（影视类）"; chkWorkflow.AutoSize = true; chkWorkflow.Location = new Point(732, 107); grp.Controls.Add(chkWorkflow);

            GroupBox grpFolder = new GroupBox();
            grpFolder.Text = "每日分类子文件夹（一键自动创建在「工作区\\日期文件夹」里；可直接改）";
            grpFolder.Location = new Point(14, 240);
            grpFolder.Size = new Size(972, 128);
            grpFolder.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            Controls.Add(grpFolder);

            int[] xs = { 16, 150, 284, 418, 552, 686, 820 };
            string[] labels = { "图片类：", "视频类：", "音频：", "文档：", "其他：", "聊天记录：", "复盘沉淀：" };
            TextBox[] tbs = new TextBox[7];
            for (int i = 0; i < 7; i++)
            {
                Label lb = new Label(); lb.Text = labels[i]; lb.AutoSize = true; lb.Location = new Point(xs[i], 31); grpFolder.Controls.Add(lb);
                TextBox tb = new TextBox(); tb.Location = new Point(xs[i] + 58, 27); tb.Size = new Size(76, 25); grpFolder.Controls.Add(tb); tbs[i] = tb;
            }
            txtImages = tbs[0]; txtVideos = tbs[1]; txtAudio = tbs[2]; txtDocs = tbs[3]; txtOther = tbs[4]; txtChats = tbs[5]; txtReview = tbs[6];

            Label lStory = new Label(); lStory.Text = "分镜（定稿A）："; lStory.AutoSize = true; lStory.Location = new Point(16, 72); grpFolder.Controls.Add(lStory);
            txtStoryboard = new TextBox(); txtStoryboard.Location = new Point(116, 68); txtStoryboard.Size = new Size(120, 25); grpFolder.Controls.Add(txtStoryboard);
            Label lScript = new Label(); lScript.Text = "剧本（定稿B）："; lScript.AutoSize = true; lScript.Location = new Point(252, 72); grpFolder.Controls.Add(lScript);
            txtScript = new TextBox(); txtScript.Location = new Point(352, 68); txtScript.Size = new Size(120, 25); grpFolder.Controls.Add(txtScript);
            Label lExtra = new Label(); lExtra.Text = "额外子文件夹："; lExtra.AutoSize = true; lExtra.Location = new Point(488, 72); grpFolder.Controls.Add(lExtra);
            txtExtra = new TextBox(); txtExtra.Location = new Point(592, 68); txtExtra.Size = new Size(350, 25); grpFolder.Controls.Add(txtExtra);
            Label lExtraHint = new Label(); lExtraHint.Text = "多个用逗号分隔，例如：表格,项目资料"; lExtraHint.AutoSize = true; lExtraHint.ForeColor = Color.DimGray; lExtraHint.Location = new Point(16, 102); grpFolder.Controls.Add(lExtraHint);

            btnDeploy = new Button();
            btnDeploy.Text = "🚀 一键部署 / 修复全部";
            btnDeploy.Location = new Point(14, 378);
            btnDeploy.Size = new Size(220, 40);
            btnDeploy.BackColor = Color.FromArgb(24, 110, 230);
            btnDeploy.ForeColor = Color.White;
            btnDeploy.FlatStyle = FlatStyle.Flat;
            btnDeploy.FlatAppearance.BorderSize = 0;
            btnDeploy.Font = new Font("Microsoft YaHei UI", 10F, FontStyle.Bold);
            btnDeploy.Click += delegate { OnDeployClick(); };
            Controls.Add(btnDeploy);

            btnDetect = new Button();
            btnDetect.Text = "🔍 自动检测";
            btnDetect.Location = new Point(244, 378);
            btnDetect.Size = new Size(130, 40);
            btnDetect.Click += delegate { RefreshDetection(true); };
            Controls.Add(btnDetect);

            btnBios = new Button();
            btnBios.Text = "🔌 BIOS 自动开机设置";
            btnBios.Location = new Point(384, 378);
            btnBios.Size = new Size(180, 40);
            btnBios.Click += delegate { ShowBiosDialog(); };
            Controls.Add(btnBios);

            btnOpen = new Button();
            btnOpen.Text = "📂 打开工作区";
            btnOpen.Location = new Point(574, 378);
            btnOpen.Size = new Size(130, 40);
            btnOpen.Click += delegate
            {
                try { Directory.CreateDirectory(txtWorkspace.Text.Trim()); Process.Start("explorer.exe", "\"" + txtWorkspace.Text.Trim() + "\""); } catch { }
            };
            Controls.Add(btnOpen);

            listStatus = new ListView();
            listStatus.View = View.Details;
            listStatus.FullRowSelect = true;
            listStatus.GridLines = false;
            listStatus.HideSelection = false;
            listStatus.Location = new Point(14, 428);
            listStatus.Size = new Size(972, 246);
            listStatus.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom;
            listStatus.Columns.Add("检测项", 190);
            listStatus.Columns.Add("状态", 90);
            listStatus.Columns.Add("说明", 660);
            Controls.Add(listStatus);

            Label lblLog = new Label();
            lblLog.Text = "运行日志";
            lblLog.AutoSize = true;
            lblLog.Location = new Point(14, 682);
            lblLog.Anchor = AnchorStyles.Bottom | AnchorStyles.Left;
            Controls.Add(lblLog);

            txtLog = new TextBox();
            txtLog.Multiline = true;
            txtLog.ReadOnly = true;
            txtLog.ScrollBars = ScrollBars.Vertical;
            txtLog.BackColor = Color.FromArgb(28, 32, 38);
            txtLog.ForeColor = Color.FromArgb(226, 232, 240);
            txtLog.Font = new Font("Consolas", 9F);
            txtLog.Location = new Point(14, 704);
            txtLog.Size = new Size(972, 112);
            txtLog.Anchor = AnchorStyles.Top | AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right;
            Controls.Add(txtLog);

            lblFooter = new Label();
            lblFooter.Text = "就绪";
            lblFooter.AutoSize = true;
            lblFooter.ForeColor = Color.DimGray;
            lblFooter.Location = new Point(14, 824);
            lblFooter.Anchor = AnchorStyles.Bottom | AnchorStyles.Left;
            Controls.Add(lblFooter);

            LoadSettingsToUi();
            Shown += delegate { RefreshDetection(false); };
        }

        private void OnPresetChanged()
        {
            if (loadingSettings) return;
            string name = cboPreset.SelectedItem as string;
            Preset p = Presets.Find(name);
            if (p == null) return;
            Settings cur = ReadSettings();
            Presets.Apply(p, cur);
            FillFolderFields(cur);
        }

        private void FillFolderFields(Settings s)
        {
            txtImages.Text = s.ImagesFolder;
            txtVideos.Text = s.VideosFolder;
            txtAudio.Text = s.AudioFolder;
            txtDocs.Text = s.DocumentsFolder;
            txtOther.Text = s.OtherFolder;
            txtChats.Text = s.ChatsFolder;
            txtReview.Text = s.ReviewFolder;
            txtStoryboard.Text = s.StoryboardFolder;
            txtScript.Text = s.ScriptFolder;
            txtExtra.Text = s.ExtraFolders;
            chkWorkflow.Checked = s.EnableStoryboard || s.EnableScript;
        }

        private void LoadSettingsToUi()
        {
            loadingSettings = true;
            Settings s = SettingsStore.Load();
            txtCodexHost.Text = s.CodexHostDir;
            txtWorkspace.Text = s.WorkspaceDir;
            txtGroup.Text = s.GroupName;
            string[] tp = s.ReviewTime.Split(':');
            int hh = 23, mm = 30;
            if (tp.Length == 2) { int.TryParse(tp[0], out hh); int.TryParse(tp[1], out mm); }
            try { dtReview.Value = DateTime.Today.AddHours(hh).AddMinutes(mm); } catch { dtReview.Value = DateTime.Today.AddHours(23).AddMinutes(30); }
            txtReviewer.Text = s.Reviewer;
            int idx = 0;
            for (int i = 0; i < cboPreset.Items.Count; i++) if ((string)cboPreset.Items[i] == s.PresetName) idx = i;
            cboPreset.SelectedIndex = idx;
            FillFolderFields(s);
            loadingSettings = false;
        }

        private Settings ReadSettings()
        {
            Settings s = new Settings();
            s.CodexHostDir = txtCodexHost.Text.Trim();
            if (s.CodexHostDir.Length == 0) s.CodexHostDir = @"D:\CodexHost";
            s.WorkspaceDir = txtWorkspace.Text.Trim();
            if (s.WorkspaceDir.Length == 0) s.WorkspaceDir = @"D:\Codex工作区";
            s.GroupName = txtGroup.Text.Trim();
            if (s.GroupName.Length == 0) s.GroupName = "导演工作室";
            s.ReviewTime = dtReview.Value.ToString("HH:mm");
            s.Reviewer = txtReviewer.Text.Trim();
            s.PresetName = (cboPreset.SelectedItem as string) ?? "自由自定义";
            s.ImagesFolder = Settings.CleanFolder(txtImages.Text); if (s.ImagesFolder.Length == 0) s.ImagesFolder = "图片";
            s.VideosFolder = Settings.CleanFolder(txtVideos.Text); if (s.VideosFolder.Length == 0) s.VideosFolder = "视频";
            s.AudioFolder = Settings.CleanFolder(txtAudio.Text); if (s.AudioFolder.Length == 0) s.AudioFolder = "音频";
            s.DocumentsFolder = Settings.CleanFolder(txtDocs.Text); if (s.DocumentsFolder.Length == 0) s.DocumentsFolder = "文档";
            s.OtherFolder = Settings.CleanFolder(txtOther.Text); if (s.OtherFolder.Length == 0) s.OtherFolder = "其他";
            s.ChatsFolder = Settings.CleanFolder(txtChats.Text); if (s.ChatsFolder.Length == 0) s.ChatsFolder = "聊天记录";
            s.ReviewFolder = Settings.CleanFolder(txtReview.Text); if (s.ReviewFolder.Length == 0) s.ReviewFolder = "沉淀";
            s.StoryboardFolder = Settings.CleanFolder(txtStoryboard.Text);
            s.ScriptFolder = Settings.CleanFolder(txtScript.Text);
            s.ExtraFolders = txtExtra.Text.Trim();
            bool wf = chkWorkflow.Checked;
            s.EnableStoryboard = wf;
            s.EnableScript = wf;
            if (wf)
            {
                if (s.StoryboardFolder.Length == 0) s.StoryboardFolder = "分镜";
                if (s.ScriptFolder.Length == 0) s.ScriptFolder = "剧本";
            }
            return s;
        }

        private void AppendLog(string msg)
        {
            if (txtLog.InvokeRequired)
            {
                txtLog.BeginInvoke(new Action<string>(AppendLog), msg);
                return;
            }
            txtLog.AppendText("[" + DateTime.Now.ToString("HH:mm:ss") + "] " + msg + Environment.NewLine);
            Application.DoEvents();
        }

        private void SetFooter(string msg)
        {
            if (lblFooter.InvokeRequired) { lblFooter.BeginInvoke(new Action<string>(SetFooter), msg); return; }
            lblFooter.Text = msg;
        }

        private static string KeyName(string key)
        {
            switch (key)
            {
                case "codexhost_installed": return "CodexHost 安装";
                case "codexhost_running": return "CodexHost 运行状态";
                case "workspace_dir": return "工作区目录";
                case "archive_folders": return "行业分类目录";
                case "watcher": return "后台归档 watcher";
                case "supervisor": return "守护监管保活";
                case "task_review": return "每日复盘任务";
                case "task_lock": return "开机清锁任务";
                case "hibernate": return "系统休眠";
                case "autologon": return "自动登录";
                case "startup_lnk": return "开机启动守护";
                case "desktop_once": return "一键重开快捷方式";
                case "room": return "群聊检测";
                case "bios_rtc": return "BIOS 定时开机";
                default: return key;
            }
        }

        private static string StatusText(string st)
        {
            if (st == "ok") return "✅ 正常";
            if (st == "warn") return "⚠️ 注意";
            return "❌ 缺失";
        }

        private void RefreshDetection(bool writeLog)
        {
            engine = new Engine(ReadSettings());
            Cursor = Cursors.WaitCursor;
            listStatus.Items.Clear();
            List<CheckItem> items = engine.Detect();
            int ok = 0, warn = 0, err = 0;
            foreach (CheckItem it in items)
            {
                ListViewItem li = new ListViewItem(KeyName(it.Key));
                li.SubItems.Add(StatusText(it.Status));
                li.SubItems.Add(it.Detail);
                if (it.Status == "ok") li.ForeColor = Color.FromArgb(22, 120, 60);
                else if (it.Status == "warn") li.ForeColor = Color.FromArgb(190, 100, 0);
                else li.ForeColor = Color.FromArgb(190, 30, 30);
                listStatus.Items.Add(li);
                if (it.Status == "ok") ok++;
                else if (it.Status == "warn") warn++;
                else err++;
            }
            Cursor = Cursors.Default;
            SetFooter(string.Format("检测完成：正常 {0} 项，注意 {1} 项，缺失 {2} 项", ok, warn, err));
            if (writeLog) AppendLog(string.Format("自动检测完成：正常 {0}，注意 {1}，缺失 {2}", ok, warn, err));
        }

        private void OnDeployClick()
        {
            Settings s = ReadSettings();
            SettingsStore.Save(s);
            txtCodexHost.Text = s.CodexHostDir; txtWorkspace.Text = s.WorkspaceDir; txtGroup.Text = s.GroupName;
            btnDeploy.Enabled = false; btnDetect.Enabled = false; btnBios.Enabled = false;
            Cursor = Cursors.WaitCursor;
            SetFooter("正在部署，请稍候...");
            bool ok = false;
            try
            {
                engine = new Engine(s);
                ok = engine.Deploy(AppendLog);
            }
            catch (Exception ex)
            {
                AppendLog("❌ 部署异常：" + ex.Message);
            }
            finally
            {
                Cursor = Cursors.Default;
                btnDeploy.Enabled = true; btnDetect.Enabled = true; btnBios.Enabled = true;
            }
            RefreshDetection(false);
            SetFooter(ok ? "一键部署完成，请查看上方检测结果" : "部署未完全成功，请查看日志");
            if (ok)
            {
                string msg = "一键部署完成！\n\n行业模板：" + s.PresetName + "\n每日分类文件夹：" + string.Join("、", s.GetAllFolders().ToArray()) +
                    "\n\n已配置：\n- 图片 / 视频哈希去重归档\n- 聊天记录增量存档\n- 每日分类目录一键自动创建\n- 每日复盘 + 自动休眠\n- watcher 守护保活\n- 开机自动清锁 + 一键重开快捷方式\n\nBIOS 定时开机需按「BIOS 自动开机设置」步骤人工确认一次（软件无法直接写入 BIOS）。";
                MessageBox.Show(this, msg, "部署完成", MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
            else
            {
                MessageBox.Show(this, "部署过程中有错误，请查看下方日志。", "提示", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        private void ShowBiosDialog()
        {
            Settings s = ReadSettings();
            Engine eng = new Engine(s);
            string board = eng.GetBoardInfo();
            Form f = new Form();
            f.Text = "BIOS 自动开机设置（主板 RTC 定时开机）";
            f.StartPosition = FormStartPosition.CenterParent;
            f.ClientSize = new Size(690, 500);
            f.Font = new Font("Microsoft YaHei UI", 9F);
            f.BackColor = Color.White;
            Label info = new Label();
            info.Location = new Point(16, 14);
            info.Size = new Size(655, 46);
            info.Text = "检测到主板：" + board + "\r\n说明：BIOS 的 RTC 定时开机无法从 Windows 内部读取或写入，需要进 BIOS 手动设置一次；其余（休眠、唤醒任务、自动登录）软件已自动检测/部署。";
            f.Controls.Add(info);
            TextBox tb = new TextBox();
            tb.Multiline = true; tb.ReadOnly = true; tb.ScrollBars = ScrollBars.Vertical;
            tb.BackColor = Color.FromArgb(246, 248, 251);
            tb.Location = new Point(16, 66); tb.Size = new Size(655, 345);
            tb.Font = new Font("Microsoft YaHei UI", 9.5F);
            tb.Text = "一、进 BIOS\r\n  开机时连续按 Del 或 F2（华硕主板按 F2 / Del）进入 BIOS，按 F7 切到高级模式。\r\n\r\n二、设置 RTC 定时开机\r\n  1. 进入：高级（Advanced） → 高级电源管理（APM）\r\n  2. 「由 RTC 唤醒 / Power On By RTC」设为：开启（Enabled）\r\n  3. 「实时钟唤醒日期（天）」设为：0（界面提示 0:每天）\r\n  4. 时间设为：" + s.ReviewTime + "（时=" + s.ReviewTime.Split(':')[0] + "，分=" + s.ReviewTime.Split(':')[1] + "，秒=0）\r\n  5. 「ErP 就绪 / ErP Support」保持：关闭（Disabled）\r\n  6. 按 F10 → 确认保存并重启\r\n\r\n三、软件侧已自动完成/检测\r\n  · 休眠已开启\r\n  · 计划任务「CodexHost每日沉淀」已开启 WakeToRun（每天 " + s.ReviewTime + "，可唤醒电脑）\r\n  · 开机自动登录已开启\r\n  · 系统启动任务「CodexHost开机清锁」会在登录前清理过期锁\r\n\r\n四、验证方式\r\n  正常点「关机」后，等到 " + s.ReviewTime + " 电脑应自动开机并复盘，完成后自动休眠。\r\n  第二天看工作区当天日期文件夹里的「" + s.ReviewFolder + "\\每日沉淀.md」是否生成。";
            f.Controls.Add(tb);
            Button btnOk = new Button();
            btnOk.Text = "我已在 BIOS 中设置完成（记录确认）";
            btnOk.Location = new Point(16, 428); btnOk.Size = new Size(270, 40);
            btnOk.BackColor = Color.FromArgb(24, 110, 230); btnOk.ForeColor = Color.White; btnOk.FlatStyle = FlatStyle.Flat; btnOk.FlatAppearance.BorderSize = 0;
            btnOk.Click += delegate
            {
                eng.ConfirmBios();
                f.DialogResult = DialogResult.OK;
                f.Close();
                AppendLog("✔ 已记录 BIOS 定时开机人工确认");
                RefreshDetection(false);
            };
            f.Controls.Add(btnOk);
            Button btnClose = new Button();
            btnClose.Text = "关闭";
            btnClose.Location = new Point(578, 428); btnClose.Size = new Size(92, 40);
            btnClose.Click += delegate { f.Close(); };
            f.Controls.Add(btnClose);
            f.ShowDialog(this);
        }
    }

    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            if (args.Length > 0 && (args[0] == "--check" || args[0] == "--deploy"))
            {
                Settings s = new Settings();
                string outPath = "";
                for (int i = 1; i < args.Length; i++)
                {
                    if (args[i] == "--codexhost" && i + 1 < args.Length) s.CodexHostDir = args[++i];
                    else if (args[i] == "--workspace" && i + 1 < args.Length) s.WorkspaceDir = args[++i];
                    else if (args[i] == "--group" && i + 1 < args.Length) s.GroupName = args[++i];
                    else if (args[i] == "--time" && i + 1 < args.Length) s.ReviewTime = args[++i];
                    else if (args[i] == "--reviewer" && i + 1 < args.Length) s.Reviewer = args[++i];
                    else if (args[i] == "--preset" && i + 1 < args.Length)
                    {
                        Preset p = Presets.Find(args[++i]);
                        if (p != null) Presets.Apply(p, s);
                    }
                    else if (args[i] == "--images" && i + 1 < args.Length) s.ImagesFolder = args[++i];
                    else if (args[i] == "--videos" && i + 1 < args.Length) s.VideosFolder = args[++i];
                    else if (args[i] == "--chats" && i + 1 < args.Length) s.ChatsFolder = args[++i];
                    else if (args[i] == "--review" && i + 1 < args.Length) s.ReviewFolder = args[++i];
                    else if (args[i] == "--extra" && i + 1 < args.Length) s.ExtraFolders = args[++i];
                    else if (args[i] == "--out" && i + 1 < args.Length) outPath = args[++i];
                }
                Engine eng = new Engine(s);
                StringBuilder sb = new StringBuilder();
                if (args[0] == "--check")
                {
                    foreach (CheckItem it in eng.Detect())
                    {
                        sb.AppendLine(it.Key + "|" + it.Status + "|" + it.Detail);
                    }
                }
                else
                {
                    bool ok = eng.Deploy(delegate(string msg) { sb.AppendLine(msg); });
                    sb.AppendLine("RESULT|" + (ok ? "OK" : "FAIL") + "|deploy");
                }
                if (!string.IsNullOrEmpty(outPath)) File.WriteAllText(outPath, sb.ToString(), new UTF8Encoding(false));
                return;
            }

            Application.Run(new MainForm());
        }
    }
}