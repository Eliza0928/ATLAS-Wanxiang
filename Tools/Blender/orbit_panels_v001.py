"""ATLAS v001. Offline hard-surface relief generator. Python 3.11+, stdlib.
U,V are face tangent coordinates in metres, D is signed depth. Panels have
a front UV island including the rim, and a separate reduced rear island.
Use Blender 5.2 via blender-skill scene.py for inspecting the exported GLBs.
"""
from pathlib import Path
from math import hypot, cos, sin, pi, sqrt
import json, struct, math, sys, hashlib

def rect(a,b,cut,x=0,y=0):
    # four runs, CCW beginning on diagonal of lower-right chamfer
    c=cut*.5
    corners=[(a-c,-b+c),(a-c,b-c),(-a+c,b-c),(-a+c,-b+c)]
    dual=[[(a,-b+cut),(a,b-cut)],[(a-cut,b),(-a+cut,b)],
          [(-a,b-cut),(-a,-b+cut)],[(-a+cut,-b),(a-cut,-b)]]
    return [[(x+px,y+py) for px,py in [corners[k],*dual[k],corners[(k+1)%4]]] for k in range(4)]

def circle(r,x,y,steps=5):
    return [[(x+r*cos(t),y+r*sin(t)) for t in [(-.25+.5*k+.5*i/steps)*pi for i in range(steps+1)]] for k in range(4)]

def vertex(p,d):return tuple(round(v,7) for v in (*p,d))
def shape(per,d):return [[vertex(p,d) for p in side] for side in per]
def contour(a,b,cut,d):return shape(rect(a,b,cut),d)

class Press:
    def __init__(self,width,height,depth,wall):
        self.X=width*.5
        self.Y=height*.5
        self.D=depth*.5
        self.wall=wall
        self.faces=[]
        self.cells=[]
        self.seams=set()
    def panel(self,x0,x1,y0,y1,feature=None):
        x0,x1,y0,y1=[round(v,7) for v in (x0,x1,y0,y1)]
        self.cells.append((x0,x1,y0,y1,feature))
        for x in (x0,x1):
            for y in (y0,y1):self.seams.add((x,y))
    def box(self,a,b,c,d):
        pa=sorted([p for p in self.seams if p[0]==b and c<=p[1]<=d],key=lambda p:p[1])
        pb=sorted([p for p in self.seams if p[1]==d and a<=p[0]<=b],reverse=True)
        pc=sorted([p for p in self.seams if p[0]==a and c<=p[1]<=d],key=lambda p:-p[1])
        pd=sorted([p for p in self.seams if p[1]==c and a<=p[0]<=b])
        return shape([pa,pb,pc,pd],self.D)
    def cap(self,loop,centre,mat=0,back=False):
        for side in loop:
            for a,b in zip(side,side[1:]):
                self.faces.append((a,centre,b,mat,True) if back else (a,b,centre,mat,False))
    def join(self,out,inner,mat=0):
        for a,b in zip(out,inner):
            from functools import lru_cache
            m,n=len(a)-1,len(b)-1
            @lru_cache(None)
            def bridge(i,j):
                if i==m and j==n:return 0,[]
                candidates=[]
                if i<m:candidates.append((a[i],a[i+1],b[j],i+1,j))
                if j<n:candidates.append((a[i],b[j+1],b[j],i,j+1))
                best=(1e30,[])
                for p,q,r,ii,jj in candidates:
                    h=(q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0])
                    if h<=1e-11:continue
                    cost,faces=bridge(ii,jj)
                    cost+=sum(math.dist(a1,a2)**2 for a1,a2 in [(p,q),(q,r),(r,p)])/h
                    if cost<best[0]:best=(cost,[(p,q,r,mat,False)]+faces)
                return best
            rows=bridge(0,0)[1]
            assert rows,(a[:4],b[:4])
            self.faces.extend(rows)
    def resolve(self,cx,cy,band):
        D=self.D
        for a,b,c,d,feature in self.cells:
            x,y=(a+b)*.5,(c+d)*.5
            sub=self.box(a,b,c,d)
            mat=0
            if feature:
                for boundary,drop,color in feature(x,y):
                    new=shape(boundary,D-drop)
                    self.join(sub,new,color);sub=new;mat=color
            self.cap(sub,vertex((x,y),sub[0][0][2]),mat)
        sub=self.box(-cx,cx,-cy,cy)
        for a,b,cut,z,mat in band:
            other=contour(a,b,cut,z)
            self.join(other,sub,mat);sub=other
        self.cap(sub,(0,0,-D),0,True)

