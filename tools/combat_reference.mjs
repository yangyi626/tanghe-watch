/** Build and serve the pinned original browser game alongside our reference launcher. */
import {spawnSync} from 'node:child_process';
import {createReadStream, existsSync, statSync} from 'node:fs';
import {createServer} from 'node:http';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const upstream=path.join(root,'third_party/small-magic');
const action=process.argv[2]||'serve';
if(action==='install'||action==='build'){
  const args=action==='install'?['ci','--ignore-scripts','--no-audit','--no-fund']:['run','build'];
  const result=spawnSync(process.platform==='win32'?'npm.cmd':'npm',args,{cwd:upstream,stdio:'inherit',shell:false});
  if(result.error)console.error(result.error.message);
  process.exit(result.status??1);
}
if(action!=='serve')throw new Error('Usage: node tools/combat_reference.mjs install|build|serve [port]');
const dist=path.join(upstream,'dist');
if(!existsSync(path.join(dist,'index.html')))throw new Error('Run install and build before serve.');
const port=Number(process.argv[3]||5550);
if(!Number.isInteger(port)||port<1||port>65535)throw new Error('Invalid port.');
const types={'.html':'text/html; charset=utf-8','.js':'text/javascript','.json':'application/json','.webp':'image/webp','.jpg':'image/jpeg','.png':'image/png','.ogg':'audio/ogg','.wasm':'application/wasm','.md':'text/plain; charset=utf-8','.txt':'text/plain; charset=utf-8','.glb':'model/gltf-binary'};
createServer((req,res)=>{
  let route;try{route=decodeURIComponent(new URL(req.url,'http://localhost').pathname);}catch{res.writeHead(400).end();return;}
  const base=route.startsWith('/small-magic/')?dist:path.join(root,'experiments/small-magic-reference');
  const relative=route.startsWith('/small-magic/')?route.slice('/small-magic/'.length):route.replace(/^\//,'');
  let file=path.resolve(base,relative||'index.html');
  if(file!==base&&!file.startsWith(base+path.sep)){res.writeHead(403).end();return;}
  if(existsSync(file)&&statSync(file).isDirectory())file=path.join(file,'index.html');
  if(!existsSync(file)||!statSync(file).isFile()){res.writeHead(404).end('Not found');return;}
  res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
  createReadStream(file).pipe(res);
}).on('error',(error)=>{
  console.error(`Cannot start reference on port ${port}: ${error.message}. Choose another port: node tools/combat_reference.mjs serve 5551`);
  process.exitCode=1;
}).listen(port,'127.0.0.1',()=>console.log(`Combat reference: http://127.0.0.1:${port}/`));
