#!/usr/bin/env node
// 사용: node apply.js                 git 폴더에 있는 앱 모두에 versions.json 을 되박는다
//       node apply.js --check         다른 값만 보고, 있으면 종료 코드 1. 앱별 판 표도 찍는다
//       node apply.js [--check] 폴더  앱 하나만
const fs = require('fs');
const os = require('os');
const path = require('path');

const V = JSON.parse(fs.readFileSync(path.join(__dirname, 'versions.json'), 'utf8'));
const args = process.argv.slice(2);
const check = args.includes('--check');
const only = args.find(arg => !arg.startsWith('--'));
const GIT = path.join(os.homedir(), 'git');

const read = file => fs.readFileSync(file, 'utf8');
const lf = text => text.replace(/\r\n/g, '\n');
const esc = text => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const quote = value => (typeof value === 'number' ? String(value) : `'${value}'`);

function edit(root, name, change, diffs) {
  const file = path.join(root, name);
  if (!fs.existsSync(file)) return diffs.push(`${name} 없음`);
  const before = read(file);
  const after = change(before, what => diffs.push(`${name} ${what}`));
  if (after !== before && !check) fs.writeFileSync(file, after);
}

function set(text, pattern, value, say, label) {
  return text.replace(pattern, (all, head, old, tail) => {
    if (old !== value) say(`${label} ${old} → ${value}`);
    return head + value + (typeof tail === 'string' ? tail : '');
  });
}

function wrapper(text, say) {
  let next = set(text, /(distributions\/gradle-)([\d.]+)(-\w+\.zip)/, V.gradle, say, 'gradle');
  if (/^distributionSha256Sum=/m.test(next)) return set(next, /^(distributionSha256Sum=)(\w+)/m, V.gradleSha256, say, 'sha256');
  say('sha256 없음');
  return next.replace(/^distributionUrl=/m, `distributionSha256Sum=${V.gradleSha256}\ndistributionUrl=`);
}

function plugins(text, say) {
  if (!text.includes('com.android.tools.build:gradle:')) say('AGP 자리 없음');
  const next = set(text, /(com\.android\.tools\.build:gradle:)([\w.-]+)/, V.agp, say, 'agp');
  return set(next, /(com\.google\.gms:google-services:)([\w.-]+)/, V.googleServices, say, 'google-services');
}

function variables(text, say) {
  for (const key of ['minSdkVersion', 'compileSdkVersion', 'targetSdkVersion']) if (!new RegExp(`\\b${key} =`).test(text)) say(`${key} 없음`);
  return text.replace(/^(\s*)(\w+)( = )(.+?)(\r?)$/gm, (all, space, key, mid, old, end) => {
    if (!(key in V.variables)) {
      say(`${key} 정본에 없음`);
      return all;
    }
    const value = quote(V.variables[key]);
    if (old !== value) say(`${key} ${old} → ${value}`);
    return space + key + mid + value + end;
  });
}

function npm(text, say) {
  let next = text;
  for (const [name, value] of Object.entries(V.npm)) next = set(next, new RegExp(`("${esc(name)}": *")([^"]*)(")`), value, say, name);
  return next;
}

function app(root) {
  const diffs = [];
  edit(root, 'android/gradle/wrapper/gradle-wrapper.properties', wrapper, diffs);
  edit(root, 'android/build.gradle', plugins, diffs);
  edit(root, 'android/variables.gradle', variables, diffs);
  if (fs.existsSync(path.join(root, 'package.json'))) edit(root, 'package.json', npm, diffs);
  for (const [from, to] of [['gradlew', 'gradlew'], ['gradlew.bat', 'gradlew.bat'], ['gradle-wrapper.jar', 'gradle/wrapper/gradle-wrapper.jar']]) {
    const source = path.join(__dirname, 'wrapper', from);
    const target = path.join(root, 'android', to);
    const as = from.endsWith('.jar') ? 'latin1' : 'utf8';
    const same = fs.existsSync(target) && lf(fs.readFileSync(source, as)) === lf(fs.readFileSync(target, as));
    if (same) continue;
    diffs.push(`android/${to} 다름`);
    if (check) continue;
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.copyFileSync(source, target);
  }
  return diffs;
}

function find(root, name, pattern) {
  const file = path.join(root, name);
  return (fs.existsSync(file) && read(file).match(pattern)?.[1]) || '-';
}

const row = root => [
  find(root, 'android/gradle/wrapper/gradle-wrapper.properties', /gradle-([\d.]+)-/),
  fs.existsSync(path.join(root, 'toolchain/versions.json'))
    ? find(root, 'toolchain/versions.json', /"agp_version": "([^"]+)"/)
    : find(root, 'android/build.gradle', /build:gradle:([\d.]+)/),
  ...['minSdk', 'compileSdk', 'targetSdk'].map(key => {
    const from = fs.existsSync(path.join(root, 'android/variables.gradle')) ? 'android/variables.gradle' : 'android/build.gradle';
    return find(root, from, new RegExp(`${key}Version = (\\d+)`));
  }),
  find(root, 'package.json', /"(?:@capacitor\/core|react-native)": "([^"]+)"/),
];

const roots = only ? [path.resolve(only)] : V.apps.map(name => path.join(GIT, name));
let bad = 0;

if (!only) {
  const image = read(path.join(__dirname, '../images/android/Dockerfile'));
  for (const part of V.sdk.filter(part => !image.includes(`"${part}"`))) {
    console.log(`다름 images/android/Dockerfile ${part} 없음`);
    bad++;
  }
}
for (const root of roots) {
  if (!fs.existsSync(root)) {
    console.log(`건너뜀 ${root}`);
    continue;
  }
  const diffs = app(root);
  bad += diffs.length;
  diffs.forEach(diff => console.log(`${check ? '다름' : '고침'} ${path.basename(root)} ${diff}`));
}
if (!only) {
  console.log(['\n앱'.padEnd(19), 'Gradle'.padEnd(8), 'AGP'.padEnd(8), 'min'.padEnd(4), 'comp'.padEnd(5), 'targ'.padEnd(5), 'Capacitor/RN'].join(' '));
  for (const root of [...roots, ...V.reactNative.map(name => path.join(GIT, name))].filter(fs.existsSync)) {
    const [gradle, agp, min, compile, target, frame] = row(root);
    console.log([path.basename(root).padEnd(18), gradle.padEnd(8), agp.padEnd(8), min.padEnd(4), compile.padEnd(5), target.padEnd(5), frame].join(' '));
  }
}
if (!bad) console.log('정본과 같음');
else if (check) process.exit(1);