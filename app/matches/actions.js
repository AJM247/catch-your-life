'use server';
import {member} from '../../lib/member';
import {redirect} from 'next/navigation';
export async function react(form){const {s}=await member();const target=String(form.get('target')||'');const operation=String(form.get('operation')||'');const back=String(form.get('back')||'');const allowed=['/matches','/matches/recommended','/likes','/likes/received','/likes/passes'];const path=allowed.includes(back)||/^\/discover\/[0-9a-f-]{36}$/i.test(back)?back:'/matches/recommended';if(!/^[0-9a-f-]{36}$/i.test(target))redirect(path+'?error=Invalid+member');const {data,error}=await s.rpc('stage6_action',{target,operation});redirect(path+'?'+new URLSearchParams(error?{error:error.message}:data?{matched:'1'}:{saved:'1'}));}
export async function markRead(){const {s}=await member();const {error}=await s.rpc('stage6_read');redirect('/notifications'+(error?'?error=Unable+to+mark+read':''));}
