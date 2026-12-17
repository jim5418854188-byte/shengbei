#!/usr/bin/env node
/**
 * 筊杯（圣杯）建模脚本：生成一个真正的 3D 模型文件 Resources/jiaobei.glb。
 *
 * 产出：
 *   Resources/jiaobei.glb          —— App 打包用的模型（Swift 端用 CupModelLoader 解析）
 *   preview/models/jiaobei.glb.js  —— 同一份字节的 base64 包装，预览在 file:// 下也能加载
 *
 * 模型内容：
 *   - 网格：月牙形杯身，外缘是标准圆、内缘收出杏仁缺口；截面一侧平（平面，中间刻一道浅槽）、
 *           一侧隆起（凸面），两端收尖。细分 192 × 112。
 *   - UV：u 沿杯身长度，v 绕截面一圈（接缝处多一列顶点，避免贴图拉伸）。
 *   - 顶点色：烘焙的 AO（刻槽、缺口一侧、收尖处更暗）。
 *   - 贴图（全部程序化烘焙，内嵌在 GLB 里）：
 *       baseColor  灰度木纹细节，与材质颜色相乘（换颜色不用换贴图）
 *       ORM        R=遮蔽(恒 1) / G=粗糙度 / B=金属度(0)
 *       normal     木纹微起伏
 *   - 材质：PBR + KHR_materials_clearcoat（漆面清漆层）。
 *
 * 坐标系与 preview / CupMeshBuilder 完全一致：原点在杯身最厚处（旋转中心），
 * 角度 0 时平面朝上、凸面朝下，所以场景里的摆放、翻转逻辑不用改。
 */
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.resolve(__dirname, '..');

// ---------- 形状参数（与 CupMeshBuilder.swift / preview 保持一致） ----------
const RO = 1.0;                 // 外缘半径
const TH = (85 * Math.PI) / 180; // 单只杯子覆盖的半角
const A = 0.38;                 // 最厚处的径向半宽
const HC = 0.27;                // 凸面厚度
const HF = 0.15;                // 平面厚度
const P = 0.78;                 // 收尖指数：越接近 1，两端越圆钝（不再是刀锋尖）
const GROOVE = 0.017;           // 平面中央浅槽深度
const CX = RO - A;              // 旋转中心到圆环中心的距离
const YOFF = (HF - HC) / 2;

const NS = 192;                 // 脊线方向细分
const NP = 112;                 // 截面方向细分
const COLS = NP + 1;            // +1：接缝处重复一列顶点，UV 才能连续

const smoothstep = (a, b, x) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};

