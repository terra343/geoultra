#!/usr/bin/env python3
"""A trial for GU Help (docs/design/GU_HELP.md): how often a plain word index over the manuals finds the
right section for a question. Prints the figures of "What was measured"; no part of a build. Own code."""
import collections
import math
import os
import random
import re

M = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "docs", "manuals", "")
secs=[]
for f in("GEOULTRA_MANUAL","GEOULTRA_REFERENCE","GULLIVER_GURU_MANUAL","GEOULTRA128_MANUAL"):
    s=open(M+f+".md").read(); s=re.sub(r"(?s)<!-- toc -->.*?<!-- /toc -->","",s); s=re.sub(r"!\[.*?\]\(.*?\)","",s)
    up={}
    code=False; cur=None
    for l in s.split("\n"):
        if l.startswith("```"): code=not code
        m=None if code else re.match(r"(#+) (.*)",l)
        if m:
            d=len(m[1]); up[d]=m[2]; cur=[f,m[2]," ".join(v for k,v in up.items() if k<d),[]]; secs.append(cur)
        elif cur: cur[3].append(l)
secs=[(f,t,p,"\n".join(b)) for f,t,p,b in secs if len("".join(b).strip())>40 and t not in("Use of AI","What was tested")]
STOP=set("a an the of to in on for and or is are be do does did how what where which who can i my me it its this that with from by as at not no when why there if you your will have has get so but into than then they them was were s t don doesn isn cannot".split())
def stem(w):
    for e in("ing","ers","er","ed","es","s"):
        if w.endswith(e) and len(w)-len(e)>=3: w=w[:-len(e)]; break
    if len(w)>3 and w[-1]==w[-2]: w=w[:-1]
    return w.rstrip("e") if len(w)>3 else w
def words(s): return [stem(w) for w in re.findall(r"[a-z0-9]+",s.lower()) if w not in STOP]
SYN={}
def build():
    global tf,ln,df,avg
    tf=[];df=collections.Counter()
    for f,t,p,b in secs:
        c=collections.Counter(words(b))
        for w in words(t): c[w]+=8
        for w in words(p): c[w]+=2
        tf.append(c); df.update(c.keys())
    ln=[sum(c.values()) for c in tf]; avg=sum(ln)/len(ln)
def ask(q,syn=False,typo=False):
    ws=words(q); W={}
    for w in ws:
        W[w]=1
        if syn:
            for x in SYN.get(w,()): W[stem(x)]=max(W.get(stem(x),0),.7)
        if typo and w not in df and len(w)>3:
            for v in df:
                if abs(len(v)-len(w))<2 and near(v,w): W[v]=.7
    r=[]
    for i,c in enumerate(tf):
        s=0
        for w,k in W.items():
            if w in c:
                idf=math.log(1+(len(tf)-df[w]+.5)/(df[w]+.5)); s+=k*idf*c[w]*2.2/(c[w]+1.2*(.25+.75*ln[i]/avg))
        r.append((s,i))
    return sorted(r,reverse=True)
def near(a,b):
    if len(a)>len(b): a,b=b,a
    if len(a)==len(b):
        d=[i for i in range(len(a)) if a[i]!=b[i]]
        return len(d)==1 or len(d)==2 and d[1]==d[0]+1 and a[d[0]]==b[d[1]] and a[d[1]]==b[d[0]]
    return any(b[:i]+b[i+1:]==a for i in range(len(b)))
