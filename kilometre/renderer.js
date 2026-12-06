// All coordinates use a right-facing 600 × 230 artboard. The tyre baseline is y=197.
function renderCar(car, options = {}) {
  const i = car.style, b = car.body;
  const profiles = {h:[65,115,211,306,77],s:[35,173,254,336,83],c:[34,171,274,348,88],f:[30,137,262,337,89],m:[38,206,285,375,92],r:[40,210,281,350,98],v:[58,90,197,345,57],w:[39,99,206,345,74],u:[40,248,267,342,80]};
  const [tail, pillar, roof, wind, height] = profiles[b];
  const rear=tail+66+(i*7%13), front=431+(i*3%14), top=height+i*5%9-4;
  const belt=127+i%5, rearGlass=b==='u'?pillar-4:pillar+6, rearDeck=b==='u'?pillar-8:tail+12;
  const colors=['#db4433','#14887c','#e09a23','#5497ad','#b9c5c4','#6968bd','#71a553','#c45776'];
  const hex=(v,def)=>/^#[\da-f]{6}$/i.test(v)?v:def;
  const paint=hex(options.paint,colors[i%colors.length]), rim=hex(options.rimColor,'#d0c9ad');
  const spokes=({mesh:15,split:10,classic:5,disc:4})[options.rim]||6;
  const drop=options.low?7:0, wide=options.kit==='wide', wing=options.wing??(i%4===0);
  const pillarX=roof+4, doorEnd=wind+17, four=['s','v','w'].includes(b)||car.model.includes('Myvi');
  const suffix='k'+i+'-', ref=id=>'url(#'+suffix+id+')';
  const wheel=x=>`<g transform="translate(${x} 167)"><circle r="30" fill="#13181d" stroke="#30353a" stroke-width="3"/><circle r="24" fill="#222b31" stroke="#090d10" stroke-width="3"/><circle r="19" fill="#606569"/><circle r="16" fill="#323638" stroke="#878884"/><path d="M10 -13q11 9 4 18l-5 -1z" fill="#d95730"/>${Array.from({length:spokes},(_,n)=>`<path d="M-2 -3 -3 -18 1 -20 3 -5Z" transform="rotate(${n*360/spokes})" fill="${rim}"/>`).join('')}<circle r="6" fill="${rim}" stroke="#555"/><circle r="2.4" fill="#20272c"/></g>`;
  const shell=`M${tail} 159 L${tail+2} 135 Q${tail+4} ${belt} ${rearDeck} ${belt-2} L${pillar} ${top+8} Q${pillar+5} ${top} ${pillar+19} ${top} L${roof} ${top-1} Q${roof+11} ${top-1} ${roof+24} ${top+6} L${wind+16} ${belt-5} Q${front+12} ${belt-5} 497 ${belt+4} L515 ${belt+14} L520 160 L517 175 L${front+34} 178 Q${front+35} 139 ${front} 136 Q${front-34} 136 ${front-35} 178 L${rear+35} 178 Q${rear+34} 136 ${rear} 136 Q${rear-34} 136 ${rear-35} 176 L${tail} 169Z`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 230" role="img" aria-label="${car.make} ${car.model}"><defs><linearGradient id="${suffix}body" x2="0" y2="1" gradientUnits="objectBoundingBox"><stop stop-color="#fff"/><stop offset=".14" stop-color="${paint}"/><stop offset=".57" stop-color="${paint}"/><stop offset=".6" stop-color="#111820"/><stop offset=".63" stop-color="${paint}"/><stop offset="1" stop-color="#30343c"/></linearGradient><linearGradient id="${suffix}glass" x2=".75" y2="1"><stop stop-color="#9baeb2"/><stop offset=".35" stop-color="#425965"/><stop offset=".65" stop-color="#24343e"/><stop offset="1" stop-color="#15202b"/></linearGradient><clipPath id="${suffix}clip"><path d="${shell}"/></clipPath></defs><ellipse cx="281" cy="197" rx="251" ry="6" fill="#10141b" opacity=".22"/>${wheel(rear)}${wheel(front)}<g transform="translate(0 ${drop})">
  ${wing?`<path d="M${tail+16} ${belt}l-5 -15h4l8 15m6 0 -4 -15h3l8 15" fill="#333b40"/><path d="M${tail-7} ${belt-19}l49 2 -7 5 -42 -1z" fill="${paint}" stroke="#212830" stroke-width="2"/>`:''}
  <path d="${shell}" fill="${ref('body')}" stroke="#1d2731" stroke-width="2.2"/>
  <g clip-path="${ref('clip')}"><path d="M${tail} 140 Q235 133 514 141" stroke="white" opacity=".48" fill="none"/>${options.stripe?'<path d="M0 148L545 139 545 145 0 159Z" fill="#edead8"/><path d="M0 161L545 146" stroke="#272c32" stroke-width="2"/>':''}
  <path d="M${rearGlass} ${top+10}Q${pillar+14} ${top+3} ${roof} ${top+4}Q${roof+12} ${top+4} ${roof+22} ${top+10}L${wind+2} ${belt-8}L${b==='u'?pillar+4:Math.max(tail+17,pillar-48)} ${belt-7}Z" fill="${ref('glass')}" stroke="#222a31" stroke-width="3"/>
  <path d="M${pillarX-11} ${top+4}l-5 ${belt-top-12}" stroke="#26303a" stroke-width="6"/>
  <path d="M${wind+5} ${belt-5}q7 17 0 40l-5 4h-${Math.max(33,wind-pillarX+32)}q-8 -14 -7 -37" fill="none" stroke="#19242c" opacity=".66"/>
  ${four?`<path d="M${pillarX-16} ${belt-7}l-3 46" stroke="#28333b" fill="none"/><rect x="${pillarX-43}" y="${belt+3}" width="13" height="3" rx="1"/>`:''}
  <rect x="${pillarX-7}" y="${belt+3}" width="14" height="3" rx="1" fill="#343f44"/>
  <path d="M${wind-5} ${belt-9}l-9 2 -3 -8q0 -4 12 -2l6 5z" fill="${paint}" stroke="#24303a" stroke-width="1.5"/>
  <path d="M${rear+37} 170l${front-rear-73} -6 -4 7z" fill="#eef1eb" opacity=".4"/>
  <path d="M${tail} ${belt+5}l23 1 -3 9h-23z" fill="#b63036" stroke="#262a30"/><path d="M${tail+3} ${belt+9}h15" stroke="#ffd7a8" stroke-width="2"/>
  <path d="M476 ${belt+5}l25 3 11 8 -30 -2z" fill="#dce9df" stroke="#394951"/><path d="M501 ${belt+9}l8 4 -8 -1z" fill="#eba443"/>
  <path d="M493 159l29 -2 -2 10 -30 2z" fill="#1b242c"/><path d="M496 161l20 -1m-21 4 20 -1" stroke="#76878d"/>
  ${wide?[rear,front].map(x=>`<path d="M${x-39} 174q-1 -41 39 -42 33 0 40 39" fill="none" stroke="#282e35" stroke-width="6" opacity=".8"/>`).join(''):''}</g>
  ${wide?`<path d="M${rear+34} 175h${front-rear-69}l6 6H${rear+30}zM${front+32} 175l47 -5 5 5 -53 6z" fill="#343c43"/>`:''}</g></svg>`;
}
if (typeof module !== 'undefined') module.exports=renderCar;
