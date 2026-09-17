const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

async function harness(reducedMotion = false) {
  const events = [], created = [], callbacks = {};
  const mapElement = {clientWidth:390, clientHeight:300};
  let camera, script;
  class FakeMap {
    constructor(element, options) { camera = this; this.options = options; }
    panTo(position) { this.position = position; this.animated = true; }
    setCenter(position) { this.position = position; this.animated = false; }
    moveCamera(value) { this.position = value.center; this.animated = false; }
    fitBounds(bounds) { this.bounds = bounds; }
    getZoom() { return 11; }
    setZoom() {}
  }
  class Bounds {
    points = [];
    extend(p) { this.points.push(p); }
    isEmpty() { return !this.points.length; }
    getNorthEast() { return {lat:()=>32,lng:()=>75}; }
    getSouthWest() { return {lat:()=>31,lng:()=>74}; }
    getCenter() { return {lat:31.5,lng:74.5}; }
  }
  class Marker {
    constructor(options) { Object.assign(this,options);created.push(this); }
    addListener(event, callback) { this.click = callback; }
  }
  const sandbox = {
    URLSearchParams, console:{},
    AutiSenseMap:{postMessage:message=>events.push(JSON.parse(message))},
    document:{body:{style:{}},getElementById:()=>mapElement,createElement:()=>({}),head:{append:value=>{script=value;}}},
    google:{maps:{Map:FakeMap,LatLngBounds:Bounds,
      importLibrary:async()=>{},
      event:{addListenerOnce:(_,event,fn)=>{callbacks[event]=fn;}},
      marker:{AdvancedMarkerElement:Marker,PinElement:class {constructor(options){this.element=options;}}},
    }},
    addEventListener:()=>{},
  };
  sandbox.window=sandbox;
  const template=fs.readFileSync('assets/referral/map.html','utf8');
  assert.equal(template.includes('test-placeholder'),false);
  const source=template.match(/<script>([\s\S]*?)<\/script>/)[1]
    .replace('__AUTISENSE_CONFIG__',JSON.stringify({key:'test-placeholder',language:'ur',dark:true,reducedMotion,locationLabel:'Test location'}));
  vm.createContext(sandbox);vm.runInContext(source,sandbox);
  await sandbox.initAutiSenseMap();callbacks.tilesloaded();
  return {sandbox,events,created,camera,script};
}
test('Generated loader uses HTTPS and reports ready without exposing credentials',async()=>{
  const h=await harness();const url=new URL(h.script.src);
  assert.equal(url.origin,'https://maps.googleapis.com');assert.equal(url.searchParams.get('language'),'ur');
  assert.equal(h.camera.options.colorScheme,'DARK');
  assert.deepEqual(h.events.filter(e=>e.type==='ready'),[{type:'ready'}]);
  assert.deepEqual(h.events.filter(e=>e.type==='stage').map(e=>e.id),
    ['bridge','script-request','script-loaded','marker-ready','map-created']);
});
test('Actual JS bridge preserves marker/list IDs and removes obsolete markers',async()=>{
  const h=await harness();
  h.sandbox.updateScene({places:[{id:'test-id',name:'Offline fixture',lat:31.5,lng:74.5}],position:null,selected:null});
  const marker=h.created[0];marker.click();
  assert.deepEqual(h.events.at(-1),{type:'select',id:'test-id'});
  assert.equal(marker.zIndex,10);assert.equal(marker.content.background,'#315EFB');
  h.sandbox.updateScene({places:[],position:null,selected:null});
  assert.equal(marker.map,null);
});
test('Reduced-motion selection uses immediate camera changes and location context',async()=>{
  const h=await harness(true);
  h.sandbox.updateScene({places:[{id:'test-id',name:'Offline fixture',lat:31.5,lng:74.5}],position:{lat:31.4,lng:74.4},selected:'test-id'});
  assert.equal(h.created.length,2);assert.equal(h.camera.animated,false);
  assert.equal(h.created[0].title,'Test location');
});
test('Authentication and script failures emit only a fixed error event',async()=>{
  const h=await harness();h.sandbox.gm_authFailure();h.script.onerror();
  assert.deepEqual(h.events.filter(e=>e.type==='error'),[{type:'error',id:'auth'},{type:'error',id:'script'}]);
});
