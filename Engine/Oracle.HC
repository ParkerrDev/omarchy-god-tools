//Kept in Adam, so the Bible is parsed once and not on every passage.
I64 oracle_rev=2;
CDoc *oracle_bible=NULL;
CDocEntry **oracle_lines=NULL; //Where each of the Bible's lines starts.

U0 OracleBible()
{//Parse the Bible and lay it out once, as $LK,"DocGoToLine",A="MN:DocGoToLine"$ would each time.
  CDocEntry *doc_e;
  I64 line=1;
  oracle_bible=DocRead(BIBLE_FILENAME,DOCF_PLAIN_TEXT|DOCF_NO_CURSOR);
  DocGoToLine(oracle_bible,1);
  oracle_lines=CAlloc((ST_BIBLE_LINES+2)*sizeof(CDocEntry *));
  doc_e=oracle_bible->head.next;
  oracle_lines[1]=doc_e;
  while (doc_e!=oracle_bible && line<=ST_BIBLE_LINES) {
    if (doc_e->type_u8==DOCT_NEW_LINE)
      oracle_lines[++line]=doc_e->next;
    doc_e=doc_e->next;
  }
}

U8 *OracleVerse(CDoc *doc,I64 line)
{//$LK,"BibleLine2Verse",A="MN:BibleLine2Verse"$ on the kept Bible, which it leaves alone.
  CDocEntry *doc_e;
  I64 i=0,cnt=DefineCnt("ST_BIBLE_BOOKS"),start=0,last_start=0;
  U8 *ptr=DefineSub(0,"ST_BIBLE_BOOK_LINES"),*ptr2,*tag,*res=NULL;
  while (i<=cnt) {
    last_start=start;
    start=Str2I64(ptr);
    if (line<start)
      break;
    i++;
    ptr+=StrLen(ptr)+1;
  }
  if (!(0<=--i<cnt))
    return NULL;
  doc_e=oracle_lines[line];
  while (doc_e!=doc && (doc_e->type_u8!=DOCT_TEXT || !*doc_e->tag))
    doc_e=doc_e->next;
  if (doc_e->type_u8==DOCT_TEXT && '0'<=*doc_e->tag<='9') {
    tag=ptr2=StrNew(doc_e->tag);
    while ('0'<=*ptr2<='9' || *ptr2==':')
      ptr2++;
    *ptr2=0;
    res=MStrPrint("%Z %s",i,"ST_BIBLE_BOOKS",tag);
    Free(tag);
    return res;
  }
  while (TRUE) {
    doc_e=doc_e->last;
    if (doc_e==doc)
      return NULL;
    if (doc_e->y+1<last_start)
      return MStrPrint("%Z",i,"ST_BIBLE_BOOKS");
    if (doc_e->type_u8==DOCT_TEXT && StrLen(doc_e->tag)>=3) {
      tag=StrNew(doc_e->tag);
      ptr=tag+StrLen(tag)-1;
      while (ptr>tag && (!('0'<=*(ptr-1)<='9') || *ptr!=':' ||
	    !('0'<=*(ptr+1)<='9')))
	ptr--;
      ptr--;
      while (ptr>=tag && '0'<=*ptr<='9')
	ptr--;
      ptr2=++ptr;
      if ('0'<=*ptr2++<='9') {
	while ('0'<=*ptr2<='9')
	  ptr2++;
	if (*ptr2++==':' && '0'<=*ptr2++<='9') {
	  while ('0'<=*ptr2<='9')
	    ptr2++;
	  *ptr2=0;
	  res=MStrPrint("%Z %s",i,"ST_BIBLE_BOOKS",ptr);
	}
      }
      Free(tag);
      if (res)
	return res;
    }
  }
}

U0 Oracle(U8 *out,I64 lines,I64 time_a,I64 time_b,I64 time_c)
{//Use TempleOS's own word and Bible selection, with the key's timing bits.
  I64 start,size=0;
  U8 *verse,*text;
  CDoc *doc;
  CDocEntry *doc_e;
  FifoU8Flush(god.fifo);
  GodBitsIns(GOD_GOOD_BITS,time_a>>GOD_BAD_BITS);
  GodBitsIns(GOD_GOOD_BITS,time_b>>GOD_BAD_BITS);
  GodBitsIns(GOD_GOOD_BITS,time_c>>GOD_BAD_BITS);
  if (!lines) {
    StrCpy(out,GodWordStr);
    return;
  }
  start=GodBits(21)%(ST_BIBLE_LINES-(lines-1))+1;
  if (!oracle_bible)
    OracleBible;
  verse=OracleVerse(oracle_bible,start);
  doc=DocNew;
  DocPrint(doc,"%s\n\n",verse);
  Free(verse);
  doc_e=oracle_lines[start];
  while (lines>0 && doc_e!=oracle_bible) {
    if (doc_e->type_u8==DOCT_TEXT)
      DocPrint(doc,"%s",doc_e->tag);
    else if (doc_e->type_u8==DOCT_NEW_LINE) {
      DocPutKey(doc,'\n');
      lines--;
    }
    doc_e=doc_e->next;
  }
  text=DocSave(doc,&size);
  if (size>6000)
    size=6000;
  MemCpy(out,text,size);
  out[size]=0;
  Free(text);
  DocDel(doc);
}