def bolt(r):
    return lambda x,y:[(circle(r*f,x,y,9),min(r,.052)*h,color) for f,h,color in [
        (1.,0.,0),(.905,.12,1),(.85,.30,2),(.76,.30,2),(.68,.08,1),(.60,.03,1),(.38,.03,1),(.30,.18,2),(.27,.30,2)]]

def slot(w,h,drop,edge,centre=True):
    def get(x,y):
        seq=[(0.,0.,0),(.19,.24,1),(.26,.94,2),(.31,1.,2)]
        if centre:seq+=[(.44,1.,2),(.52,.4,1),(.60,.24,1)]
        for d,z,mat in seq:
            yield rect(w-d*edge,h-d*edge,edge*(.70-.42*d),x,y),drop*z,mat
    return get

def ridge(a,b,edge,d):
    def get(x,y):
        for s,h,c in [(0,0,0),(.19,.75,1),(.28,1.,2)]:
            yield rect(a-s*edge,b-s*edge,edge*(.83-.50*s),x,y),h*d,c
    return get

def floor():
    P=Press(1.125,1.125,.025,False)
    x=y=.449
    # Broad tread band, paired lift handles and slotted fasteners.
    for k in range(21):
        P.panel(-.348,.348,-.311+k*.622/21,-.311+(k+1)*.622/21,ridge(.294+.020*(k%2),.0034,.0032,.0016))
    for l,r in [(-x,-.348),(.348,x)]:
        P.panel(l,r,-.311,-.182)
        P.panel(l,r,-.182,.182,slot(.009,.134,.0036,.008,True))
        P.panel(l,r,.182,.311)
    for sign in [-1,1]:
        y0,y1=sorted((sign*.311,sign*y))
        for l,r,feature in [
            (-x,-.365,bolt(.020)),(-.365,-.193,slot(.058,.007,.003,.006,False)),
            (-.193,.193,slot(.127,.024,.006,.022)),(.193,.365,slot(.058,.007,.003,.006,False)),(.365,x,bolt(.020))]:
            P.panel(l,r,y0,y1,feature)
    P.resolve(x,y,[
        (.470,.470,.029,.0125,0),(.476,.476,.032,.0125,0),(.479,.479,.034,.0096,1),
        (.482,.482,.035,.0062,2),(.489,.489,.036,.0062,2),(.494,.494,.037,.0104,1),
        (.525,.525,.054,.0104,0),(.527,.527,.054,.0088,1),(.53,.53,.055,.0088,2),
        (.532,.532,.056,.0104,1),(.547,.547,.062,.0104,0),(.552,.552,.063,.006,1),
        (.557,.557,.064,.002,2),(.560,.560,.064,-.001,2),(.5625,.5625,.064,-.0125,2)])
    return P

def wall():
    P=Press(1.68,5.04,.065,True)
    x=.646;y=2.25
    # Central plaque remains flat for the game's star chart.
    for l,r in [(-x,-.565),(.565,x)]:
        P.panel(l,r,-1.28,-.6,bolt(.023))
        P.panel(l,r,-.6,.6,slot(.018,.516,.007,.017,True))
        P.panel(l,r,.6,1.28,bolt(.023))
    P.panel(-.565,.565,-1.28,1.28)
    # Long top inspection strip framed by inset lines.
    for y0,y1,feature in [(1.28,1.46,ridge(.486,.009,.008,.004)),(1.46,2.12,slot(.434,.053,.014,.046)),(2.12,y,ridge(.258,.009,.008,.004))]:
        P.panel(-.529,.529,y0,y1,feature)
    for l,r in [(-x,-.529),(.529,x)]:
        P.panel(l,r,1.28,1.56,bolt(.022))
        P.panel(l,r,1.56,1.97,slot(.012,.112,.006,.01,False))
        P.panel(l,r,1.97,y,bolt(.022))
    # Service hatch at the bottom with inset louvers, locks and a socket.
    for y0,y1 in [(-y,-2.04),(-1.49,-1.28)]:
        P.panel(-x,-.488,y0,y1,bolt(.024))
        P.panel(-.488,.488,y0,y1,ridge(.465,.008,.007,.004))
        P.panel(.488,x,y0,y1,bolt(.024))
    for i in range(8):
        P.panel(-x,.237,-2.04+i*.55/8,-2.04+(i+1)*.55/8,ridge(.362,.020,.018,.014))
    P.panel(.237,x,-2.04,-1.901,slot(.106,.016,.006,.015))
    P.panel(.237,x,-1.901,-1.49,bolt(.145))
    P.resolve(x,y,[
        (.675,2.283,.036,.0325,0),(.686,2.296,.044,.0325,0),(.697,2.307,.05,.0235,1),
        (.701,2.312,.052,.019,2),(.716,2.329,.061,.019,2),(.728,2.34,.064,.028,1),
        (.750,2.415,.082,.028,0),(.759,2.425,.085,.023,1),(.766,2.436,.088,.023,2),
        (.774,2.448,.091,.027,1),(.817,2.491,.110,.027,0),(.828,2.503,.115,.019,1),
        (.834,2.512,.116,.011,2),(.84,2.52,.118,-.0325,2)])
    return P

