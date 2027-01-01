const fs=require('fs'),assert=require('assert');
const css=fs.readFileSync(__dirname+'/../renderer/app.css','utf8');
assert(css.includes('BUILD 2102 Poster'));
assert(css.includes('map_backdrop_home.webp'));
assert(css.includes('content-visibility:auto'));
assert(!css.slice(css.indexOf('BUILD 2102')).includes('backdrop-filter:'));
const t=JSON.parse(fs.readFileSync(__dirname+'/../renderer/templates.json','utf8'));
for(const k in t) assert(t[k].includes('assets/logo.png'),k);
const pkg=JSON.parse(fs.readFileSync(__dirname+'/../package.json','utf8'));
assert.strictEqual(pkg.emberBuild, 2108); /* BUILD 2108 pin */
console.log('build2101 poster OK');
