import 'server-only';
import {createClient} from '@supabase/supabase-js';
import {createHmac} from 'node:crypto';
import {headers} from 'next/headers';
import {supabase} from './supabase';
export async function allowed(scope){const s=await supabase();const {data:f,error}=await s.rpc('stage12_flags');if(error||!f)return false;if(scope==='register'&&!f.registration)return false;const key=process.env.SUPABASE_SERVICE_ROLE_KEY,secret=process.env.RATE_LIMIT_SECRET;if(!key||!secret)return process.env.NODE_ENV!=='production'||process.env.REQUIRE_AUTH_RATE_LIMIT!=='true';const h=await headers();const ip=h.get('x-vercel-forwarded-for')?.split(',')[0]?.trim()||'unknown';const subject=createHmac('sha256',secret).update(ip).digest('hex');const admin=createClient(process.env.NEXT_PUBLIC_SUPABASE_URL,key,{auth:{persistSession:false}});const {data,error:e}=await admin.rpc('stage12_limit',{s:scope,k:subject});return !e&&data===true;}