// ---------- 网格 ----------
function buildMesh() {
  const vcount = (NS + 1) * COLS;
  const pos = new Float32Array(vcount * 3);
  const uv = new Float32Array(vcount * 2);
  const col = new Uint8Array(vcount * 4);

  for (let i = 0; i <= NS; i++) {
    const s = i / NS;
    const th = -TH + 2 * TH * s;
    const w = Math.pow(Math.max(0, Math.sin(Math.PI * s)), P);
    const a = A * w, hc = HC * w, hf = HF * w, rs = RO - a;
    const nx = -Math.cos(th), nz = Math.sin(th);
    const grooveSpan = smoothstep(0.12, 0.32, s) * (1 - smoothstep(0.68, 0.88, s));

    for (let j = 0; j <= NP; j++) {
      const v = i * COLS + j;
      const ph = (j / NP) * Math.PI * 2;
      const c = Math.cos(ph), sn = Math.sin(ph);
      let y = sn >= 0 ? hf * Math.pow(sn, 0.55) : -hc * Math.pow(-sn, 0.9);
      const g = sn > 0 ? Math.exp(-Math.pow((ph - Math.PI / 2) / 0.09, 2)) * grooveSpan : 0;
      y -= GROOVE * w * g;

      pos[v * 3] = rs * nx + a * c * nx + CX;
      pos[v * 3 + 1] = y - YOFF;
      pos[v * 3 + 2] = rs * nz + a * c * nz;

      uv[v * 2] = s;
      uv[v * 2 + 1] = j / NP;

      // 顶点 AO：刻槽里、朝向缺口的一侧、收尖处更暗
      const inner = Math.max(0, -c);
      let ao = 1 - 0.34 * g - 0.09 * inner * w - 0.10 * (1 - w);
      ao *= 0.95 + 0.05 * Math.abs(sn);
      const byte = Math.max(0, Math.min(255, Math.round(ao * 255)));
      col[v * 4] = byte; col[v * 4 + 1] = byte; col[v * 4 + 2] = byte; col[v * 4 + 3] = 255;
    }
  }

  // 三角形
  const indices = new Uint16Array(NS * NP * 6);
  let k = 0;
  for (let i = 0; i < NS; i++) {
    for (let j = 0; j < NP; j++) {
      const v0 = i * COLS + j, v1 = v0 + 1;
      const v2 = v0 + COLS, v3 = v2 + 1;
      indices[k++] = v0; indices[k++] = v2; indices[k++] = v1;
      indices[k++] = v1; indices[k++] = v2; indices[k++] = v3;
    }
  }

  // 用带符号体积保证绕序朝外
  const tri = (a, b, c) => {
    const ax = pos[a * 3], ay = pos[a * 3 + 1], az = pos[a * 3 + 2];
    const bx = pos[b * 3], by = pos[b * 3 + 1], bz = pos[b * 3 + 2];
    const cx = pos[c * 3], cy = pos[c * 3 + 1], cz = pos[c * 3 + 2];
    return [
      ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx),
      (by - ay) * (cz - az) - (bz - az) * (cy - ay),
      (bz - az) * (cx - ax) - (bx - ax) * (cz - az),
      (cx - ax) * (by - ay) - (cy - ay) * (bx - ax),
    ];
  };
  let vol = 0;
  for (let t = 0; t < indices.length; t += 3) vol += tri(indices[t], indices[t + 1], indices[t + 2])[0];
  if (vol < 0) {
    for (let t = 0; t < indices.length; t += 3) {
      const tmp = indices[t + 1]; indices[t + 1] = indices[t + 2]; indices[t + 2] = tmp;
    }
    vol = -vol;
  }

  // 法线：面积加权累加
  const nor = new Float32Array(vcount * 3);
  for (let t = 0; t < indices.length; t += 3) {
    const f = tri(indices[t], indices[t + 1], indices[t + 2]);
    for (let m = 0; m < 3; m++) {
      const vi = indices[t + m] * 3;
      nor[vi] += f[1]; nor[vi + 1] += f[2]; nor[vi + 2] += f[3];
    }
  }
  // 接缝那一列与第 0 列位置相同：法线取平均，避免出现一道折痕
  for (let i = 0; i <= NS; i++) {
    const a = (i * COLS) * 3, b = (i * COLS + NP) * 3;
    for (let m = 0; m < 3; m++) { const sum = nor[a + m] + nor[b + m]; nor[a + m] = sum; nor[b + m] = sum; }
  }
  const normalize = (vi) => {
    const x = nor[vi * 3], y = nor[vi * 3 + 1], z = nor[vi * 3 + 2];
    const len = Math.sqrt(x * x + y * y + z * z);
    if (len < 1e-9) return false;
    nor[vi * 3] = x / len; nor[vi * 3 + 1] = y / len; nor[vi * 3 + 2] = z / len;
    return true;
  };
  for (let v = 0; v < vcount; v++) {
    if (normalize(v)) continue;
    // 收尖处三角形退化：借用相邻一圈的法线
    const row = Math.floor(v / COLS);
    const near = row === 0 ? v + COLS : v - COLS;
    nor[v * 3] = nor[near * 3]; nor[v * 3 + 1] = nor[near * 3 + 1]; nor[v * 3 + 2] = nor[near * 3 + 2];
    if (!normalize(v)) { nor[v * 3] = 0; nor[v * 3 + 1] = 0; nor[v * 3 + 2] = row === 0 ? -1 : 1; }
  }

  let min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let v = 0; v < vcount; v++) {
    for (let m = 0; m < 3; m++) {
      const val = pos[v * 3 + m];
      if (val < min[m]) min[m] = val;
      if (val > max[m]) max[m] = val;
    }
  }
  return { vcount, pos, nor, uv, col, indices, min, max, volume: vol };
}

