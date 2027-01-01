# makes /tmp/fix/out/*.lua -> one Luau patch script from line diffs vs the source now in the file
import sys,difflib
def q(s): return '[==[\n'+s+']==]'
def patch(name,old,new):
    a=old.splitlines(True); b=new.splitlines(True); rows=[]
    for tag,i1,i2,j1,j2 in difflib.SequenceMatcher(None,a,b,autojunk=False).get_opcodes():
        if tag!='equal': rows.append('{%d,%d,%s}'%(i1+1,i2,q(''.join(b[j1:j2]))))
    return 'E["%s"]={n=%d,r={%s}}'%(name,len(old.encode()),',\n'.join(rows))
TAIL='''
local SES=game:GetService("ScriptEditorService") local bk=game.ServerStorage.DebugPassBackup local out={}
for path,e in E do local s=game for w in path:gmatch("[^.]+") do s=s:FindFirstChild(w) end
 local src=s.Source if #src~=e.n then table.insert(out,"SIZE "..path.." "..#src) continue end
 local L={} for l in src:gmatch("[^\\n]*\\n?") do if l~="" then table.insert(L,l) end end
 for i=#e.r,1,-1 do local r=e.r[i] local n={} for k=1,r[1]-1 do n[k]=L[k] end table.insert(n,r[3]) for k=r[2]+1,#L do table.insert(n,L[k]) end L=n end
 local t=table.concat(L) local f,er=loadstring(t) if not f then table.insert(out,"SYNTAX "..path..tostring(er)) continue end
 if not bk:FindFirstChild(s.Name) then local v=Instance.new("StringValue") v.Name=s.Name v.Value=src v.Parent=bk end
 SES:UpdateSourceAsync(s,function() return t end) table.insert(out,s.Name.." "..#t.." ok="..tostring(s.Source==t)) end
return table.concat(out,"\\n")'''
def make(items): return 'local E={}\n'+'\n'.join(patch(*i) for i in items)+TAIL
