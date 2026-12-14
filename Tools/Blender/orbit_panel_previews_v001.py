"""Write Blender scene.py job specifications to the supplied temporary directory."""
from pathlib import Path
import json,sys
d=Path(sys.argv[1]).resolve()
assets=Path(__file__).resolve().parents[2]/'Project Assets/03-3D-Assets'
def spec(model,pos=(0,0,0),rot=(0,0,0),size=1):
 return dict(file=str(assets/('Orbit'+model)/('orbit_'+model.lower()+'_v001.glb')),position=pos,rotation=rot,scale=size)
def scene(key,assets,camera,res):
 sc=dict(assets=assets,camera=dict(position=camera,lens=70,look_at=[0,0,0]),lights=[
  dict(type='sun',rotation=[56,-25,-29],energy=3.3),
  dict(type='sun',rotation=[11,27,30],energy=.67),
  dict(type='sun',rotation=[84,41,73],energy=.6)],
 background=dict(color=[.128,.167,.209],strength=.95),
 output=dict(path=str(d/(key+'.png')),resolution=res,engine='cycles',samples=5))
 (d/(key+'.json')).write_text(json.dumps(sc),encoding='utf8')
scene('floor',[spec('Floor')],[.72,-1.025,2.82],[960,900])
scene('wall',[spec('Wall')],[4.35,-10.58,1.04],[620,1180])
scene('pair',[spec('Floor',[-.94,0,0],[68,0,-8],2.8),spec('Wall',[1.719,-.65,0],[0,0,-11])],[1.1,-12.63,1.3],[1220,1110])
