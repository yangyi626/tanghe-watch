/** Attach standalone Tripo skeleton clips to the original mesh by bone identity. */
import {createRequire} from 'node:module';
import {pathToFileURL} from 'node:url';
import path from 'node:path';
const require=createRequire(path.resolve(process.env.TANGHE_ASSET_TOOLS || 'tools','package.json'));
const {NodeIO}=await import(pathToFileURL(require.resolve('@gltf-transform/core')));
const {ALL_EXTENSIONS}=await import(pathToFileURL(require.resolve('@gltf-transform/extensions')));
const {dequantize,copyToDocument,prune,unpartition}=await import(pathToFileURL(require.resolve('@gltf-transform/functions')));
const {MeshoptDecoder}=await import(pathToFileURL(require.resolve('meshoptimizer')));
await MeshoptDecoder.ready;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const [source,output,...clips]=process.argv.slice(2);
const document=await io.read(source);
await document.transform(dequantize());
const bones=new Map(document.getRoot().listNodes().map(n=>[n.getName(),n]));
for(const file of clips){
 const clip=await io.read(file);
 const sourceAnimations=clip.getRoot().listAnimations();
 const map=copyToDocument(document,clip,sourceAnimations);
 for(const original of sourceAnimations){
  const animation=map.get(original);
  for(const channel of animation.listChannels()){
   const name=channel.getTargetNode().getName();
   const target=bones.get(name);
   if(!target)throw new Error('Missing bone '+name);
   channel.setTargetNode(target);
   if(name.endsWith(':Hips') && channel.getTargetPath()==='translation'){
    const accessor=channel.getSampler().getOutput();
    const values=accessor.getArray().slice();const base=target.getTranslation();
    for(let i=0;i<values.length;i+=3){values[i]=base[0];values[i+2]=base[2];}
    accessor.setArray(values);
   }
  }
 }
}
for(const extension of document.getRoot().listExtensionsUsed()){
 if(['EXT_meshopt_compression','KHR_mesh_quantization'].includes(extension.extensionName))extension.dispose();
}
await document.transform(prune(),unpartition());
await io.write(output,document);
console.log(JSON.stringify({output,animations:document.getRoot().listAnimations().map(a=>a.getName())}));