build()
Q="""how do I mount a disk image|Mounting and unmounting;Your first disk images
eject a disk|Mounting and unmounting
can I use a usb stick|Sticks, the SD card and removing a stick
remove the stick safely|Sticks, the SD card and removing a stick
how do I print to pdf|PostScript;Choosing a printer
my printer prints nothing|Choosing a printer;The print queue
stop a print job|The print queue
change the language to german|Settings;Language packs
is there a dutch version|Language packs;Settings
make the letters bigger|GeoUltra's fonts;System fonts;Themes
install a new font|System fonts
change the colours of the desktop|Themes
dark mode|Themes
copy a file to another drive|Drag and drop;Files and folders;Two panes
delete a file|Files and folders
rename a file|Files and folders
make a new folder|Files and folders
undelete a file|Files and folders
where is the trash|Files and folders;Drag and drop
geowrite asks for the master disk|The bypass;Serial numbers;Serial numbers of your applications;Installing programs from their original disks
wrong serial number|Serial numbers;Serial numbers of your applications
install geopublish from the original disk|Installing programs from their original disks
my disk is full|A DNP drive's size;Files and folders
make a drive bigger|A DNP drive's size
check a disk for errors|Checking a disk;validate: checking a disk
is my disk damaged|Checking a disk;validate: checking a disk
where are the backups|The backup copy
get an old version of my disk back|The backup copy
run two programs at once|Tasks
switch between programs|Tasks
start a basic game|BASIC programs;BASIC
load a prg file|BASIC programs
quit to basic|The menus;Hibernation and switching off
turn off the computer|Hibernation and switching off
save my session and go on tomorrow|Hibernation and switching off
the clock is wrong|Settings
set the time zone|Settings
the mouse is too fast|Settings
mouse wheel does not scroll|Settings;Opening documents
copy text from geowrite to geopaint|Clipboard
open a document|Opening documents
which program opens this file|Opening documents
how much memory does it need|What you need;The REU: its layout and settings;The parts
a program needs more reu|Programs' REU;The settings and their trade-offs
no reu found|What you need;Starting
which firmware do I need|What you need
upgrade to the new version|Upgrading from an earlier version
does it work with a real 1541|Limits and known problems;Drives: what works where
can I use my sd2iec|Limits and known problems;Drives: what works where
list files in gush|Commands
write a script|Control flow and scripts
what is error 33|GEOS disk errors;Appendix: error numbers;GeoUltra's own errors
command history|The screen and keys
define a function key|Aliases and function keys
switch to 80 columns|40 and 80 columns
keys on the c128 numeric keypad|The keyboard
call a bulletin board|GUru
download a file from a bbs|Files from a board
browse the web|GUlliver;Which pages come;What they are
a page does not open|When something does not work;Which pages come
save a web page|Copy and save
bookmark a page|Favourites
two windows side by side|Two panes
show files as icons|Views and sorting
sort by date|Views and sorting
calculator|Desk accessories
keyboard shortcuts|The menus;Moving around;The desktop
speed up my computer|Settings;Speed
the pointer looks strange|The pointer in 80 columns;Settings;Themes
get files from my pc|Sticks, the SD card and removing a stick;Files and folders;Your first disk images"""
OUT="what is the capital of france;how do I bake bread;who won the world cup;tell me a joke;fix my car engine;best pizza in town".split(";")
SYN={stem(k):v.split() for k,v in dict(eject="unmount",remove="unmount delete",insert="mount",attach="mount",usb="stick",bigger="size larger",enlarge="size resize",colour="theme palette",color="colour theme",dark="theme",
 quit="leave exit",turn="switch",off="switch",computer="c64",bulletin="board bbs",bbs="board",browse="browser web",bookmark="favourites",download="file receive",trash="waste delete",errors="error",damaged="validate check",
 broken="validate check",check="validate",speed="turbo",fast="speed turbo",clock="time",program="application",programs="application",app="application",job="queue",window="pane",windows="pane",side="pane",session="hibernate",save="copy",dutch="language",german="language",
 english="language",french="language",calculator="accessory",letters="font",text="font",serial="number",master="serial original",upgrade="version replace",update="upgrade version",pc="companion",memory="reu",ram="reu",restore="backup",undelete="deleted",game="prg basic",printer="printing").items()}
def run(name,**k):
    a=b=0; miss=[]
    L=Q.split("\n")
    for l in L:
        q,w=l.split("|"); w=w.split(";"); r=ask(q,**k)
        n=[secs[i][1] for s,i in r[:3] if s>0]
        a+=bool(n) and n[0] in w; b+=any(x in w for x in n)
        if not any(x in w for x in n): miss.append((q,n))
    print("%-22s first %d, in first three %d of %d"%(name,a,b,len(L))); return miss
run("words only"); run("+ typos",typo=True); m=run("+ synonyms",syn=True,typo=True)
for x in m: print("  ",x)
for q in OUT: r=ask(q,syn=True,typo=True)[0]; print(q,"->",round(r[0],1),secs[r[1]][1])
lo=sorted((round(ask(l.split("|")[0],syn=True,typo=True)[0][0],1),l.split("|")[0]) for l in Q.split("\n"))[:8]; print("lowest in scope",lo)
post=sum(len(c) for c in tf); print("index:",len(df),"stems",post,"postings; text",sum(len(s[3]) for s in secs))
random.seed(1); mt=tot=0
for l in Q.split("\n"):
    q,w=l.split("|"); ws=q.split(); i=max(range(len(ws)),key=lambda i:len(ws[i])); x=ws[i]
    if len(x)<5: continue
    p=random.randrange(1,len(x)-1); ws[i]=x[:p]+x[p+1]+x[p]+x[p+2:]; n=[secs[j][1] for s,j in ask(" ".join(ws),syn=True,typo=True)[:3] if s>0]
    tot+=1; mt+=any(y in w.split(";") for y in n)
print("longest word misspelt: in first three",mt,"of",tot)
