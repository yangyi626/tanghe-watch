/* TangHe synchronous browser checkpoint. No network; one game-specific namespace. */
(() => {
 const KEY='tanghe_campaign_v1.json';
 window.TangheStorage={
  read(backup=false){try{return localStorage.getItem(KEY+(backup?'.bak':''))||''}catch{return ''}},
  write(text){
   try {
    const state=JSON.parse(text);
    if(!state||!Number.isInteger(state.schema)||!Number.isInteger(state.act_index))return 'invalid';
    const previous=localStorage.getItem(KEY);
    if(previous){
     try{const old=JSON.parse(previous);if(old&&Number.isInteger(old.schema)&&old.choices&&old.flags)localStorage.setItem(KEY+'.bak',previous)}catch{}
    }
    localStorage.setItem(KEY,text);
    return localStorage.getItem(KEY)===text?'ok':'readback_failed';
   } catch(error) {return error?.name||'storage_unavailable'}
  }
 };
})();