// ---------- 程序化木纹 ----------
function hash2(ix, iy, seed) {
  let h = Math.imul(ix, 374761393) ^ Math.imul(iy, 668265263) ^ Math.imul(seed, 1442695041);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
// 值噪声；y 方向按 wrapY 周期（保证贴图在 v 方向首尾相接）
function vnoise(x, y, wrapY, seed) {
  const ix = Math.floor(x), iy = Math.floor(y);
  const fx = x - ix, fy = y - iy;
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const y0 = ((iy % wrapY) + wrapY) % wrapY, y1 = (y0 + 1) % wrapY;
  const a = hash2(ix, y0, seed), b = hash2(ix + 1, y0, seed);
  const c = hash2(ix, y1, seed), d = hash2(ix + 1, y1, seed);
  const top = a + (b - a) * sx, bottom = c + (d - c) * sx;
  return top + (bottom - top) * sy;
}
// 木纹：纹理沿杯身长度方向（u）延伸，v 方向是年轮的横向切面。
// 频率压低、并用低频噪声把年轮扭弯，避免变成等距的「拉丝金属」细条纹。
function grain(u, v) {
  const warp = vnoise(u * 2.2, v * 3, 3, 10);          // 大尺度弯曲
  const n2 = vnoise(u * 3, v * 6, 6, 11);
  const n1 = vnoise(u * 5, v * 20, 20, 12);
  const n3 = vnoise(u * 12, v * 42, 42, 13);
  const rings = 0.5 + 0.5 * Math.sin(2 * Math.PI * (v * 4 + 3.0 * warp + 0.8 * n2));
  return 0.30 * n1 + 0.34 * Math.pow(rings, 1.3) + 0.24 * n2 + 0.12 * n3;
}

// ---------- PNG 编码（只用 Node 自带 zlib） ----------
const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function pngChunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(body));
  return Buffer.concat([len, body, crc]);
}
function encodePNG(width, height, channels, data) {
  const stride = width * channels;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0;
    Buffer.from(data.buffer, data.byteOffset + y * stride, stride).copy(raw, y * (stride + 1) + 1);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0); ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; ihdr[9] = channels === 1 ? 0 : 2; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    pngChunk('IHDR', ihdr),
    pngChunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

function buildTextures(size) {
  const W = size, H = size;
  const height = new Float32Array(W * H);
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const u = x / W, v = y / H;
      height[y * W + x] = 0.8 * grain(u, v) + 0.2 * vnoise(u * 40, v * 160, 160, 21);
    }
  }
  const base = new Uint8Array(W * H);
  const orm = new Uint8Array(W * H * 3);
  const normal = new Uint8Array(W * H * 3);
  const K = 2.3; // 法线强度：让木纹微起伏在哑光表面上也能读出来，但不至于像锉刀
  for (let y = 0; y < H; y++) {
    const ym = (y - 1 + H) % H, yp = (y + 1) % H;
    for (let x = 0; x < W; x++) {
      const xm = Math.max(0, x - 1), xp = Math.min(W - 1, x + 1);
      const h = height[y * W + x];
      // 木纹明暗拉得更开：真实老木/漆木有深浅年轮，不是均匀一色
      base[y * W + x] = Math.round(255 * Math.min(1, 0.70 + 0.30 * h));
      const o = (y * W + x) * 3;
      orm[o] = 255;
      // 粗糙度：整体偏哑光，让高光是一层柔和的渐变而不是镜面条带
      orm[o + 1] = Math.round(255 * (0.52 + 0.20 * (1 - h)));
      orm[o + 2] = 0;
      const dhdu = (height[y * W + xp] - height[y * W + xm]) * 0.5;
      const dhdv = (height[yp * W + x] - height[ym * W + x]) * 0.5;
      let nx = -dhdu * K, ny = -dhdv * K, nz = 1;
      const len = Math.sqrt(nx * nx + ny * ny + nz * nz);
      nx /= len; ny /= len; nz /= len;
      normal[o] = Math.round((nx * 0.5 + 0.5) * 255);
      normal[o + 1] = Math.round((ny * 0.5 + 0.5) * 255);
      normal[o + 2] = Math.round((nz * 0.5 + 0.5) * 255);
    }
  }
  return {
    width: W, height: H,
    base: encodePNG(W, H, 1, base),
    orm: encodePNG(W, H, 3, orm),
    normal: encodePNG(W, H, 3, normal),
  };
}

