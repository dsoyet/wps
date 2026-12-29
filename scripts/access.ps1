# Consume Windows tracerpt CSV from the lab's FileIO + Registry profile.
param([string]$Trace='trace.csv')
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
Add-Type @"
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
public static class WpsAccess {
  static bool Has(string value,string token) {return value.IndexOf(token,StringComparison.OrdinalIgnoreCase)>=0;}
  public static void Count(string csv,string result) {
    var processes=new Dictionary<int,string>();
    var files=new Dictionary<string,string>();
    var counts=new SortedDictionary<string,int>();
    foreach(string line in File.ReadLines(csv,Encoding.Default)) {
      if(line.Length<30) continue;
      string kind=line.Substring(0,12).Trim();
      if(kind!="Registry" && kind!="Process" && kind!="FileIo") continue;
      string op=line.Substring(13,11).Trim();
      if(kind=="FileIo" && op!="Create" && op!="Read" && op!="Write") continue;
      if(kind=="Registry" && op!="Open" && op!="Create" && op!="QueryValue" && op!="SetValue") continue;
      if(kind=="Process" && op!="Start" && op!="DCStart" && op!="End") continue;
      string[] p=line.Split(',');
      if(p.Length<24) continue;
      if(kind=="Process") {
        if(p.Length<28) continue;
        int id=Convert.ToInt32(p[20].Trim(),16);
        processes.Remove(id);
        string name=p[27].Trim().Trim('\"').ToLowerInvariant();
        if(op!="End" && (name=="wps.exe" || name=="wpp.exe" || name=="et.exe" || name=="promecefpluginhost.exe")) processes[id]=name;
        continue;
      }
      int pid=Convert.ToInt32(p[9].Trim(),16);
      string nameOfProcess;
      string category="other";
      if(kind=="FileIo" && op=="Create") {
        if(p.Length<26) continue;
        string path=p[25];
        if(Has(path,@"\lab\")) category="lab";
        else if(Has(path,@"\kingsoft\")) category=Has(path,@"\addons\")?"plugin":"kingsoft";
        files[p[20].Trim()]=category;
      }
      if(!processes.TryGetValue(pid,out nameOfProcess)) continue;
      if(kind=="FileIo" && op!="Create" && !files.TryGetValue(p[21].Trim(),out category)) category="unresolved";
      if(kind=="Registry") {
        category=Has(p[23],@"\kingsoft\")?"kingsoft":"other";
        if(p[20].Trim()!="0") category+="-nonzero";
      }
      string key=nameOfProcess+","+kind+","+op+","+category;
      if(!counts.ContainsKey(key)) counts[key]=0;
      counts[key]++;
    }
    using(var output=new StreamWriter(result)) {
      output.WriteLine("process,provider,operation,category,events");
      foreach(var item in counts) output.WriteLine(item.Key+","+item.Value);
    }
  }
}
"@
[WpsAccess]::Count((Resolve-Path $Trace).Path,"$PSScriptRoot\access.csv")
