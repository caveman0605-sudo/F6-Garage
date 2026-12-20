using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Net;
using System.Diagnostics;
using System.Reflection;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using System.Drawing;
using System.Threading.Tasks;

public class Setup {
    const string Bin="FullThrottle/Binaries/Win64/", UE=Bin+"ue4ss/", Scripts=UE+"Mods/FTGarage/Scripts/";
    const string Ini=UE+"UE4SS-settings.ini", Mods=UE+"Mods/mods.txt", App="F6Garage/";
    const string LoaderURL="https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v4.0.0/UE4SS_v4.0.0.zip";
    const string LoaderHash="251AD0D1381A241750E036F5918CBF2B5D7EC58EBC608CB2DD09D459D0C81E45";
    const string GameHash="367C988EEC8ECCD20FA7DA89FF661A9E43EA34F756C36121042CAEEC4371FBED";
    const string Proxy=Bin+"dwmapi.dll", Runtime=UE+"UE4SS.dll";
    const string Record=App+"setup.txt";
    static readonly string[] LoaderFiles={Proxy,Runtime,UE+"LICENSE",UE+"Mods/shared/UEHelpers/UEHelpers.lua",UE+"UE4SS_SDK_Backends/UE4SS.json"};
    static readonly string[] PlayerFiles={"Launcher.ps1","Common.ps1","Play.cmd","Restore.cmd","public.xml","README.md"};
    static readonly UTF8Encoding Utf=new UTF8Encoding(false,true);
    public class Payload {public string name,sha256;public long size;}
    public class Manifest {public string game,repo; public int version,schema; public Payload[] files;}
    string root, desktop, backup;
    Dictionary<string,string> changes=new Dictionary<string,string>();
    List<string> written=new List<string>();
    public Action<string> Status=delegate{};
    public Setup(string folder,string desktopFolder) {
        root=Path.GetFullPath(folder).TrimEnd('\\')+"\\";
        desktop=Path.Combine(desktopFolder,"F6 Garage.lnk");
        backup=Path.Combine(root,"F6Backups","Setup-"+DateTime.Now.ToString("yyyyMMdd-HHmmss-fff"));
    }
    static void Require(bool ok,string reason){if(!ok)throw new InvalidOperationException(reason);}
    static string Hash(Stream s){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(s)).Replace("-","");}
    static string HashFile(string s){using(var f=File.OpenRead(s))return Hash(f);}
    static string HashData(byte[] data){using(var s=new MemoryStream(data))return Hash(s);}
    static string ModPath(string name){
        if(name=="main.lua"||Regex.IsMatch(name,@"^bike(1_[1-6]|[23]_[1-4])\.png\z"))return Scripts+name;
        if(Regex.IsMatch(name,@"^FT(Models|Garage)_P\.(pak|ucas|utoc)\z"))return "FullThrottle/Content/Paks/"+name;
        throw new InvalidDataException("Unexpected release asset.");
    }
    string Local(string path){
        string p=Path.GetFullPath(Path.Combine(root,path));
        Require(p.StartsWith(root,StringComparison.OrdinalIgnoreCase),"File outside game folder.");
        for(string q=p;q!=null && q.Length>=root.Length;q=Path.GetDirectoryName(q))
            if(File.Exists(q)||Directory.Exists(q))Require((File.GetAttributes(q)&FileAttributes.ReparsePoint)==0,"Linked path, please check "+q);
        return p;
    }
    static byte[] Read(ZipArchive zip,string name){
        var e=zip.Entries.Single(a=>a.FullName.Replace('\\','/')==name);
        using(var s=e.Open())using(var m=new MemoryStream()){s.CopyTo(m);return m.ToArray();}
    }
    static byte[] Resource(string name){
        using(var s=Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
        using(var m=new MemoryStream()){s.CopyTo(m);return m.ToArray();}
    }
    static void Closed(){
        Require(!Process.GetProcessesByName("FullThrottle").Any()&&!Process.GetProcessesByName("FullThrottle-Win64-Shipping").Any(),"Close Full Throttle first, then try again.");
    }
    void Write(string path,byte[] bytes){
        string file=Local(path);
        if(bytes==null&&!File.Exists(file))return;
        if(bytes!=null&&File.Exists(file)&&HashFile(file)==HashData(bytes))return;
        Closed();
        string saved=null;
        if(File.Exists(file)){
            saved=Local(Path.Combine(backup,path));Directory.CreateDirectory(Path.GetDirectoryName(saved));File.Copy(file,saved);
        }
        changes.Add(file,saved);written.Add(file);
        if(bytes==null)File.Delete(file);
        else {
            Directory.CreateDirectory(Path.GetDirectoryName(file));File.WriteAllBytes(file,bytes);
            Require(HashFile(file)==HashData(bytes),"Verification failed for "+file);
        }
    }
    static string SetOption(string text,string name,string value){
        var pattern=new Regex(@"(?im)^[ \t]*"+Regex.Escape(name)+@"[ \t]*=[^\r\n]*");
        Require(pattern.IsMatch(text),"UE4SS setting missing: "+name);
        return pattern.Replace(text,name+" = "+value);
    }
    static string Enable(string text,bool enabled){
        var pattern=new Regex(@"(?im)^[ \t]*FTGarage[ \t]*:[^\r\n]*(?:\r?\n|$)");
        string rest=pattern.Replace(text,"");
        if(!enabled)return rest;
        return rest+(rest.Length>0&&!rest.EndsWith("\n")?"\r\n":"")+"FTGarage : 1\r\n";
    }
    string LinkTarget(){
        if(!File.Exists(desktop))return null;
        dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        return (string)shell.CreateShortcut(desktop).TargetPath;
    }
    void Shortcut(){
        string target=Local(App+"Play.cmd");
        if(File.Exists(desktop)){
            Require(String.Equals(target,LinkTarget(),StringComparison.OrdinalIgnoreCase),"An unrelated F6 Garage shortcut already exists. Rename it and retry.");
            return;
        }
        dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        dynamic link=shell.CreateShortcut(desktop);
        link.TargetPath=target;link.WorkingDirectory=root;link.IconLocation=Local("FullThrottle.exe")+",0";
        link.Description="Full Throttle with optional F6 Garage updates";link.Save();
    }
    public void Run(bool uninstall,bool shortcut){
        Closed();
        Require(File.Exists(Local("FullThrottle.exe"))&&Directory.Exists(Local(Bin)),"Choose the folder containing FullThrottle.exe.");
        try{
            if(uninstall)Remove();else Install(shortcut);
        }catch{
            written.Reverse();
            foreach(string f in written){
                if(changes[f]==null)File.Delete(f);else File.Copy(changes[f],f,true);
            }
            throw;
        }
    }
    void Install(bool shortcut){
        Status("Checking the game and signed bike packs...");
        Require(HashFile(Local("FullThrottle/Content/Paks/FullThrottle-Windows.utoc"))==GameHash,"Unsupported game build. Requires Windows 0.1.14.");
        using(var res=Assembly.GetExecutingAssembly().GetManifestResourceStream("Garage.zip"))
        using(var z=new ZipArchive(res,ZipArchiveMode.Read)){
            byte[] bytes=Read(z,App+"manifest.json");
            using(var rsa=new RSACryptoServiceProvider()){
                rsa.FromXmlString(Utf.GetString(Resource("public.xml")));
                Require(rsa.VerifyData(bytes,"SHA256",Read(z,App+"manifest.sig")),"Invalid signature.");
            }
            var m=new JavaScriptSerializer().Deserialize<Manifest>(Utf.GetString(bytes));
            Require(m.game==GameHash&&m.schema==1&&m.repo=="caveman0605-sudo/F6-Garage"&&m.files.Length==21&&m.files.Select(x=>x.name).Distinct().Count()==21,"Invalid manifest.");
            foreach(var item in m.files)ModPath(item.name);
            if(File.Exists(Local(Scripts+"main.lua"))){
                var v=Regex.Match(File.ReadAllText(Local(Scripts+"main.lua")),@"Ready v(\d+) ");
                Require(v.Success && (Int32.Parse(v.Groups[1].Value)<=m.version || new[]{"B63DEDCFDA88160BA254180F3695231ADA472862E0B362BF9AB2C370FC2CA28B","A2CE220FF094FE258CCBE5283BFF2318FD0EEED457CFE35EDF903EEDA8923651"}.Contains(HashFile(Local(Scripts+"main.lua")))),"Unknown or newer menu installed. Check your existing installation.");
            }
            if(shortcut&&File.Exists(desktop))
                Require(String.Equals(LinkTarget(),Local(App+"Play.cmd"),StringComparison.OrdinalIgnoreCase),"An unrelated F6 Garage shortcut exists. Uncheck the shortcut option to continue.");
            Status("Downloading official UE4SS v4.0.0 from GitHub...");
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            byte[] loader;
            using(var client=new WebClient()){
                client.Headers["User-Agent"]="F6-Garage-Setup";
                loader=client.DownloadData(LoaderURL);
            }
            Require(HashData(loader)==LoaderHash,"UE4SS download failed verification.");
            using(var zip=new ZipArchive(new MemoryStream(loader),ZipArchiveMode.Read)){
                var records=File.Exists(Local(Record))?File.ReadAllLines(Local(Record)).ToList():new List<string>();
                foreach(string path in LoaderFiles){
                    byte[] data=Read(zip,path.Substring(Bin.Length));
                    if(File.Exists(Local(path))){
                        Require(HashFile(Local(path))==HashData(data),"Different loader or shared file detected. It was left intact. Check "+path);
                    }else records.Add(path+"="+HashData(data));
                }
                string ini=File.Exists(Local(Ini))?File.ReadAllText(Local(Ini),Utf):Utf.GetString(Read(zip,Ini.Substring(Bin.Length))).TrimStart('\uFEFF');
                string settings=SetOption(SetOption(ini,"HookInitGameState","0"),"bForceGUObjectArrayForIteration","true");
                if(!File.Exists(Local(Ini)))records.Add(Ini+"="+HashData(Utf.GetBytes(settings)));
                else if(ini!=settings&&!records.Any(x=>x.StartsWith("original="))){
                    records.Add("original="+Convert.ToBase64String(File.ReadAllBytes(Local(Ini))));
                    records.Add("configured="+HashData(Utf.GetBytes(settings)));
                }
                string mods=File.Exists(Local(Mods))?File.ReadAllText(Local(Mods),Utf):"";
                if(!File.Exists(Local(Mods)))records.Add("newmods");
                Status("Installing bike packs and menu...");
                foreach(var item in m.files){
                    byte[] data=Read(z,App+item.name);
                    Require(data.Length==item.size&&HashData(data)==item.sha256,"Damaged asset "+item.name);
                    Write(ModPath(item.name),data);
                }
                foreach(string file in PlayerFiles)Write(App+file,Read(z,App+file));
                foreach(string file in LoaderFiles)Write(file,Read(zip,file.Substring(Bin.Length)));
                Write(Ini,Utf.GetBytes(settings));
                Write(Mods,Utf.GetBytes(Enable(mods,true)));
                Write(Record,Utf.GetBytes(String.Join("\r\n",records.Distinct())+"\r\n"));
                if(shortcut)Shortcut();
            }
        }
    }
    void Remove(){
        Require(File.Exists(Local(Record)),"No F6 Garage setup record in this folder.");
        Status("Backing up and removing F6 Garage...");
        var records=File.ReadAllLines(Local(Record));
        string mods=File.Exists(Local(Mods))?Enable(File.ReadAllText(Local(Mods),Utf),false):"";
        bool shared=Regex.IsMatch(mods,@"(?m)^\s*[^;\s:]+\s*:") ||
            Directory.GetDirectories(Local(UE+"Mods")).Any(x=>!new[]{"ftgarage","shared"}.Contains(Path.GetFileName(x).ToLowerInvariant()));
        Write(Mods,records.Contains("newmods")&&mods.Length==0?null:Utf.GetBytes(mods));
        using(var z=new ZipArchive(Assembly.GetExecutingAssembly().GetManifestResourceStream("Garage.zip"),ZipArchiveMode.Read)){
            var m=new JavaScriptSerializer().Deserialize<Manifest>(Utf.GetString(Read(z,App+"manifest.json")));
            foreach(var item in m.files)Write(ModPath(item.name),null);
        }
        foreach(string file in PlayerFiles)Write(App+file,null);
        foreach(string file in new[]{"F6.offer","F6.accept"})Write(Scripts+file,null);
        if(shared&&records.Contains(Ini+"="+(File.Exists(Local(Ini))?HashFile(Local(Ini)):""))){
            Status("Keeping shared UE4SS files for other mods...");
        }
        if(!shared){
            foreach(string f in LoaderFiles.Concat(new[]{Ini}))
                if(File.Exists(Local(f))&&records.Contains(f+"="+HashFile(Local(f))))Write(f,null);
        }
        var original=records.FirstOrDefault(x=>x.StartsWith("original="));
        if(original!=null&&File.Exists(Local(Ini))&&records.Contains("configured="+HashFile(Local(Ini))))
            Write(Ini,Convert.FromBase64String(original.Substring(9)));
        Write(Record,null);
        if(String.Equals(LinkTarget(),Local(App+"Play.cmd"),StringComparison.OrdinalIgnoreCase))File.Delete(desktop);
    }
}
public class GarageWindow:Form {
    readonly TextBox folder=new TextBox();
    readonly Label status=new Label();
    readonly Button install=new Button(),remove=new Button(),browse=new Button();
    readonly CheckBox shortcut=new CheckBox();
    bool busy;
    string desktop=Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
    static readonly Color aqua=Color.FromArgb(57,218,211);
    T Place<T>(T c,string title,int x,int y,int w,int h) where T:Control{
        c.Text=title;c.SetBounds(x,y,w,h);Controls.Add(c);return c;
    }
    Button Style(Button b){
        b.FlatStyle=FlatStyle.Flat;b.FlatAppearance.BorderSize=0;b.BackColor=Color.FromArgb(44,54,67);
        b.Cursor=Cursors.Hand;return b;
    }
    IEnumerable<string> Candidates(){
        yield return AppDomain.CurrentDomain.BaseDirectory;
        string previous=null;
        try{
            string link=Path.Combine(desktop,"F6 Garage.lnk");
            if(File.Exists(link)){
                dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                string target=shell.CreateShortcut(link).TargetPath;
                if(target.EndsWith(@"\F6Garage\Play.cmd",StringComparison.OrdinalIgnoreCase))
                    previous=Path.GetDirectoryName(Path.GetDirectoryName(target));
            }
        }catch(System.Runtime.InteropServices.COMException){}
        if(previous!=null)yield return previous;
        string home=Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        foreach(string parent in new[]{Path.Combine(home,"Downloads"),desktop,Path.Combine(home,"Games"),@"C:\Games",
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),@"Steam\steamapps\common"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),@"itch\apps")}){
            string[] dirs;
            try{dirs=Directory.GetDirectories(parent,"*throttle*");}catch{continue;}
            foreach(string d in dirs)yield return d;
        }
    }
    public GarageWindow(){
        Text="F6 Garage Setup";ClientSize=new Size(605,385);StartPosition=FormStartPosition.CenterScreen;
        MaximizeBox=false;FormBorderStyle=FormBorderStyle.FixedDialog;
        BackColor=Color.FromArgb(20,26,35);ForeColor=Color.White;Font=new Font("Segoe UI",10);
        Place(new Label(),"F6   /   GARAGE",26,20,410,44).Font=new Font("Segoe UI",22,FontStyle.Bold);
        Place(new Label(),"FULL THROTTLE       /       WINDOWS",30,68,480,27).ForeColor=aqua;
        Place(new Label(),"Game folder",30,112,200,26);
        Place(folder,Candidates().FirstOrDefault(x=>File.Exists(Path.Combine(x,"FullThrottle.exe")))??"",30,140,437,29);
        Style(Place(browse,"Browse",477,136,97,34)).Click+=delegate{
            using(var dlg=new OpenFileDialog{Title="Select FullThrottle.exe",Filter="Full Throttle|FullThrottle.exe"}){
                if(dlg.ShowDialog()==DialogResult.OK)folder.Text=Path.GetDirectoryName(dlg.FileName);
            }
        };
        Place(shortcut,"Create an F6 Garage desktop shortcut with update checks",30,184,545,27).Checked=true;
        Place(status,"Downloads UE4SS v4.0.0 from GitHub and configures the mod loader.\nClose Full Throttle before continuing.",30,222,545,64).ForeColor=Color.LightGray;
        Style(Place(remove,"Uninstall",30,306,130,46)).Click+=delegate{Run(true);};
        Style(Place(install,"Install F6 Garage",355,306,220,46)).Click+=delegate{Run(false);};
        install.BackColor=aqua;install.ForeColor=BackColor;install.Font=new Font(Font,FontStyle.Bold);
        FormClosing+=delegate(object sender,FormClosingEventArgs e){e.Cancel=busy;};
    }
    async void Run(bool uninstall){
        if(busy)return;
        if(uninstall&&MessageBox.Show("Remove F6 Garage from "+folder.Text+"? Backups will remain in F6Backups.",Text,MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
        busy=true;install.Enabled=remove.Enabled=browse.Enabled=folder.Enabled=shortcut.Enabled=false;
        try{
            var job=new Setup(folder.Text.Trim().Trim('"'),desktop);
            bool link=shortcut.Checked;
            job.Status=msg=>BeginInvoke(new Action(()=>status.Text=msg));
            await Task.Run(()=>job.Run(uninstall,link));
            status.Text=uninstall?"F6 Garage removed. Backups are in F6Backups.":"Installed. Launch with "+(link?"the F6 Garage desktop shortcut":"F6Garage\\Play.cmd")+" and press F6 in the garage.";
        }catch(Exception ex){status.Text="Setup stopped.";MessageBox.Show(ex.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning);}
        finally{busy=false;install.Enabled=remove.Enabled=browse.Enabled=folder.Enabled=shortcut.Enabled=true;}
    }
    [STAThread] public static void Main(){
        Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);Application.Run(new GarageWindow());
    }
}