// ---------- GLB 写出 ----------
function writeGLB(mesh, tex) {
  const chunks = [];
  let offset = 0;
  const bufferViews = [];
  const accessors = [];

  const addView = (buf, target) => {
    const pad = (4 - (offset % 4)) % 4;
    if (pad) { chunks.push(Buffer.alloc(pad)); offset += pad; }
    const view = { buffer: 0, byteOffset: offset, byteLength: buf.length };
    if (target) view.target = target;
    bufferViews.push(view);
    chunks.push(buf);
    offset += buf.length;
    return bufferViews.length - 1;
  };
  const addAccessor = (view, componentType, count, type, extra) => {
    accessors.push(Object.assign({ bufferView: view, componentType, count, type }, extra || {}));
    return accessors.length - 1;
  };
  const bufOf = (typed) => Buffer.from(typed.buffer, typed.byteOffset, typed.byteLength);

  const aPos = addAccessor(addView(bufOf(mesh.pos), 34962), 5126, mesh.vcount, 'VEC3',
    { min: mesh.min, max: mesh.max });
  const aNor = addAccessor(addView(bufOf(mesh.nor), 34962), 5126, mesh.vcount, 'VEC3');
  const aUv = addAccessor(addView(bufOf(mesh.uv), 34962), 5126, mesh.vcount, 'VEC2');
  const aCol = addAccessor(addView(bufOf(mesh.col), 34962), 5121, mesh.vcount, 'VEC4', { normalized: true });
  const aIdx = addAccessor(addView(bufOf(mesh.indices), 34963), 5123, mesh.indices.length, 'SCALAR');

  const images = [];
  const textures = [];
  [['jiaobei_base', tex.base], ['jiaobei_orm', tex.orm], ['jiaobei_normal', tex.normal]].forEach(([name, data]) => {
    const view = addView(data, undefined);
    images.push({ bufferView: view, mimeType: 'image/png', name });
    textures.push({ sampler: 0, source: images.length - 1 });
  });

  const bin = Buffer.concat(chunks);
  const json = {
    asset: { version: '2.0', generator: 'shengbei tools/build_cup_model.js' },
    extensionsUsed: ['KHR_materials_clearcoat'],
    scene: 0,
    scenes: [{ name: 'Scene', nodes: [0] }],
    nodes: [{ name: 'Jiaobei', mesh: 0 }],
    meshes: [{
      name: 'JiaobeiCup',
      primitives: [{
        attributes: { POSITION: aPos, NORMAL: aNor, TEXCOORD_0: aUv, COLOR_0: aCol },
        indices: aIdx,
        material: 0,
        mode: 4,
      }],
    }],
    materials: [{
      name: 'JiaobeiLacquer',
      pbrMetallicRoughness: {
        // 线性空间的朱红漆；贴图只提供明暗细节，所以换颜色不用换贴图
        baseColorFactor: [0.46, 0.022, 0.015, 1],
        baseColorTexture: { index: 0 },
        metallicFactor: 0,
        roughnessFactor: 1,
        metallicRoughnessTexture: { index: 1 },
      },
      occlusionTexture: { index: 1, strength: 1 },
      normalTexture: { index: 2, scale: 0.55 },
      // 清漆收得很轻：真实筊杯是打磨过的木 / 陶，不是钢琴烤漆，镜面高光会显出塑料感
      extensions: { KHR_materials_clearcoat: { clearcoatFactor: 0.28, clearcoatRoughnessFactor: 0.42 } },
    }],
    textures,
    images,
    samplers: [{ magFilter: 9729, minFilter: 9987, wrapS: 10497, wrapT: 10497 }],
    accessors,
    bufferViews,
    buffers: [{ byteLength: bin.length }],
  };

  let jsonBuf = Buffer.from(JSON.stringify(json), 'utf8');
  const jsonPad = (4 - (jsonBuf.length % 4)) % 4;
  if (jsonPad) jsonBuf = Buffer.concat([jsonBuf, Buffer.alloc(jsonPad, 0x20)]);
  const binPad = (4 - (bin.length % 4)) % 4;
  const binBuf = binPad ? Buffer.concat([bin, Buffer.alloc(binPad)]) : bin;

  const header = Buffer.alloc(12);
  header.writeUInt32LE(0x46546c67, 0); // 'glTF'
  header.writeUInt32LE(2, 4);
  header.writeUInt32LE(12 + 8 + jsonBuf.length + 8 + binBuf.length, 8);
  const jsonHead = Buffer.alloc(8);
  jsonHead.writeUInt32LE(jsonBuf.length, 0);
  jsonHead.writeUInt32LE(0x4e4f534a, 4); // 'JSON'
  const binHead = Buffer.alloc(8);
  binHead.writeUInt32LE(binBuf.length, 0);
  binHead.writeUInt32LE(0x004e4942, 4); // 'BIN\0'

  return Buffer.concat([header, jsonHead, jsonBuf, binHead, binBuf]);
}

