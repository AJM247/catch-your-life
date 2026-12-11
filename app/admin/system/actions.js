'use server';
import {supabase} from '../../../lib/supabase';
import {redirect} from 'next/navigation';
export async function configure(form){const s=await supabase();const {error}=await s.rpc('stage12_config',{m:form.get('maintenance')==='on',r:form.get('registration')==='on'});redirect('/admin/system?result='+ (error?'failed':'saved'));}
export async function cleanup(){const s=await supabase();const {error}=await s.rpc('stage12_cleanup');redirect('/admin/system?result='+ (error?'failed':'cleaned'));}
