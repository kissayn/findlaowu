"""Reproducible level design helper. Not needed to play the Godot game."""
from collections import deque
import random, json

DIRS = [(0,-1), (1,0), (0,1), (-1,0)]
BITS = [1,2,4,8]
OPP = [4,8,1,2]
def neighbor(p, d):
    x,y=p%3+DIRS[d][0],p//3+DIRS[d][1]
    return y*3+x if 0<=x<3 and 0<=y<3 else -1
def actions(ports,s,stamps):
    cells,p,mask=s
    for d in range(4):
        q=neighbor(p,d)
        if q>=0 and cells[q]>=0 and ports[cells[p]]&BITS[d] and ports[cells[q]]&OPP[d]:
            bit=(1<<stamps.index(cells[q])) if cells[q] in stamps else 0
            yield (cells,q,mask|bit),('walk',p,q)
    gap=cells.index(-1)
    for d in range(4):
        q=neighbor(gap,d)
        if q>=0 and q!=p:
            new=list(cells);new[gap],new[q]=new[q],-1
            yield (tuple(new),p,mask),('slide',q,gap)
def solve(ports,cells,p,goal,stamps=(),limit=90000):
    initial=(tuple(cells),p,0);q=deque([initial]);prev={initial:None}
    while q and len(prev)<limit:
        s=q.popleft()
        if s[0][s[1]]==goal and s[2]==(1<<len(stamps))-1:
            seq=[]
            while prev[s]:
                old,action=prev[s];seq.append(action);s=old
            return list(reversed(seq)),len(prev)
        for ns,a in actions(ports,s,stamps):
            if ns not in prev:prev[ns]=(s,a);q.append(ns)
    return None,len(prev)

if __name__=='__main__':
    rng=random.Random(703)
    targets=[(5,8,()),(8,12,()),(12,16,(5,)),(15,19,(5,)),(18,23,(5,6)),(22,29,(5,6)),(26,36,(5,6))]
    levels=[]
    for low,high,stamps in targets:
        for attempt in range(5000):
            ports=[rng.choice([3,5,6,9,10,12,7,11,13,14,15]) for _ in range(8)]
            cells=list(range(8))+[-1];rng.shuffle(cells)
            p=cells.index(0);goal=7
            seq,visited=solve(ports,cells,p,goal,stamps,limit=60000)
            if not seq or not low<=len(seq)<=high:continue
            slides=sum(a[0]=='slide' for a in seq)
            if slides<max(2,low//3):continue
            if len(stamps)==0 and slides<3:continue
            entry=dict(ports=ports,cells=cells,player=p,goal=goal,stamps=list(stamps),optimal=len(seq),solution=seq,visited=visited)
            levels.append(entry);print(json.dumps(entry),flush=True);break
        else:raise RuntimeError('No suitable level')
    from pathlib import Path
    Path(__file__).with_name('level_candidates.json').write_text(json.dumps(levels,indent=2),encoding='utf-8')