// ---------- 回读校验（和 Swift 端 CupModelLoader 走同一套解析逻辑） ----------
function readGLB(buf) {
  if (buf.readUInt32LE(0) !== 0x46546c67) throw new Error('不是 GLB 文件');
  if (buf.readUInt32LE(4) !== 2) throw new Error('只支持 glTF 2.0');
  let p = 12, json = null, bin = null;
  while (p < buf.length) {
    const len = buf.readUInt32LE(p), type = buf.readUInt32LE(p + 4);
    const data = buf.subarray(p + 8, p + 8 + len);
    if (type === 0x4e4f534a) json = JSON.parse(data.toString('utf8'));
    else if (type === 0x004e4942) bin = data;
    p += 8 + len;
  }
  if (!json || !bin) throw new Error('缺少 JSON 或 BIN 块');
  const prim = json.meshes[0].primitives[0];
  const read = (index) => {
    const acc = json.accessors[index];
    const view = json.bufferViews[acc.bufferView];
    // bin 本身就是 buffer 0 的起始视图，偏移从它算起
    const start = (view.byteOffset || 0) + (acc.byteOffset || 0);
    const comps = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }[acc.type];
    const size = { 5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4 }[acc.componentType];
    const stride = view.byteStride || comps * size;
    const out = [];
    for (let i = 0; i < acc.count; i++) {
      const row = [];
      for (let c = 0; c < comps; c++) {
        const o = start + i * stride + c * size;
        if (acc.componentType === 5126) row.push(bin.readFloatLE(o));
        else if (acc.componentType === 5123) row.push(bin.readUInt16LE(o));
        else if (acc.componentType === 5125) row.push(bin.readUInt32LE(o));
        else if (acc.componentType === 5121) row.push(bin.readUInt8(o) / 255);
        else throw new Error('不支持的 componentType ' + acc.componentType);
      }
      out.push(row);
    }
    return out;
  };
  const positions = read(prim.attributes.POSITION);
  const normals = read(prim.attributes.NORMAL);
  const indices = read(prim.indices).map((r) => r[0]);
  return { json, positions, normals, indices };
}

// ---------- 主流程 ----------
const mesh = buildMesh();
const tex = buildTextures(512);
const glb = writeGLB(mesh, tex);

// 回读校验
const back = readGLB(glb);
const maxIndex = back.indices.reduce((m, v) => Math.max(m, v), 0);
const checks = [
  ['顶点数量一致', back.positions.length === mesh.vcount],
  ['索引数量一致', back.indices.length === mesh.indices.length],
  ['索引未越界', maxIndex < mesh.vcount],
  ['法线为单位向量', back.normals.every((n) => Math.abs(Math.hypot(n[0], n[1], n[2]) - 1) < 1e-3)],
  ['位置回读一致', Math.abs(back.positions[1000][0] - mesh.pos[3000]) < 1e-6],
  ['体积为正（绕序朝外）', mesh.volume > 0],
];
let ok = true;
for (const [name, pass] of checks) {
  if (!pass) ok = false;
  console.log((pass ? '  ✓ ' : '  ✗ ') + name);
}
if (!ok) { console.error('模型校验失败，未写出文件'); process.exit(1); }

const glbPath = path.join(ROOT, 'Resources', 'jiaobei.glb');
fs.mkdirSync(path.dirname(glbPath), { recursive: true });
fs.writeFileSync(glbPath, glb);

const previewDir = path.join(ROOT, 'preview', 'models');
fs.mkdirSync(previewDir, { recursive: true });
fs.writeFileSync(path.join(previewDir, 'jiaobei.glb.js'),
  '/* 由 tools/build_cup_model.js 生成：Resources/jiaobei.glb 的 base64 包装，供 file:// 下的预览加载 */\n' +
  'window.JIAOBEI_GLB_B64 = "' + glb.toString('base64') + '";\n');

console.log(`顶点 ${mesh.vcount} · 三角形 ${mesh.indices.length / 3} · 贴图 ${tex.width}×${tex.height} ×3`);
console.log(`体积 ${mesh.volume.toFixed(3)} · 包围盒 x[${mesh.min[0].toFixed(2)}, ${mesh.max[0].toFixed(2)}] y[${mesh.min[1].toFixed(2)}, ${mesh.max[1].toFixed(2)}] z[${mesh.min[2].toFixed(2)}, ${mesh.max[2].toFixed(2)}]`);
console.log(`写出 ${path.relative(ROOT, glbPath)}（${(glb.length / 1024).toFixed(0)} KB）`);
console.log(`写出 ${path.relative(ROOT, path.join(previewDir, 'jiaobei.glb.js'))}（${(fs.statSync(path.join(previewDir, 'jiaobei.glb.js')).size / 1024).toFixed(0)} KB）`);
