// Encode the PNG maps to KTX2 (Basis Universal) with mipmaps.
// BaseColor: ETC1S (transcodes to BC1/ETC1 on GPU: smallest memory).
// Normal + ORM: UASTC (transcodes to BC7/ASTC: keeps normals clean), RDO + Zstd.
import { createRequire } from "module";
import { readFileSync, writeFileSync } from "fs";
const require = createRequire(process.argv[2] + "/");
const { encodeToKTX2 } = await import(process.argv[2] + "/node_modules/ktx2-encoder/dist/node/index.js");
const sharp = require("sharp");

const dir = process.argv[3];
const imageDecoder = async (buf) => {
  const { data, info } = await sharp(buf).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { data: new Uint8Array(data), width: info.width, height: info.height };
};
const jobs = [
  ["BaseColor", { isUASTC: false, isInputSRGB: true, isPerceptual: true, qualityLevel: 230, compressionLevel: 3 }],
  ["Normal", { isUASTC: true, isNormalMap: true, isInputSRGB: false, isPerceptual: false, rdoUASTC: true, rdoQualityLevel: 1, needSupercompression: true }],
  ["ORM", { isUASTC: true, isInputSRGB: false, isPerceptual: false, rdoUASTC: true, rdoQualityLevel: 1.5, needSupercompression: true }],
];
for (const [name, opt] of jobs) {
  const src = readFileSync(`${dir}/T_DungeonFloor_${name}.png`);
  const t = Date.now();
  const out = await encodeToKTX2(new Uint8Array(src), { generateMipmap: true, imageDecoder, ...opt });
  writeFileSync(`${dir}/T_DungeonFloor_${name}.ktx2`, out);
  console.log(name, (out.length / 1e6).toFixed(2), "MB", ((Date.now() - t) / 1000).toFixed(1), "s");
}
