// A JSON request and each subsequent viewer event have the same byte limit.
export function Lines(accept,limit=512) {
  const line=Buffer.alloc(limit);
  let used=0;
  return chunk=>{
    for(let pos=0;pos<chunk.length;) {
      const end=chunk.indexOf(10,pos);
      const length=(end<0?chunk.length:end)-pos;
      if(length>limit-used)throw Error("Line too long");
      chunk.copy(line,used,pos,pos+length);
      used+=length;
      if(end<0)return;
      const text=line.toString("utf8",0,used);
      used=0;
      if(!accept(text))return;
      pos=end+1;
    }
  };
}

// Reserve one additional slot for autosave and shutdown, even under load.
export function Serial(limit=16) {
  let pending=0,turn=Promise.resolve();
  const queue=(job,save=false)=>{
    if(pending>=limit+Number(save))return Promise.reject(Error("TempleOS is busy"));
    pending++;
    const run=turn.then(job).finally(()=>{pending--});
    turn=run.catch(()=>{});
    return run;
  };
  queue.idle=()=>turn;
  return queue;
}

export function Session(client,{view,input,answer},timeout=5000) {
  let viewing=false,done=false;
  client.on("error",()=>client.destroy());
  client.setTimeout(timeout,()=>client.destroy());
  const receive=Lines(line=>{
    if(viewing) {
      input(line);
      return true;
    }
    const sent=JSON.parse(line);
    if(!sent || typeof sent!=="object")throw Error("Not a request");
    if(sent.do==="view" && ["song","doodle","desktop"].includes(sent.tool)) {
      view(client,sent.tool);
      viewing=true;
      client.setTimeout(0);
      return true;
    }
    done=true;
    client.setTimeout(30000);
    answer(sent).then(reply=>({ok:true,...reply}),error=>({ok:false,text:String(error.message||error)}))
      .then(reply=>client.end(JSON.stringify({...reply,said:reply.text??""})+"\n",()=>client.destroy()));
    return false;
  });
  client.on("data",chunk=>{
    if(done)return;
    try {receive(chunk)} catch {done=true;client.destroy()}
  });
}
