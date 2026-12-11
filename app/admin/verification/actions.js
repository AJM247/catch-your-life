'use server';import {supabase} from '../../../lib/supabase';import {redirect} from 'next/navigation';
export async function review(f){const s=await supabase();const {error}=await s.rpc('stage10_review',{ids:f.getAll('ids'),decision:f.get('decision'),reason:String(f.get('reason')||'')});redirect('/admin/verification?'+(error?'error=review':'saved=1'))}
export async function warn(f){const s=await supabase();const {error}=await s.rpc('stage10_warn',{target:f.get('target'),reason:f.get('reason')});redirect('/admin/verification?'+(error?'error=warning':'saved=1'))}
