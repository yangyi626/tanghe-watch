/** Decode meshopt/quantized deliveries into standard glTF for Godot 4.5. */
import {createRequire} from 'node:module';
import {pathToFileURL} from 'node:url';
import path from 'node:path';
const require=createRequire(path.resolve(process.env.TANGHE_ASSET_TOOLS || 'tools', 'package.json'));
const {NodeIO}=await import(pathToFileURL(require.resolve('@gltf-transform/core')));
const {ALL_EXTENSIONS}=await import(pathToFileURL(require.resolve('@gltf-transform/extensions')));
const {dequantize}=await import(pathToFileURL(require.resolve('@gltf-transform/functions')));
const {MeshoptDecoder}=await import(pathToFileURL(require.resolve('meshoptimizer')));
await MeshoptDecoder.ready;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const [input,output]=process.argv.slice(2);
if(!input || !output)throw new Error('Usage: node tools/normalize_glb.mjs input.glb output.glb');
const document=await io.read(input);
await document.transform(dequantize());
for(const extension of document.getRoot().listExtensionsUsed()) {
  if(['EXT_meshopt_compression','KHR_mesh_quantization'].includes(extension.extensionName))extension.dispose();
}
await io.write(output,document);
console.log(JSON.stringify({file:output,meshes:document.getRoot().listMeshes().length,skins:document.getRoot().listSkins().length}));