def make_glb(P,path):
    from collections import Counter
    edges=Counter()
    positions=[]; lookup={}; uv=[]; indices=[[],[],[]]
    def coord(p):
        return p if P.wall else (p[0],p[2],-p[1])
    for a,b,c,m,back in P.faces:
        dx,dy,dz=(y-x for x,y in zip(a,b))
        du,dv,dw=(y-x for x,y in zip(a,c))
        n=(dy*dw-dz*dv,dz*du-dx*dw,dx*dv-dy*du)
        area=math.hypot(*n)
        assert (n[2]<0 if back else n[2]>0),(a,b,c,n)
        for p,q in [(a,b),(b,c),(c,a)]:
            edges[p,q]+=1
            key=(p,back)
            indices[0].append(lookup.setdefault(key,len(positions)))
            if lookup[key]<len(positions):continue
            positions.append(coord(p))
            u=.5+p[0]/(2*P.X);v=.5+p[1]/(2*P.Y)
            uv.append((.823+.17*u,.008+.17*v) if back else (.008+.8*u,.008+(.98 if P.wall else .8)*(1-v)))
    bad=[(p,q,count) for (p,q),count in edges.items() if count!=1 or edges[q,p]!=1]
    assert not bad,(len(bad),bad[:3])
    doc={'asset':{'version':'2.0','generator':'ATLAS pressed panels v001'},'scene':0,'scenes':[{'nodes':[0]}],
        'nodes':[{'mesh':0,'name':path.stem}], 'meshes':[{'name':path.stem,'primitives':[]}],
        'materials':[],'accessors':[],'bufferViews':[]}
    buf=bytearray()
    def accessor(rows,n,kind=5126):
        offset=len(buf)
        for row in rows:
            buf.extend(struct.pack('<'+('f' if kind==5126 else 'I')*n,*row))
        j=len(doc['accessors']);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(buf)-offset,'target':34962 if kind==5126 else 34963})
        doc['accessors'].append({'bufferView':j,'componentType':kind,'type':['','SCALAR','VEC2','VEC3'][n],'count':len(rows),'min':[min(f) for f in zip(*rows)],'max':[max(f) for f in zip(*rows)]})
        return j
    colors=[((.83-.63*min(1.,(P.D-max(-P.D,p[2] if P.wall else p[1]))/(P.D*.46))),)*3 for p in positions]
    att={'COLOR_0':accessor(colors,3),'POSITION':accessor(positions,3),'TEXCOORD_0':accessor(uv,2)}
    for i,(name,val,metal,rough) in enumerate([('Ceramic',.74,.12,.4)]):
        doc['materials'].append({'name':name,'pbrMetallicRoughness':{'baseColorFactor':[val*.955,val*.98,val,1.0],'metallicFactor':metal,'roughnessFactor':rough}})
        doc['meshes'][0]['primitives'].append({'attributes':att,'material':i,'indices':accessor([(v,) for v in indices[i]],1,5125)})
    doc['buffers']=[{'byteLength':len(buf)}]
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*((-len(js))%4)
    data=struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(buf),len(js),0x4e4f534a)+js+struct.pack('<II',len(buf),0x004e4942)+buf
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(data)
    print(path,len(data),len(P.faces),len(set(positions)),hashlib.sha256(data).hexdigest())

if __name__=='__main__':
    target=Path(sys.argv[1]).resolve()
    for tag,panel in [('Floor',floor),('Wall',wall)]:
        make_glb(panel(),target/('Orbit'+tag)/('orbit_'+tag.lower()+'_v001.glb'))
