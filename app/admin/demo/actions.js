'use server';
import {supabase} from '../../../lib/supabase';import {redirect} from 'next/navigation';
export async function manage(form){const s=await supabase();const op=String(form.get('op'));const ids=form.getAll('ids').map(Number).filter(n=>Number.isInteger(n)&&n>=1&&n<=100);const {error}=await s.rpc('stage129_manage',{op,ids,payload:{enabled:form.get('enabled')==='on',replies:form.get('replies')==='on',welcome:String(form.get('welcome')||''),reply:String(form.get('reply')||'')}});redirect('/admin/demo?result='+(error?'failed':'saved'));}
